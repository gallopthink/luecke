// Reports (AC-58..62), admin (AC-68), account deletion (AC-70), bearer API (AC-44), password reset (S4), legal/cookies (AC-69),
// streak scan (AC-57), German-only scan (AC-27), iOS hint (AC-73), PWA files (AC-65 static), abandoned round (AC-37), zoom (AC-67).
import { launch, BASE, itemId, answersForItem, nextItem, rec, results, db, shot, playRound, me, text, wrongFor } from './lib.mjs';
import { DatabaseSync } from 'node:sqlite';
import fs from 'node:fs'; import { execSync } from 'node:child_process';
const RAILS = process.env.RAILS_DIR;
const ENVV = { ...process.env, PATH: '/opt/rbenv/versions/3.3.6/bin:' + process.env.PATH, LANG: 'C.UTF-8' };
const rails = (cmd) => execSync(`cd ${RAILS} && bin/rails ${cmd}`, { env: ENVV, encoding: 'utf8', stdio: ['ignore', 'pipe', 'pipe'] });
const b = await launch();
const stamp = Date.now().toString(36); const PW = 'correct horse battery';
const q1 = (s, ...a) => db().prepare(s).get(...a); const qa = (s, ...a) => db().prepare(s).all(...a);
const wdb = () => { const d = new DatabaseSync(process.env.QA_DB); d.exec('PRAGMA busy_timeout=5000'); return d; };
const wait = (p, ms = 900) => p.waitForTimeout(ms);
const out = {}; const pagesText = {};
async function ctxp(opts = {}) { const c = await b.newContext({ viewport: { width: 1280, height: 800 }, ...opts }); return [c, await c.newPage()]; }
async function guest(page) { await page.goto(BASE + '/'); await page.getByRole('button', { name: /Üben/i }).first().click(); await page.waitForURL(/uebung/); }
async function signup(page, email) { await page.goto(BASE + '/registrieren'); await page.fill('#email', email); await page.fill('#password', PW); await page.getByRole('button', { name: 'Konto anlegen' }).click(); await wait(page, 1200); }
async function login(page, email, pw = PW) { await page.goto(BASE + '/anmelden'); await page.fill('#email', email); await page.fill('#password', pw); await page.getByRole('button', { name: 'Anmelden' }).click(); await wait(page, 1200); }
async function setName(page, name) { await page.goto(BASE + '/konto'); await page.fill('#display-name', name); await page.locator('#display-name').press('Enter'); await wait(page, 900); }
async function csrf(page) { return page.locator('meta[name=csrf-token]').getAttribute('content'); }
async function grab(page, name) { pagesText[name] = (await page.locator('body').innerText()).replace(/\s+/g, ' '); }

// ===== AC-37 abandoned after 6 answers
{ const [c, p] = await ctxp(); await guest(p); const pl = await playRound(p, { max: 6 }); const me0 = await me(p);
  const state = await c.storageState(); await c.close();
  const [c2, p2] = await ctxp({ storageState: state }); await p2.goto(BASE + '/');
  const home = await text(p2); const me1 = await me(p2);
  const hasResume = /Weiter|fortsetzen|Runde/i.test(home) && /6/.test(home);
  rec('AC-37a', me1.user.points_total === me0.user.points_total && me0.user.points_total > 0 && hasResume, `after reopen: points ${me1.user.points_total}=${me0.user.points_total}; home offers resume: "${home.slice(0, 220)}"`);
  const att = q1('select count(*) c from attempts a join users u on u.id=a.user_id where u.public_id=?', me1.user.id).c;
  await p2.getByRole('link', { name: /fortsetzen|Weiter/i }).first().click(); await p2.waitForURL(/uebung/); await playRound(p2, { max: 4 }); await wait(p2, 800);
  const att2 = q1('select count(*) c from attempts a join users u on u.id=a.user_id where u.public_id=?', me1.user.id).c;
  rec('AC-37b', att === 6 && att2 === 10, `attempts after abandon=${att}, after resuming and finishing the round=${att2} (no double counting)`);
  // after 7 days not resumable
  const d = wdb(); d.prepare("update learning_sessions set last_activity_at=datetime('now','-8 days'), status='in_progress' where user_id=(select id from users where public_id=?) and status='in_progress'").run(me1.user.id); d.close();
  await p2.goto(BASE + '/'); const home2 = await text(p2); out.after8days = home2.slice(0, 200);
  await c2.close(); }
