#!/usr/bin/env python3
"""Key-news banner data (10-Dec-2026, Aamir): how much each High-impact release of the week moved the market.

Every public-live pass calls this with the public live.json. It keeps a small price log (all 28 pairs, one row per
live.json update, about every 10 min) in <pub>/price_log.json and writes <pub>/news_impact.json, which the dashboard's
news banner reads:

  usualHour   median, over the logged week, of the average absolute 1-hour % move across all 28 pairs
  events[]    one per High-impact release time + currency of the week (CPI and Core CPI at the same minute share one):
              ccy, utc, events (names), base (price time just before release), after (price time ~1 h later),
              done (the 1 h window is complete), ccyMove (average % move of the currency against the other 7, + = stronger),
              market (average absolute % move of all 28 pairs in the same hour), pairs {pair: % move for the currency},
              top [pair, pips] the currency's biggest pair move in pips, since (currency % move from base to the latest price)

Release times come from data/weeks.js (PKT clock, UTC+5). Prices are MT5 broker bids from the EA's live.json.
An optional seed file (price log rows rebuilt from the live branch history) fills the log before this script first ran.

usage: news_impact.py <public live.json> <public data dir> <weeks.js> [seed.json]
"""
import datetime as dt
import json
import os
import re
import statistics
import sys

KEEP_DAYS = 9
BASE_MAX_MIN = 40      # the last price before release must be at most this old
WINDOW_MIN = 60        # reaction window


def load(path):
    try:
        with open(path, encoding="utf-8") as f:
            return json.load(f)
    except (OSError, ValueError):
        return None


def ts(s):
    return dt.datetime.strptime(s, "%Y-%m-%dT%H:%M:%SZ").replace(tzinfo=dt.timezone.utc).timestamp()


def iso(t):
    return dt.datetime.fromtimestamp(t, dt.timezone.utc).strftime("%Y-%m-%dT%H:%M:%SZ")


def weeks_news(path, week):
    with open(path, encoding="utf-8") as f:
        txt = f.read()
    m = re.search(r"window\.FXDATA\s*=\s*", txt)
    data = json.loads(txt[m.end():].rstrip().rstrip(";")) if m else {}
    for w in data.get("weeks", []):
        if w.get("id") == week:
            return w.get("news") or []
    return []


def rel_utc(n):
    m = re.match(r"^(\d{1,2}):(\d{2})$", str(n.get("time") or "").strip())
    if not m:
        return None
    t = dt.datetime.strptime(f"{n['date']} {int(m.group(1)):02d}:{m.group(2)}", "%Y-%m-%d %H:%M").replace(tzinfo=dt.timezone.utc)
    return t.timestamp() - 5 * 3600     # weeks.js times are PKT


def pct(a, b):
    return (b / a - 1) * 100 if a and b else None


def ccy_moves(ccy, p0, p1):
    """% move of each pair that holds ccy, signed so + = ccy stronger."""
    out = {}
    for pr, a in p0.items():
        b = p1.get(pr)
        if ccy not in (pr[:3], pr[3:]) or not a or not b:
            continue
        v = pct(a, b)
        out[pr] = round(v if pr[:3] == ccy else -v, 3)
    return out


def market_move(p0, p1):
    v = [abs(pct(a, p1[k])) for k, a in p0.items() if k in p1 and a and p1[k]]
    return sum(v) / len(v) if v else None


def at_or_before(log, t):
    best = None
    for r in log:
        if r["t"] <= t:
            best = r
        else:
            break
    return best


def first_after(log, t):
    for r in log:
        if r["t"] >= t:
            return r
    return None


def main(live_path, pub, weeks_path, seed_path=None):
    live = load(live_path) or {}
    log_path = os.path.join(pub, "price_log.json")
    log = (load(log_path) or {}).get("rows") or []
    if seed_path:
        seed = (load(seed_path) or {}).get("rows") or []
        have = {r["t"] for r in log}
        log += [r for r in seed if r["t"] not in have]
    if live.get("at") and isinstance(live.get("prices"), dict) and live["prices"]:
        t = ts(live["at"])
        if not any(r["t"] == t for r in log):
            log.append({"t": t, "p": {k: v for k, v in live["prices"].items() if isinstance(v, (int, float)) and v > 0}})
    log.sort(key=lambda r: r["t"])
    if log:
        cut = log[-1]["t"] - KEEP_DAYS * 86400
        log = [r for r in log if r["t"] >= cut]
    with open(log_path, "w", encoding="utf-8") as f:
        json.dump({"rows": log}, f, separators=(",", ":"))

    week = live.get("week")
    if not week or not log:
        return
    # usual hour: average |1 h move| across all pairs, median over the log (weekend gaps skipped)
    hours = []
    for i, r in enumerate(log):
        nxt = first_after(log[i + 1:], r["t"] + WINDOW_MIN * 60)
        if nxt and nxt["t"] - r["t"] <= (WINDOW_MIN + 20) * 60:
            m = market_move(r["p"], nxt["p"])
            if m is not None:
                hours.append(m)
    usual = statistics.median(hours) if hours else None

    groups = {}
    for n in weeks_news(weeks_path, week):
        if n.get("impact") != "High":
            continue
        t = rel_utc(n)
        if t is None:
            continue
        groups.setdefault((t, n["ccy"]), []).append(n["event"])
    now_t = log[-1]["t"]
    events = []
    for (t, ccy), names in sorted(groups.items()):
        e = {"ccy": ccy, "utc": iso(t), "events": names}
        if now_t >= t:
            b = at_or_before(log, t)
            if b and t - b["t"] <= BASE_MAX_MIN * 60:
                a = first_after(log, t + WINDOW_MIN * 60)
                done = a is not None
                if not a:
                    a = log[-1]
                if a["t"] > b["t"]:
                    pm = ccy_moves(ccy, b["p"], a["p"])
                    if pm:
                        top = max(pm, key=lambda k: abs(pm[k]))
                        pip = 0.01 if top.endswith("JPY") else 0.0001
                        raw = a["p"][top] - b["p"][top]
                        sm = ccy_moves(ccy, b["p"], log[-1]["p"])
                        mk = market_move(b["p"], a["p"])
                        e.update({"base": iso(b["t"]), "after": iso(a["t"]), "done": done,
                                  "ccyMove": round(sum(pm.values()) / len(pm), 3), "market": round(mk, 3) if mk is not None else None,
                                  "pairs": pm, "top": [top, round(raw / pip, 1)],
                                  "since": round(sum(sm.values()) / len(sm), 3) if sm else None, "sinceAt": iso(log[-1]["t"])})
        events.append(e)
    out = {"week": week, "at": iso(now_t), "usualHour": round(usual, 3) if usual is not None else None, "windowMin": WINDOW_MIN, "events": events}
    with open(os.path.join(pub, "news_impact.json"), "w", encoding="utf-8") as f:
        json.dump(out, f, separators=(",", ":"))


if __name__ == "__main__":
    if len(sys.argv) < 4:
        sys.exit(__doc__)
    main(*sys.argv[1:5])
