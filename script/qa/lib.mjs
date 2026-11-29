// Shared helpers for the QA browser scripts. Usage: NODE_PATH=<dir with playwright-core> node script/qa/<script>.mjs
import { createRequire } from 'node:module';
import { DatabaseSync } from 'node:sqlite';
const require = createRequire(process.env.PW_DIR ? process.env.PW_DIR + '/' : import.meta.url);
export const { chromium } = require('playwright-core');
export const BASE = process.env.BASE || 'http://127.0.0.1:3100';
export const DB = process.env.QA_DB;
export const SHOTS = process.env.SHOTS || '/home/claude/german-app/docs/qa-screenshots/qa2';
export const results = [];
export function rec(ac, ok, evidence) { results.push({ ac, ok, evidence }); console.log(`${ok ? 'PASS' : 'FAIL'} ${ac}: ${evidence}`); }
export function db() { return new DatabaseSync(DB, { readOnly: true }); }
export function answersForItem(itm) {
  const r = db().prepare('select e.answers, e.public_id ep, e.sentence_before sb, e.sentence_after sa, e.chips, e.frame_id, e.head_lemma, e.domain, e.register, e.cefr, e.tier, e.source from session_items si join exercises e on e.id=si.exercise_id where si.public_id=?').get(itm);
  return r ? { ...r, answers: JSON.parse(r.answers), chips: JSON.parse(r.chips) } : null;
}
export async function launch() {
  return chromium.launch({ executablePath: process.env.CHROME || undefined, args: ['--no-sandbox'] });
}
export async function itemId(page) {
  return page.locator('input[name=item]').first().getAttribute('value');
}
export async function shot(page, name) { await page.screenshot({ path: `${SHOTS}/${name}.png`, fullPage: false }); }
// Waits until the exercise form shows another item than `prev`, or the recap is shown. Returns 'recap' or the new item id.
export async function nextItem(page, prev) {
  await page.waitForFunction((p) => {
    if (location.pathname.endsWith('/auswertung')) return true;
    const i = document.querySelector('input[name=item]');
    return i && i.value !== p;
  }, prev, { timeout: 15000 });
  if (page.url().endsWith('/auswertung')) return 'recap';
  return itemId(page);
}
const ARTS = ['der', 'die', 'das', 'den', 'dem', 'des'];
export function wrongFor(info) {
  const tok = info.answers[0].split(' ');
  if (ARTS.includes(tok[0])) for (const cand of ARTS) { const t = [cand, ...tok.slice(1)].join(' '); if (!info.answers.includes(t)) return t; }
  return tok.join(' ') + 'x';
}
// Plays the current exercise page until the recap (or `max` answers). wrong: Set of 0-based positions answered wrongly.
export async function playRound(page, { wrong = new Set(), max = 10, enterKey = true } = {}) {
  const played = [];
  if (!(await page.locator('input[name=item]').count())) { const w = page.getByRole('button', { name: 'Weiter' }); if (await w.count()) { await w.first().click(); await page.waitForSelector('input[name=item]', { state: 'attached' }); } }
  for (let i = 0; i < max; i++) {
    const itm = await itemId(page); const info = answersForItem(itm);
    const typed = wrong.has(i) ? wrongFor(info) : info.answers[0];
    await page.fill('#answer', typed); await page.keyboard.press('Enter');
    await page.waitForSelector('#feedback .panel', { timeout: 10000 });
    played.push({ itm, typed, ok: !wrong.has(i), info });
    if (i === max - 1 && max < 10) break;
    await page.waitForTimeout(450); await page.keyboard.press('Enter');
    const n = await nextItem(page, itm);
    if (n === 'recap') break;
  }
  return played;
}
export async function me(page) { return (await page.request.get(BASE + '/api/v1/me')).json(); }
export async function text(page) { return (await page.locator('main').innerText()).replace(/\s+/g, ' ').trim(); }
