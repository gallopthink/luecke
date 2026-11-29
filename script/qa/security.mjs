// Security probes (authz/IDOR, CSRF, rate limits, cookie flags, XSS, mass assignment, open redirect, odd input).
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
// ---------- two users + one admin-less
const A = await api(), B = await api(), C = await api();
await guest(A); await guest(B); await guest(C);
const sessA = await A.get('/api/v1/sessions/current'); const sessAj = await sessA.json();
const sessB = await B.get('/api/v1/sessions/current'); const sessBj = await sessB.json();
note('api sessions create shape', Object.keys(sessAj));
const sidB = sessBj.session?.id || sessBj.id; const itemB = sessBj.item?.id || sessBj.session?.current_item?.id;
const sidA = sessAj.session?.id || sessAj.id; const itemA = sessAj.item?.id;
// ===== IDOR
const idor = {};
idor.sessionGet = (await A.get(`/api/v1/sessions/${sidB}`)).status();
idor.sessionRecap = (await A.get(`/api/v1/sessions/${sidB}/recap`)).status();
idor.nextItem = (await A.post(`/api/v1/sessions/${sidB}/next_item`, { data: {} })).status();
idor.answer = (await A.post(`/api/v1/items/${itemB}/answer`, { data: { answer: 'x', client_attempt_id: 'qa-idor-0001' } })).status();
idor.report = (await A.post(`/api/v1/items/${itemB}/report`, { data: { category: 'other' } })).status();
idor.htmlExercise = (await A.get(`/runden/${sidB}/uebung`)).status();
idor.htmlRecap = (await A.get(`/runden/${sidB}/auswertung`)).status();
const tA = await csrfOf(A);
idor.htmlAnswer = (await A.post(`/runden/${sidB}/antworten`, { form: { authenticity_token: tA, item: itemB, answer: 'x', client_attempt_id: 'qa-idor-0002' }, maxRedirects: 0 })).status();
idor.htmlAdvance = (await A.post(`/runden/${sidB}/weiter`, { form: { authenticity_token: tA }, maxRedirects: 0 })).status();
idor.reportSheet = (await A.get(`/fehler-melden?satz=${itemB}`)).status();
const bAttempts = db().prepare('select count(*) c from attempts a join users u on u.id=a.user_id where u.public_id=?').get((await me(B)).user.id).c;
rec('SEC-idor-sessions', Object.entries(idor).every(([k, s]) => [403, 404].includes(s) || (k === 'htmlAnswer' && s === 303)) && bAttempts === 0 && !db().prepare("select 1 x from attempts where client_attempt_id like 'qa-idor%'").get(), `A accessing B's session/item: ${JSON.stringify(idor)}; B attempts written by A: ${bAttempts}`);
// user report/other-user routes
const bid = (await me(B)).user.id;
const nr = await A.post(`/api/v1/users/${bid}/report`, { data: { category: 'other' } }); note('report guest B without name by A', nr.status());
// admin endpoints as a plain guest and as plain registered
const adm = {};
for (const p of ['/api/v1/admin/reports', '/api/v1/admin/pool', '/api/v1/admin/generation_runs', '/api/v1/admin/rule_cards']) adm[p] = (await A.get(p)).status();
adm.approve = (await A.post('/api/v1/admin/exercises/ex_NOPE/approve', { data: {} })).status();
adm.topup = (await A.post('/api/v1/admin/topup', { data: {} })).status();
adm.rename = (await A.patch(`/api/v1/admin/users/${bid}`, { data: { display_name: 'hacked' } })).status();
adm.htmlRename = (await A.patch(`/admin/namen/${bid}`, { form: { authenticity_token: tA, display_name: 'hacked' }, maxRedirects: 0 })).status();
rec('SEC-admin-authz', Object.values(adm).every(s => [401, 403, 404, 302, 303].includes(s)), `guest vs admin endpoints: ${JSON.stringify(adm)}`);
// ===== group authz
const E = await api(); await guest(E); const emailE = `sec-e-${stamp}@example.test`; await signup(E, emailE);
{ const t = await csrfOf(E, '/konto'); await E.patch('/konto/name', { form: { authenticity_token: t, display_name: 'Sec' + stamp.slice(-5) }, maxRedirects: 0 }); }
const gr = await E.post('/api/v1/groups', { data: { name: 'SecGroup' } }); const grj = await gr.json(); note('group create', [gr.status(), Object.keys(grj)]);
const gid = grj.group?.id; const gcode = grj.group?.invite_code;
const gi = {};
gi.get = (await A.get(`/api/v1/groups/${gid}`)).status();
gi.rotate = (await A.post(`/api/v1/groups/${gid}/invite/rotate`, { data: {} })).status();
gi.kick = (await A.delete(`/api/v1/groups/${gid}/members/${(await me(E)).user.id}`)).status();
gi.leave = (await A.delete(`/api/v1/groups/${gid}/membership`)).status();
gi.htmlShow = (await A.get(`/gruppen/${gid}`)).status();
gi.htmlRotate = (await A.post(`/gruppen/${gid}/einladung`, { form: { authenticity_token: tA }, maxRedirects: 0 })).status();
gi.htmlKick = (await A.delete(`/gruppen/${gid}/mitglieder/${(await me(E)).user.id}`, { form: { authenticity_token: tA }, maxRedirects: 0 })).status();
gi.previewNoCode = (await A.get('/api/v1/groups/preview?code=ZZZZZZZZ')).status();
const preview = await (await A.get(`/api/v1/groups/preview?code=${gcode}`)).text(); note('preview content for valid code (should be name+count only)', preview.slice(0, 300));
rec('SEC-group-authz', [gi.get, gi.rotate, gi.kick, gi.htmlShow, gi.htmlRotate, gi.htmlKick].every(s => [403, 404, 303, 302].includes(s)) && !/members|owner_id|email/.test(preview), `outsider on group ${gid}: ${JSON.stringify(gi)}`);
// member (non-owner) tries to kick/rotate
{ const F = await api(); await guest(F); const tF = await csrfOf(F, '/konto'); await F.patch('/konto/name', { form: { authenticity_token: tF, display_name: 'Mem' + stamp.slice(-5) }, maxRedirects: 0 }); const jr = await F.post('/api/v1/groups/join', { data: { invite_code: gcode } });
  const rot = await F.post(`/api/v1/groups/${gid}/invite/rotate`, { data: {} }); const kick = await F.delete(`/api/v1/groups/${gid}/members/${(await me(E)).user.id}`);
  rec('SEC-group-member-not-owner', jr.status() < 300 && [403, 404].includes(rot.status()) && [403, 404].includes(kick.status()), `member join=${jr.status()} ${(await jr.text()).slice(0, 120)} rotate=${rot.status()} kick owner=${kick.status()} code=${gcode}`); }
