"""Imported first by every script here: makes them runnable from any working directory (repo root, Rails root)."""
import os, sys
HERE = os.path.dirname(os.path.abspath(__file__))
os.chdir(HERE)
for p in (HERE, os.path.join(HERE, "src")):
    if p not in sys.path: sys.path.insert(0, p)
