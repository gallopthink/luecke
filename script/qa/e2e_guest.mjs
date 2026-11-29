// Guest journey in headless Chromium: AC-1, 7, 8, 9, 28, 33, 34-40, 58, 66-67 (partial), 39 cookies.
// Usage: QA_DB=<dev sqlite> PW_DIR=<dir with playwright-core> BASE=http://127.0.0.1:3100 node script/qa/e2e_guest.mjs
import { launch, BASE, itemId, answersForItem, nextItem, rec, results, db, shot } from './lib.mjs';
import fs from 'node:fs';
const AXE = process.env.AXE || '/opt/rbenv/versions/3.3.6/lib/ruby/gems/3.3.0/gems/axe-core-api-4.14.0/node_modules/axe-core/axe.min.js';
const axeSrc = fs.readFileSync(AXE, 'utf8');
const ARTS = ['der', 'die', 'das', 'den', 'dem', 'des', 'ein', 'eine', 'einen', 'einem', 'einer', 'eines'];
function wrongFor(info) {
  const tok = info.answers[0].split(' ');
  for (const cand of ['dem', 'den', 'der', 'die', 'das', 'des']) {
    const t = [cand, ...tok.slice(1)].join(' ');
    if (!info.answers.includes(t) && ARTS.includes(tok[0])) return t;
  }
  return tok.map((w, i) => (i === tok.length - 2 ? w + 'x' : w)).join(' ').replace(/xx$/, 'x') + (tok.length < 2 ? 'x' : '');
}
const rcOf = (itm) => db().prepare('select r.code from session_items si join rule_contexts r on r.id=si.rule_context_id where si.public_id=?').get(itm)?.code;
const attemptsCount = () => db().prepare('select count(*) c from attempts').get().c;
const out = { wrong: [], exercises: [], axe: [], layout: [] };
async function axe(page, name) {
  await page.evaluate(axeSrc);
  const r = await page.evaluate(async () => (await axe.run(document, { runOnly: ['wcag2a', 'wcag2aa', 'wcag21aa', 'best-practice'] })).violations.map(v => ({ id: v.id, impact: v.impact, n: v.nodes.length })));
  out.axe.push({ name, v: r });
  return r.filter(v => ['serious', 'critical'].includes(v.impact));
}
async function layout(page, name, w) {
  const m = await page.evaluate(() => {
    const small = [...document.querySelectorAll('a[href],button,input:not([type=hidden]),select,textarea,summary,[role=button]')]
      .filter(e => { const r = e.getBoundingClientRect(); const cs = getComputedStyle(e); return r.width > 0 && r.height > 0 && cs.visibility !== 'hidden' && !e.closest('[hidden]') && !e.classList.contains('skip-link') && !/skip/i.test(e.className); })
      .map(e => { const r = e.getBoundingClientRect(); return { t: (e.innerText || e.getAttribute('aria-label') || e.name || '').trim().slice(0, 30), tag: e.tagName, w: Math.round(r.width), h: Math.round(r.height) }; })
      .filter(x => x.w < 44 || x.h < 44);
    return { sw: document.documentElement.scrollWidth, iw: window.innerWidth, small };
  });
  out.layout.push({ name, w, ...m });
  return m;
}
const b = await launch();
async function guestRun(width, height, label) {
  const ctx = await b.newContext({ viewport: { width, height } });
  const page = await ctx.newPage();
  const consoleErr = []; page.on('console', m => { if (['error', 'warning'].includes(m.type())) consoleErr.push(m.text()); }); page.on('pageerror', e => consoleErr.push('PAGEERROR ' + e.message));
  const bad = []; page.on('response', r => { if (r.status() >= 400) bad.push(r.status() + ' ' + r.url()); });
  await page.goto(BASE + '/');
  const cookies0 = (await ctx.cookies()).map(c => c.name);
  rec('AC-39a/' + label, !cookies0.includes('lucke_token'), `GET / sets cookies: ${cookies0.join(',') || 'none'} (no guest cookie lucke_token)`);
  await shot(page, `${label}-00-start`);
  const sevNone = await axe(page, `${label}-start`); rec('AC-66a/' + label + '-start', sevNone.length === 0, `axe serious/critical on start: ${JSON.stringify(sevNone)}`);
  await page.getByRole('button', { name: /Üben/i }).first().click();
  await page.waitForURL(/uebung/);
  const ck = await ctx.cookies(); const tok = ck.find(c => c.name === 'lucke_token');
  rec('AC-39b/' + label, !!tok && tok.httpOnly && tok.sameSite === 'Lax', `guest cookie after first POST /runden: ${JSON.stringify({ httpOnly: tok?.httpOnly, sameSite: tok?.sameSite, secure: tok?.secure })} (Secure false is expected only over http dev)`);
  // AC-9 empty + whitespace
  const before = attemptsCount();
  await page.press('#answer', 'Enter');
  let msg = await page.locator('[role=alert]').first().innerText().catch(() => '');
  await page.fill('#answer', '   '); await page.press('#answer', 'Enter'); await page.waitForTimeout(600);
  const msg2 = await page.locator('[role=alert]').first().innerText().catch(() => '');
  rec('AC-9/' + label, /schreib eine Antwort/.test(msg) && /schreib eine Antwort/.test(msg2) && attemptsCount() === before, `empty -> "${msg}", spaces -> "${msg2}", attempts before=${before} after=${attemptsCount()}`);
  await shot(page, `${label}-01-empty-error`);
  let wrongIdx = new Set([2, 5, 8]);
  const sessionsResults = [];
  for (let s = 0; s < 5; s++) {
    const allCorrect = s === 1;
    let wrongCount = 0; let prev = null; let i = 0;
    for (; i < 10; i++) {
      const itm = await itemId(page); const info = answersForItem(itm);
      const header = (await page.locator('header').first().innerText()).replace(/\s+/g, ' ');
      if (s === 0) {
        const dom = await page.evaluate(() => ({ gaps: document.querySelectorAll('#sentence .gap').length, chips: document.querySelectorAll('.chips .chip').length, inputs: document.querySelectorAll('main input[type=text],main input:not([type])').length, submits: document.querySelectorAll('#answer-form button[type=submit]').length, report: !!document.querySelector('#report-link'), lang: document.documentElement.lang }));
        out.exercises.push({ itm, dom, header, chips: info.chips, answers: info.answers });
        if (i === 0) {
          rec('AC-1/' + label, dom.gaps === 1 && dom.chips >= 2 && dom.inputs === 1 && dom.submits === 1, `DOM: ${JSON.stringify(dom)} sentence="${info.sb} ___ ${info.sa}" chips=${info.chips}`);
          rec('AC-34a/' + label, /Satz 1 von 10/.test(header), `progress indicator text: "${header}"`);
          rec('AC-58a/' + label, dom.report, '"Fehler melden" link present on exercise');
          await shot(page, `${label}-02-exercise`);
          const lay = await layout(page, 'exercise', width); const sev = await axe(page, `${label}-exercise`);
          rec('AC-66b/' + label + '-exercise', sev.length === 0, `axe serious/critical: ${JSON.stringify(sev)}`);
          if (width === 360) rec('AC-8a/exercise', lay.sw <= lay.iw && lay.small.length === 0, `scrollWidth=${lay.sw} innerWidth=${lay.iw}; targets <44px: ${JSON.stringify(lay.small)}`);
        }
      }
      const rc = rcOf(itm);
      const isWrong = !allCorrect && s === 0 && wrongIdx.has(i);
      const typed = isWrong ? wrongFor(info) : info.answers[0];
      await page.fill('#answer', typed); await page.keyboard.press('Enter');
      await page.waitForSelector('#feedback .panel', { timeout: 10000 });
      const fb = (await page.locator('#feedback').innerText()).replace(/\s+/g, ' ');
      const live = await page.locator('#feedback').getAttribute('aria-live');
      const focus = await page.evaluate(() => document.activeElement.textContent.trim());
      if (isWrong) {
        wrongCount++;
        const links = await page.locator('#feedback details.rulecard summary').allInnerTexts();
        out.wrong.push({ rc, itm, sentence: `${info.sb} ___ ${info.sa}`, expected: info.answers[0], typed, feedback: fb, ruleCards: links });
        rec(`AC-28/${label}/${rc}`, /Du hast geschrieben/.test(fb) && /Richtig ist/.test(fb) && /Warum\?/.test(fb) && links.length >= 1 && live === 'polite', `typed "${typed}" expected "${info.answers[0]}" ruleCards=${links.length}: ${fb.slice(0, 220)}`);
        if (wrongCount === 1) { await shot(page, `${label}-03-wrong-feedback`); const lay = await layout(page, 'wrong-feedback', width); const sev = await axe(page, `${label}-wrong-feedback`); rec('AC-66b/' + label + '-wrong-feedback', sev.length === 0, JSON.stringify(sev)); if (width === 360) rec('AC-8b/wrong-feedback', lay.sw <= lay.iw && lay.small.length === 0, `scrollWidth=${lay.sw}/${lay.iw}; small targets ${JSON.stringify(lay.small)}`); }
      } else if (i === 0 && s === 0) {
        rec('AC-33/' + label, /Richtig/.test(fb) && (await page.locator('#feedback details.rulecard').count()) === 0 && /Regel ansehen/.test(fb), `correct feedback: ${fb}`);
        await shot(page, `${label}-03a-right-feedback`);
      }
      if (i === 0 && s === 0) rec('AC-7a/' + label, focus === 'Weiter' && live === 'polite', `after answering focus is on "${focus}", #feedback aria-live=${live}`);
      await page.waitForTimeout(450); await page.keyboard.press('Enter');
      const n = await nextItem(page, itm);
      if (n === 'recap') { i++; break; }
    }
    const recapText = (await page.locator('main').innerText()).replace(/\s+/g, ' ');
    sessionsResults.push({ s, answered: i, wrongCount, recapText });
    if (s === 0) {
      await shot(page, `${label}-04-recap`);
      const nOk = 10 - wrongCount;
      rec('AC-35/' + label, new RegExp(`${nOk} von 10 richtig`).test(recapText) && /Punkte/.test(recapText) && /Weiter üben/.test(recapText) && (wrongCount === 0 || /Du hast geschrieben|Richtig ist|Dein|falsch|Fehler/i.test(recapText)), `recap: ${recapText.slice(0, 400)}`);
      const lay = await layout(page, 'recap', width); const sev = await axe(page, `${label}-recap`); rec('AC-66b/' + label + '-recap', sev.length === 0, JSON.stringify(sev));
      if (width === 360) rec('AC-8c/recap', lay.sw <= lay.iw && lay.small.length === 0, `scrollWidth=${lay.sw}/${lay.iw}; small targets ${JSON.stringify(lay.small)}`);
    }
    if (allCorrect) rec('AC-38/' + label, /Alles richtig/.test(recapText) && !/Das war nicht richtig|Fehler:/.test(recapText), `zero-mistake recap: ${recapText.slice(0, 200)}`);
    if (s < 4) { await page.getByRole('button', { name: /Weiter üben/ }).click(); await page.waitForURL(/uebung/); }
  }
  rec('AC-36/' + label, sessionsResults.every(r => r.answered === 10), `5 consecutive sessions each with ${sessionsResults.map(r => r.answered)} answered exercises`);
  rec('AC-34b/' + label, sessionsResults.every(r => r.answered === 10), 'each session has exactly 10 items');
  const bad2 = bad.filter(x => !/favicon/.test(x));
  rec('NFR-console/' + label, consoleErr.length === 0 && bad2.length === 0, `console errors/warnings: ${JSON.stringify(consoleErr)} http>=400: ${JSON.stringify(bad2)}`);
  await ctx.storageState({ path: `/tmp/guest-state-${label}.json` });
  await ctx.close();
}
await guestRun(1280, 800, 'd1280');
await guestRun(360, 640, 'm360');
fs.writeFileSync(process.env.OUT || '/tmp/e2e_guest.json', JSON.stringify({ results, out }, null, 1));
await b.close();
