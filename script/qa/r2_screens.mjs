// Round 2: screens not browser-driven before (report sheet, groups, signup/merge, mastery page, account deletion, leaderboards) at 360 px with axe.
// Usage: QA_DB=<server sqlite> PW_DIR=<dir with playwright-core> CHROME=<chrome> BASE=http://127.0.0.1:3100 node script/qa/r2_screens.mjs
import { launch, BASE, itemId, answersForItem, rec, results, db, shot, playRound, me, text } from './lib.mjs';
import fs from 'node:fs';
const AXE = '/opt/rbenv/versions/3.3.6/lib/ruby/gems/3.3.0/gems/axe-core-api-4.14.0/node_modules/axe-core/axe.min.js';
const axeSrc = fs.readFileSync(AXE, 'utf8');
const b = await launch();
const stamp = Date.now().toString(36).slice(-5);
const PW = 'correct horse battery';
const q = (s, ...a) => db().prepare(s).get(...a);
async function ctx() { const c = await b.newContext({ viewport: { width: 360, height: 640 } }); const p = await c.newPage(); p.setDefaultTimeout(8000); return [c, p]; }
async function axe(page, name) {
  await page.evaluate(axeSrc);
  const v = await page.evaluate(async () => (await axe.run(document, { runOnly: ['wcag2a', 'wcag2aa', 'wcag21aa', 'best-practice'] })).violations.map(x => ({ id: x.id, impact: x.impact, n: x.nodes.length })));
  const sev = v.filter(x => ['serious', 'critical'].includes(x.impact));
  const sw = await page.evaluate(() => [document.documentElement.scrollWidth, window.innerWidth]);
  const small = await page.evaluate(() => [...document.querySelectorAll('a[href],button,input:not([type=hidden]),select,textarea,summary')].filter(e => { const r = e.getBoundingClientRect(); const cs = getComputedStyle(e); return r.width > 0 && r.height > 0 && cs.visibility !== 'hidden' && !e.closest('[hidden]') && !/skip/i.test(e.className) && (r.width < 44 || r.height < 44); }).map(e => `${e.tagName}:${(e.innerText || e.name || e.id || '').trim().slice(0, 25)}:${Math.round(e.getBoundingClientRect().width)}x${Math.round(e.getBoundingClientRect().height)}`));
  rec('AXE/' + name, sev.length === 0 && sw[0] <= sw[1], `serious/critical=${JSON.stringify(sev)} (${v.length} kinds total) scrollWidth=${sw[0]}/${sw[1]} small targets(<44)=${JSON.stringify(small.slice(0, 6))}`);
  return small;
}
async function guestStart(p) { await p.goto(BASE + '/'); await p.getByRole('button', { name: /Üben/i }).first().click(); await p.waitForURL(/uebung/); }
const nameForm = (p) => p.locator('form[action="/konto/name"]').first();
async function setName(p, n) { await p.goto(BASE + '/rangliste'); await nameForm(p).locator('input[type=text]').first().fill(n); await nameForm(p).locator('button[type=submit]').first().click(); await p.waitForTimeout(1000); }

// ---- 1. Report sheet
{
  const [c, p] = await ctx(); await guestStart(p);
  const itm = await itemId(p); const info = answersForItem(itm);
  await p.click('#report-link'); await p.waitForTimeout(700);
  await shot(p, 'r2-report-sheet');
  await axe(p, 'report-sheet');
  const cats = await p.locator('input[name=category]').evaluateAll(a => a.map(x => x.value));
  await p.locator('form[action="/fehler-meldungen"] button[type=submit]').last().click(); await p.waitForTimeout(900);
  const noCat = (await p.locator('[role=alert]').first().innerText().catch(() => '')).replace(/\s+/g, ' ');
  const ml = await p.locator('#report-note').getAttribute('maxlength').catch(() => null);
  await p.locator('label[for=category-wrong_answer]').click();
  await p.fill('#report-note', 'Test <b>x</b> & "q" ' + 'ä'.repeat(10));
  await p.locator('form[action="/fehler-meldungen"] button[type=submit]').last().click(); await p.waitForTimeout(1500);
  const conf = (await p.locator('body').innerText()).replace(/\s+/g, ' ');
  const rep = q('select * from error_reports order by id desc limit 1');
  const mine = q('select id from exercises where public_id=?', info.ep);
  rec('R2-report', cats.length === 4 && noCat.length > 0 && rep && rep.exercise_id === mine.id && /Test/.test(rep.note), `categories=${cats}; no-category error="${noCat}"; maxlength=${ml}; queue row cat=${rep?.category} kind=${rep?.reporter_kind}; confirmation: ${conf.slice(0, 220)}`);
  await shot(p, 'r2-report-confirmed');
  await axe(p, 'report-confirmed');
  const hasNext = await p.locator('input[name=item]').count();
  rec('R2-report-continue', hasNext > 0, `after report (unanswered item): url=${p.url()} has item form=${hasNext}`);
  if (hasNext) { const nx = await itemId(p); rec('R2-report-replacement', nx !== itm, `current item changed ${itm} -> ${nx}`); }
  await c.close();
}

