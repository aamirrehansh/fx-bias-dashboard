#!/usr/bin/env python3
"""Sized High-only News rule (Aamir 6-Dec-2026, news surprise backtest). Same rule as app.js sizedPrep and the
MT5 FX Bias Monitor (V1.25+):
  - only High-impact rows count (weight = tier weight: 2 for payrolls/headline jobs, CPI, PCE, rate decisions; else 1);
    Medium/Low rows get weight 0
  - before release: sign(forecast - previous) x polarity x tier weight
  - released: z = (actual - forecast) x polarity / usual miss of that indicator (data/news_scale.js, Forex Factory,
    converted to the plan's units), capped +-3, x tier weight. Usual miss 0 (e.g. a rate never surprised) -> +-3.
  - News factor = sum / max(sum of weights, newsMinW), capped +-1.

Usage: python3 tools/news_sized.py [week_id]   re-scores that week (default: latest) in data/weeks.js and rewrites
data/plan.csv when it is the latest week. Plan rows carry the usual miss as "NZ,<miss>" lines after each N row.
"""
import json, math, os, re, sys

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
from extract_weeks import ROOT, _strength, write_plan  # noqa: E402

WJS = os.path.join(ROOT, "data/weeks.js")
PLAN = os.path.join(ROOT, "data/plan.csv")
PFX = "window.FXDATA="
SCALE_JS = os.path.join(ROOT, "data/news_scale.js")

RATE_NAME = {"USD": "federal funds rate", "EUR": "main refinancing rate", "GBP": "official bank rate", "JPY": "boj policy rate",
             "AUD": "cash rate", "NZD": "official cash rate", "CAD": "overnight rate", "CHF": "snb policy rate"}
EU_ADJ = {"germany": "german ", "france": "french ", "italy": "italian ", "spain": "spanish ", "euro area": "", "eurozone": ""}
SYN = [(r"^nonfarm payrolls$", "non-farm employment change"), (r"^adp nonfarm employment change$", "adp non-farm employment change"),
       (r"^initial jobless claims$", "unemployment claims"), (r"^ism non-manufacturing pmi$", "ism services pmi"),
       (r"^ism non-manufacturing prices paid$", "ism services prices"), (r"^ism manufacturing prices paid$", "ism manufacturing prices"),
       (r"^philadelphia fed manufacturing index$", "philly fed manufacturing index"),
       (r"^(hcob|s&p global/cips|s&p global|jibun bank|au jibun bank) ", "")]
TIER1 = re.compile(r"(non-?farm payrolls|non-farm employment change|^employment change|\bcpi\b|pce price|interest rate decision)", re.I)
_SCALE = None


def scale_table():
    global _SCALE
    if _SCALE is None:
        s = open(SCALE_JS, encoding="utf-8").read()
        _SCALE = json.loads(s[s.index("{"):s.rindex("}") + 1])
    return _SCALE


def clean_event(ev):
    return re.sub(r"\s*\*.*$", "", str(ev or "")).strip()


def scale_for(e):
    raw = clean_event(e.get("event"))
    m = re.search(r"\(([^)]*)\)\s*$", raw)
    ctry = m.group(1).lower() if m else ""
    ccy = e.get("ccy")
    nm = re.sub(r"\s*\([^)]*\)\s*$", "", raw).strip().lower()
    if "interest rate decision" in nm:
        nm = RATE_NAME.get(ccy, nm)
    for pat, to in SYN:
        nm = re.sub(pat, to, nm)
    pre = EU_ADJ.get(ctry, "") if ccy == "EUR" else ""
    T = scale_table()
    for v in ("", "flash ", "final ", "prelim ", "advance ", "revised "):
        k = "%s|%s%s%s" % (ccy, pre, v, nm)
        if k in T:
            return k, T[k][0], T[k][1]
    return None


def plan_miss(e, sc):
    """Usual miss in the plan's units (FF counts 92000 vs plan 92 -> /1000). None = no table entry (sign only)."""
    if not sc:
        return None
    _, miss, medf = sc
    fc = e.get("forecast")
    k = 0
    if medf and isinstance(fc, (int, float)) and fc:
        k = int(round(math.log10(medf / abs(fc)) / 3.0)) * 3
    return miss / (10 ** k)


