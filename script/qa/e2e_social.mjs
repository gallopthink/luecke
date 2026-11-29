// Social/admin/report/reset journeys: AC-46, 47, 50, 52-55, 59-62, 68, 69, 70, 72, 73, 57, password reset, admin as guest/normal/admin.
import { launch, BASE, itemId, answersForItem, rec, results, db, shot, playRound, me, text } from './lib.mjs';
import fs from 'node:fs'; import { execSync } from 'node:child_process';
const RAILS = process.env.RAILS_DIR;
const ENVV = { ...process.env, PATH: '/opt/rbenv/versions/3.3.6/bin:' + process.env.PATH, LANG: 'C.UTF-8' };
const rails = (cmd) => execSync(`cd ${RAILS} && bin/rails ${cmd}`, { env: ENVV, encoding: 'utf8', stdio: ['ignore', 'pipe', 'pipe'] });
const b = await launch();
const stamp = Date.now().toString(36);
const PW = 'correct horse battery';
const q1 = (s, ...a) => db().prepare(s).get(...a);
const qa = (s, ...a) => db().prepare(s).all(...a);
const users = {};
const wait = (p, ms = 900) => p.waitForTimeout(ms);
async function mk(name, { signup = true, rounds = 1, display = null, wrong = new Set([1]) } = {}) {
  const ctx = await b.newContext({ viewport: { width: 1280, height: 800 } }); const page = await ctx.newPage();
  const email = `${name}-${stamp}@example.test`;
  await page.goto(BASE + '/'); await page.getByRole('button', { name: /Üben/i }).first().click(); await page.waitForURL(/uebung/);
  for (let r = 0; r < rounds; r++) { await playRound(page, { wrong }); if (r < rounds - 1) { await page.getByRole('button', { name: /Weiter üben/ }).click(); await page.waitForURL(/uebung/); } }
  if (signup) { await page.goto(BASE + '/registrieren'); await page.fill('#email', email); await page.fill('#password', PW); await page.getByRole('button', { name: 'Konto anlegen' }).click(); await wait(page, 1200); }
  if (display) await setName(page, display);
  users[name] = { ctx, page, email };
  return users[name];
}
async function setName(page, name, ret = 'rangliste') {
  await page.goto(BASE + '/rangliste');
  const f = page.locator('#display-name'); if (!(await f.count())) { await page.goto(BASE + '/konto'); }
  await page.fill('#display-name', name); await page.locator('#display-name').press('Enter'); await wait(page, 1000);
  return await text(page);
}
const out = {};
// --- users
const U1 = await mk('owner', { rounds: 2 }), U2 = await mk('member'), U3 = await mk('outsider'), G = await mk('guestnoname', { signup: false });
// AC-46: nobody with no name on a board
await U1.page.goto(BASE + '/rangliste?zeitraum=gesamt'); let t0 = await text(U1.page);
rec('AC-46', !/Owner|owner/.test(t0) && /Wähle einen Namen|Name wählen/i.test(t0), `named-less registered user sees prompt and no board row: ${t0.slice(0, 260)}`);
const meU1 = await me(U1.page); rec('AC-46b', meU1.user.leaderboard_eligible === false, `API leaderboard_eligible=${meU1.user.leaderboard_eligible} (no display name)`);
// AC-47 names
const nameU1 = 'Anna' + stamp.slice(-4);
const r1 = await setName(U1.page, 'x'); rec('AC-47-len', /2|Zeichen|kurz/i.test(r1) && !(await me(U1.page)).user.display_name, `1-char name: ${r1.slice(0, 200)}`);
const r2 = await setName(U1.page, 'Arschloch'); rec('AC-47-blocklist', /geht nicht|nicht erlaubt|anderen/i.test(r2) && !(await me(U1.page)).user.display_name, `blocklisted name: ${r2.slice(0, 220)}`);
const r2b = await setName(U1.page, 'ADOLF'); out.blocklist2 = r2b.slice(0, 200);
const r2c = await setName(U1.page, 'a'.repeat(21)); out.long = r2c.slice(0, 200);
const r3 = await setName(U1.page, nameU1); rec('AC-47', (await me(U1.page)).user.display_name === nameU1, `name set -> ${(await me(U1.page)).user.display_name}; page: ${r3.slice(0, 160)}`);
await U1.page.goto(BASE + '/rangliste?zeitraum=gesamt'); const lb1 = await text(U1.page);
rec('AC-47-board', lb1.includes(nameU1) && lb1.includes(String((await me(U1.page)).user.points_total)), `board shows name+points: ${lb1.slice(0, 260)}`);
await shot(U1.page, 'social-leaderboard');
// duplicate name (case-insensitive)
const r4 = await setName(U2.page, nameU1.toUpperCase()); rec('AC-47-unique', !(await me(U2.page)).user.display_name, `duplicate name (other case) -> ${r4.slice(0, 200)}`);
// XSS name
const xss = '<img src=x onerror=1>'; const r5 = await setName(U2.page, xss); const dn = (await me(U2.page)).user.display_name; out.xssName = { result: r5.slice(0, 200), stored: dn };
if (dn) { await U2.page.goto(BASE + '/rangliste?zeitraum=gesamt'); const h = await U2.page.locator('main').innerHTML(); rec('SEC-xss-name', !h.includes('<img src=x'), `stored name rendered escaped: ${/&lt;img/.test(h)}`); }
else rec('SEC-xss-name', true, `markup characters rejected by validation: ${r5.slice(0, 160)}`);
const nameU2 = 'Ben' + stamp.slice(-4); await setName(U2.page, nameU2);
// guest with name but no signup
const nameG = 'Gast' + stamp.slice(-4); await setName(G.page, nameG);
await G.page.goto(BASE + '/rangliste?zeitraum=gesamt'); const lbG = await text(G.page);
rec('AC-50-ui', lbG.includes('Anna') && lbG.includes('Ben') && /Diese Woche/.test(lbG) && /Gesamt/.test(lbG), `board toggle + named users: ${lbG.slice(0, 300)}`);
await U1.page.goto(BASE + '/rangliste?zeitraum=woche'); out.weekBoard = (await text(U1.page)).slice(0, 300);
await U3.page.goto(BASE + '/rangliste'); const lbU3 = await text(U3.page);
rec('AC-46-c', !lbU3.includes('Outsider') , 'unnamed outsider not on board');
// topic board
await U1.page.goto(BASE + '/rangliste/themen'); const tp = await U1.page.locator('main a[href*="/rangliste/themen/"]').evaluateAll(as => as.map(a => a.getAttribute('href')));
out.topics = tp;
if (tp.length) { await U1.page.goto(BASE + tp[0]); const tt = await text(U1.page); rec('AC-52', tt.length > 20, `topic board ${tp[0]}: ${tt.slice(0, 200)}`);
  // user with 0 points on that topic must not appear: U2 played 1 round; compare each topic board vs DB
}
// ---- Groups
await U1.page.goto(BASE + '/gruppen'); await U1.page.fill('#group-name', 'Lernkreis ' + stamp.slice(-3)); await U1.page.getByRole('button', { name: 'Gruppe anlegen' }).click().catch(async () => { await U1.page.locator('#group-name').press('Enter'); }); await wait(U1.page, 1200);
const created = await text(U1.page); const code = (await U1.page.locator('.codebox').first().innerText()).trim(); const gurl = U1.page.url();
const gid = q1('select public_id, invite_code from friend_groups order by id desc limit 1');
rec('AC-53a', !!code && /Gruppe|bereit/i.test(created), `group created, code=${code}, page=${created.slice(0, 160)}`);
await shot(U1.page, 'social-group-created');
// invite link join as U2
await U2.page.goto(BASE + '/g/' + code.replace(/-/g, '')); await wait(U2.page, 500);
const inv = await text(U2.page); await U2.page.getByRole('button', { name: /Beitreten|Gruppe beitreten/ }).first().click(); await wait(U2.page, 1200);
const gp = await text(U2.page);
rec('AC-53b', gp.includes(nameU1) && gp.includes(nameU2), `member joined via link; board: ${gp.slice(0, 260)}`);
// invalid code by U3 (needs name first)
await setName(U3.page, 'Cara' + stamp.slice(-4));
await U3.page.goto(BASE + '/gruppen'); await U3.page.fill('#join-code', 'ZZZZ-ZZZZ'); await U3.page.locator('#join-code').press('Enter'); await wait(U3.page, 1000);
const badJoin = await text(U3.page);
rec('AC-53c', /ungültig|nicht gefunden|Code/i.test(badJoin) && !q1('select 1 x from group_memberships gm join users u on u.id=gm.user_id where u.display_name like ?', 'Cara%'), `invalid code: ${badJoin.slice(0, 200)}`);
// AC-54 non-member by id
const resp = await U3.page.goto(BASE + '/gruppen/' + gid.public_id); const nm = await text(U3.page);
rec('AC-54', [403, 404].includes(resp.status()) || /nicht|Hier darfst du nicht|nicht gefunden/i.test(nm) && !nm.includes(nameU2), `non-member GET /gruppen/<id> -> ${resp.status()} ${nm.slice(0, 120)}`);
const api = await U3.page.request.get(BASE + '/api/v1/groups/' + gid.public_id); rec('AC-54-api', [403, 404].includes(api.status()), `API non-member -> ${api.status()} ${(await api.text()).slice(0, 120)}`);
// U3 joins by code, then leaves (AC-55)
await U3.page.goto(BASE + '/gruppen'); await U3.page.fill('#join-code', gid.invite_code); await U3.page.locator('#join-code').press('Enter'); await wait(U3.page, 1200);
const joined3 = await text(U3.page); const pts3 = (await me(U3.page)).user.points_total;
await U3.page.locator('summary', { hasText: 'verlassen' }).first().click(); await U3.page.getByRole('button', { name: /verlassen|Ja/ }).last().click(); await wait(U3.page, 1200);
const left3 = await text(U3.page);
await U1.page.goto(gurl.replace(/\?.*/, '').replace(/\/$/, '')); const bd = await text(U1.page);
const lbAfter = await (async () => { await U3.page.goto(BASE + '/rangliste?zeitraum=gesamt'); return text(U3.page); })();
rec('AC-55', !bd.includes('Cara') && pts3 > 0 && lbAfter.includes('Cara'), `after leave: not on group board (${!bd.includes('Cara')}), still on global board (${lbAfter.includes('Cara')}), pts=${pts3}`);
// AC-72: kick + rotate + old code
await U1.page.goto(BASE + '/gruppen/' + gid.public_id + '?ansicht=verwalten'); await wait(U1.page, 500);
const manageText = await text(U1.page);
await U1.page.locator('summary', { hasText: 'Entfernen' }).first().click(); await U1.page.getByRole('button', { name: /entfernen/i }).last().click(); await wait(U1.page, 1200);
const afterKick = await text(U1.page);
rec('AC-72a', /nicht mehr in der Gruppe/.test(afterKick) && !q1('select 1 x from group_memberships gm join users u on u.id=gm.user_id where u.display_name=?', nameU2), `kick: ${afterKick.slice(0, 200)}`);
await U1.page.locator('summary', { hasText: 'Neuen Code' }).first().click().catch(() => {}); 
await U1.page.getByRole('button', { name: /Ja, neuen Code erzeugen/ }).click().catch(e => out.rotateErr = String(e).slice(0, 100)); await wait(U1.page, 1200);
const newCode = q1('select invite_code from friend_groups where public_id=?', gid.public_id).invite_code;
rec('AC-72b', newCode !== gid.invite_code, `invite code rotated ${gid.invite_code} -> ${newCode}`);
await U2.page.goto(BASE + '/gruppen'); await U2.page.fill('#join-code', gid.invite_code); await U2.page.locator('#join-code').press('Enter'); await wait(U2.page, 1200);
const rejoin = await text(U2.page); const stillIn = q1('select 1 x from group_memberships gm join users u on u.id=gm.user_id join friend_groups g on g.id=gm.friend_group_id where u.display_name=? and g.public_id=?', nameU2, gid.public_id);
rec('AC-72c', !stillIn, `kicked member re-join with OLD code: member row exists=${!!stillIn}; msg=${rejoin.slice(0, 160)}`);
// old code >30d
{ const wdb = new (await import('node:sqlite')).DatabaseSync(process.env.QA_DB); wdb.exec('PRAGMA busy_timeout=5000');
  wdb.prepare("update friend_groups set invite_expires_at=datetime('now','-1 day') where public_id=?").run(gid.public_id); wdb.close(); }
await U2.page.goto(BASE + '/gruppen'); await U2.page.fill('#join-code', newCode); await U2.page.locator('#join-code').press('Enter'); await wait(U2.page, 1200);
const expJoin = await text(U2.page); const inNow = q1('select 1 x from group_memberships gm join users u on u.id=gm.user_id join friend_groups g on g.id=gm.friend_group_id where u.display_name=? and g.public_id=?', nameU2, gid.public_id);
rec('AC-72d', !inNow && /abgelaufen|ungültig|nicht mehr/i.test(expJoin), `expired code join: member=${!!inNow} msg=${expJoin.slice(0, 200)}`);
// ---- Report from second user
fs.writeFileSync(process.env.OUT || '/tmp/e2e_social1.json', JSON.stringify({ results, out, users: Object.fromEntries(Object.entries(users).map(([k, v]) => [k, v.email])) }, null, 1));
await b.close();
