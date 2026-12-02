import { describe, expect, it } from 'vitest';
import {
  assertFirebaseClaimsShape,
  verifyFirebaseIdToken,
} from '../src/auth/firebase';
import { ApiError } from '../src/errors';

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

describe('firebase auth claims', () => {
  it('requires sub, auth_time, iat, exp', () => {
    expect(() =>
      assertFirebaseClaimsShape({
        sub: 'uid1',
        auth_time: 1,
        iat: 1,
        exp: 2,
      }),
    ).not.toThrow();

    expect(() => assertFirebaseClaimsShape({ sub: 'uid1' })).toThrow(ApiError);
  });

  it('rejects missing Bearer token without network', async () => {
    await expect(
      verifyFirebaseIdToken({
        authorizationHeader: null,
        projectId: 'tupic-project',
        kv: new MemoryKv() as unknown as KVNamespace,
      }),
    ).rejects.toMatchObject({ status: 401, code: 'unauthorized' });
  });

  it('rejects malformed token', async () => {
    await expect(
      verifyFirebaseIdToken({
        authorizationHeader: 'Bearer not-a-jwt',
        projectId: 'tupic-project',
        kv: new MemoryKv() as unknown as KVNamespace,
      }),
    ).rejects.toMatchObject({ status: 401, code: 'unauthorized' });
  });

  it('rejects forged token signature', async () => {
    const header = btoa(JSON.stringify({ alg: 'RS256', kid: 'fake' }));
    const payload = btoa(
      JSON.stringify({
        sub: 'uid',
        aud: 'tupic-project',
        iss: 'https://securetoken.google.com/tupic-project',
        iat: Math.floor(Date.now() / 1000),
        exp: Math.floor(Date.now() / 1000) + 3600,
        auth_time: Math.floor(Date.now() / 1000),
      }),
    );
    const fake = `${header}.${payload}.fakesig`;

    await expect(
      verifyFirebaseIdToken({
        authorizationHeader: `Bearer ${fake}`,
        projectId: 'tupic-project',
        kv: new MemoryKv() as unknown as KVNamespace,
        fetchImpl: async () =>
          new Response(JSON.stringify({ keys: [] }), { status: 200 }),
      }),
    ).rejects.toMatchObject({ status: 401, code: 'unauthorized' });
  });
});
