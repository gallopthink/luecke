// Page-level checks: AC-8/66 (axe + layout at 360/1280 on all screens), AC-67 (200% text), AC-27 (German-only scan), AC-57 (no streaks),
// AC-65 static (manifest, icons, service worker registration), AC-69 (legal pages, footer, cookie inventory), AC-73 (iOS hint), AC-66 keyboard-only.
import { launch, chromium, BASE, rec, results, db, answersForItem, itemId, text, playRound, me, shot, nextItem } from './lib.mjs';
import fs from 'node:fs';
const AXE = '/opt/rbenv/versions/3.3.6/lib/ruby/gems/3.3.0/gems/axe-core-api-4.14.0/node_modules/axe-core/axe.min.js';
const axeSrc = fs.readFileSync(AXE, 'utf8');
const b = await launch(); const stamp = Date.now().toString(36); const PW = 'correct horse battery';
const wait = (p, ms = 900) => p.waitForTimeout(ms);
const out = { axe: [], layout: [], english: [], streak: [] };
async function mk(width, height, opts = {}) { const c = await b.newContext({ viewport: { width, height }, ...opts }); return [c, await c.newPage()]; }
async function axe(page, name) { await page.evaluate(axeSrc); const r = await page.evaluate(async () => (await axe.run(document, { runOnly: ['wcag2a', 'wcag2aa', 'wcag21aa', 'best-practice'] })).violations.map(v => ({ id: v.id, impact: v.impact, n: v.nodes.length, sample: v.nodes[0]?.html?.slice(0, 120) }))); out.axe.push({ name, v: r }); return r; }
async function layout(page, name) {
  const m = await page.evaluate(() => { const small = [...document.querySelectorAll('a[href],button,input:not([type=hidden]),select,textarea,summary,[role=button]')].filter(e => { const r = e.getBoundingClientRect(); const cs = getComputedStyle(e); return r.width > 0 && r.height > 0 && cs.visibility !== 'hidden' && !e.closest('[hidden]') && !/skip/.test(e.className); }).map(e => { const r = e.getBoundingClientRect(); return { t: (e.innerText || e.getAttribute('aria-label') || e.name || '').trim().slice(0, 28), tag: e.tagName, cls: e.className.toString().slice(0, 30), w: Math.round(r.width), h: Math.round(r.height) }; }).filter(x => x.w < 44 || x.h < 44); return { sw: document.documentElement.scrollWidth, iw: window.innerWidth, small }; });
  out.layout.push({ name, ...m }); return m; }
const EN = /\b(the|and|please|click|loading|submit|error|settings|login|logout|sign ?up|sign ?in|home|welcome|continue|cancel|save|delete|email address|password|username|next|back|your|you|are|is not|invalid|failed|success|dashboard|leaderboard|profile|streak|points)\b/gi;
const ALLOW = new Set(['leaderboard', 'email address']);
async function scan(page, name) { const t = (await page.locator('body').innerText()).replace(/\s+/g, ' '); const hits = [...new Set((t.match(EN) || []).map(x => x.toLowerCase()))].filter(x => !ALLOW.has(x) && !['is', 'are', 'you', 'back', 'next', 'home', 'save', 'delete', 'error', 'points', 'password', 'continue', 'your', 'the', 'and'].includes(x) || false); const strong = (t.match(/\b(the|and|please|click|loading|submit|settings|login|logout|welcome|cancel|dashboard|profile|streak|invalid|failed|success|username|sign in|sign up)\b/gi) || []); out.english.push({ name, strong: [...new Set(strong.map(s => s.toLowerCase()))], len: t.length }); const st = t.match(/Streak|Serie|Tage in Folge|Erinnerung|Benachrichtigung|Push|täglich(e|es)? Ziel|Flamme|Dranbleiben/gi) || []; out.streak.push({ name, hits: st }); return { strong, st }; }

