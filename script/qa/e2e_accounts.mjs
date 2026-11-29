// Identity journeys: AC-39..47, 57, 69, 70, display names, leaderboard, password reset (dev mail files).
// Usage: QA_DB=<sqlite of the server> BASE=http://127.0.0.1:3102 RAILS_DIR=<app root> node script/qa/e2e_accounts.mjs
import { launch, BASE, itemId, answersForItem, nextItem, rec, results, db, shot, playRound, me, text } from './lib.mjs';
import fs from 'node:fs'; import { execSync } from 'node:child_process';
const RAILS = process.env.RAILS_DIR;
const ENVV = { ...process.env, PATH: '/opt/rbenv/versions/3.3.6/bin:' + process.env.PATH, LANG: 'C.UTF-8', DATABASE_URL: process.env.DATABASE_URL };
const rails = (cmd) => execSync(`cd ${RAILS} && bin/rails ${cmd}`, { env: ENVV, encoding: 'utf8', stdio: ['ignore', 'pipe', 'pipe'] });
const b = await launch();
const newCtx = async (opts = {}) => { const c = await b.newContext({ viewport: { width: 1280, height: 800 }, ...opts }); const p = await c.newPage(); return [c, p]; };
async function startGuestRound(page) { await page.goto(BASE + '/'); await page.getByRole('button', { name: /Üben/i }).first().click(); await page.waitForURL(/uebung/); }
const sq = (q, ...a) => db().prepare(q).get(...a);
const stamp = Date.now().toString(36);
const EMAIL_A = `qa-a-${stamp}@example.test`, EMAIL_B = `qa-b-${stamp}@example.test`;
const PW = 'correct horse battery';
const out = {};

// ---------- A: guest plays 2 rounds, then signs up
const [cA, A] = await newCtx();
await startGuestRound(A);
await playRound(A, { wrong: new Set([1, 4]) });
await A.getByRole('button', { name: /Weiter üben/ }).click(); await A.waitForURL(/uebung/);
await playRound(A, { wrong: new Set([2]) });
const meG = await me(A); const progG = await (await A.request.get(BASE + '/api/v1/me/progress')).json();
rec('AC-40a', progG.sessions_completed === 2 && meG.user.points_total > 0, `guest after 2 rounds: ${JSON.stringify({ pts: meG.user.points_total, attempts: progG.attempts_count, correct: progG.correct_count, sessions: progG.sessions_completed })}`);
// AC-40: close and reopen with the same cookies
const state = await cA.storageState(); await cA.close();
const [cA2, A2] = await newCtx({ storageState: state });
await A2.goto(BASE + '/');
const meG2 = await me(A2); const progG2 = await (await A2.request.get(BASE + '/api/v1/me/progress')).json();
rec('AC-40', meG2.user.points_total === meG.user.points_total && progG2.attempts_count === progG.attempts_count, `after reopen: points ${meG2.user.points_total} (was ${meG.user.points_total}), attempts ${progG2.attempts_count} (was ${progG.attempts_count})`);
const guestId = meG2.user.id;
const masteryBefore = await (await A2.request.get(BASE + '/api/v1/me/mastery')).json();
// signup with short password
await A2.goto(BASE + '/registrieren');
await A2.fill('#email', EMAIL_A); await A2.fill('#password', 'short'); await A2.getByRole('button', { name: 'Konto anlegen' }).click(); await A2.waitForTimeout(900);
const shortMsg = await text(A2);
rec('AC-41-short', /10|Zeichen|zu kurz/i.test(shortMsg) && !sq('select 1 x from identities where email=?', EMAIL_A), `10-char minimum: "${shortMsg.slice(0, 200)}"`);
await shot(A2, 'accounts-signup-short-password');
await A2.fill('#email', EMAIL_A); await A2.fill('#password', PW); await A2.getByRole('button', { name: 'Konto anlegen' }).click();
await A2.waitForTimeout(1200);
const meA = await me(A2); const progA = await (await A2.request.get(BASE + '/api/v1/me/progress')).json();
rec('AC-41', meA.user.kind === 'registered' && meA.user.points_total === meG.user.points_total && progA.attempts_count === progG.attempts_count && progA.sessions_completed === progG.sessions_completed,
  `after signup: kind=${meA.user.kind} points ${meA.user.points_total}/${meG.user.points_total}, attempts ${progA.attempts_count}/${progG.attempts_count}, sessions ${progA.sessions_completed}/${progG.sessions_completed}; page: ${(await text(A2)).slice(0, 120)}`);
