import { AuthorizationError, CimdFetchError, OAuthProvider } from '@cloudflare/workers-oauth-provider'; import { WebStandardStreamableHTTPServerTransport } from '@modelcontextprotocol/sdk/server/webStandardStreamableHttp.js';
import { keyOk, READ, WRITE, type Env } from './env'; import { consentPage, english, messagePage } from './page'; import { sync } from './sync'; import { server } from './tools';
const html = (body: string, status = 200, headers = new Headers()) => { headers.set('content-type', 'text/html; charset=utf-8'); return new Response(body, { status, headers }); };
async function authorize(req: Request, env: Env): Promise<Response> {
  const o = env.OAUTH_PROVIDER, url = new URL(req.url);
  try {
    if (req.method === 'POST') {
      const f = await req.formData(), handle = String(f.get('handle'));
      if (f.get('decision') !== 'approve') { const d = await o.denyConsent(req, handle); return new Response(null, { status: 302, headers: d.headers }); }
      if (!(await keyOk(env, String(f.get('key') ?? '').trim()))) { await new Promise(r => setTimeout(r, 700)); url.searchParams.set('bad', '1'); return new Response(null, { status: 303, headers: { location: url.pathname + url.search } }); }
      const a = await o.approveConsent(req, handle, { scope: [READ, ...(f.get('write') ? [WRITE] : []), 'offline_access'] }); const { redirectTo } = await o.completeAuthorization({ request: a.request, userId: 'owner', metadata: {}, scope: a.request.scope, props: {} }); a.headers.set('location', redirectTo); return new Response(null, { status: 302, headers: a.headers });
    }
    const bad = url.searchParams.has('bad'); url.searchParams.delete('bad'); const r = await o.parseAuthRequest(new Request(url, req)), d = await o.describeConsent(r), c = await o.beginConsent(r); return html(consentPage(d, c.handle, bad, english(req)), 200, c.headers);
  } catch (e) {
    if (e instanceof AuthorizationError && e.redirectTo) return Response.redirect(e.redirectTo, 302);
    if (e instanceof AuthorizationError || e instanceof CimdFetchError) return html(english(req) ? messagePage(true, 'Not connected', 'This page expired or the request is not valid. Go back to Claude and press Connect again.') : messagePage(false, 'ما كمل الربط', 'الصفحة انتهت أو الطلب غير صحيح. ارجع لـ Claude واضغط Connect مرة ثانية.'), 400);
    throw e;
  }
}
const main = { async fetch(req: Request, env: Env): Promise<Response> { const p = new URL(req.url).pathname; if (p === '/sync') return sync(req, env); if (p === '/authorize') return authorize(req, env); if (p === '/' || p === '/server') { const no = !env.APP_KEY || env.APP_KEY.length < 20; return html(english(req) ? messagePage(true, 'The Hadeed server is running', no ? 'One thing left: add the APP_KEY secret (20 characters or more).' : 'Put this address in the app: Settings, Advanced settings, Claude connector.') : messagePage(false, 'سيرفر حديد شغّال', no ? 'باقي تضيف المفتاح APP_KEY (20 حرف أو أكثر).' : 'حط هذا الرابط في التطبيق: الإعدادات، ثم إعدادات متقدمة، ثم كونيكتر Claude.')); } return new Response('Not found', { status: 404 }); } };
const mcp = { async fetch(req: Request, env: Env, ctx: ExecutionContext): Promise<Response> { const scope = (ctx as unknown as { auth: { scope: string[] } }).auth.scope; const s = server(env, scope), t = new WebStandardStreamableHTTPServerTransport({ sessionIdGenerator: undefined, enableJsonResponse: true }); await s.connect(t); return t.handleRequest(req); } };
/** The address is only known at request time, so there is one provider per origin. */
const made = new Map<string, OAuthProvider<Env>>();
const provider = (origin: string) => { let p = made.get(origin); if (!p) { if (made.size > 8) made.clear(); p = new OAuthProvider<Env>({ apiRoute: '/mcp', apiHandler: mcp as never, defaultHandler: main as never, authorizeEndpoint: '/authorize', tokenEndpoint: '/oauth/token', clientRegistrationEndpoint: '/oauth/register', clientIdMetadataDocumentEnabled: true, scopesSupported: [READ, WRITE, 'offline_access'], requiredScopes: [READ, WRITE], resourceMetadata: { resource: origin + '/mcp', authorization_servers: [origin], resource_name: 'Hadeed' } as never, refreshTokenIdleTTL: 90 * 86400 } as never); made.set(origin, p); } return p; };
export default { fetch: (req: Request, env: Env, ctx: ExecutionContext) => provider(new URL(req.url).origin).fetch(req, env, ctx) };
