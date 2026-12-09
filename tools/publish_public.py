#!/usr/bin/env python3
"""Build the PUBLIC live files from the private ones (6-Dec-2026, Aamir).

The MT5 EAs upload their full live files (balances, $ P/L, lots, risk, all accounts) to the PRIVATE repo
aamirrehansh/fx-bias-private, branch 'live'. This script writes the public copies that the shared dashboard reads:

  data/live.json       model feed (scores, setups, news, alerts...). autoTrade -> only the 5ers per-pair status.
  data/live_5ers.json  5ers trades: pair, side, entry, SL, TP, now, times, exit reason. No lots / $ / balance.
  data/ledger_5ers.json every closed 5ers trade ever seen (append-only public trade record, 9-Dec).
  (no FTMO or OneRoyal trade files)

Closed deals carry no SL/TP, so SL/TP seen while a trade was open are kept from the previous public file.

usage: publish_public.py <private_dir> <public_dir>
"""
import json, os, re, sys

POS_KEYS = ["sym", "side", "open", "sl", "tp", "now", "since"]
CLOSED_KEYS = ["sym", "side", "open", "close", "sl", "tp", "why", "opened", "at"]
PRIVATE_WORDS = re.compile(r"risk|lot|\$|balance|equity|margin", re.I)
TRADE_WORDS = re.compile(r"\bTRADE\b|OPENED|CLOSED|order failed|\bband\b|\blots?\b", re.I)


def load(path):
    try:
        with open(path, encoding="utf-8") as f:
            return json.load(f)
    except (OSError, ValueError):
        return None


def keep(o, keys):
    return {k: o[k] for k in keys if k in o}


def tier(p):
    """8-Dec-2026 (Aamir): risk tier for the Discord card, from the EA comment 'FXBM <pair> FULL|LOW|FLIP ...'.
    FLIP trades use the low band on 5ers. Only the tier name is published, never the % or lots."""
    w = str(p.get("comment", "")).upper().split()
    if "FULL" in w:
        return "Full band"
    if "LOW" in w or "FLIP" in w:
        return "Half band"
    return ""


def pub_pos(p):
    r = keep(p, POS_KEYS)
    t = tier(p)
    if t:
        r["tier"] = t
    return r


def scrub_status(st):
    out = []
    for x in st or []:
        x = str(x)
        out.append(x.split(" ")[0] + " skipped (size)" if PRIVATE_WORDS.search(x) else x)
    return out


def write_ledger(pub, closed, raw_closed):
    """9-Dec-2026 (Aamir, AdSense prep): permanent public record of EVERY closed 5ers trade, wins and losses.
    The EA's closed list only covers recent deals, so each run merges it into data/ledger_5ers.json (never drops a row).
    Same public fields as live_5ers.json plus the band name (Full band / Half band); no lots, $ or %."""
    path = os.path.join(pub, "ledger_5ers.json")
    led = load(path) or {}
    rows = {(r.get("sym"), r.get("opened")): r for r in led.get("trades") or []}
    tiers = {(c.get("sym"), c.get("opened")): tier(c) for c in raw_closed}
    changed = False
    for r in closed:
        k = (r.get("sym"), r.get("opened"))
        if not k[0] or not k[1]:
            continue
        row = dict(r)
        t = tiers.get(k) or (rows.get(k) or {}).get("tier")
        if t:
            row["tier"] = t
        if rows.get(k) != row:
            rows[k] = row
            changed = True
    if not changed and os.path.exists(path):
        return
    trades = sorted(rows.values(), key=lambda r: str(r.get("opened")), reverse=True)
    out = {"account": "5ers", "note": "Every closed trade of the public 5ers account, newest first. Prices are platform fills.",
           "since": trades[-1].get("opened") if trades else None, "trades": trades}
    with open(path, "w", encoding="utf-8") as f:
        json.dump(out, f, separators=(",", ":"))


def main(priv, pub):
    full = load(os.path.join(priv, "live.json"))
    five = load(os.path.join(priv, "live_5ers.json"))
    if not full and not five:
        print("no private files, nothing to publish")
        return 0
    os.makedirs(pub, exist_ok=True)
    A5 = (five or {}).get("autoTrade") or {}

    if full:
        j = {k: v for k, v in full.items() if k != "autoTrade"}
        j["autoTrade"] = {"status": scrub_status(A5.get("status"))}
        # 7-Dec: the master EA's alerts carry its own trade pushes (lots, band risk %) -> keep model alerts only
        j["alerts"] = [a for a in (full.get("alerts") or [])
                       if not (TRADE_WORDS.search(str(a.get("text", ""))) or PRIVATE_WORDS.search(str(a.get("text", ""))))]
        with open(os.path.join(pub, "live.json"), "w", encoding="utf-8") as f:
            json.dump(j, f, separators=(",", ":"))

    if five:
        prev = load(os.path.join(pub, "live_5ers.json")) or {}
        pa = prev.get("autoTrade") or {}
        known = {}  # (sym, opened) -> (sl, tp) recorded while open
        for p in pa.get("positions") or []:
            if p.get("sl") and p.get("tp"):
                known[(p.get("sym"), p.get("since"))] = (p["sl"], p["tp"])
        for c in pa.get("closed") or []:
            if c.get("sl") and c.get("tp"):
                known[(c.get("sym"), c.get("opened"))] = (c["sl"], c["tp"])
        closed = []
        for c in A5.get("closed") or []:
            r = keep(c, CLOSED_KEYS)
            k = (c.get("sym"), c.get("opened"))
            if k in known:
                r["sl"], r["tp"] = known[k]
            closed.append(r)
        out = {"week": five.get("week", ""), "at": five.get("at"),
               "autoTrade": {"account": "5ers", "public": True, "on": A5.get("on", True),
                             "status": scrub_status(A5.get("status")),
                             "positions": [pub_pos(p) for p in A5.get("positions") or []],
                             "closed": closed}}
        with open(os.path.join(pub, "live_5ers.json"), "w", encoding="utf-8") as f:
            json.dump(out, f, separators=(",", ":"))
        write_ledger(pub, closed, A5.get("closed") or [])

    stale = os.path.join(pub, "live_ftmo.json")
    if os.path.exists(stale):
        os.remove(stale)
    return 0


if __name__ == "__main__":
    sys.exit(main(sys.argv[1], sys.argv[2]))