// ===== CSRF
const csrf = {};
const N = await api(); const cn = await csrfOf(N);
csrf.runden_no_token = (await N.post('/runden', { maxRedirects: 0 })).status();
csrf.runden_bad_token = (await N.post('/runden', { form: { authenticity_token: 'x' }, maxRedirects: 0 })).status();
const G2 = await api(); await guest(G2);
csrf.answer = (await G2.post(`/runden/${(await (await G2.get('/api/v1/sessions/current')).json()).session?.id}/antworten`, { form: { item: 'x', answer: 'x' }, maxRedirects: 0 })).status();
csrf.login = (await N.post('/anmelden', { form: { email: emailE, password: PW }, maxRedirects: 0 })).status();
csrf.signup = (await N.post('/registrieren', { form: { email: `csrf-${stamp}@example.test`, password: PW }, maxRedirects: 0 })).status();
csrf.logout = (await E.delete('/abmelden', { maxRedirects: 0 })).status();
csrf.deleteAccount = (await E.delete('/konto', { form: { password: PW }, maxRedirects: 0 })).status();
csrf.name = (await E.patch('/konto/name', { form: { display_name: 'CsrfName' }, maxRedirects: 0 })).status();
csrf.group = (await E.post('/gruppen', { form: { name: 'csrfgroup' }, maxRedirects: 0 })).status();
csrf.report = (await E.post('/fehler-meldungen', { form: { kind: 'sentence', item: 'x', category: 'other' }, maxRedirects: 0 })).status();
csrf.password = (await E.patch('/konto/passwort', { form: { current_password: PW, new_password: 'brand new password 1' }, maxRedirects: 0 })).status();
const stillAlive = (await me(E)).user.kind === 'registered' && (await me(E)).user.display_name === 'Sec' + stamp.slice(-5);
rec('SEC-csrf-html', Object.values(csrf).every(s => [422, 403, 400].includes(s)) && stillAlive, `HTML state-changing requests without/invalid token: ${JSON.stringify(csrf)} (account untouched: ${stillAlive})`);
// API with cookie auth, no token, form-encoded cross-site-like
const apiNoCsrf = (await E.raw_post('/api/v1/groups', { form: { name: 'viaform' } })).status();
note('API cookie-auth POST form-encoded without CSRF token (relies on SameSite=Lax)', apiNoCsrf);
// ===== cookies
const cookieProbe = await (async () => { const r = await (await api()); const resp = await r.get('/'); const sc = resp.headersArray().filter(h => h.name.toLowerCase() === 'set-cookie').map(h => h.value); const resp2 = await r.post('/runden', { form: { authenticity_token: (await csrfOf(r)) }, maxRedirects: 0 }); const sc2 = resp2.headersArray().filter(h => h.name.toLowerCase() === 'set-cookie').map(h => h.value); return { get: sc, post: sc2 }; })();
rec('SEC-cookie-flags-dev', [...cookieProbe.get, ...cookieProbe.post].every(c => /httponly/i.test(c) && /samesite=lax/i.test(c)), `Set-Cookie flags (dev, http): ${JSON.stringify([...cookieProbe.get, ...cookieProbe.post].map(c => c.replace(/=[^;]+/, '=…')))}`);
// headers
const hdr = (await (await api()).get('/')).headers();
note('security headers', Object.fromEntries(['content-security-policy', 'x-frame-options', 'x-content-type-options', 'referrer-policy', 'strict-transport-security', 'permissions-policy', 'server', 'x-powered-by'].map(k => [k, hdr[k] || null])));
// ===== mass assignment
const mass = {};
const M = await api(); await guest(M); const mm = await me(M);
const r1 = await M.patch('/api/v1/me', { data: { display_name: 'Mass' + stamp.slice(-5), role: 'admin', kind: 'registered', points_total: 99999, level_estimate: 'C1', name_locked: true, merged_into_id: 1 } });
const after = db().prepare('select role, kind, points_total, level_estimate, name_locked, merged_into_id from users where public_id=?').get(mm.user.id);
mass.me = { status: r1.status(), after };
const tM = await csrfOf(M, '/registrieren');
const rs = await M.post('/registrieren', { form: { authenticity_token: tM, email: `mass-${stamp}@example.test`, password: PW, role: 'admin', 'user[role]': 'admin', kind: 'registered', points_total: '5000' }, maxRedirects: 0 });
const idr = db().prepare('select u.role, u.points_total from identities i join users u on u.id=i.user_id where i.email=?').get(`mass-${stamp}@example.test`);
mass.signup = { status: rs.status(), user: idr };
const gm = await M.post('/api/v1/groups', { data: { name: 'MassGroup', owner_id: 1, invite_code: 'AAAAAAAA', archived_at: null } }); const gmj = await gm.json().catch(() => ({}));
mass.group = { status: gm.status(), code: gmj.group?.invite_code, owner: db().prepare('select owner_id, invite_code from friend_groups order by id desc limit 1').get() };
rec('SEC-mass-assignment', after.role === 'user' && after.points_total === 0 && after.merged_into_id == null && (!idr || (idr.role === 'user' && idr.points_total === 0)) && mass.group.code !== 'AAAAAAAA', `me PATCH extra attrs -> ${JSON.stringify(mass)}`);
// ===== open redirect
const redirects = {};
const O = await api(); await guest(O); const tO = await csrfOf(O, '/konto');
let n = 0; for (const v of ['https://evil.example/x', '//evil.example', '/\\evil.example', 'javascript:alert(1)', 'rangliste\n//evil.example', 'rangliste%0d%0aLocation: https://evil.example', '/gruppen/..%2f..%2fevil', 'http:evil.example', 'rangliste', '/rangliste?x=//evil.example']) {
  const r = await O.patch('/konto/name', { form: { authenticity_token: tO, display_name: 'Redir' + stamp.slice(-4) + (n++), weiter_zu: v }, maxRedirects: 0 });
  redirects[v] = r.status() + ' -> ' + (r.headers()['location'] || '(none)'); }
