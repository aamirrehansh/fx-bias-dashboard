"""Rate-day carry (Aamir 16-Dec-2026, chose "Add at +-15 points").

A central-bank rate decision whose release-day move is big keeps working for weeks. For each decision:
move = the currency's average move against the other 7 from the release hour to 26 hours after it.
|move| >= 0.5% -> carry sign = sign(move), held for 4 weeks. Per currency: sum of live signs, capped at +-1.
Model: strength += CARRY_PTS x carry (15 pts = factor x 0.15 weight).
Backtest (backtests/live-score/results.md): next-week picks 50% -> 55% right.

Ledger data/rate_carry.json keeps every decision with its measured move, so the Sunday build doesn't
need old prices. Moves are measured from the live branch price log (data/price_log.json, ~9 days kept)
or from MT5 H1 CSVs (<dir>/<PAIR>_H1.csv, server time = UTC+2, +3 in US summer time).

Usage:
  python3 tools/rate_carry.py add <utc YYYY-MM-DDTHH:MM> <CCY> "<event>"     # register a decision
  python3 tools/rate_carry.py measure [--pricelog FILE] [--h1 DIR]          # fill moves that can be measured
  python3 tools/rate_carry.py carry <monday YYYY-MM-DD>                     # carry per currency for that week
"""
import datetime as dt
import glob
import json
import math
import os
import sys

ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
LEDGER = os.path.join(ROOT, "data", "rate_carry.json")
CCYS = ["USD", "EUR", "GBP", "JPY", "CHF", "CAD", "AUD", "NZD"]
THRESH = 0.5      # % move vs the other 7 needed to count
HOLD_DAYS = 28    # 4 weeks
CARRY_PTS = 15.0  # strength points for a full +-1 carry (= 0.15 weight)
WINDOW_H = 26     # move measured from the release hour to this many hours later (backtest: release bar open -> 26h)


def load():
    if os.path.exists(LEDGER):
        return json.load(open(LEDGER))
    return {"rule": "move >= %.1f%% over %dh after the decision, held %d days, +-%g pts" % (THRESH, WINDOW_H, HOLD_DAYS, CARRY_PTS), "decisions": []}


def save(L):
    L["decisions"].sort(key=lambda d: d["utc"])
    with open(LEDGER, "w") as f:
        json.dump(L, f, indent=1)
        f.write("\n")


def utc(s):
    return dt.datetime.fromisoformat(s.replace("Z", "")).replace(tzinfo=dt.timezone.utc)


def ccy_index(prices):
    """{pair: price} -> {ccy: log index x100}, each currency's average log level against the other 7."""
    out = {c: 0.0 for c in CCYS}
    n = {c: 0 for c in CCYS}
    for p, v in prices.items():
        b, q = p[:3], p[3:6]
        if b in out and q in out and v and v > 0:
            x = 100 * math.log(v)
            out[b] += x
            out[q] -= x
            n[b] += 1
            n[q] += 1
    return {c: out[c] / 7 for c in CCYS} if all(n[c] == 7 for c in CCYS) else None


def series_from_pricelog(path):
    rows = json.load(open(path))["rows"]
    return [(dt.datetime.fromtimestamp(r["t"], dt.timezone.utc), r["p"]) for r in rows]


def series_from_h1(d):
    data = {}
    for f in glob.glob(os.path.join(d, "*_H1.csv")):
        pair = os.path.basename(f)[:6]
        for ln in open(f).read().splitlines()[1:]:
            x = ln.split(",")
            t = dt.datetime.strptime(x[0], "%Y.%m.%d %H:%M")
            data.setdefault(t, {})[pair] = float(x[4])
    out = []
    for t in sorted(data):
        # server bar open time -> UTC time of the bar close
        ny_dst = _us_dst(t.date())
        tu = (t - dt.timedelta(hours=3 if ny_dst else 2) + dt.timedelta(hours=1)).replace(tzinfo=dt.timezone.utc)
        out.append((tu, data[t]))
    return out


def _us_dst(d):
    y = d.year
    mar = dt.date(y, 3, 8) + dt.timedelta(days=(6 - dt.date(y, 3, 8).weekday()) % 7)
    nov = dt.date(y, 11, 1) + dt.timedelta(days=(6 - dt.date(y, 11, 1).weekday()) % 7)
    return mar <= d < nov


def at_or_before(series, t):
    best = None
    for tt, p in series:
        if tt <= t:
            best = (tt, p)
        else:
            break
    return best