def sgn(v):
    return 1 if v > 0 else -1 if v < 0 else 0


def prep_row(e):
    """Turn a plan news row into the sized rule (idempotent)."""
    hi = e.get("impact") == "High"
    ev = clean_event(e.get("event"))
    t1 = bool(hi and TIER1.search(ev) and not re.match(r"(?i)^adp", ev))
    tw = (2 if t1 else 1) if hi else 0
    e.setdefault("weightOld", e.get("weight"))
    e["weight"] = tw
    e["tier1"] = t1
    sc = scale_for(e) if hi else None
    e["miss"] = plan_miss(e, sc)
    e["scaleKey"] = sc[0] if sc else None
    pol = e.get("polarity") or 1
    fc, pv = e.get("forecast"), e.get("previous")
    e["score"] = sgn(fc - pv) * pol * tw if hi and isinstance(fc, (int, float)) and isinstance(pv, (int, float)) else 0
    return e


def released_score(e, actual, forecast):
    tw = e.get("weight") or 0
    if not tw:
        return 0
    d = (actual - forecast) * (e.get("polarity") or 1)
    miss = e.get("miss")
    if miss is None:
        z = sgn(d)
    elif miss > 0:
        z = d / miss
    else:
        z = 3 * sgn(d)
    return max(-3.0, min(3.0, z)) * tw


def row_score(e):
    a, fc = e.get("actual"), e.get("forecast")
    if isinstance(a, (int, float)) and isinstance(fc, (int, float)):
        return released_score(e, a, fc)
    return e.get("score") or 0


def news_factor(rows, minw):
    sw = sum(r["weight"] for r in rows)
    f = sum(row_score(r) for r in rows) / max(sw, minw or 2)
    return max(-1.0, min(1.0, f))


def apply_sized(week):
    """Re-score a week's Sunday plan with the sized rule: news rows, currency News + strength + rank, pair scores."""
    wt = week["weights"]
    wt["newsRule"] = "sized"
    for e in week.get("news", []):
        if e.get("ccy"):
            prep_row(e)
    minw = wt.get("newsMinW", 2)
    smap = {}
    for c in week["currencies"]:
        rows = [e for e in week.get("news", []) if e.get("ccy") == c["ccy"] and e.get("weight") is not None]
        c.setdefault("newsOld", c.get("news"))
        c["news"] = round(news_factor(rows, minw), 6) if rows else 0.0
        c["strength"] = _strength(wt, c)
        smap[c["ccy"]] = c["strength"]
    for i, c in enumerate(sorted(week["currencies"], key=lambda x: -x["strength"])):
        c["rank"] = i + 1
    for p in week["pairs"]:
        s = round(smap[p["pair"][:3]] - smap[p["pair"][3:]], 6)
        p.setdefault("scoreNewsOld", p.get("score"))
        p["score"] = s
        p["bias"] = "BUY" if s >= 0 else "SELL"
    return week


def main(wid=None):
    raw = open(WJS, encoding="utf-8").read().strip()
    data = json.loads(raw[len(PFX):].rstrip(";"))
    live = [x for x in data["weeks"] if not x.get("missing")]
    w = [x for x in data["weeks"] if x["id"] == wid][0] if wid else live[-1]
    apply_sized(w)
    with open(WJS, "w", encoding="utf-8") as f:
        f.write(PFX + json.dumps(data, ensure_ascii=False, separators=(",", ":"), default=str) + ";\n")
    if w is live[-1]:
        write_plan(data["weeks"], PLAN)
    for c in sorted(w["currencies"], key=lambda x: x["rank"]):
        print("%s news %+.3f (was %+.3f) strength %+.2f" % (c["ccy"], c["news"], c.get("newsOld") or 0, c["strength"]))
    for p in w["pairs"]:
        if p.get("tier") in ("TRADE", "RESERVE", "WATCH"):
            print("%s %s %s %+.1f (was %+.1f)" % (p["tier"], p["pair"], p["bias"], p["score"], p.get("scoreNewsOld") or 0))


if __name__ == "__main__":
    main(sys.argv[1] if len(sys.argv) > 1 else None)
