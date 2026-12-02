import type { Env } from '../env';
import { getEntitlementSnapshot } from '../db/entitlements';
import { jsonOk } from '../errors';

export async function handleEntitlements(params: {
  env: Env;
  uid: string;
  corsHeaders: HeadersInit;
}): Promise<Response> {
  const snap = await getEntitlementSnapshot({
    db: params.env.DB,
    uid: params.uid,
    usageTimezone: params.env.USAGE_TIMEZONE || 'Asia/Seoul',
  });

  return jsonOk(
    {
      uid: snap.uid,
      plan: snap.plan,
      usageTimezone: snap.usageTimezone,
      monthKey: snap.monthKey,
      limits: {
        monthlyPriceKrw: snap.limits.monthlyPriceKrw,
        playlistImportsPerMonth: snap.limits.playlistImportsPerMonth,
        maxVideosPerImport: snap.limits.maxVideosPerImport,
        creatorSyncSlots: snap.limits.creatorSyncSlots,
      },
      usage: {
        playlistImportsUsed: snap.playlistImportsUsed,
        playlistImportsReserved: snap.playlistImportsReserved,
        playlistImportsRemaining: snap.playlistImportsRemaining,
      },
      // Plans are server-managed; clients cannot change plan via this API.
      planMutableByClient: false,
    },
    200,
    params.corsHeaders,
  );
}
