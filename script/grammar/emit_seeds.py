import _boot
import validate_seeds as v, yamlout as y, yaml, framing
out,errs,warns,_=v.run()
assert not errs
fm=framing.assign(out)
for o in out: o['frame']=fm[o['id']]
order=['id','sentence','gap','answers','chips','rc','primary','trigger','number_forced_by','cefr','domain','register','frame','lemmas','notes']
lines=["version: 1","sentences:"]
for o in out:
    rec={k:o[k] for k in order if k in o and o[k] not in (None,"")}
    lines.append(y.record(rec))
open('../../data/grammar/seed_sentences.yaml','w',encoding='utf-8').write("\n".join(lines)+"\n")
d=yaml.safe_load(open('../../data/grammar/seed_sentences.yaml',encoding='utf-8'))
assert len(d['sentences'])==len(out)
for a,b in zip(d['sentences'],out):
    assert a['answers']==b['answers'] and a['gap']==b['gap'] and a['sentence']==b['sentence'],a['id']
import seedlib as _sl
print("ok",len(out),"dropped (filler tail, no other number cue):",len(_sl.DROPPED))
