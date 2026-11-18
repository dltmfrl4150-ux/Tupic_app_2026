/**
 * Attack-scenario tests for sharePosts / shareGroups rules.
 *
 * Emulator only (demo project id — never reaches real Firebase):
 *   firebase emulators:exec --only firestore --project demo-tupic \
 *     "node firestore/rules.attack.test.js"
 *
 * Each case asserts the SECURE outcome. A failing case = real rule gap.
 */
const { readFileSync } = require('fs');
const { resolve } = require('path');
const {
  initializeTestEnvironment,
  assertFails,
  assertSucceeds,
} = require('@firebase/rules-unit-testing');
const firebase = require('firebase/compat/app');

const PROJECT_ID = 'demo-tupic';
const RULES = readFileSync(resolve(__dirname, '../firestore.rules'), 'utf8');
const serverTs = () => firebase.firestore.FieldValue.serverTimestamp();

const results = [];
async function check(name, expectation, op) {
  try {
    await (expectation === 'deny' ? assertFails(op()) : assertSucceeds(op()));
    results.push({ name, ok: true });
  } catch (err) {
    results.push({ name, ok: false, detail: String(err && (err.stack || err.message)).slice(0, 700) });
  }
}

function snapshot(overrides = {}) {
  return {
    channelName: 'Channel',
    isKidsChannel: false,
    playOrder: 'oldestAdded',
    videos: [{ youtubeVideoId: 'abc12345678', title: 'Vid', manualOrder: 0 }],
    ...overrides,
  };
}

function post(uid, channelId, version, overrides = {}) {
  return {
    groupId: `${uid}__${channelId}`,
    ownerUid: uid,
    version,
    title: 'Channel',
    category: 'music',
    isKids: false,
    videoCount: 1,
    snapshot: snapshot(),
    createdAt: serverTs(),
    status: 'published',
    ...overrides,
  };
}

/** Mirrors the Flutter client publish transaction (read group, bump, post). */
function publish(ctx, uid, channelId, postId, overrides = {}) {
  const db = ctx.firestore();
  const groupRef = db.collection('shareGroups').doc(`${uid}__${channelId}`);
  const postRef = db.collection('sharePosts').doc(postId);
  return db.runTransaction(async (tx) => {
    const snap = await tx.get(groupRef);
    const next = snap.exists ? snap.data().latestVersion + 1 : 1;
    if (snap.exists) {
      tx.set(
        groupRef,
        { ownerUid: uid, sourceChannelId: channelId, latestVersion: next, updatedAt: serverTs() },
        { merge: true },
      );
    } else {
      tx.set(groupRef, {
        ownerUid: uid,
        sourceChannelId: channelId,
        latestVersion: next,
        createdAt: serverTs(),
        updatedAt: serverTs(),
      });
    }
    tx.set(postRef, post(uid, channelId, next, overrides));
  });
}