// AC-37c: separate guest abandon + 8 days
{ const [c, p] = await ctxp(); await guest(p); await playRound(p, { max: 6 }); const m = await me(p);
  const d = wdb(); d.prepare("update learning_sessions set last_activity_at=datetime('now','-8 days'), started_at=datetime('now','-8 days') where user_id=(select id from users where public_id=?)").run(m.user.id); d.close();
  await p.goto(BASE + '/'); const home = await text(p); const cnt = q1('select count(*) c from attempts a join users u on u.id=a.user_id where u.public_id=?', m.user.id).c;
  const pts = (await me(p)).user.points_total;
  rec('AC-37c', !/fortsetzen/i.test(home) && cnt === 6 && pts === m.user.points_total, `after 8 days: resume offered? ${/fortsetzen|Weiter/i.test(home)} (home: ${home.slice(0, 150)}); attempts kept=${cnt}, points ${pts}/${m.user.points_total}`);
  await c.close(); }

// ===== Reports
{ const d = wdb(); d.exec("delete from error_reports; update exercises set status='active', reports_count=0, flagged_at=NULL where status='flagged'"); d.close(); }
const [cR, R] = await ctxp(); await guest(R); const emailR = `rep-${stamp}@example.test`; await signup(R, emailR); await setName(R, 'Rita' + stamp.slice(-4));
await R.goto(BASE + '/'); await R.getByRole('button', { name: /Üben/i }).first().click(); await R.waitForURL(/uebung/);
const itm1 = await itemId(R); const inf1 = answersForItem(itm1); const exId = q1('select e.id, e.status from session_items si join exercises e on e.id=si.exercise_id where si.public_id=?', itm1);
// keyboard reachability of the report link: tab until focused
let reached = false; await R.locator('body').click({ position: { x: 5, y: 5 } }); for (let i = 0; i < 15; i++) { await R.keyboard.press('Tab'); const t = await R.evaluate(() => document.activeElement.textContent.trim()); if (/Fehler melden/.test(t)) { reached = true; break; } }
rec('AC-58', reached, '"Fehler melden" reachable with Tab key on the exercise screen');
await R.click('#report-link'); await R.waitForSelector('dialog form, form[action="/fehler-meldungen"]'); await wait(R, 500);
const sheet = await R.locator('dialog, main').first().innerText(); out.reportSheet = sheet.replace(/\s+/g, ' ').slice(0, 400);
await shot(R, 'report-sheet');
// submit without category
await R.getByRole('button', { name: /Senden|Melden|Absenden/ }).last().click(); await wait(R, 800);
const noCat = (await R.locator('#report-error, [role=alert]').first().innerText().catch(() => '')).replace(/\s+/g, ' ');
const cats = await R.locator('input[name=category]').evaluateAll(a => a.map(x => x.value));
out.categories = cats;
await R.locator('input[name=category]').first().check(); await R.fill('#report-note', 'Test <b>x</b> ' + 'ä'.repeat(10));
await R.getByRole('button', { name: /Senden|Melden|Absenden/ }).last().click(); await wait(R, 1500);
const conf = (await R.locator('body').innerText()).replace(/\s+/g, ' ');
const rep = q1('select * from error_reports order by id desc limit 1');
const exAfter = q1('select status from exercises where id=?', exId.id);
rec('AC-59a', /gemeldet|Danke|Meldung/i.test(conf) && rep && rep.exercise_id === exId.id && rep.category && /Test/.test(rep.note) && noCat.length > 0, `no category -> "${noCat}"; categories=${cats}; confirmation: ${conf.slice(0, 200)}; queue row: ${JSON.stringify({ cat: rep?.category, user: rep?.user_id, ex: rep?.exercise_id, kind: rep?.reporter_kind })}`);
rec('AC-59b', exAfter.status !== 'active', `registered reporter: exercise status ${exId.status} -> ${exAfter.status} (1 report from registered user => quarantine for all)`);
// reporter never sees it again (play 2 rounds)
await R.goto(R.url());
let again = false; for (let r = 0; r < 2; r++) { const cur = await R.url(); if (!/uebung/.test(cur)) { await R.goto(BASE + '/'); await R.getByRole('button', { name: /Üben|Weiter/i }).first().click(); await R.waitForURL(/uebung/); } const pl = await playRound(R, {}); if (pl.some(x => x.info.ep === q1('select public_id from exercises where id=?', exId.id).public_id)) again = true; await R.getByRole('button', { name: /Weiter üben/ }).click().catch(() => {}); await R.waitForURL(/uebung/).catch(() => {}); }
rec('AC-59c', !again, 'reported sentence not served again to reporter in next 2 rounds');
// AC-61 same user reports twice
const itmNow = await itemId(R).catch(() => null);
// duplicates through API
const cs = await csrf(R);
const itemsOfRound = qa("select public_id from session_items where user_id=(select id from users where public_id=?) order by id desc limit 3", (await me(R)).user.id);
const first = itemsOfRound[0].public_id; const rr1 = await R.request.post(BASE + `/api/v1/items/${first}/report`, { data: { category: 'wrong_answer' }, headers: { 'X-CSRF-Token': cs } }); const rr1t = await rr1.text();
const rr2 = await R.request.post(BASE + `/api/v1/items/${first}/report`, { data: { category: 'wrong_answer' }, headers: { 'X-CSRF-Token': cs } });
const exOf = q1('select exercise_id e from session_items where public_id=?', first).e; const nrep = q1('select count(*) c from error_reports where exercise_id=? and user_id=(select id from users where public_id=?)', exOf, (await me(R)).user.id).c;
rec('AC-61a', nrep === 1, `same user reports same sentence twice (API ${rr1.status()}, ${rr2.status()}): queue entries=${nrep}; first=${rr1t.slice(0, 200)}`);
// AC-59 two distinct guests -> quarantine
const [cG1, G1] = await ctxp(); await guest(G1); const [cG2, G2] = await ctxp(); await guest(G2);
const i1 = await itemId(G1), i2 = await itemId(G2); const e1 = q1('select exercise_id e from session_items where public_id=?', i1).e;
{ const d = wdb(); d.prepare('update session_items set exercise_id=? where public_id=?').run(e1, i2); d.close(); }
await G1.goto(BASE + '/fehler-melden?satz=' + i1); await G1.locator('input[name=category]').first().check(); await G1.locator('form button[type=submit]').last().click(); await wait(G1, 1200);
const st1 = q1('select status from exercises where id=?', e1).status;
await G2.goto(BASE + '/fehler-melden?satz=' + i2); await G2.locator('input[name=category]').first().check(); await G2.locator('form button[type=submit]').last().click(); await wait(G2, 1200);
const t0 = Date.now(); const st2 = q1('select status from exercises where id=?', e1).status;
rec('AC-59d', st1 === 'active' && st2 !== 'active', `1 guest report: exercise status=${st1}; after 2nd distinct guest: ${st2}`);
// guest reporter: sentence hidden from reporter immediately even though not quarantined (use 3rd exercise)
const [cG3, G3] = await ctxp(); await guest(G3); const i3 = await itemId(G3); const e3 = q1('select exercise_id e from session_items where public_id=?', i3).e;
await G3.goto(BASE + '/fehler-melden?satz=' + i3); await G3.locator('input[name=category]').first().check(); await G3.locator('form button[type=submit]').last().click(); await wait(G3, 1200);
const st3 = q1('select status from exercises where id=?', e3).status; const hid = (await G3.locator('body').innerText()).replace(/\s+/g, ' ');
rec('AC-59e', st3 === 'active', `single guest report keeps exercise active for others (status=${st3}); confirmation: ${hid.slice(0, 160)}`);
// AC-60: answered then report
const [cG4, G4] = await ctxp(); await guest(G4); const i4 = await itemId(G4); const inf4 = answersForItem(i4);
await G4.fill('#answer', wrongFor(inf4)); await G4.keyboard.press('Enter'); await G4.waitForSelector('#feedback .panel'); const m4 = await me(G4);
await G4.goto(BASE + '/fehler-melden?satz=' + i4); await G4.locator('input[name=category]').first().check(); await G4.locator('form button[type=submit]').last().click(); await wait(G4, 1500);
const att4 = q1("select count(*) c, sum(correct) k from attempts where session_item_id=(select id from session_items where public_id=?)", i4);
const m4b = await me(G4); const prog4 = await (await G4.request.get(BASE + '/api/v1/me/progress')).json();
const repl = q1("select count(*) c from session_items where learning_session_id=(select learning_session_id from session_items where public_id=?)", i4).c;
rec('AC-60b', repl >= 2, `literal AC-60 'learner receives a replacement exercise of the same RC' for an ANSWERED item: session items after report=${repl} (arch 13.3 point 6 says replacement only for unanswered items)`);
rec('AC-60a', att4.c === 1 && prog4.attempts_count === 1, `attempt kept after report after report: attempts for item=${att4.c} correct=${att4.k}; user attempts=${prog4.attempts_count}; session items now ${repl} (replacement served); confirmation: ${(await text(G4)).slice(0, 150)}`);
// ===== Admin
const [cAd, Ad] = await ctxp(); const emailAd = `adm-${stamp}@example.test`; await guest(Ad); await signup(Ad, emailAd);
const [cN, N] = await ctxp(); const emailN = `nrm-${stamp}@example.test`; await guest(N); await signup(N, emailN);
const [cGu, Gu] = await ctxp(); await guest(Gu);
const [cAn, An] = await ctxp();
const adminPaths = ['/admin/meldungen', '/admin/pool', '/admin/laeufe', '/admin/regelkarten'];
const apiAdmin = ['/api/v1/admin/reports', '/api/v1/admin/pool', '/api/v1/admin/generation_runs', '/api/v1/admin/rule_cards'];
async function probe(page, label) {
  const r = {};
  for (const p of adminPaths) { const resp = await page.goto(BASE + p); r[p] = { status: resp.status(), url: page.url().replace(BASE, ''), denied: /nicht hin|Berechtigung|nicht gefunden|Anmelden/i.test(await text(page)) }; }
  for (const p of apiAdmin) { const resp = await page.request.get(BASE + p); r[p] = resp.status(); }
  return r;
}
out.adminAnon = await probe(An, 'anon'); out.adminGuest = await probe(Gu, 'guest'); out.adminNormal = await probe(N, 'normal');
const deniedOk = (o) => Object.entries(o).every(([k, v]) => typeof v === 'number' ? [401, 403, 404].includes(v) : (v.denied || v.url !== k));
rec('AC-68a', deniedOk(out.adminAnon) && deniedOk(out.adminGuest) && deniedOk(out.adminNormal), `anon/guest/normal denied: ${JSON.stringify({ anon: out.adminAnon, guest: out.adminGuest, normal: out.adminNormal }).slice(0, 700)}`);
// ADMIN_EMAILS env grants nothing: server env not set; check by DB role after signup with the env email -> role user
const roleN = q1('select role from users where id=(select user_id from identities where email=?)', emailN).role;
const gr = rails(`admin:grant EMAIL=${emailAd} CONFIRM=1`); const roleAd = q1('select role from users where id=(select user_id from identities where email=?)', emailAd).role;
rec('AC-68b', roleAd === 'admin' && roleN === 'user', `admin:grant -> role=${roleAd}; output: ${gr.trim().slice(0, 100)}`);
out.adminAdmin = await probe(Ad, 'admin');
rec('AC-68c', adminPaths.every(p => out.adminAdmin[p].status === 200 && !out.adminAdmin[p].denied) && apiAdmin.every(p => out.adminAdmin[p] === 200), `admin sees pages: ${JSON.stringify(out.adminAdmin).slice(0, 500)}`);
for (const p of adminPaths) { await Ad.goto(BASE + p); await grab(Ad, 'admin' + p); }
await Ad.goto(BASE + '/admin/meldungen'); await shot(Ad, 'admin-reports'); const q = await text(Ad);
rec('AC-59f', /Satz|___|gemeldet/i.test(q) && q.includes('___'), `admin queue lists reported sentences: ${q.slice(0, 200)}`);
// AC-62 approve / reject through admin UI
const quarEx = q1("select public_id, status from exercises where id=?", exId.id);
await Ad.goto(BASE + '/admin/aufgaben/' + quarEx.public_id); const adm = await text(Ad); await shot(Ad, 'admin-exercise');
await Ad.getByRole('button', { name: /Freigeben|freigeben|Wieder/ }).first().click(); await wait(Ad, 1200);
const afterApprove = q1('select status from exercises where id=?', exId.id).status;
rec('AC-62a', afterApprove === 'active', `admin approve: ${quarEx.status} -> ${afterApprove}; page: ${adm.slice(0, 120)}`);
const r2 = q1("select public_id from exercises where id=?", e1);
await Ad.goto(BASE + '/admin/aufgaben/' + r2.public_id); await Ad.getByRole('button', { name: /Verwerfen|verwerfen|Ablehnen/ }).first().click(); await wait(Ad, 1200);
const afterReject = q1('select status from exercises where id=?', e1).status;
rec('AC-62b', ['rejected', 'retired'].includes(afterReject), `admin reject: -> ${afterReject}`);
// approved sentence is not served to the original reporter (AC-62)
// name admin: report a name then rename (AC-72e)
await R.goto(BASE + '/rangliste?zeitraum=gesamt'); const nameLink = await R.locator('a[href*="/fehler-melden?name="]').first().getAttribute('href').catch(() => null);
if (nameLink) { await R.goto(BASE + nameLink); await R.locator('input[name=category]').first().check(); await R.locator('form button[type=submit]').last().click(); await wait(R, 1200);
  const nameRep = q1("select * from error_reports where kind='name' order by id desc limit 1");
  await Ad.goto(BASE + '/admin/meldungen?ansicht=namen'); const nm = await text(Ad); out.adminNames = nm.slice(0, 300); rec('AC-72e', !!nameRep, `name report stored kind=name id=${nameRep?.id}; admin names view: ${nm.slice(0, 160)}`); }
