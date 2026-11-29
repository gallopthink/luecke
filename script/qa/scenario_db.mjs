// Builds a scratch copy of the dev DB with crafted exercises (clones of seed 223) so that a browser run can hit the exact
// sentences used in the acceptance criteria. Only touches the scratch DB, never application code.
import { DatabaseSync } from 'node:sqlite';
import { copyFileSync } from 'node:fs';
import crypto from 'node:crypto';

const T = (role, lemma, form, stem, facets = []) => ({ role, lemma, form, stem_len_fold: stem, facets });
export const CRAFTED = {
  X_GEBE: { before: 'Ich gebe', after: 'ein Buch.', chips: ['der', 'klein', 'Mann'], answers: ['dem kleinen Mann'],
    ti: [T('det', 'der', 'dem', 2, [{ word_class: 'art', det_type: 'def', case: 'dat', gn: 'm' }]), T('adj', 'klein', 'kleinen', 5, [{ word_class: 'adj', decl: 'weak', case: 'dat', gn: 'm' }]), T('noun', 'Mann', 'Mann', 4)] },
  X_FREUNDIN: { before: 'Ich besuche', after: '.', chips: ['Freundin', 'mein'], answers: ['meine Freundin'],
    ti: [T('det', 'mein', 'meine', 4, [{ word_class: 'art', det_type: 'poss', case: 'akk', gn: 'f' }]), T('noun', 'Freundin', 'Freundin', 8)] },
  X_MAEUSE: { before: 'Die Kinder helfen', after: '.', chips: ['schön', 'Maus'], answers: ['schönen Mäusen'],
    ti: [T('adj', 'schön', 'schönen', 6, [{ word_class: 'adj', decl: 'strong', case: 'dat', gn: 'pl' }]), T('noun', 'Maus', 'Mäusen', 5)] },
  X_STRASSE: { before: 'Wir gehen durch', after: '.', chips: ['der', 'groß', 'Straße'], answers: ['die großen Straßen'],
    ti: [T('det', 'der', 'die', 1, [{ word_class: 'art', det_type: 'def', case: 'akk', gn: 'pl' }]), T('adj', 'groß', 'großen', 5, [{ word_class: 'adj', decl: 'weak', case: 'akk', gn: 'pl' }]), T('noun', 'Straße', 'Straßen', 6)] },
  X_GENITIV: { before: 'Das Auto', after: 'ist alt.', chips: ['der', 'Mann'], answers: ['des Mannes', 'des Manns'],
    ti: [T('det', 'der', 'des', 1, [{ word_class: 'art', det_type: 'def', case: 'gen', gn: 'm' }]), T('noun', 'Mann', 'Mannes', 4)] },
  X_DATIV_HUND: { before: 'Der Junge folgt', after: '.', chips: ['der', 'Hund'], answers: ['dem Hund', 'dem Hunde'],
    ti: [T('det', 'der', 'dem', 2, [{ word_class: 'art', det_type: 'def', case: 'dat', gn: 'm' }]), T('noun', 'Hund', 'Hund', 4)] },
};

export function build(src, dst) {
  copyFileSync(src, dst);
  const d = new DatabaseSync(dst);
  d.exec('PRAGMA journal_mode=WAL');
  const base = d.prepare("select * from exercises where public_id='ex_V47VWX87P50VC4RE'").get() || d.prepare("select * from exercises where status='active' and cefr='A1' order by id limit 1").get();
  const erc = d.prepare('select * from exercise_rule_contexts where exercise_id=?').all(base.id);
  const cols = Object.keys(base).filter(c => c !== 'id');
  let n = 0;
  for (const [k, c] of Object.entries(CRAFTED)) {
    const row = { ...base };
    delete row.id;
    row.public_id = 'ex_QA' + k.slice(2).padEnd(13, 'X').slice(0, 13);
    row.source_ref = 'qa.' + k; row.status = 'retired'; row.cefr = 'A1'; row.tier = 1;
    row.sentence_before = c.before; row.sentence_after = c.after; row.chips = JSON.stringify(c.chips);
    row.answers = JSON.stringify(c.answers); row.token_info = JSON.stringify(c.ti); row.head_lemma = c.ti.at(-1).lemma;
    row.normalized_digest = crypto.createHash('sha256').update(k).digest('hex');
    row.frame_id = 'qa.' + k;
    d.prepare(`insert into exercises (${cols.join(',')}) values (${cols.map(() => '?').join(',')})`).run(...cols.map(x => row[x]));
    const id = d.prepare('select id from exercises where public_id=?').get(row.public_id).id;
    for (const e of erc) d.prepare('insert into exercise_rule_contexts (exercise_id, rule_context_id, role, slots, created_at, updated_at) values (?,?,?,?,?,?)').run(id, e.rule_context_id, e.role, e.slots, e.created_at, e.updated_at);
    n++;
  }
  d.close();
  return n;
}
export function only(dst, key) {
  const d = new DatabaseSync(dst);
  d.exec('PRAGMA busy_timeout=5000');
  d.exec("update exercises set status='retired' where status='active'");
  d.prepare("update exercises set status='active', activated_at=datetime('now') where source_ref=?").run('qa.' + key);
  d.close();
}
if (process.argv[1].endsWith('scenario_db.mjs') && process.argv[2]) console.log('crafted', build(process.argv[2], process.argv[3]));
