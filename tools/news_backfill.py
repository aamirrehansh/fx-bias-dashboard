#!/usr/bin/env python3
"""Backfill news actuals the MT5 (MQL5) calendar never filled, then rewrite plan.csv.

Usage: python3 tools/news_backfill.py [week_id]      (default: last week in weeks.js)
Reads data/pulse/actuals_<week>.csv  (date,ccy,event,actual,source; event = plan name, the part before "*" is enough),
sets those news rows' actual in data/weeks.js (the dashboard scores them actual vs Forex Factory forecast) and rewrites
data/plan.csv, whose N-row score the MT5 monitor uses until it finds an actual itself:
backfilled -> actual vs forecast, release + 2h with no actual -> 0, otherwise the Sunday forecast-vs-previous score.
The monitor re-downloads plan.csv hourly, so its live strength and pair scores follow without a reload.
Source for actuals (4-Dec, Aamir): Trading Economics indicator pages, read through Aamir's PC browser (cloud is blocked).
"""
import csv, json, os, re, sys
sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
from extract_weeks import ROOT, write_plan, news_plan_score

WJS = os.path.join(ROOT, "data/weeks.js")
PLAN = os.path.join(ROOT, "data/plan.csv")
PFX = "window.FXDATA="
key = lambda d, c, e: "%s|%s|%s" % (d, c, re.sub(r"[^a-z0-9]+", " ", str(e).lower().split("*")[0]).strip())


def main(wid=None):
    raw = open(WJS, encoding="utf-8").read().strip()
    data = json.loads(raw[len(PFX):].rstrip(";"))
    live = [x for x in data["weeks"] if not x.get("missing")]
    w = [x for x in data["weeks"] if x["id"] == wid][0] if wid else live[-1]
    fn = os.path.join(ROOT, "data/pulse/actuals_%s.csv" % w["id"])
    rows = list(csv.DictReader(open(fn, encoding="utf-8"))) if os.path.exists(fn) else []
    idx = {key(n["date"], n["ccy"], n["event"]): n for n in w.get("news", [])}
    for r in rows:
        n = idx.get(key(r["date"], r["ccy"], r["event"]))
        if not n:
            print("NOT FOUND in plan news:", r["date"], r["ccy"], r["event"]); continue
        n["actual"] = float(r["actual"]); n["actSrc"] = r.get("source") or "backfill"
        print("%s %s %-45s actual %g  forecast %s  -> %+g" % (n["date"], n["ccy"], n["event"][:45], n["actual"], n["forecast"], news_plan_score(n)))
    with open(WJS, "w", encoding="utf-8") as f:
        f.write(PFX + json.dumps(data, ensure_ascii=False, separators=(",", ":"), default=str) + ";\n")
    if w is live[-1]:
        write_plan(data["weeks"], PLAN)


if __name__ == "__main__":
    main(sys.argv[1] if len(sys.argv) > 1 else None)
