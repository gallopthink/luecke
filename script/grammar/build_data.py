import _boot
"""Regenerates the generated data files in dependency order and validates everything:
number_cues.yaml -> frames.yaml -> seed_sentences.yaml (needs frames for the `frame` field) -> number_test_cases.yaml -> rule cards -> validate_all.
Usage: python3 script/grammar/build_data.py   (any working directory). Does not regenerate lexicon.yaml/taxonomy.yaml (python3 build_lexicon.py / gen_taxonomy.py)."""
import subprocess, sys, os
HERE = os.path.dirname(os.path.abspath(__file__))
for script in ("build_regional.py", "gen_number_cues.py", "gen_plural_cues.py", "build_frames.py", "emit_seeds.py", "verb_seeds.py", "order_seeds.py", "gen_number_tests.py", "build_rulecards.py", "validate_all.py"):
    r = subprocess.run([sys.executable, os.path.join(HERE, script)], capture_output=True, text=True)
    print(f"-- {script}: exit {r.returncode}")
    if script == "validate_all.py" or r.returncode != 0: print(r.stdout[-3000:], r.stderr[-1500:])
    if r.returncode != 0: sys.exit(r.returncode)
