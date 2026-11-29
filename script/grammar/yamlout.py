import _boot
import re, json
_SAFE = re.compile(r"^[A-Za-zÄÖÜäöüß][A-Za-zÄÖÜäöüß0-9_./ -]*$")
_RESERVED = {"y","n","yes","no","on","off","true","false","null","~"}
def sc(v):
    if v is None: return "null"
    if v is True: return "true"
    if v is False: return "false"
    if isinstance(v, int): return str(v)
    if isinstance(v, float): return repr(v)
    s = str(v)
    if s.lower() in _RESERVED or not _SAFE.match(s) or s.endswith(" ") or ": " in s or " #" in s or s.startswith("-"):
        return json.dumps(s, ensure_ascii=False)
    return s
def flow(v):
    if isinstance(v, dict):
        return "{" + ", ".join(f"{sc(k)}: {flow(x)}" for k, x in v.items()) + "}"
    if isinstance(v, (list, tuple)):
        return "[" + ", ".join(flow(x) for x in v) + "]"
    return sc(v)
def record(rec, indent=2, first="- "):
    """block mapping record, scalar/flow values on one line each"""
    pad = " " * indent
    lines = []
    for i, (k, v) in enumerate(rec.items()):
        pre = pad + (first if i == 0 else "  ")
        lines.append(f"{pre}{k}: {flow(v)}")
    return "\n".join(lines)
