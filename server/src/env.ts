import type { OAuthHelpers } from '@cloudflare/workers-oauth-provider';
export interface Env { DB: D1Database; OAUTH_KV: KVNamespace; APP_KEY: string; OAUTH_PROVIDER: OAuthHelpers }
export const READ = 'workouts:read', WRITE = 'routines:write';
const digest = (s: string) => crypto.subtle.digest('SHA-256', new TextEncoder().encode(s));
/** Constant-time check of the one secret that guards this server. */
export async function keyOk(env: Env, given: string | null | undefined): Promise<boolean> {
  if (!given || !env.APP_KEY || env.APP_KEY.length < 20) return false;
  const [a, b] = await Promise.all([digest(given), digest(env.APP_KEY)]); return crypto.subtle.timingSafeEqual(a, b);
}