// ---- set up users: guest with progress, registered with progress, named
const [cg, g] = await mk(1280, 800); await g.goto(BASE + '/'); await g.getByRole('button', { name: /Üben/i }).first().click(); await g.waitForURL(/uebung/);
const recapPlay = await playRound(g, { wrong: new Set([1, 6]) }); const recapUrl = g.url();
const [cr, r] = await mk(1280, 800); await r.goto(BASE + '/'); await r.getByRole('button', { name: /Üben/i }).first().click(); await r.waitForURL(/uebung/); await playRound(r, { wrong: new Set([2]) });
const emailR = `pg-${stamp}@example.test`; await r.goto(BASE + '/registrieren'); await r.fill('#email', emailR); await r.fill('#password', PW); await r.getByRole('button', { name: 'Konto anlegen' }).click(); await wait(r, 1200);
await r.goto(BASE + '/konto'); await r.fill('#display-name', 'Pg' + stamp.slice(-6)); await r.locator('#display-name').press('Enter'); await wait(r, 900);
// group for join screen
await r.goto(BASE + '/gruppen'); await r.fill('#group-name', 'PgGruppe'); await r.locator('#group-name').press('Enter'); await wait(r, 1200); const code = (await r.locator('.codebox').first().innerText()).trim();
// ---- every screen at both widths
const screens = [
  ['start', g, '/'], ['strengths', g, '/staerken'], ['rules', g, '/regeln'], ['rulecard', g, '/regeln/ART.DAT'], ['leaderboard', g, '/rangliste?zeitraum=gesamt'], ['topics', g, '/rangliste/themen'], ['groups-guest', g, '/gruppen'],
  ['signup', g, '/registrieren'], ['login', g, '/anmelden'], ['password-reset', g, '/passwort/vergessen'], ['account', g, '/konto'], ['imprint', g, '/impressum'], ['privacy', g, '/datenschutz'], ['offline', g, '/offline'],
  ['group-invite', g, '/g/' + code.replace(/-/g, '')], ['groups-registered', r, '/gruppen'], ['account-registered', r, '/konto'], ['404', g, '/404'], ['500', g, '/500'] ];
for (const w of [1280, 360]) {
  const [c, p] = await mk(w, w === 360 ? 640 : 800, { storageState: await cg.storageState() });
  const [c2, p2] = await mk(w, w === 360 ? 640 : 800, { storageState: await cr.storageState() });
  for (const [name, who, path] of screens) {
    const page = who === r ? p2 : p; const resp = await page.goto(BASE + path); await wait(page, 300);
    const v = await axe(page, `${w}/${name}`); const L = await layout(page, `${w}/${name}`); const s = await scan(page, `${w}/${name}`);
    if (name === 'start' || name === 'leaderboard') await shot(page, `pages-${w}-${name}`);
  }
  // recap screen & feedback
  await p.goto(BASE + recapUrl.replace(/uebung$/, 'auswertung').replace(BASE, '')); await wait(p, 300); await axe(p, `${w}/recap`); await layout(p, `${w}/recap`); await scan(p, `${w}/recap`);
  // report dialog (sheet) on a fresh exercise
  await p.goto(BASE + '/'); const open = p.getByRole('link', { name: /Weiter|fortsetzen/ }); 
  const [c3, p3] = await mk(w, w === 360 ? 640 : 800); await p3.goto(BASE + '/'); await p3.getByRole('button', { name: /Üben/i }).first().click(); await p3.waitForURL(/uebung/);
  await p3.click('#report-link'); await p3.waitForSelector('input[name=category]'); await wait(p3, 400); await axe(p3, `${w}/report-sheet`); await layout(p3, `${w}/report-sheet`); await scan(p3, `${w}/report-sheet`); await shot(p3, `pages-${w}-report-sheet`);
  await c.close(); await c2.close(); await c3.close();
}
const serious = out.axe.filter(a => a.v.some(x => ['serious', 'critical'].includes(x.impact)));
rec('AC-66-axe', serious.length === 0, `axe (wcag2a/aa/21aa+best-practice) serious/critical on ${out.axe.length} page-states: ${serious.length} pages with violations ${JSON.stringify(serious.map(s => [s.name, s.v.filter(x => ['serious', 'critical'].includes(x.impact))]))}; any-impact violations: ${JSON.stringify(out.axe.filter(a => a.v.length).map(a => [a.name, a.v.map(x => x.id + ':' + x.impact)]))}`);
const lay360 = out.layout.filter(l => l.name.startsWith('360/')); 
rec('AC-8-noscroll', lay360.every(l => l.sw <= l.iw), `horizontal overflow at 360px: ${JSON.stringify(lay360.filter(l => l.sw > l.iw).map(l => [l.name, l.sw, l.iw]))} on ${lay360.length} screens`);
const smalls = lay360.filter(l => l.small.length);
rec('AC-8-targets', smalls.length === 0, `interactive elements <44x44 at 360px: ${JSON.stringify(smalls.map(l => [l.name, l.small.map(s => `${s.tag}.${s.cls}:"${s.t}" ${s.w}x${s.h}`)]))}`.slice(0, 1800));
rec('AC-27-scan', out.english.every(e => e.strong.length === 0), `English tokens found: ${JSON.stringify(out.english.filter(e => e.strong.length).map(e => [e.name, e.strong]))} over ${out.english.length} screens (regex scan, see report for limits)`);
rec('AC-57', out.streak.every(s => s.hits.length === 0), `streak/reminder words: ${JSON.stringify(out.streak.filter(s => s.hits.length))}`);