async function main() {
  const env = await initializeTestEnvironment({
    projectId: PROJECT_ID,
    firestore: { rules: RULES, host: '127.0.0.1', port: 8080 },
  });
  try {
    await env.clearFirestore();
    const alice = env.authenticatedContext('alice');
    const bob = env.authenticatedContext('bob');
    const posts = (ctx) => ctx.firestore().collection('sharePosts');

    // --- Regression: normal client flows must keep working ---
    await check('normal publish v1', 'allow', () => publish(alice, 'alice', 'ch_main', 'p1'));
    await check('normal publish v2', 'allow', () => publish(alice, 'alice', 'ch_main', 'p2'));
    await check('kids publish (isKids matches snapshot)', 'allow', () =>
      publish(alice, 'alice', 'ch_kids', 'k1', {
        isKids: true,
        category: 'kids',
        snapshot: snapshot({ isKidsChannel: true }),
      }),
    );
    await check('owner cancels own post', 'allow', () =>
      posts(alice).doc('p1').update({ status: 'cancelled', cancelledAt: serverTs() }),
    );

    // --- 1. isKids vs snapshot.isKidsChannel ---
    await check('isKids=true with general snapshot', 'deny', () =>
      publish(alice, 'alice', 'ch_a1', 'a1', { isKids: true }),
    );
    await check('isKids=false with kids snapshot', 'deny', () =>
      publish(alice, 'alice', 'ch_a1b', 'a1b', { snapshot: snapshot({ isKidsChannel: true }) }),
    );

    // --- 2. duplicate post for same group + version ---
    // Group alice__ch_main is at latestVersion 2 now.
    await check('second post with same version, no group bump', 'deny', () =>
      posts(alice).doc('dup').set(post('alice', 'ch_main', 2)),
    );

    // --- 3. other user's post ---
    await check('bob cancels alice post', 'deny', () =>
      posts(bob).doc('p2').update({ status: 'cancelled', cancelledAt: serverTs() }),
    );
    await check('bob rewrites ownerUid to himself', 'deny', () =>
      posts(bob).doc('p2').update({ ownerUid: 'bob', status: 'cancelled', cancelledAt: serverTs() }),
    );
    await check('bob edits alice post title', 'deny', () =>
      posts(bob).doc('p2').update({ title: 'pwned' }),
    );
    await check('bob posts into alice group', 'deny', () =>
      posts(bob).doc('b1').set(post('alice', 'ch_main', 2, { ownerUid: 'bob' })),
    );
    await check('bob deletes alice post', 'deny', () => posts(bob).doc('p2').delete());

    // --- 4. reactivating a cancelled post ---
    await check('owner reactivates cancelled post', 'deny', () =>
      posts(alice).doc('p1').update({ status: 'published' }),
    );
    await check('owner rewrites cancelledAt', 'deny', () =>
      posts(alice).doc('p1').update({ status: 'cancelled', cancelledAt: new Date(2000, 0, 1) }),
    );
    await check('owner edits snapshot while cancelling', 'deny', () =>
      posts(alice).doc('p2').update({
        status: 'cancelled',
        cancelledAt: serverTs(),
        snapshot: snapshot({ channelName: 'swapped' }),
      }),
    );

    // --- 5. forged video list / required fields ---
    await check('videoCount does not match videos', 'deny', () =>
      publish(alice, 'alice', 'ch_f1', 'f1', { videoCount: 5 }),
    );
    await check('empty videos list', 'deny', () =>
      publish(alice, 'alice', 'ch_f2', 'f2', { videoCount: 0, snapshot: snapshot({ videos: [] }) }),
    );
    await check('missing title', 'deny', () => {
      const p = post('alice', 'ch_f3', 1);
      delete p.title;
      return posts(alice).doc('f3').set(p);
    });
    await check('extra top-level field', 'deny', () =>
      publish(alice, 'alice', 'ch_f4', 'f4', { featured: true }),
    );
    await check('created as cancelled', 'deny', () =>
      publish(alice, 'alice', 'ch_f5', 'f5', { status: 'cancelled' }),
    );
    await check('unknown category', 'deny', () =>
      publish(alice, 'alice', 'ch_f6', 'f6', { category: 'adult' }),
    );
    await check('createdAt forged far in the future (pins to top)', 'deny', () =>
      publish(alice, 'alice', 'ch_f7', 'f7', { createdAt: new Date(2099, 0, 1) }),
    );
    await check('snapshot extra key', 'deny', () =>
      publish(alice, 'alice', 'ch_f8', 'f8', { snapshot: { ...snapshot(), hidden: 'x' } }),
    );

    // --- Known limits (informational; rules cannot loop over lists or see
    //     sibling writes). Reported, never fail the run. ---
    const limits = [];
    async function probe(name, op) {
      try {
        await op();
        limits.push(`ALLOWED  ${name}`);
      } catch (_) {
        limits.push(`blocked  ${name}`);
      }
    }
    await probe('two posts for one version inside a single batch', () => {
      const db = alice.firestore();
      const batch = db.batch();
      batch.set(db.collection('shareGroups').doc('alice__ch_l1'), {
        ownerUid: 'alice', sourceChannelId: 'ch_l1', latestVersion: 1,
        createdAt: serverTs(), updatedAt: serverTs(),
      });
      batch.set(db.collection('sharePosts').doc('l1a'), post('alice', 'ch_l1', 1));
      batch.set(db.collection('sharePosts').doc('l1b'), post('alice', 'ch_l1', 1));
      return batch.commit();
    });
    await probe('non-map / malformed entries inside snapshot.videos', () =>
      publish(alice, 'alice', 'ch_l2', 'l2', {
        videoCount: 2,
        snapshot: snapshot({ videos: ['not-a-map', { youtubeVideoId: 7 }] }),
      }),
    );
    await probe('arbitrary third-party thumbnailUrl in a video entry', () =>
      publish(alice, 'alice', 'ch_l3', 'l3', {
        snapshot: snapshot({
          videos: [{ youtubeVideoId: 'abc12345678', title: 'V', manualOrder: 0,
            thumbnailUrl: 'https://tracker.example/p.gif' }],
        }),
      }),
    );
    await probe('post title differs from snapshot.channelName', () =>
      publish(alice, 'alice', 'ch_l4', 'l4', { title: 'Different title' }),
    );

    const failed = results.filter((r) => !r.ok);
    for (const r of results) {
      console.log(`${r.ok ? 'PASS' : 'FAIL'}  ${r.name}${r.ok ? '' : `  (${r.detail})`}`);
    }
    console.log(`\nattack tests: ${results.length - failed.length}/${results.length} secure`);
    console.log('\nknown limits (informational):');
    for (const line of limits) console.log(`  ${line}`);
    if (failed.length) process.exitCode = 1;
  } finally {
    await env.cleanup();
  }
}

main().catch((err) => {
  console.error('attack tests: ERROR', err);
  process.exit(1);
});
