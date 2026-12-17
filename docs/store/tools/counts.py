import os, sys
sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import store_copy as c
long = "\n\n".join(((h + "\n") if h else "") + "\n".join(ls) for h, ls in c.LONG)
rows = [("name", c.NAME, 30), ("subtitle", c.SUB, 30), ("short", c.SHORT, 80), ("long", long, 4000)]
bad = False
for n, t, lim in rows:
    ok = len(t) <= lim; bad |= not ok
    print(f"{n:9} {len(t):4} / {lim:4}  {'OK' if ok else 'TOO LONG'}")
for f, r, cap, _ in c.SHOTS:
    print(f"caption   {len(cap):4}         {r}: {cap}")
sys.exit(bad)
