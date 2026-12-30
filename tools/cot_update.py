#!/usr/bin/env python3
"""Mid-week COT update after every CFTC release (30-Dec-2026, Aamir).

Since 16-Dec-2026 the CFTC publishes COT twice a week: Wednesday's report holds Monday's positions and
Friday's holds Wednesday's (3:30 PM ET = 1:30 AM PKT next day; holidays shift it). Aamir's rule: after EVERY
release, update COT in the model and compare it with the release just before it (Wed or Fri), at the
normal COT weight. Same COT rule as the Sunday plan (extract_weeks.blend_cot):
  50% NC net % change vs the previous release (tiers 2/10/25/50%), 25% COT RSI level (contrarian, full
  score on a reversal), 25% NC net rank across the 8 currencies.

Data: CFTC legacy futures-only, public API publicreporting.cftc.gov (same nets as Sarmaaya).
COT RSI 52/26/13 = COT index (net - min) / (max - min) x 100 over the last 52/26/13 REPORTS, which is how
Sarmaaya counts (checked 30-Dec on the 21-Dec report: report-count windows match Sarmaaya, week windows don't).
Reversal: all three RSI >= 95 and net lower than the previous release, or the first release out of that
extreme (previous all >= 95, now not, net falling); UP mirrors with <= 5 and net rising.

What it writes (no workbook rebuild, like tools/macro_pulse.py):
  data/pulse/cot_<week>.json   every release applied to the week (re-applied by extract_weeks on a rebuild)
  data/weeks.js                week["cotLive"] + one "COT update" snapshot, then the macro pulse snapshot is
                               rebuilt on top of it so the newest snapshot carries both
  data/plan.csv                COT column of the C rows (the MT5 monitor re-downloads plan.csv hourly)
The Sunday plan values in week["currencies"] stay as they were.

Usage: python3 tools/cot_update.py [--dry] [--file cftc.json]
"""
import copy, datetime as dt, json, os, sys, urllib.parse, urllib.request

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import extract_weeks as X

WJS = os.path.join(X.ROOT, "data/weeks.js")
PLAN = os.path.join(X.ROOT, "data/plan.csv")
PFX = "window.FXDATA="
API = "https://publicreporting.cftc.gov/resource/6dca-aqww.json"
CODES = {"098662": "USD", "099741": "EUR", "096742": "GBP", "097741": "JPY",
         "092741": "CHF", "090741": "CAD", "232741": "AUD", "112741": "NZD"}
FIELDS = ("cotPrev", "cotCurr", "cotChg", "cotDir", "rsi52", "rsi26", "rsi13", "rsiExtreme", "cotReversal")


def fetch(since):
    q = {"$where": "report_date_as_yyyy_mm_dd >= '%s' AND cftc_contract_market_code in (%s)"
                   % (since, ",".join("'%s'" % c for c in CODES)),
         "$select": "report_date_as_yyyy_mm_dd,cftc_contract_market_code,noncomm_positions_long_all,noncomm_positions_short_all",
         "$limit": "5000"}
    req = urllib.request.Request(API + "?" + urllib.parse.urlencode(q), headers={"User-Agent": "fx-bias-dashboard"})
    with urllib.request.urlopen(req, timeout=60) as r:
        return json.load(r)


def series(rows):
    """{ccy: {report date: NC net}} keeping only dates where all 8 currencies are in."""
    s = {c: {} for c in CODES.values()}
    for x in rows:
        c = CODES.get(x.get("cftc_contract_market_code"))
        if c:
            s[c][x["report_date_as_yyyy_mm_dd"][:10]] = int(float(x["noncomm_positions_long_all"])) - int(float(x["noncomm_positions_short_all"]))
    dates = sorted(set.intersection(*(set(v) for v in s.values())))
    return {c: {d: v[d] for d in dates} for c, v in s.items()}, dates


def cot_index(vals, end, n):
    ds = [d for d in sorted(vals) if d <= end][-n:]
    v = [vals[d] for d in ds]
    lo, hi = min(v), max(v)
    return round(100.0 * (vals[end] - lo) / (hi - lo), 3) if hi > lo else 50.0


def release_rows(S, dates, cur, prev):
    out = {}
    for c, vals in S.items():
        r = {n: cot_index(vals, cur, n) for n in (52, 26, 13)}
        rp = {n: cot_index(vals, prev, n) for n in (52, 26, 13)}
        net, pnet = vals[cur], vals[prev]
        top, bot = all(r[n] >= 95 for n in r), all(r[n] <= 5 for n in r)
        ptop, pbot = all(rp[n] >= 95 for n in rp), all(rp[n] <= 5 for n in rp)
        rev = None
        if net < pnet and (top or ptop):
            rev = "REVERSAL DOWN"
        elif net > pnet and (bot or pbot):
            rev = "REVERSAL UP"
        out[c] = {"cotPrev": float(pnet), "cotCurr": float(net), "cotChg": float(net - pnet),
                  "cotDir": "INCREASING" if net > pnet else "DECREASING" if net < pnet else "UNCHANGED",
                  "rsi52": r[52], "rsi26": r[26], "rsi13": r[13],
                  "rsiExtreme": "TOP" if top else "BOTTOM" if bot else None, "cotReversal": rev}
    return out


def score_release(week, rel):
    """COT factor per currency for one release, with the week's COT rule; adds 'cot' and 'cotParts' to rel rows."""
    tmp = {"weights": week["weights"], "currencies": [dict(c, **rel["rows"][c["ccy"]]) for c in week["currencies"]]}
    sc = X.blend_cot(tmp)
    for c in tmp["currencies"]:
        rel["rows"][c["ccy"]]["cot"] = sc[c["ccy"]]
        rel["rows"][c["ccy"]]["cotParts"] = c["cotParts"]
    return rel


