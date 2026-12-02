export type PlanId = 'FREE' | 'PREMIUM' | 'PRO';

export interface PlanLimits {
  plan: PlanId;
  monthlyPriceKrw: number;
  playlistImportsPerMonth: number;
  maxVideosPerImport: number;
  /** Future creator-sync slots (not enforced in phase 1). */
  creatorSyncSlots: number;
}

export const PLANS: Record<PlanId, PlanLimits> = {
  FREE: {
    plan: 'FREE',
    monthlyPriceKrw: 0,
    playlistImportsPerMonth: 2,
    maxVideosPerImport: 50,
    creatorSyncSlots: 0,
  },
  PREMIUM: {
    plan: 'PREMIUM',
    monthlyPriceKrw: 1900,
    playlistImportsPerMonth: 10,
    maxVideosPerImport: 200,
    creatorSyncSlots: 5,
  },
  PRO: {
    plan: 'PRO',
    monthlyPriceKrw: 3900,
    playlistImportsPerMonth: 30,
    maxVideosPerImport: 500,
    creatorSyncSlots: 15,
  },
};

export function isPlanId(value: string): value is PlanId {
  return value === 'FREE' || value === 'PREMIUM' || value === 'PRO';
}

export function getPlanLimits(plan: PlanId): PlanLimits {
  return PLANS[plan];
}

/**
 * Effective max videos for an import: min(plan, first-ship safety cap, requested).
 * Separates plan entitlements from early production clamp.
 */
export function resolveMaxVideos(params: {
  plan: PlanId;
  requested?: number;
  firstShipMax: number;
}): number {
  const planMax = getPlanLimits(params.plan).maxVideosPerImport;
  const safety = Math.max(1, params.firstShipMax);
  const requested =
    typeof params.requested === 'number' && Number.isFinite(params.requested)
      ? Math.floor(params.requested)
      : planMax;
  return Math.max(1, Math.min(planMax, safety, requested));
}
