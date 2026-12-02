import { jsonOk } from '../errors';

/** Public health — no config, secrets, or user data. */
export function handleHealth(corsHeaders: HeadersInit): Response {
  return jsonOk({ ok: true }, 200, corsHeaders);
}
