import { createRequire } from 'node:module'; const require = createRequire(process.env.PW_DIR + '/'); const { request } = require('playwright-core');
const B = process.env.BASE;
async function mkuser(name) { const c = await request.newContext({ baseURL: B }); const h = await (await c.get('/')).text(); const t = h.match(/csrf-token" content="([^"]+)/)[1]; await c.post('/runden', { form: { authenticity_token: t }, maxRedirects: 0 }); c._t = t; c.api = (m, u, d) => c[m](u, { data: d, headers: { 'X-CSRF-Token': t } }); await c.api('patch', '/api/v1/me', { display_name: name }); return c; }
const owner = await mkuser('Own' + Date.now().toString(36).slice(-5)); const mem = await mkuser('Mem' + Date.now().toString(36).slice(-5));
const g = await (await owner.api('post', '/api/v1/groups', { name: 'DbgGroup' })).json(); console.log(JSON.stringify(g));
const code = g.group.invite_code;
for (const c of [code, code.replace('-', ''), code.toLowerCase()]) { const r = await mem.api('post', '/api/v1/groups/join', { code: c }); console.log('join', c, r.status(), (await r.text()).slice(0, 100)); if (r.status() < 300) break; }
// NUL byte
const cur = await (await mem.get('/api/v1/sessions/current')).json(); const it = cur.item.id;
const r2 = await mem.api('post', `/api/v1/items/${it}/answer`, { answer: 'a\u0000b', client_attempt_id: 'qa-nul-0001' }); console.log('nul', r2.status(), (await r2.text()).slice(0, 200));
// HTML idor: other user's item
const o2 = await mkuser('Idr' + Date.now().toString(36).slice(-5)); const cur2 = await (await o2.get('/api/v1/sessions/current')).json();
const r3 = await mem.post(`/runden/${cur2.session.id}/antworten`, { form: { authenticity_token: mem._t, item: cur2.item.id, answer: 'x', client_attempt_id: 'qa-idor-html-0001' }, maxRedirects: 0 }); console.log('html answer other session', r3.status(), r3.headers()['location']);
const r4 = await mem.post(`/runden/${(await (await mem.get('/api/v1/sessions/current')).json()).session.id}/antworten`, { form: { authenticity_token: mem._t, item: cur2.item.id, answer: 'x', client_attempt_id: 'qa-idor-html-0002' }, maxRedirects: 0 }); console.log('html answer own session + other item', r4.status(), r4.headers()['location']);
