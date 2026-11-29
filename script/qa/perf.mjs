// AC-24 latency: next item + answer through the API with a bearer guest; reports client-side ms and server X-Runtime. BASE=http://127.0.0.1:3103 N=200
import { DatabaseSync } from 'node:sqlite';
const BASE = process.env.BASE || 'http://127.0.0.1:3103'; const N = +(process.env.N || 200);
const call = async (m, p, body, tok) => { const t0 = performance.now(); const r = await fetch(BASE + p, { method: m, headers: { 'content-type': 'application/json', ...(tok ? { authorization: 'Bearer ' + tok } : {}) }, body: body ? JSON.stringify(body) : undefined }); const j = await r.json().catch(() => ({})); return { s: r.status, ms: performance.now() - t0, rt: +r.headers.get('x-runtime') * 1000, j }; };
const pct = (a, p) => a.slice().sort((x, y) => x - y)[Math.min(a.length - 1, Math.floor(a.length * p))].toFixed(1);
const g = await call('POST', '/api/v1/auth/guest', {}); const tok = g.j.token; const db = new DatabaseSync(process.env.QA_DB, { readOnly: true });
const next = [], ans = [], nextRt = [], ansRt = []; let done = 0, status = {};
let s = await call('POST', '/api/v1/sessions', {}, tok); if (!s.j.session) { console.log('sessions failed', s.s, JSON.stringify(s.j).slice(0,300), 'guest', g.s, JSON.stringify(g.j).slice(0,200)); process.exit(1); } let sid = s.j.session.id; let item = s.j.item; next.push(s.ms); nextRt.push(s.rt);
while (done < N) {
  const ex = db.prepare('select e.answers from session_items si join exercises e on e.id=si.exercise_id where si.public_id=?').get(item.id); const answer = JSON.parse(ex.answers)[0];
  const a = await call('POST', `/api/v1/items/${item.id}/answer`, { answer: done % 4 === 3 ? answer + 'x' : answer, client_attempt_id: `perf-${Date.now()}-${done}` }, tok); ans.push(a.ms); ansRt.push(a.rt); status[a.s] = (status[a.s] || 0) + 1; done++;
  const n = await call('POST', `/api/v1/sessions/${sid}/next_item`, {}, tok);
  if (n.s === 200 && n.j.item) { item = n.j.item; next.push(n.ms); nextRt.push(n.rt); }
  else { const ns = await call('POST', '/api/v1/sessions', {}, tok); if (!ns.j.session) { console.log('cannot start', ns.s, JSON.stringify(ns.j).slice(0, 200)); break; } sid = ns.j.session.id; item = ns.j.item; next.push(ns.ms); nextRt.push(ns.rt); }
}
console.log(JSON.stringify({ answers: ans.length, statuses: status, answer_ms: { p50: pct(ans, .5), p95: pct(ans, .95), max: Math.max(...ans).toFixed(1) }, answer_server_ms: { p50: pct(ansRt, .5), p95: pct(ansRt, .95) }, next_item_ms: { n: next.length, p50: pct(next, .5), p95: pct(next, .95), max: Math.max(...next).toFixed(1) }, next_server_ms: { p50: pct(nextRt, .5), p95: pct(nextRt, .95) } }));
