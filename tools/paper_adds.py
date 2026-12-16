#!/usr/bin/env python3
"""Paper tracker for mid-week adds and swaps (17-Dec-2026, Aamir chose "Paper-track adds and swaps").

The EA keeps the Sunday pairs and direction; the live score only brakes. This logs, with no real trade, what an
add/swap rule would have done, so after 4-6 weeks we can compare it with the Sunday plan:

  ADD   a pair NOT on the Sunday shortlist whose Sunday score was under 25 (or the other way) and whose live score
        now reaches 25 or more -> paper entry in the live direction at the current MT5 bid.
  FLIP  a shortlisted (TRADE/WATCH/RESERVE) pair whose live score is 25 or more AGAINST its Sunday bias
        -> paper entry in the new direction (the swap).

One event per pair per week (the first time it qualifies); it is held to the weekly close (rest-of-week, the same
measure as the 16-Dec backtest). No new events in the last 3 hours before the weekly close (Fri 19:00 UTC).
Each pass also stores the latest price for the week's events, so after Friday it holds the close.

Every public-live pass calls it with the public live.json:
  usage: paper_adds.py <public live.json> <public data dir> <weeks.js> [seed.json]
Writes <public data dir>/paper_adds.json  {"line": 25, "weeks": {"<Monday>": [event, ...]}}  (last 12 weeks kept)
"""
import datetime as dt
import json
import os
import re
import sys

LINE = 25.0
KEEP_WEEKS = 12
SHORT = ("TRADE", "WATCH", "RESERVE")


def load(path):
    try:
        with open(path, encoding="utf-8") as f:
            return json.load(f)
    except (OSError, ValueError):
        return None


def week_plan(path, week):
    with open(path, encoding="utf-8") as f:
        txt = f.read()
    m = re.search(r"window\.FXDATA\s*=\s*", txt)
    data = json.loads(txt[m.end():].rstrip().rstrip(";")) if m else {}
    for w in data.get("weeks", []):
        if w.get("id") == week:
            return w
    return None


def parse(s):
    return dt.datetime.strptime(s, "%Y-%m-%dT%H:%M:%SZ").replace(tzinfo=dt.timezone.utc)


def step(live, plan, out):
    """Apply one live.json snapshot to the tracker dict (also used to backfill from the live branch history)."""
    week, at = live.get("week"), live.get("at")
    prices = live.get("prices") or {}
    if not week or not at or not plan or plan.get("id") != week or not isinstance(prices, dict):
        return False
    t = parse(at)
    monday = dt.datetime.fromisoformat(week).replace(tzinfo=dt.timezone.utc)
    cutoff = monday + dt.timedelta(days=4, hours=19)         # Fri 19:00 UTC = 3 h before the weekly close
    if t < monday - dt.timedelta(hours=3) or t > monday + dt.timedelta(days=5):
        return False
    evs = out["weeks"].setdefault(week, [])
    seen = {e["pair"] for e in evs}
    sun = {p["pair"]: p for p in plan.get("pairs", [])}
    changed = False
    for lp in live.get("pairs") or []:
        pr, sc = lp.get("pair"), lp.get("score")
        p0, px = sun.get(pr), prices.get(pr)
        if not p0 or not isinstance(sc, (int, float)) or not px:
            continue
        if pr in seen or t > cutoff or abs(sc) < LINE:
            continue
        s0, b0, tier = p0.get("score") or 0, p0.get("bias"), p0.get("tier") or "NO"
        side = "BUY" if sc > 0 else "SELL"
        if tier in SHORT:
            if side == b0:
                continue
            kind = "FLIP"
        else:
            if abs(s0) >= LINE and (s0 > 0) == (sc > 0):
                continue          # already 25+ this way on Sunday: left out for gate/caps, not a mid-week add
            kind = "ADD"
        evs.append({"kind": kind, "pair": pr, "side": side, "at": at, "entry": px, "score": round(sc, 1),
                    "sunScore": round(s0, 1), "sunBias": b0, "tier": tier, "last": px, "lastAt": at})
        seen.add(pr)
        changed = True
    for e in evs:                                              # carry the latest price to the weekly close
        px = prices.get(e["pair"])
        if px and at > e["lastAt"]:
            e["last"], e["lastAt"] = px, at
            changed = True
    return changed


def main(live_path, pub, weeks_path, seed_path=None):
    live = load(live_path)
    if not live:
        return
    path = os.path.join(pub, "paper_adds.json")
    out = load(path) or (load(seed_path) if seed_path else None) or {}   # seed = this week rebuilt from the live branch history
    out.setdefault("weeks", {})
    out["line"] = LINE
    plan = week_plan(weeks_path, live.get("week"))
    if step(live, plan, out) or not os.path.exists(path):
        for k in sorted(out["weeks"])[:-KEEP_WEEKS]:
            del out["weeks"][k]
        out["at"] = live.get("at")
        with open(path, "w", encoding="utf-8") as f:
            json.dump(out, f, separators=(",", ":"))


if __name__ == "__main__":
    main(*sys.argv[1:5])
