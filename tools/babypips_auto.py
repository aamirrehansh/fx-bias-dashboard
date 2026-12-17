#!/usr/bin/env python3
"""Rule-based BabyPips macro pulse (17-Dec, Aamir: run without Claude or the laptop).

Morning (daily recap): the VPS "BabyPips Reader" EA fetches each Financial & Forex Market Recap
page and uploads its Scoreboard..end-of-article HTML to the private repo (data/babypips/recap_<date>.html).
This script reads those snippets, takes the 7 USD pairs from the Scoreboard table (same numbers the
manual runs used) and appends one row per recap to data/pulse/babypips_<Monday>.csv.
Scoring itself (rel vs 8-ccy average, top/bottom 2, 0.15% noise) stays in extract_weeks.compute_macro_pulse.

Policy notes (was the evening judgement): sentences of the same recap's commentary that report one central
bank's action or remark with a clear hawkish (+1) or dovish (-1) direction; see commentary_notes().
The RSS feed (readable from GitHub, unlike the article pages) only supplies each recap's publish time.

Usage: python3 tools/babypips_auto.py --recaps DIR [--rss FILE ...] [--dry]
Then runs tools/macro_pulse.py for every week it changed.
"""
import argparse, csv, datetime as dt, glob, html, os, re, sys
import xml.etree.ElementTree as ET

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
from extract_weeks import ROOT

PAIRS = ("EURUSD", "GBPUSD", "AUDUSD", "NZDUSD", "USDJPY", "USDCHF", "USDCAD")
RECAP_HDR = "utc|day|EURUSD|GBPUSD|AUDUSD|NZDUSD|USDJPY|USDCHF|USDCAD|url|drivers"
NOTES_HDR = "utc|ccy|delta|url|note"
URL = "https://www.babypips.com/news/daily-financial-forex-market-recap-%s"

# ---- policy notes from the recap commentary (replaces Claude's evening judgement) --------------
# A sentence counts only if it names exactly ONE of the 8 central banks / their officials, reports an
# action or remark (said, signalled, hiked, held, poised...), carries one clear direction, and is not a
# preview, a market-pricing line or a data story (News covers data). Tested 17-Dec on 30 Nov-16 Dec recaps.
BANKS = {
    "USD": r"\bFed\b|FOMC|Federal Reserve|Powell|Warsh|Williams|Waller|Bowman|Musalem|Goolsbee|Barkin|Logan|Hammack|Kashkari|Jefferson",
    "EUR": r"\bECB\b|European Central Bank|Lagarde|Lane\b|Schnabel|Šimkus|Simkus|Stournaras|Moulin|Villeroy|Nagel",
    "GBP": r"\bBoE\b|\bBOE\b|Bank of England|Bailey|Pill\b|Breeden|Greene|Lombardelli|Dhingra",
    "JPY": r"\bBoJ\b|\bBOJ\b|Bank of Japan|Ueda|Himino|Uchida",
    "AUD": r"\bRBA\b|Reserve Bank of Australia|Bullock|Hauser",
    "NZD": r"\bRBNZ\b|Reserve Bank of New Zealand|Hawkesby|Breman",
    "CAD": r"\bBoC\b|\bBOC\b|Bank of Canada|Macklem",
    "CHF": r"\bSNB\b|Swiss National Bank|Schlegel",
}
ACT = r"\b(said|says|told|flagged|signal(?:ed|led|s)?|warned|called|described|stressed|repeated|projections?|poised|dropped|raised (?:its|rates|interest)|hiked|cut (?:its|rates)|held|kept rates|read .* as)\b"
HAWK = r"\bhikes?\b|\bhiking\b|raise (?:its |the )?(?:policy )?rates?|rate increases?|further increases|more increases|tightening|hawkish|higher borrowing|rates? (?:may )?needs? to (?:rise|go higher)"
DOVE = r"\bcuts?\b|dovish|easier policy|\beasing\b|steady pause|\bneutral\b|no change|dropped a line|stay at 0%|hold at 0%"
DAMP = r"less likely|reluctant|\bdent|\btrim|\bpare|fade|doubt|give up|scaled back|only one more"
SKIP = r"ahead of|\bbefore\b|\bdue\b|expect|priced|Cheat Sheet|Event Guide|previewed|Premium|\bcould\b|\btest\b|forecast;|Why it mattered|CPI|PMI|GDP|jobs|payroll|unemployment|retail sales|wage"


def commentary_notes(h):
    """{ccy: (+1/-1, evidence sentence)} from one recap's commentary."""
    end = h.find("Stay frosty")
    body = h[:end] if end > 0 else h
    cut = re.search(r"Upcoming Potential Catalysts", body)
    if cut:
        body = body[:cut.start()]
    paras = [re.sub(r"\s+", " ", strip(x[1])) for x in re.findall(r"<(p|li)\b[^>]*>(.*?)</\1>", body, re.S)]
    score, why = {}, {}
    for para in paras:
        for snt in re.split(r"(?<=[.!?])\s+(?=[A-Z])", para):
            banks = [c for c, rx in BANKS.items() if re.search(rx, snt)]
            if len(banks) != 1 or re.search(SKIP, snt, re.I) or not re.search(ACT, snt, re.I):
                continue
            hk, dv = bool(re.search(HAWK, snt, re.I)), bool(re.search(DOVE, snt, re.I))
            if hk and re.search(DAMP, snt, re.I):
                hk, dv = False, True
            if hk == dv:
                continue
            c = banks[0]
            score[c] = score.get(c, 0) + (1 if hk else -1)
            why.setdefault(c, snt)
    return {c: (1 if v > 0 else -1, why[c]) for c, v in score.items() if v}