// ---- 2. Names, leaderboard, groups
const nameA = 'Ana' + stamp, nameB = 'Bo' + stamp;
const [cA, A] = await ctx(); await guestStart(A); await playRound(A, { wrong: new Set([2, 6]) });
await A.goto(BASE + '/rangliste'); await axe(A, 'leaderboard-prompt'); await shot(A, 'r2-board-prompt');
await setName(A, nameA);
await A.goto(BASE + '/rangliste?zeitraum=gesamt');
let t = await text(A);
const mePts = (await me(A)).user.points_total;
rec('R2-board-immediate', t.includes(nameA) && t.includes(String(mePts)), `board right after naming (own pts ${mePts}): ${t.slice(0, 260)}`);
await A.waitForTimeout(31000);
await A.goto(BASE + '/rangliste?zeitraum=gesamt'); t = await text(A);
rec('R2-board-after-cache', t.includes(nameA) && t.includes(String(mePts)), `board after 31 s: ${t.slice(0, 260)}`);
await A.goto(BASE + '/rangliste'); const tw = await text(A);
rec('R2-board-week', tw.includes(nameA) && /Diese Woche/.test(tw), `weekly board: ${tw.slice(0, 200)}`);
await shot(A, 'r2-board-week'); await axe(A, 'leaderboard');
await A.goto(BASE + '/gruppen'); await axe(A, 'groups-index'); await shot(A, 'r2-groups-index');
await A.locator('form[action="/gruppen"] input[type=text]').first().fill('Kurs ' + stamp);
await A.locator('form[action="/gruppen"] button[type=submit]').first().click(); await A.waitForTimeout(1500);
const gtxt = await text(A); const code = (gtxt.match(/[A-Z0-9]{4}-[A-Z0-9]{4}/) || [])[0];
rec('R2-group-create', !!code && /bereit|Code/.test(gtxt), `group created, code=${code}: ${gtxt.slice(0, 200)}`);
await shot(A, 'r2-group-created'); await axe(A, 'group-created');
const gurl = A.url();
const [cB, B] = await ctx(); await guestStart(B); await playRound(B, { wrong: new Set([1]) });
await B.goto(BASE + '/gruppen'); let bt = await text(B);
rec('R2-group-join-needs-name', /Name/.test(bt) && (await B.locator('form[action="/gruppen/beitreten"]').count()) === 0, `unnamed guest sees name step first: ${bt.slice(0, 200)}`);
await shot(B, 'r2-groups-name-step'); await axe(B, 'groups-name-step');
await setName(B, nameB);
await B.goto(BASE + '/gruppen'); await B.locator('form[action="/gruppen/beitreten"] input[type=text]').first().fill(code); await B.locator('form[action="/gruppen/beitreten"] button[type=submit]').first().click(); await B.waitForTimeout(1500);
bt = await text(B);
rec('R2-group-join', bt.includes(nameA) && bt.includes(nameB), `B joined, group board: ${bt.slice(0, 260)}`);
await shot(B, 'r2-group-board'); await axe(B, 'group-board');
const [cC, C] = await ctx(); await C.goto(BASE + '/g/' + code); const ct = await text(C);
rec('R2-invite-link', /Einladung|Gruppe|beitreten/i.test(ct) && !ct.includes(nameA), `anonymous invite link preview: ${ct.slice(0, 200)}`);
await axe(C, 'invite-link'); await cC.close();
await B.locator('summary', { hasText: 'verlassen' }).first().click(); await shot(B, 'r2-group-leave');
await B.getByRole('button', { name: /verlassen/ }).last().click(); await B.waitForTimeout(1500);
const stillMember = q('select count(*) c from group_memberships where user_id=(select id from users where display_name=?)', nameB).c;
rec('R2-group-leave', stillMember === 0, `after leave memberships=${stillMember}; page: ${(await text(B)).slice(0, 150)}`);
await cB.close();