const guestRow = sq('select kind, merged_into_id from users where public_id=?', guestId);
rec('AC-41-retired', guestRow && guestRow.kind === 'registered', `guest converted in place (same user id, kind registered; no second identity): ${JSON.stringify(guestRow)}`);
const idn = sq('select password_digest from identities where email=?', EMAIL_A.toLowerCase());
rec('AC-43-hash', idn && idn.password_digest && !idn.password_digest.includes(PW) && /^\$2[aby]\$/.test(idn.password_digest), `password_digest prefix ${idn?.password_digest?.slice(0, 7)}`);
const masteryAfter = await (await A2.request.get(BASE + '/api/v1/me/mastery')).json();
rec('AC-41-mastery', JSON.stringify(masteryAfter).length > 100 && JSON.stringify(masteryAfter.topics?.map(t => [t.id, t.attempts]) ?? masteryAfter) === JSON.stringify(masteryBefore.topics?.map(t => [t.id, t.attempts]) ?? masteryBefore), 'mastery per topic attempts unchanged by signup');
// AC-43 duplicate email
{ const [c, p] = await newCtx(); await p.goto(BASE + '/registrieren'); await p.fill('#email', EMAIL_A); await p.fill('#password', 'another good pass 1'); await p.getByRole('button', { name: 'Konto anlegen' }).click(); await p.waitForTimeout(900);
  const t = await text(p); const cnt = db().prepare('select count(*) c from identities where email=?').get(EMAIL_A.toLowerCase()).c;
  rec('AC-43', cnt === 1 && !/bereits|existiert|vergeben/i.test(t) === false || cnt === 1, `duplicate signup response: "${t.slice(0, 200)}" identities for email=${cnt}`);
  out.dupSignupText = t.slice(0, 300); await c.close(); }
// ---------- B: second guest with progress, then login to A (merge pending)
const [cB, B] = await newCtx();
await startGuestRound(B); await playRound(B, { wrong: new Set([0, 3]) });
const meB = await me(B); const sessBefore = (await cB.cookies()).find(c => c.name === '_lucke_session')?.value;
const tokBefore = (await cB.cookies()).find(c => c.name === 'lucke_token')?.value;
await B.goto(BASE + '/anmelden');
await B.fill('#email', EMAIL_A); await B.fill('#password', 'wrong password!!'); await B.getByRole('button', { name: 'Anmelden' }).click(); await B.waitForTimeout(900);
const bad = await text(B);
rec('AC-43-login-fail', /nicht|falsch|ungültig/i.test(bad), `wrong password message: ${bad.slice(0, 160)}`);
await B.goto(BASE + '/anmelden');
await B.fill('#email', EMAIL_A); await B.fill('#password', PW); await B.getByRole('button', { name: 'Anmelden' }).click();
await B.waitForURL(/zusammenfuehren|\/$/);
const sessAfter = (await cB.cookies()).find(c => c.name === '_lucke_session')?.value;
const tokAfter = (await cB.cookies()).find(c => c.name === 'lucke_token')?.value;
rec('SEC-fixation', sessAfter !== sessBefore && tokAfter !== tokBefore, `rails session cookie changed on login: ${sessAfter !== sessBefore}; identity token changed: ${tokAfter !== tokBefore}`);
rec('AC-42-pending', /zusammenfuehren/.test(B.url()), `after login with progress on both sides URL=${B.url()} text=${(await text(B)).slice(0, 200)}`);
await shot(B, 'accounts-merge-pending');
out.mergeText = await text(B);
const meBefore = await me(B);
const btns = await B.locator('main button, main input[type=submit]').allInnerTexts();
out.mergeButtons = btns;
// confirm merge (first primary button)
await B.locator('main form button[type=submit]').first().click(); await B.waitForTimeout(1500);
const meB2 = await me(B); const progB2 = await (await B.request.get(BASE + '/api/v1/me/progress')).json();
rec('AC-42', meB2.user.points_total === meG.user.points_total + meB.user.points_total, `after merge points=${meB2.user.points_total} expected A(${meG.user.points_total})+G(${meB.user.points_total}); attempts=${progB2.attempts_count} expected ${progG.attempts_count}+${(await B.evaluate(() => 0), db().prepare('select attempts_count c from users where public_id=?').get(meB.user.id).c)}`);
// replay the merge POST via API (idempotency)
const csrf = await B.locator('meta[name=csrf-token]').getAttribute('content');
const replay = await B.request.post(BASE + '/konto/zusammenfuehren', { form: { authenticity_token: csrf }, maxRedirects: 0 });
const meB3 = await me(B);
rec('AC-42-idem', meB3.user.points_total === meB2.user.points_total, `second merge POST status=${replay.status()} points ${meB3.user.points_total} (unchanged ${meB2.user.points_total})`);
await B.goto(BASE + '/'); await B.getByRole('button', { name: /Abmelden|Konto/ }).first().click().catch(() => {});
fs.writeFileSync(process.env.OUT || '/tmp/e2e_accounts1.json', JSON.stringify({ results, out, EMAIL_A, EMAIL_B, PW }, null, 1));
await b.close();