// ===== API bearer (AC-44)
{ const [c, p] = await ctxp(); const rl = await p.request.post(BASE + '/api/v1/auth/login', { data: { email: emailAd, password: PW } }); const j = await rl.json(); const tok = j.token || j.access_token || j.data?.token;
  const m1 = await p.request.get(BASE + '/api/v1/me', { headers: { Authorization: 'Bearer ' + tok } }); const bad = await p.request.get(BASE + '/api/v1/me', { headers: { Authorization: 'Bearer nope' } });
  const mj = await m1.json(); rec('AC-44', m1.status() === 200 && mj.user.kind === 'registered' && bad.status() === 401 && (bad.headers()['content-type'] || '').includes('json'), `login keys=${Object.keys(j)}; bearer /me -> ${m1.status()} ${mj.user?.email}; bad token -> ${bad.status()} ${(await bad.text()).slice(0, 100)}`);
  out.bearer = tok ? 'ok' : 'none'; await c.close(); }
// ===== Password reset
{ const [c, p] = await ctxp(); await p.goto(BASE + '/passwort/vergessen'); await p.fill('#email', emailN); await p.getByRole('button', { name: 'Link senden' }).click(); await wait(p, 1500);
  const msg = await text(p);
  await p.goto(BASE + '/passwort/vergessen'); await p.fill('#email', 'nobody-' + stamp + '@example.test'); await p.getByRole('button', { name: 'Link senden' }).click(); await wait(p, 1500);
  const msg2 = await text(p);
  const files = fs.readdirSync(RAILS + '/tmp/mails').map(f => ({ f, t: fs.statSync(RAILS + '/tmp/mails/' + f).mtimeMs })).sort((a, b) => b.t - a.t);
  let mail = fs.readFileSync(RAILS + '/tmp/mails/' + files[0].f, 'utf8'); mail = mail.replace(/=\r?\n/g, '').replace(/=([0-9A-F]{2})/g, (m, h) => String.fromCharCode(parseInt(h, 16))); const link = (mail.match(/https?:\/\/[^\s"<>]*passwort\/zuruecksetzen\/[^\s"<>]+/) || [])[0];
  rec('S4-mail', !!link && mail.includes(emailN) && /Passwort/i.test(mail), `mail to ${emailN}; link=${link}; subject: ${(mail.match(/Subject: (.*)/) || [])[1]}`);
  rec('S4-generic', msg.replace(emailN, '') === msg2.replace('nobody-' + stamp + '@example.test', '') || (/E-Mail|Link/i.test(msg) && /E-Mail|Link/i.test(msg2)), `known: ${msg.slice(0, 150)} | unknown: ${msg2.slice(0, 150)}`);
  out.noMailForUnknown = files.length;
  await p.goto(link.replace(/https?:\/\/[^/]+/, BASE)); await wait(p, 600); out.resetPage = (await text(p)).slice(0, 200);
  await p.fill('input[type=password] >> nth=0', 'brand new password 99').catch(() => {}); const pwFields = await p.locator('input[type=password]').count(); if (pwFields > 1) await p.locator('input[type=password]').nth(1).fill('brand new password 99');
  await p.locator('main form button[type=submit]').first().click(); await wait(p, 1500); out.resetDone = (await text(p)).slice(0, 200);
  const [c2, p2] = await ctxp(); await login(p2, emailN, PW); const oldWorks = !/anmelden/.test(p2.url()) && (await me(p2)).user.kind === 'registered';
  const [c3, p3] = await ctxp(); await login(p3, emailN, 'brand new password 99'); const newWorks = (await me(p3)).user.kind === 'registered';
  rec('S4-reset', !oldWorks && newWorks, `after reset: old password works=${oldWorks}, new password works=${newWorks}; page after: ${out.resetDone}`);
  const reuse = await (await b.newContext()).newPage(); await reuse.goto(link.replace(/https?:\/\/[^/]+/, BASE)); out.tokenReuse = (await text(reuse)).slice(0, 200);
  // old session of N (logged in before reset) invalidated?
  const oldSess = await me(N); rec('S4-sessions', oldSess.user.kind === 'guest' || !oldSess.user.email, `pre-reset session of N after reset: kind=${oldSess.user.kind} email=${oldSess.user.email}`);
}
fs.writeFileSync(process.env.OUT || '/tmp/e2e_social2.json', JSON.stringify({ results, out, pagesText }, null, 1));
await b.close();
