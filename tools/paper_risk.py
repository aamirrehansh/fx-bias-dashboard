#!/usr/bin/env python3
"""Paper tracker for the live risk-mood overlay (21-Dec-2026, Aamir chose "Paper tracker at 5%").

Risk mood = Nasdaq-100 move since the prior Friday close x each currency's 10-year sensitivity
(MT5 weekly 2016-22 fit: AUD +0.99, NZD +0.74, GBP +0.46, CAD +0.05, EUR -0.18, CHF -0.29, JPY -0.76, USD -1.0).
Currency risk score = loading x move / 2%, capped at +-1. At 5% weight that is up to +-5 strength points.
Review 21-Dec (reports/Factor_Driver_Review_21Dec2026.md): it explains same-week moves but showed no forward edge
over 2023-26, so it is only tracked here, not used in the live score or the EA. Compare after 4-6 weeks.

What it logs, no real trades:
  SNAPSHOT  once a day Mon-Thu after 22:00 UTC (NY close): Nasdaq move, the 8 risk scores and the 28 MT5 prices.
            The app scores each one against the rest of the week (does the risk tilt pick the pair direction?).
  ADD       a pair whose live score is under 25 but would reach 25+ with the overlay (paper entry that way).
  DROP      a pair whose live score is 25+ but would fall under 25 with the overlay (the result shows what the
            live-direction trade made, so a loss here means the overlay would have helped).
  Paper score = live score + 5 x (risk base - risk quote), minus the 5 points the week holds in Macro
  (Macro 35 -> 30) when the plan weights carry Macro above 30.
One event per pair per week; none in the last 3 hours before the weekly close (Fri 19:00 UTC).

Every public-live pass calls it:
  usage: paper_risk.py <public live.json> <public data dir> <weeks.js>
Writes <public data dir>/paper_risk.json (last 12 weeks kept). Nasdaq comes from Yahoo Finance (NQ=F futures,
which trade almost 24 h; ^NDX as fallback), fetched at most every 10 minutes.
"""
import datetime as dt
import json
import math
import os
import re
import sys
import urllib.request

LOAD = {"USD": -1.0, "EUR": -0.18, "GBP": 0.46, "JPY": -0.76, "CHF": -0.29, "CAD": 0.05, "AUD": 0.99, "NZD": 0.74}
SCALE = 0.02          # a 2% Nasdaq move = full score for a loading of 1
WEIGHT = 5.0          # strength points for a full +-1 (= 5% weight)
LINE = 25.0
KEEP_WEEKS = 12
FETCH_EVERY = 600     # seconds
SYMBOLS = ("NQ=F", "^NDX")
CCYS = list(LOAD)


def load(path):
    try:
        with open(path, encoding="utf-8") as f:
            return json.load(f)
    except (OSError, ValueError):
        return None


def parse(s):
    return dt.datetime.strptime(s, "%Y-%m-%dT%H:%M:%SZ").replace(tzinfo=dt.timezone.utc)


def iso(t):
    return t.strftime("%Y-%m-%dT%H:%M:%SZ")


def week_plan(path, week):
    with open(path, encoding="utf-8") as f:
        txt = f.read()
    m = re.search(r"window\.FXDATA\s*=\s*", txt)
    data = json.loads(txt[m.end():].rstrip().rstrip(";")) if m else {}
    for w in data.get("weeks", []):
        if w.get("id") == week:
            return w
    return None


def fetch_bars():
    """Hourly Nasdaq bars [(utc datetime, close)] for the last 10 days, or None."""
    for sym in SYMBOLS:
        url = "https://query1.finance.yahoo.com/v8/finance/chart/%s?range=10d&interval=1h" % urllib.request.quote(sym)
        try:
            req = urllib.request.Request(url, headers={"User-Agent": "Mozilla/5.0"})
            with urllib.request.urlopen(req, timeout=20) as r:
                res = json.load(r)["chart"]["result"][0]
            ts, cl = res["timestamp"], res["indicators"]["quote"][0]["close"]
            bars = [(dt.datetime.fromtimestamp(t, dt.timezone.utc), c) for t, c in zip(ts, cl) if c]
            if bars:
                return sym, bars
        except Exception as e:  # noqa: BLE001 - any network/format problem: try the next symbol
            print("nasdaq fetch failed", sym, e)
    return None, None


def plan_macro(plan):
    """Latest Macro factor per currency (newest snapshot of the week, else Sunday)."""
    m = {c["ccy"]: c.get("macro") or 0 for c in plan.get("currencies", [])}
    ups = sorted(plan.get("updates") or [], key=lambda u: u.get("at", ""))
    if ups:
        m.update({c["ccy"]: c.get("macro") or 0 for c in ups[-1].get("currencies", [])})
    return m