// ---- AC-67: 200 % text at 360px (root font-size doubled; also CSS zoom variant)
for (const mode of ['font-size', 'zoom']) {
  const [c, p] = await mk(360, 640); await p.goto(BASE + '/'); await p.getByRole('button', { name: /Üben/i }).first().click(); await p.waitForURL(/uebung/);
  if (mode === 'font-size') await p.evaluate(() => document.documentElement.style.setProperty('font-size', '200%', 'important')); else await p.evaluate(() => { document.documentElement.style.zoom = '2'; });
  await wait(p, 400);
  const info = await p.evaluate(() => { const els = [...document.querySelectorAll('#sentence,.chip,#answer,button[type=submit],.eyebrow')]; const bad = els.map(e => { const r = e.getBoundingClientRect(); const cs = getComputedStyle(e); return { id: e.id || e.className, right: Math.round(r.right), left: Math.round(r.left), w: Math.round(r.width), clipped: e.scrollWidth > e.clientWidth + 1 && cs.overflow !== 'visible' }; }); return { sw: document.documentElement.scrollWidth, iw: innerWidth, bad: bad.filter(x => x.right > innerWidth + 1 || x.left < -1 || x.clipped) }; });
  await shot(p, `zoom200-${mode}-exercise`);
  await p.fill('#answer', 'zzz'); await p.keyboard.press('Enter'); await p.waitForSelector('#feedback .panel'); await wait(p, 300);
  const info2 = await p.evaluate(() => ({ sw: document.documentElement.scrollWidth, iw: innerWidth })); await shot(p, `zoom200-${mode}-feedback`);
  rec('AC-67/' + mode, info.sw <= info.iw && info.bad.length === 0 && info2.sw <= info2.iw, `200% (${mode}) at 360px: exercise scrollWidth ${info.sw}/${info.iw} clipped/overflowing: ${JSON.stringify(info.bad)}; feedback scrollWidth ${info2.sw}/${info2.iw}`); await c.close();
}
// ---- keyboard-only full flow (AC-7, AC-66): no mouse, Tab order, focus indicator
{ const [c, p] = await mk(1280, 800); await p.goto(BASE + '/'); await wait(p, 500);
  const initialFocus = await p.evaluate(() => document.activeElement.tagName + ':' + document.activeElement.textContent.trim());
  if (!/Üben/.test(initialFocus) || !/^BUTTON/.test(initialFocus)) { for (let i = 0; i < 8; i++) { const f = await p.evaluate(() => document.activeElement.tagName + ':' + document.activeElement.textContent.trim()); if (/^BUTTON:.*Üben/.test(f)) break; await p.keyboard.press('Tab'); } }
  const onUeben = initialFocus; await p.keyboard.press('Enter'); await p.waitForURL(/uebung/, { timeout: 8000 }).catch(() => {});
  const startedByKeyboard = /uebung/.test(p.url());
  let trapFree = true; const seq = []; const outlines = [];
  for (let i = 0; i < 4 && startedByKeyboard; i++) { const itm = await itemId(p); const info = answersForItem(itm);
    const inputFocused = await p.evaluate(() => document.activeElement.id); await p.keyboard.type(info.answers[0]); await p.keyboard.press('Enter'); await p.waitForSelector('#feedback .panel'); await wait(p, 450);
    const fo = await p.evaluate(() => { const e = document.activeElement; const cs = getComputedStyle(e); return { t: e.textContent.trim(), outline: cs.outlineStyle + ' ' + cs.outlineWidth, shadow: cs.boxShadow !== 'none' }; }); outlines.push(fo); seq.push([inputFocused, fo.t]);
    await p.keyboard.press('Enter'); await nextItem(p, itm); }
  rec('AC-7', startedByKeyboard && seq.every(s => s[0] === 'answer' && s[1] === 'Weiter'), `keyboard-only: start via Tab+Enter (${onUeben}), per exercise: input focused id / focus after answer = ${JSON.stringify(seq)}`);
  rec('AC-66-focus', outlines.every(o => (o.outline && !/^none/.test(o.outline)) || o.shadow), `focus indicator on Weiter: ${JSON.stringify(outlines.slice(0, 2))}`);
  // tab order on feedback: Weiter -> Fehler melden -> ...; no trap: tab 12 times must change focus targets
  const order = []; for (let i = 0; i < 12; i++) { await p.keyboard.press('Tab'); order.push(await p.evaluate(() => (document.activeElement.textContent || document.activeElement.tagName).trim().slice(0, 18))); }
  out.tabOrder = order; rec('AC-66-notrap', new Set(order).size > 3, `tab sequence after exercise form: ${JSON.stringify(order)}`); await c.close(); }
