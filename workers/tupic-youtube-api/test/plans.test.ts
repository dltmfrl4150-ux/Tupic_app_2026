import { describe, expect, it } from 'vitest';
import { PLANS, resolveMaxVideos } from '../src/config/plans';

describe('plans', () => {
  it('defines FREE / PREMIUM / PRO limits', () => {
    expect(PLANS.FREE.playlistImportsPerMonth).toBe(2);
    expect(PLANS.FREE.maxVideosPerImport).toBe(50);
    expect(PLANS.PREMIUM.playlistImportsPerMonth).toBe(10);
    expect(PLANS.PREMIUM.maxVideosPerImport).toBe(200);
    expect(PLANS.PRO.playlistImportsPerMonth).toBe(30);
    expect(PLANS.PRO.maxVideosPerImport).toBe(500);
  });

  it('clamps to first-ship safety max separately from plan', () => {
    expect(
      resolveMaxVideos({ plan: 'PRO', requested: 500, firstShipMax: 50 }),
    ).toBe(50);
    expect(
      resolveMaxVideos({ plan: 'FREE', requested: 100, firstShipMax: 50 }),
    ).toBe(50);
    expect(
      resolveMaxVideos({ plan: 'PREMIUM', requested: 80, firstShipMax: 200 }),
    ).toBe(80);
  });
});