def step(live, plan, out, now_utc, bars_fn=fetch_bars):
    week, at = live.get("week"), live.get("at")
    prices = live.get("prices") or {}
    if not week or not at or not isinstance(prices, dict):
        return False
    t = parse(at)
    monday = dt.datetime.fromisoformat(week).replace(tzinfo=dt.timezone.utc)
    if t < monday - dt.timedelta(hours=3) or t > monday + dt.timedelta(days=5):
        return False
    W = out["weeks"].setdefault(week, {"snaps": [], "events": []})
    changed = False
    # Nasdaq: refresh at most every FETCH_EVERY seconds
    last_f = out.get("fetchedAt")
    if not last_f or (now_utc - parse(last_f)).total_seconds() >= FETCH_EVERY:
        sym, bars = bars_fn()
        out["fetchedAt"] = iso(now_utc)
        changed = True
        if bars:
            if not W.get("base"):
                pre = [b for b in bars if b[0] < monday - dt.timedelta(hours=2)]  # last bar before the FX week opens
                if pre:
                    W["base"] = {"sym": sym, "at": iso(pre[-1][0]), "px": pre[-1][1]}
            if W.get("base") and W["base"]["sym"] == sym:
                W["ndx"] = {"at": iso(bars[-1][0]), "px": bars[-1][1]}
    if not W.get("base") or not W.get("ndx"):
        return changed
    move = math.log(W["ndx"]["px"] / W["base"]["px"])
    risk = {c: round(max(-1.0, min(1.0, LOAD[c] * move / SCALE)), 4) for c in CCYS}
    W["now"] = {"at": W["ndx"]["at"], "move": round(move * 100, 3), "risk": risk}
    # daily snapshot after the NY close, Mon-Thu (day index 0-3)
    d = (t - monday).days
    if 0 <= d <= 3 and t.hour >= 22 and not any(s["day"] == d for s in W["snaps"]):
        W["snaps"].append({"day": d, "at": at, "move": round(move * 100, 3), "risk": risk, "prices": dict(prices)})
        changed = True
    # ADD / DROP events against the live score
    cutoff = monday + dt.timedelta(days=4, hours=19)
    mac = plan_macro(plan) if plan and plan.get("id") == week else {}
    wm = ((plan or {}).get("weights") or {}).get("macro") or 0.30
    extra = max(0.0, wm - 0.30) * 100          # Macro points that belong to the overlay slot
    seen = {e["pair"] for e in W["events"]}
    for lp in live.get("pairs") or []:
        pr, sc = lp.get("pair"), lp.get("score")
        px = prices.get(pr)
        if not pr or not isinstance(sc, (int, float)) or not px or pr in seen or t > cutoff:
            continue
        b, q = pr[:3], pr[3:]
        paper = sc + WEIGHT * (risk[b] - risk[q]) - extra * (mac.get(b, 0) - mac.get(q, 0))
        if abs(sc) < LINE <= abs(paper):
            kind, side = "ADD", ("BUY" if paper > 0 else "SELL")
        elif abs(sc) >= LINE > abs(paper):
            kind, side = "DROP", ("BUY" if sc > 0 else "SELL")
        else:
            continue
        W["events"].append({"kind": kind, "pair": pr, "side": side, "at": at, "entry": px, "score": round(sc, 1),
                            "paper": round(paper, 1), "move": round(move * 100, 2), "last": px, "lastAt": at})
        seen.add(pr)
        changed = True
    for e in W["events"]:
        p = prices.get(e["pair"])
        if p and at > e["lastAt"]:
            e["last"], e["lastAt"] = p, at
            changed = True
    if at > W.get("lastAt", ""):
        W["last"], W["lastAt"] = dict(prices), at
        changed = True
    return changed


def main(live_path, pub, weeks_path):
    live = load(live_path)
    if not live:
        return
    path = os.path.join(pub, "paper_risk.json")
    out = load(path) or {}
    out.setdefault("weeks", {})
    out.update({"load": LOAD, "scale": SCALE * 100, "weight": WEIGHT, "line": LINE})
    plan = week_plan(weeks_path, live.get("week"))
    if step(live, plan, out, dt.datetime.now(dt.timezone.utc)) or not os.path.exists(path):
        for k in sorted(out["weeks"])[:-KEEP_WEEKS]:
            del out["weeks"][k]
        out["at"] = live.get("at")
        with open(path, "w", encoding="utf-8") as f:
            json.dump(out, f, separators=(",", ":"))


if __name__ == "__main__":
    main(*sys.argv[1:4])