// ---- PWA static + SW registration
{ const [c, p] = await mk(1280, 800); await p.goto(BASE + '/'); await wait(p, 1500);
  const mf = await (await p.request.get(BASE + '/manifest.json')).json();
  const icons = mf.icons || []; const sizes = {}; for (const ic of icons) { const resp = await p.request.get(BASE + ic.src); const buf = await resp.body(); sizes[ic.src] = [resp.status(), buf.readUInt32BE(16) + 'x' + buf.readUInt32BE(20), ic.purpose]; }
  const sw = await p.evaluate(async () => { const regs = await navigator.serviceWorker.getRegistrations(); return regs.map(r => ({ scope: r.scope, active: !!r.active })); });
  const swr = await p.request.get(BASE + '/service-worker.js');
  rec('AC-65-static', mf.name && mf.short_name && mf.start_url && mf.display === 'standalone' && icons.some(i => i.sizes === '192x192') && icons.some(i => i.sizes === '512x512') && icons.some(i => i.purpose === 'maskable') && Object.values(sizes).every(s => s[0] === 200) && sw.length > 0 && swr.status() === 200, `manifest ${JSON.stringify({ name: mf.name, short_name: mf.short_name, start_url: mf.start_url, display: mf.display })}, icons ${JSON.stringify(sizes)}, SW registered ${JSON.stringify(sw)}, /service-worker.js ${swr.status()} ${swr.headers()['content-type']}`);
  await c.close(); }
// ---- AC-69 legal + cookies
{ const [c, p] = await mk(1280, 800); const res = {}; for (const path of ['/impressum', '/datenschutz']) { const resp = await p.goto(BASE + path); res[path] = [resp.status(), (await text(p)).slice(0, 160)]; }
  const footerOn = []; for (const path of ['/', '/anmelden', '/registrieren', '/rangliste', '/regeln', '/staerken', '/konto']) { await p.goto(BASE + path); footerOn.push([path, (await p.locator('footer a[href="/impressum"]').count()) > 0 && (await p.locator('footer a[href="/datenschutz"]').count()) > 0]); }
  await p.goto(BASE + '/'); await p.getByRole('button', { name: /Üben/i }).first().click(); await p.waitForURL(/uebung/); await playRound(p, { max: 2 });
  const names = (await c.cookies()).map(x => x.name); await p.goto(BASE + '/datenschutz'); const priv = await text(p); const ls = await p.evaluate(() => Object.keys(localStorage));
  const listed = names.every(n => priv.includes(n));
  rec('AC-69a', Object.values(res).every(r => r[0] === 200 && /Platzhalter|ersetz|Muster|Pflicht|Betreiber/i.test(r[1] + priv)), `legal pages: ${JSON.stringify(res)}`);
  rec('AC-69b', footerOn.filter(f => !f[1]).length <= 1, `footer links on: ${JSON.stringify(footerOn)}`);
  rec('AC-69c', listed && names.every(n => ['_lucke_session', 'lucke_token', 'lucke_pending_merge'].includes(n)), `cookies set after play: ${names}; all named on /datenschutz: ${listed}; localStorage keys: ${ls}`);
  await c.close(); }
// ---- AC-73 iOS
{ const UA = 'Mozilla/5.0 (iPhone; CPU iPhone OS 17_4 like Mac OS X) AppleWebKit/605.1.15 (KHTML, like Gecko) Version/17.4 Mobile/15E148 Safari/604.1';
  const [cgi, pg] = await mk(390, 844, { userAgent: UA, isMobile: true, hasTouch: true }); await pg.goto(BASE + '/'); await pg.getByRole('button', { name: /Üben/i }).first().click(); await pg.waitForURL(/uebung/); await playRound(pg, {}); await pg.getByRole('link', { name: /Fertig für heute/ }).click(); await wait(pg, 800);
  const guestHome = await text(pg); const iosVisibleGuest = /Zum Home-Bildschirm/.test(await pg.locator('body').innerText());
  await pg.goto(BASE + '/konto'); const guestAcc = await pg.locator('body').innerText(); 
  const [cri, pr] = await mk(390, 844, { userAgent: UA, isMobile: true, hasTouch: true, storageState: await cr.storageState() }); await pr.goto(BASE + '/'); await wait(pr, 800); const regHome = await pr.locator('body').innerText(); await pr.goto(BASE + '/konto'); await wait(pr, 800); const regAcc = await pr.locator('body').innerText();
  rec('AC-73', /Fortschritt speichern/.test(guestHome) && !iosVisibleGuest && !/Zum Home-Bildschirm/.test(guestAcc) && /Zum Home-Bildschirm/.test(regHome + regAcc), `iOS UA: guest home shows save-progress banner=${/Fortschritt speichern/.test(guestHome)}, guest sees iOS install hint=${iosVisibleGuest || /Zum Home-Bildschirm/.test(guestAcc)}; registered sees iOS hint (home or account)=${/Zum Home-Bildschirm/.test(regHome + regAcc)}`); await cgi.close(); await cri.close(); }
fs.writeFileSync(process.env.OUT || '/tmp/e2e_pages.json', JSON.stringify({ results, out }, null, 1));
await b.close();