def measure(L, series, now=None):
    now = now or dt.datetime.now(dt.timezone.utc)
    if not series:
        return 0
    first, last = series[0][0], series[-1][0]
    done = 0
    for d in L["decisions"]:
        if d.get("move") is not None:
            continue
        t0 = utc(d["utc"])
        t1 = t0 + dt.timedelta(hours=WINDOW_H)
        if t0 - dt.timedelta(hours=2) < first or t1 > last:
            continue
        a, b = at_or_before(series, t0), at_or_before(series, t1)
        if not a or not b or (t0 - a[0]).total_seconds() > 2 * 3600:
            continue
        ia, ib = ccy_index(a[1]), ccy_index(b[1])
        if not ia or not ib:
            continue
        d["move"] = round(ib[d["ccy"]] - ia[d["ccy"]], 3)
        d["measuredAt"] = now.replace(microsecond=0).isoformat().replace("+00:00", "Z")
        done += 1
    return done


RATE_WORDS = ("interest rate decision", "cash rate", "overnight rate", "official bank rate", "policy rate",
              "federal funds rate", "main refinancing rate")


def register_from_news(L, news):
    """Add the plan week's High rate decisions (plan times are PKT = UTC+5) so next Sunday can measure them."""
    n = 0
    for e in news or []:
        ev = str(e.get("event") or "")
        if str(e.get("impact")) != "High" or not any(w in ev.lower() for w in RATE_WORDS) or e.get("ccy") not in CCYS:
            continue
        hm = str(e.get("time") or "")
        if len(hm.split(":")) != 2:
            continue
        t = dt.datetime.fromisoformat(e["date"] + "T" + hm.zfill(5)) - dt.timedelta(hours=5)
        u = t.strftime("%Y-%m-%dT%H:%MZ")
        if not any(d["ccy"] == e["ccy"] and abs((utc(d["utc"]) - utc(u)).total_seconds()) < 12 * 3600 for d in L["decisions"]):
            L["decisions"].append({"utc": u, "ccy": e["ccy"], "event": ev, "move": None})
            n += 1
    return n


def carry(L, monday):
    """Carry per currency for the week starting `monday` (decisions measured by the Friday close before it)."""
    fri = dt.datetime.combine(dt.date.fromisoformat(monday) - dt.timedelta(days=3), dt.time(22, 0), dt.timezone.utc)
    tot = {c: 0 for c in CCYS}
    used = []
    for d in L["decisions"]:
        t0 = utc(d["utc"])
        age = (fri - t0).total_seconds() / 86400
        if d.get("move") is None or not (1 <= age <= HOLD_DAYS) or abs(d["move"]) < THRESH:
            continue
        s = 1 if d["move"] > 0 else -1
        tot[d["ccy"]] += s
        used.append(dict(d, sign=s))
    fac = {c: max(-1, min(1, v)) for c, v in tot.items()}
    return {"monday": monday, "factor": fac, "pts": {c: CARRY_PTS * v for c, v in fac.items()}, "used": used,
            "pending": [d for d in L["decisions"] if d.get("move") is None and utc(d["utc"]) < fri]}


def main(a):
    L = load()
    if not a or a[0] not in ("add", "measure", "carry"):
        print(__doc__)
        return
    if a[0] == "add":
        t, c, ev = a[1], a[2].upper(), a[3] if len(a) > 3 else ""
        u = utc(t).strftime("%Y-%m-%dT%H:%MZ")
        if not any(d["utc"] == u and d["ccy"] == c for d in L["decisions"]):
            L["decisions"].append({"utc": u, "ccy": c, "event": ev, "move": None})
        save(L)
        print("added", u, c, ev)
    elif a[0] == "measure":
        n = 0
        if "--pricelog" in a:
            n += measure(L, series_from_pricelog(a[a.index("--pricelog") + 1]))
        if "--h1" in a:
            n += measure(L, series_from_h1(a[a.index("--h1") + 1]))
        save(L)
        print("measured", n, "decisions;", sum(d.get("move") is None for d in L["decisions"]), "still open")
    else:
        r = carry(L, a[1])
        for d in r["used"]:
            print("  %s %s %-40s move %+.2f%% -> %+d" % (d["utc"], d["ccy"], d["event"][:40], d["move"], d["sign"]))
        for d in r["pending"]:
            print("  NOT MEASURED YET: %s %s %s" % (d["utc"], d["ccy"], d["event"]))
        print("carry pts:", " ".join("%s %+g" % (c, r["pts"][c]) for c in CCYS))


if __name__ == "__main__":
    main(sys.argv[1:])