def snapshot(week, prev, rel):
    """New snapshot = latest snapshot's Fund/Seas/News/Macro with this release's COT factor."""
    wt = week["weights"]
    src = {c["ccy"]: c for c in (prev["currencies"] if prev else week["currencies"])}
    cur = []
    for c0 in week["currencies"]:
        c = dict(src.get(c0["ccy"], c0))
        c["cot"] = rel["rows"][c0["ccy"]]["cot"]
        cur.append({"ccy": c0["ccy"], "fund": c["fund"], "cot": c["cot"], "seas": c["seas"], "news": c["news"], "macro": c["macro"],
                    "strength": X._strength(wt, c)})
    for i, c in enumerate(sorted(cur, key=lambda x: -x["strength"])):
        c["rank"] = i + 1
    sm = {c["ccy"]: c["strength"] for c in cur}
    pairs = [{"pair": p["pair"], "score": round(sm[p["pair"][:3]] - sm[p["pair"][3:]], 6),
              "bias": "BUY" if sm[p["pair"][:3]] - sm[p["pair"][3:]] >= 0 else "SELL"} for p in week["pairs"]]
    out = {"at": rel["at"], "note": "COT update: CFTC report %s vs previous release %s." % (rel["report"], rel["prev"]),
           "currencies": cur, "pairs": pairs, "cotUpdate": True}
    if prev and prev.get("news"):
        out["news"] = prev["news"]
    return out


def apply_releases(week, releases):
    """Add one snapshot per release (in order) and set week['cotLive'] to the newest. Used here and by extract_weeks."""
    ups = [u for u in week.get("updates", []) if not u.get("cotUpdate")]
    for rel in sorted(releases, key=lambda r: r["report"]):
        score_release(week, rel)
        base = [u for u in ups if not u.get("macroPulse")]
        prev = sorted(base, key=lambda u: u["at"])[-1] if base else None
        ups.append(snapshot(week, prev, rel))
    week["updates"] = ups
    if releases:
        r = sorted(releases, key=lambda r: r["report"])[-1]
        week["cotLive"] = {"at": r["at"], "report": r["report"], "prev": r["prev"], "rows": r["rows"],
                           "sundayReport": week.get("sources", {}).get("cotDates", [None, None])[-1]}


def sunday_report(week):
    d = (week.get("sources") or {}).get("cotDates") or []
    try:
        return dt.datetime.strptime(d[-1], "%d-%b-%y").date().isoformat()
    except (IndexError, ValueError):
        return None


def load_releases(wid):
    p = os.path.join(X.ROOT, "data/pulse/cot_%s.json" % wid)
    return json.load(open(p)) if os.path.exists(p) else []


def main(dry=False, src=None):
    raw = open(WJS, encoding="utf-8").read().strip()
    data = json.loads(raw[len(PFX):].rstrip(";"))
    w = [x for x in data["weeks"] if not x.get("missing")][-1]
    rels = load_releases(w["id"])
    have = max([r["report"] for r in rels] + [sunday_report(w) or ""])
    since = (dt.date.fromisoformat(w["id"]) - dt.timedelta(days=420)).isoformat()
    rows = json.load(open(src)) if src else fetch(since)
    S, dates = series(rows)
    if len(dates) < 53:
        print("too little CFTC history (%d reports)" % len(dates)); return 1
    cur = dates[-1]
    if cur <= have:
        print("no new COT release: latest CFTC report %s, week %s already has %s" % (cur, w["id"], have)); return 0
    prev = dates[-2]
    rel = {"report": cur, "prev": prev, "at": dt.datetime.now(dt.timezone.utc).strftime("%Y-%m-%dT%H:%M:%SZ"),
           "rows": release_rows(S, dates, cur, prev)}
    rels = [r for r in rels if r["report"] != cur] + [rel]
    old = {c["ccy"]: c["cot"] for c in w["currencies"]}
    apply_releases(w, copy.deepcopy(rels))
    for c, r in w["cotLive"]["rows"].items():
        p = r["cotParts"]
        print("%s net %+d -> %+d (%+.1f%%)  RSI %s/%s/%s %s  COT %+.3f (Sunday %+.3f)" % (
            c, r["cotPrev"], r["cotCurr"], p["changePct"], round(r["rsi52"]), round(r["rsi26"]), round(r["rsi13"]),
            r["cotReversal"] or r["rsiExtreme"] or "", r["cot"], old[c]))
    if dry:
        print("dry run: nothing written"); return 0
    with open(os.path.join(X.ROOT, "data/pulse/cot_%s.json" % w["id"]), "w") as f:
        json.dump([{k: r[k] for k in ("report", "prev", "at", "rows")} for r in rels], f, indent=1)
    with open(WJS, "w", encoding="utf-8") as f:
        f.write(PFX + json.dumps(data, ensure_ascii=False, separators=(",", ":"), default=str) + ";\n")
    if w.get("macroPulse"):
        import macro_pulse  # rebuild the macro snapshot on top of the COT one (also rewrites plan.csv)
        macro_pulse.main(w["id"])
    else:
        X.write_plan(data["weeks"], PLAN)
    print("COT %s vs %s applied to week %s" % (cur, prev, w["id"]))
    return 0


if __name__ == "__main__":
    a = sys.argv[1:]
    sys.exit(main("--dry" in a, a[a.index("--file") + 1] if "--file" in a else None))
