// Rate-limit probes (AC-61 429, login/signup/reset/report/guest throttles). Run against a server with RACK_ATTACK_ENABLED=1 and fresh counters.
// Target should run with RACK_ATTACK_ENABLED=1 for the throttle probes. BASE=http://127.0.0.1:3100
import { launch, chromium, BASE, rec, results, db, answersForItem, itemId, text, playRound } from './lib.mjs';
import { createRequire } from 'node:module';
import fs from 'node:fs';
const require = createRequire(process.env.PW_DIR + '/');
const { request } = require('playwright-core');
const b = await launch();
const stamp = Date.now().toString(36); const PW = 'correct horse battery';
const out = { probes: [] };
const note = (k, v) => { out.probes.push([k, v]); console.log('  ..', k, JSON.stringify(v).slice(0, 300)); };
async function csrfOf(ctx, path = '/') { const h = await (await ctx.get(path)).text(); return (h.match(/csrf-token" content="([^"]+)/) || [])[1]; }
async function guest(ctx) { const t = await csrfOf(ctx); const r = await ctx.post('/runden', { form: { authenticity_token: t }, maxRedirects: 0 }); return r; }
async function signup(ctx, email) { const t = await csrfOf(ctx, '/registrieren'); return ctx.post('/registrieren', { form: { authenticity_token: t, email, password: PW }, maxRedirects: 0 }); }
const me = async (ctx) => (await ctx.get('/api/v1/me')).json();

const api = async () => {
  const raw = await request.newContext({ baseURL: BASE, ignoreHTTPSErrors: true });
  for (const m of ['post', 'patch', 'delete', 'put']) {
    const orig = raw[m].bind(raw); raw['raw_' + m] = orig;
    raw[m] = async (url, opts = {}) => {
      if (url.startsWith('/api/') && !(opts.headers && opts.headers.Authorization)) { raw._t ||= await csrfOf(raw); opts = { ...opts, headers: { ...(opts.headers || {}), 'X-CSRF-Token': raw._t } }; }
      return orig(url, opts);
    };
  }
  return raw;
};
const stamp2 = stamp; const emailE = `rl-e-${stamp}@example.test`; const bid = null;
// ===== rate limits (needs rack-attack enabled)
const rl = {};
const T = await api(); const eml = `rl-${stamp}@example.test`;
const seq = []; for (let i = 0; i < 8; i++) { const r = await T.post('/api/v1/auth/login', { data: { email: eml, password: 'bad password ' + i } }); seq.push(r.status()); }
rl.login = seq; const retry = (await T.post('/api/v1/auth/login', { data: { email: eml, password: 'x' } })).headers()['retry-after'];
const seq2 = []; for (let i = 0; i < 5; i++) { const r = await T.post('/api/v1/auth/password_reset', { data: { email: eml } }); seq2.push(r.status()); } rl.reset = seq2;
const T2 = await api(); const seq3 = []; for (let i = 0; i < 12; i++) { const r = await T2.post('/api/v1/auth/signup', { data: { email: `rls-${i}-${stamp}@example.test`, password: PW } }); seq3.push(r.status()); } rl.signup = seq3;
// report 20/hour per user
const RP = await api(); await guest(RP); const sresp = await (await RP.get('/api/v1/sessions/current')).json(); let sid = sresp.session.id; let it = sresp.item.id; const rseq = [];
for (let i = 0; i < 23; i++) { const r = await RP.post(`/api/v1/items/${it}/report`, { data: { category: 'other' } }); rseq.push(r.status()); const j = await r.json().catch(() => ({})); const nxt = j.replacement?.id || j.item?.id; if (nxt) it = nxt; }
rl.report = rseq;
// guest creation per ip: 130 quick guest creations
const gs = []; for (let i = 0; i < 125; i++) { const c = await api(); const r = await c.post('/api/v1/auth/guest', { data: {} }); gs.push(r.status()); await c.dispose(); } rl.guestCreate = { ok: gs.filter(s => s < 300).length, throttled: gs.filter(s => s === 429).length, first429At: gs.indexOf(429) };
rec('SEC-ratelimits', rl.login.includes(429) && rl.reset.includes(429) && rl.signup.includes(429) && rl.report.includes(429) && rl.guestCreate.throttled > 0, `login ${rl.login}, reset ${rl.reset}, signup ${rl.signup}, report ${rl.report}, guest creation ${JSON.stringify(rl.guestCreate)}; retry-after=${retry}`);
fs.writeFileSync(process.env.OUT || '/tmp/ratelimits.json', JSON.stringify({ results, rl }, null, 1));
await b.close();
