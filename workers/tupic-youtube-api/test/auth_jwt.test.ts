import { describe, expect, it } from 'vitest';
import { SignJWT, exportJWK, generateKeyPair } from 'jose';
import { verifyFirebaseIdToken } from '../src/auth/firebase';

class MemoryKv {
  store = new Map<string, string>();
  async get(key: string): Promise<string | null> {
    return this.store.get(key) ?? null;
  }
  async put(key: string, value: string): Promise<void> {
    this.store.set(key, value);
  }
  async delete(key: string): Promise<void> {
    this.store.delete(key);
  }
}

async function mintToken(params: {
  privateKey: CryptoKey;
  kid: string;
  aud: string;
  iss: string;
  exp: number;
  iat: number;
}) {
  return new SignJWT({
    auth_time: params.iat,
  })
    .setProtectedHeader({ alg: 'RS256', kid: params.kid })
    .setSubject('test-uid-1')
    .setAudience(params.aud)
    .setIssuer(params.iss)
    .setIssuedAt(params.iat)
    .setExpirationTime(params.exp)
    .sign(params.privateKey);
}

describe('firebase jwt verify (local keys)', () => {
  it('accepts valid token and rejects expired / wrong project', async () => {
    const { publicKey, privateKey } = await generateKeyPair('RS256');
    const jwk = await exportJWK(publicKey);
    jwk.kid = 'test-kid';
    jwk.alg = 'RS256';
    jwk.use = 'sig';

    const kv = new MemoryKv();
    await kv.put('firebase:jwks:v1', JSON.stringify({ keys: [jwk] }));

    const now = Math.floor(Date.now() / 1000);
    const good = await mintToken({
      privateKey,
      kid: 'test-kid',
      aud: 'tupic-project',
      iss: 'https://securetoken.google.com/tupic-project',
      iat: now - 10,
      exp: now + 3600,
    });

    const user = await verifyFirebaseIdToken({
      authorizationHeader: `Bearer ${good}`,
      projectId: 'tupic-project',
      kv: kv as unknown as KVNamespace,
      now: new Date(now * 1000),
    });
    expect(user.uid).toBe('test-uid-1');

    const expired = await mintToken({
      privateKey,
      kid: 'test-kid',
      aud: 'tupic-project',
      iss: 'https://securetoken.google.com/tupic-project',
      iat: now - 7200,
      exp: now - 60,
    });
    await expect(
      verifyFirebaseIdToken({
        authorizationHeader: `Bearer ${expired}`,
        projectId: 'tupic-project',
        kv: kv as unknown as KVNamespace,
        now: new Date(now * 1000),
      }),
    ).rejects.toMatchObject({ status: 401, code: 'unauthorized' });

    const wrongProject = await mintToken({
      privateKey,
      kid: 'test-kid',
      aud: 'other-project',
      iss: 'https://securetoken.google.com/other-project',
      iat: now - 10,
      exp: now + 3600,
    });
    await expect(
      verifyFirebaseIdToken({
        authorizationHeader: `Bearer ${wrongProject}`,
        projectId: 'tupic-project',
        kv: kv as unknown as KVNamespace,
        now: new Date(now * 1000),
      }),
    ).rejects.toMatchObject({ status: 401, code: 'unauthorized' });
  });
});