rec('SEC-open-redirect', Object.values(redirects).every(l => !/evil/.test(l)), `weiter_zu probes: ${JSON.stringify(redirects)}`);
// login redirect params
const lr = await (await api()).post('/anmelden', { form: { authenticity_token: await csrfOf(await api(), '/anmelden'), email: 'x@y.z', password: 'pw', return_to: 'https://evil.example', weiter_zu: 'https://evil.example' }, maxRedirects: 0 });
note('login with return_to param', [lr.status(), lr.headers()['location']]);
// ===== XSS: answers, notes, names, group names
const X = await api(); const bx = await b.newContext(); const px = await bx.newPage(); const dialogs = []; px.on('dialog', d => { dialogs.push(d.message()); d.dismiss(); });
await px.goto(BASE + '/'); await px.getByRole('button', { name: /Üben/i }).first().click(); await px.waitForURL(/uebung/);
const payloads = ['<script>alert(1)</script>', '"><img src=x onerror=alert(2)>', "'; alert(3); //", '<svg/onload=alert(4)>'];
const found = [];
for (const pl of payloads) { await px.fill('#answer', pl); await px.keyboard.press('Enter'); await px.waitForSelector('#feedback .panel'); const html = await px.locator('#feedback').innerHTML(); found.push([pl, html.includes(pl), html.includes(pl.replace(/</g, '&lt;'))]); await px.waitForTimeout(450); await px.keyboard.press('Enter'); await px.waitForTimeout(900); }
// sentences in recap w/ payload answers
const recapHtml = await px.content();
rec('SEC-xss-answer', dialogs.length === 0 && found.every(f => !f[1]), `answer payloads rendered raw? ${JSON.stringify(found)}; dialogs: ${JSON.stringify(dialogs)}`);
// group name & display name & report note
const tx = await csrfOf(E, '/gruppen');
const gname = '<img src=x onerror=alert(9)>';
const gx = await E.post('/gruppen', { form: { authenticity_token: tx, name: gname }, maxRedirects: 0 }); const loc = gx.headers()['location']; note('xss group name create', [gx.status(), loc]);
const gpage = await (await E.get('/gruppen')).text();
rec('SEC-xss-groupname', !gpage.includes(gname) && !gpage.includes('<img src=x onerror=alert(9)>'), `group name payload on /gruppen escaped: ${gpage.includes('&lt;img') ? 'yes (escaped)' : 'rejected or absent'}; status ${gx.status()}`);
// report note XSS
const R2 = await bx.newPage(); R2.on('dialog', d => { dialogs.push(d.message()); d.dismiss(); });
// ===== bad input: 500s?
const odd = {};
const Z = await api(); await guest(Z); const zs = await (await Z.get('/api/v1/sessions/current')).json(); const zi = zs.item?.id; note('Z current shape', Object.keys(zs));
const tZ = await csrfOf(Z);
odd.longAnswer = (await Z.post(`/api/v1/items/${zi}/answer`, { data: { answer: 'a'.repeat(5000), client_attempt_id: 'qa-odd-0001' } })).status();
odd.nullByte = (await Z.post(`/api/v1/items/${zi}/answer`, { data: { answer: 'a\u0000b', client_attempt_id: 'qa-odd-0002' } })).status();
odd.badUtf8Html = (await Z.get('/rangliste?zeitraum=%ff%fe')).status();
odd.badUtf8Path = (await Z.get('/regeln/%ff')).status();
odd.traversal = (await Z.get('/regeln/..%2f..%2f..%2fetc%2fpasswd')).status();
odd.sqlish = (await Z.get(`/rangliste/themen/${encodeURIComponent("x' OR 1=1 --")}`)).status();
odd.hugeJson = (await Z.post(`/api/v1/items/${zi}/answer`, { data: { answer: { a: 'b' }, client_attempt_id: ['x'] } })).status();
odd.badJson = (await Z.post('/api/v1/sessions', { headers: { 'content-type': 'application/json' }, data: '{bad json' })).status();
odd.unknownApi = (await Z.get('/api/v1/nonexistent')).status();
odd.unknownHtml = (await Z.get('/nonexistent')).status();
odd.devPreviews = (await Z.get('/dev/previews')).status();
odd.railsInfo = (await Z.get('/rails/info/routes')).status();
odd.wrongMethod = (await Z.delete('/runden')).status();
odd.answerNoItem = (await Z.post(`/api/v1/items/nope/answer`, { data: { answer: 'x', client_attempt_id: 'qa-odd-0003' } })).status();
odd.emptyAnswerApi = (await Z.post(`/api/v1/items/${zi}/answer`, { data: { answer: '   ', client_attempt_id: 'qa-odd-0004' } })).status();
rec('SEC-odd-input-no-500', Object.values(odd).every(s => s < 500), `statuses: ${JSON.stringify(odd)}`);
note('dev routes exposed on this server (RAILS_ENV=development, must be 404 in production)', odd.devPreviews);
// ===== bearer lifecycle / logout invalidates
const L = await api(); const lt = await L.post('/api/v1/auth/login', { data: { email: emailE, password: PW } }); const ltj = await lt.json(); const tok = ltj.token || ltj.access_token;
const authH = { Authorization: 'Bearer ' + tok };
const m1 = (await L.get('/api/v1/me', { headers: authH })).status(); await L.delete('/api/v1/auth/session', { headers: authH }); const m2 = (await (await api()).get('/api/v1/me', { headers: authH })).status();
rec('SEC-token-logout', m1 === 200 && m2 === 401, `bearer before logout ${m1}, after DELETE /auth/session ${m2}`);
if (!process.env.SKIP_RL) {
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
}
fs.writeFileSync(process.env.OUT || '/tmp/security.json', JSON.stringify({ results, out, rl }, null, 1));
await b.close();
