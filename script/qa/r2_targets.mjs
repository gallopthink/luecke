// Round 2: effective tap-target size of radio/checkbox controls (input or its label) at 360 px on /konto and the report sheet.
import { launch, BASE, itemId } from './lib.mjs';
const b = await launch(); const c = await b.newContext({ viewport: { width: 360, height: 640 } }); const p = await c.newPage();
const measure = () => p.evaluate(() => [...document.querySelectorAll('input[type=radio],input[type=checkbox]')].map(i => { const l = i.labels?.[0]; const r = (l || i).getBoundingClientRect(); const ri = i.getBoundingClientRect(); return { name: i.name, input: `${Math.round(ri.width)}x${Math.round(ri.height)}`, label: l ? `${Math.round(r.width)}x${Math.round(r.height)}` : null }; }));
await p.goto(BASE + '/'); await p.getByRole('button', { name: /Üben/i }).first().click(); await p.waitForURL(/uebung/);
await p.goto(BASE + '/konto'); console.log('konto', JSON.stringify(await measure()));
await p.goBack(); await p.click('#report-link'); await p.waitForTimeout(600); console.log('report', JSON.stringify(await measure()));
await b.close();