// ---- 3. Mastery page
await A.goto(BASE + '/staerken'); const st = await text(A);
const hs = await A.evaluate(() => document.documentElement.scrollHeight);
rec('R2-mastery', /Stärken|Niveau|Schwächen/i.test(st) && st.length > 100, `mastery page height=${hs}px text: ${st.slice(0, 260)}`);
await shot(A, 'r2-mastery'); await axe(A, 'mastery');

// ---- 4. Signup (guest A -> registered) and merge
const emailA = `r2-${stamp}@example.test`;
await A.goto(BASE + '/registrieren'); await axe(A, 'signup');
const ptsBefore = (await me(A)).user.points_total;
await A.fill('#email', emailA); await A.fill('#password', PW); await A.getByRole('button', { name: 'Konto anlegen' }).click(); await A.waitForTimeout(1500);
const mA = await me(A);
rec('R2-signup', mA.user.kind === 'registered' && mA.user.points_total === ptsBefore && mA.user.display_name === nameA, `kind=${mA.user.kind} pts ${mA.user.points_total}/${ptsBefore} name=${mA.user.display_name}; page=${(await text(A)).slice(0, 120)}`);
const memb = q('select count(*) c from group_memberships where user_id=(select id from users where display_name=?)', nameA).c;
rec('R2-signup-keeps-group', memb === 1, `owner membership kept after signup: ${memb}`);
await shot(A, 'r2-after-signup'); await axe(A, 'after-signup');
const [cD, D] = await ctx(); await guestStart(D); await playRound(D, { wrong: new Set([0]) });
const ptsD = (await me(D)).user.points_total;
await D.goto(BASE + '/anmelden'); await axe(D, 'login');
await D.fill('#email', emailA); await D.fill('#password', PW); await D.locator('form[action="/anmelden"] button[type=submit]').click(); await D.waitForTimeout(1500);
const mt = await text(D);
rec('R2-merge-screen', /zusammenführen/i.test(mt) && mt.includes(`${ptsBefore} + ${ptsD}`), `merge screen (A=${ptsBefore} G=${ptsD}): ${mt.slice(0, 220)}`);
await shot(D, 'r2-merge'); await axe(D, 'merge');
await D.locator('main form button[type=submit]').first().click(); await D.waitForTimeout(1500);
const mD = await me(D);
rec('R2-merge-total', mD.user.points_total === ptsBefore + ptsD, `after merge points=${mD.user.points_total} expected ${ptsBefore + ptsD}; ${(await text(D)).slice(0, 120)}`);

// ---- 5. Account deletion (registered, via UI)
await D.goto(BASE + '/konto'); await axe(D, 'account'); await shot(D, 'r2-account');
await D.locator('details summary').last().click();
await D.fill('#delete-password', 'wrong password!!'); await D.locator('button.btn--danger').click(); await D.waitForTimeout(1200);
const wrongPw = (await text(D)).slice(0, 260);
const stillThere = q('select count(*) c from identities where email=?', emailA).c;
rec('R2-delete-wrong-pw', stillThere === 1 && /Passwort/i.test(wrongPw), `wrong password: identity rows=${stillThere}; page: ${wrongPw}`);
await shot(D, 'r2-delete-wrong');
await D.locator('#delete-password').fill(PW); await D.locator('button.btn--danger').click(); await D.waitForTimeout(2000);
const afterDel = (await text(D)).slice(0, 200);
const rows = { identities: q('select count(*) c from identities where email=?', emailA).c, users_with_name: q('select count(*) c from users where display_name=?', nameA).c, memberships_named: memb };
rec('R2-delete', rows.identities === 0 && rows.users_with_name === 0, `after delete: ${JSON.stringify(rows)}; page: ${afterDel}`);
await shot(D, 'r2-after-delete');
const aMe = await A.request.get(BASE + '/api/v1/me'); const aj = await aMe.json().catch(() => ({}));
rec('R2-delete-sessions', !(aj.user && aj.user.kind === 'registered'), `old session context /api/v1/me after deletion: ${aMe.status()} ${JSON.stringify(aj).slice(0, 140)}`);
await D.goto(BASE + '/anmelden'); await D.fill('#email', emailA); await D.fill('#password', PW); await D.locator('form[action="/anmelden"] button[type=submit]').click(); await D.waitForTimeout(1000);
rec('R2-delete-login', /stimmt nicht/.test(await text(D)), `login after deletion: ${(await text(D)).slice(0, 120)}`);
await D.goto(BASE + '/rangliste?zeitraum=gesamt');
rec('R2-delete-board', !(await text(D)).includes(nameA), 'deleted user absent from global board');
await b.close();
fs.writeFileSync(process.env.OUT || '/tmp/r2_screens.json', JSON.stringify({ results }, null, 1));