def monday(d):
    return d - dt.timedelta(days=d.weekday())


def read_rows(path, hdr):
    if not os.path.exists(path):
        with open(path, "w", encoding="utf-8") as f:
            f.write(hdr + "\n")
    return list(csv.DictReader(open(path, encoding="utf-8"), delimiter="|"))


def strip(s):
    return html.unescape(re.sub(r"<[^>]+>", "", s)).strip()


def parse_scoreboard(h):
    """{pair: (pct, driver)} plus DXY from the recap's Scoreboard table."""
    out = {}
    for tr in re.findall(r"<tr[^>]*>(.*?)</tr>", h, re.S):
        tds = [strip(x) for x in re.findall(r"<td[^>]*>(.*?)</td>", tr, re.S)]
        if len(tds) < 3:
            continue
        name = tds[0].replace("/", "").replace(" ", "").upper()
        m = re.match(r"([+\-\u2212]?\d+(?:\.\d+)?)\s*%", tds[2])
        if not m:
            continue
        if name in PAIRS or name == "DXY":
            out[name] = (float(m.group(1).replace("\u2212", "-")), tds[3] if len(tds) > 3 else "")
    return out


def recap_row(date, h, pub=None):
    sb = parse_scoreboard(h)
    miss = [p for p in PAIRS if p not in sb]
    if miss:
        raise ValueError("scoreboard missing %s" % ",".join(miss))
    mv = {"USD": 0.0}
    for p in PAIRS:
        v = sb[p][0]
        mv[p[3:] if p.startswith("USD") else p[:3]] = -v if p.startswith("USD") else v
    avg = sum(mv.values()) / 8
    drv = {p[3:] if p.startswith("USD") else p[:3]: "%s %+.2f%%" % (p[:3] + "/" + p[3:], sb[p][0]) + (", " + sb[p][1] if sb[p][1] else "") for p in PAIRS}
    drv["USD"] = ("DXY %+.2f%%" % sb["DXY"][0] + (", " + sb["DXY"][1] if sb["DXY"][1] else "")) if "DXY" in sb else "base"
    order = sorted(mv, key=lambda c: -(mv[c] - avg))
    drivers = "; ".join("%s: %s" % (c, drv[c]) for c in order) + " [auto]"
    m = re.search(r'<time[^>]*datetime="(\d{4}-\d{2}-\d{2}T\d{2}:\d{2})', h)
    utc = m.group(1) if m else (pub or "%sT22:30" % date.isoformat())
    return [utc, str(date.weekday())] + ["%.2f" % sb[p][0] for p in PAIRS] + [URL % date.isoformat(), drivers.replace("|", "/")]


def rss_pubdates(rss_files):
    pub = {}
    for fn in rss_files:
        try:
            for it in ET.parse(fn).getroot().iter("item"):
                link = (it.findtext("link") or "").strip()
                m = re.search(r"market-recap-(\d{4}-\d{2}-\d{2})$", link)
                if m:
                    t = dt.datetime.strptime(it.findtext("pubDate").strip(), "%a, %d %b %Y %H:%M:%S %z").astimezone(dt.timezone.utc)
                    pub[m.group(1)] = t.strftime("%Y-%m-%dT%H:%M")
        except Exception:
            pass
    return pub


def main():
    ap = argparse.ArgumentParser()
    ap.add_argument("--recaps", default="")
    ap.add_argument("--rss", nargs="*", default=[])
    ap.add_argument("--dry", action="store_true")
    a = ap.parse_args()
    pulse = os.path.join(ROOT, "data/pulse")
    raw = open(os.path.join(ROOT, "data/weeks.js"), encoding="utf-8").read().strip()
    import json
    weeks = {w["id"] for w in json.loads(raw[len("window.FXDATA="):].rstrip(";"))["weeks"] if not w.get("missing")}
    changed = set()
    pub = rss_pubdates(a.rss)

    for fn in sorted(glob.glob(os.path.join(a.recaps, "recap_*.html"))) if a.recaps else []:
        d = dt.date.fromisoformat(re.search(r"(\d{4}-\d{2}-\d{2})", fn).group(1))
        wid = monday(d).isoformat()
        if d.weekday() > 4 or wid not in weeks:
            continue
        path = os.path.join(pulse, "babypips_%s.csv" % wid)
        rows = read_rows(path, RECAP_HDR)
        if any(r["url"] == URL % d.isoformat() for r in rows):
            continue
        try:
            htm = open(fn, encoding="utf-8", errors="replace").read()
            row = recap_row(d, htm, pub.get(d.isoformat()))
        except ValueError as e:
            print("skip", fn, e)
            continue
        print("recap", "|".join(row))
        if not a.dry:
            with open(path, "a", encoding="utf-8") as f:
                f.write("|".join(row) + "\n")
        changed.add(wid)
        # policy notes: one per currency and direction per week (a repeat of known guidance is not a shift)
        npath = os.path.join(pulse, "babypips_notes_%s.csv" % wid)
        have = {(r["ccy"], int(r["delta"])) for r in read_rows(npath, NOTES_HDR)}
        for ccy, (delta, why) in sorted(commentary_notes(htm).items()):
            if (ccy, delta) in have:
                continue
            print("note", ccy, "%+d" % delta, why)
            if not a.dry:
                with open(npath, "a", encoding="utf-8") as f:
                    f.write("|".join([row[0], ccy, str(delta), row[-2], (why[:200] + " [auto]").replace("|", "/")]) + "\n")

    if a.dry or not changed:
        print("no changes" if not changed else "dry run")
        return
    import macro_pulse
    for wid in sorted(changed):
        macro_pulse.main(wid)


if __name__ == "__main__":
    main()
