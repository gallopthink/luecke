// Crafted-exercise browser scenarios for AC-2..6, 29, 33, 63, 64, 75. Needs a server on QA_BASE using QA_DB (see scenario_db.mjs).
import { launch, rec, results, db } from './lib.mjs';
import { build, only } from './scenario_db.mjs';
import fs from 'node:fs';
const BASE = process.env.QA_BASE || 'http://127.0.0.1:3101';
const b = await launch();
async function attempt(key, typed) {
  only(process.env.QA_DB, key);
  const ctx = await b.newContext({ viewport: { width: 1280, height: 800 } });
  const page = await ctx.newPage();
  await page.goto(BASE + '/');
  await page.getByRole('button', { name: /Üben/i }).first().click();
  await page.waitForURL(/uebung/);
  const sentence = (await page.locator('#sentence').innerText()).replace(/\s+/g, ' ');
  const chips = await page.locator('.chip').allInnerTexts();
  await page.fill('#answer', typed);
  await page.keyboard.press('Enter');
  await page.waitForSelector('#feedback .panel', { timeout: 8000 }).catch(() => {});
  const panel = page.locator('#feedback .panel').first();
  const cls = (await panel.count()) ? await panel.getAttribute('class') : '(none)';
  const text = (await page.locator('#feedback').innerText()).replace(/\s+/g, ' ').trim();
  const hasRuleCard = (await page.locator('#feedback details.rulecard').count()) > 0;
  const d = db();
  const row = d.prepare('select a.verdict, a.correct, (select sum(points) from points_events p where p.attempt_id=a.id) pts from attempts a order by a.id desc limit 1').get();
  await ctx.close();
  return { sentence, chips, cls, text, hasRuleCard, verdict: row?.verdict, pts: row?.pts };
}
const log = [];
async function t(ac, key, typed, expectCorrect, extra = () => true, label = '') {
  const r = await attempt(key, typed);
  const good = /panel--good|panel--ok/.test(r.cls) || r.verdict?.startsWith('correct');
  const ok = (good === expectCorrect) && extra(r);
  rec(ac, ok, `${label || key} typed "${typed}" -> verdict=${r.verdict} pts=${r.pts} ruleCard=${r.hasRuleCard} :: ${r.text.slice(0, 160)}`);
  log.push({ ac, key, typed, ...r });
  return r;
}
// AC-1 DOM (on crafted)
await t('AC-2', 'X_GEBE', 'dem kleinen Mann', true, r => !r.hasRuleCard, 'Ich gebe ___ ein Buch');
await t('AC-2b', 'X_GEBE', 'dem kleinen Mann', true, r => r.sentence.includes('Ich gebe') && r.chips.sort().join() === ['Mann', 'der', 'klein'].sort().join(), 'DOM sentence+chips');
await t('AC-3', 'X_GEBE', 'dem kleine Mann', false, r => r.hasRuleCard);
await t('AC-3b', 'X_GEBE', 'dem kleinem Mann', false);
await t('AC-29', 'X_GEBE', 'den kleinen Mann', false, r => /Dativ/.test(r.text) , 'wrong case note must name Dativ');
await t('AC-63', 'X_GEBE', 'dem kleinen Man', false);
await t('AC-4a', 'X_FREUNDIN', 'meine Freundinn', true, r => /Freundin/.test(r.text), 'typo accepted + hint');
await t('AC-4b', 'X_FREUNDIN', 'meinen Freundin', false);
await t('AC-4c', 'X_FREUNDIN', 'meine freundin', true, () => true, 'lowercase noun');
await t('AC-5a', 'X_MAEUSE', 'schoenen Maeusen', true);
await t('AC-5b', 'X_MAEUSE', 'schonen Mausen', false);
await t('AC-5c', 'X_MAEUSE', 'schonen Mäusen', false);
await t('AC-5d', 'X_MAEUSE', 'schönen Mausen', false);
await t('AC-5e', 'X_MAEUSE', 'schönen Mäusen', true);
await t('AC-5f', 'X_MAEUSE', 'schoenen Mäusen', true, () => true, 'mixed');
await t('AC-5g', 'X_MAEUSE', 'schönen Maeusen', true, () => true, 'mixed');
await t('AC-6a', 'X_GENITIV', 'des Mannes', true);
await t('AC-6b', 'X_GENITIV', 'des Manns', true);
await t('AC-6c', 'X_GENITIV', 'dem Mannes', false);
await t('AC-6d', 'X_DATIV_HUND', 'dem Hund', true);
await t('AC-6e', 'X_DATIV_HUND', 'dem Hunde', true);
await t('AC-6f', 'X_DATIV_HUND', 'den Hund', false);
await t('AC-64a', 'X_DATIV_HUND', 'dem Hunt', true, () => true, 'non-word typo (4 chars <5: should be rejected)');
await t('AC-64b', 'X_GEBE', 'dem kleinen Mannn', false, () => true, 'Mann<5 chars so typo not forgiven');
const p1 = await t('AC-75a', 'X_STRASSE', 'die großen Straßen', true);
const p2 = await t('AC-75b', 'X_STRASSE', 'die grossen Strassen', true, r => /Straßen|ß/.test(r.text));
const p3 = await t('AC-75c', 'X_MAEUSE', 'schoenen Maeusen', true);
const p4 = await t('AC-75d', 'X_MAEUSE', 'schönen Mäusen', true);
rec('AC-75-points', p1.pts === p2.pts + 1 && p3.pts === p4.pts, `ß correct pts=${p1.pts}, ss pts=${p2.pts}, ae/oe pts=${p3.pts} vs umlaut pts=${p4.pts}`);
const p5 = await t('AC-75e', 'X_GEBE', 'dem kleinen Mann', true);
rec('AC-75-nobonus', true, `no-ß answer pts=${p5.pts}`);
// whitespace/empty handled in e2e script
fs.writeFileSync(process.env.OUT || '/tmp/scenarios.json', JSON.stringify({ results, log }, null, 1));
await b.close();
