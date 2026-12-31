#!/usr/bin/env python3
"""Paper tracker of the weekly reversal model (31-Dec-2026, Aamir: "built paper tracker and add as a separate tab").

Rules are the 31-Dec backtest's (project files backtests/new-model/results.md). Paper only: no EA, not in the live score.

  FX      At the Friday close each currency's week move = average log return of its 7 pairs. z = that move / the
          standard deviation of its last 26 weekly moves (this week included). |z| > 2 -> fade score -z, else 0.
          Pair score = base - quote. Top 3 pairs by |score|; keep only pairs whose D1 EMA20 vs EMA50 trend is AGAINST
          the trade direction. Enter at the Monday open, stop 3 x D1 ATR(14), exit at the Friday close.
  XAUUSD  Gold's own weekly log return z (26-week std), |z| > 2, fade it next week. Same stop and exit.
  USTEC   Nasdaq-100 the same with |z| > 1.5.
  Result in R (risk = 3 ATR) after the backtest's cost of 0.03 ATR (= 0.01 R). $ = R x 1% of a $3,000 example.

Prices
  FX      MT5 broker bids of all 28 pairs from the EA's live.json, through the price log news_impact.py keeps
          (<pub>/price_log.json, one row every few minutes, 9 days). D1 bars are built from it on the MT5 server day
          (New York 17:00 = server midnight), so ATR/EMA come from MT5 prices like the backtest. History before this
          script first ran is in tools/reversal_seed.json (indicator state, weekly closes, currency moves).
          Stops are checked on the logged prices (every few minutes; the backtest used H1 highs/lows).
  XAUUSD, USTEC: not in the EA feed. Yahoo Finance daily bars of the front futures (GC=F gold, NQ=F Nasdaq-100),
          fetched at most every 15 minutes; the backtest used MT5 XAUUSD / USTEC D1, which follow these closely.

usage: paper_reversal.py <public data dir> <seed.json>
Writes <public data dir>/paper_reversal.json.
"""
import datetime as dt
import json
import math
import os
import sys
import urllib.request

try:
    from zoneinfo import ZoneInfo
    NY = ZoneInfo("America/New_York")
except Exception:  # noqa: BLE001
    NY = None

CCYS = ["USD", "EUR", "GBP", "JPY", "AUD", "NZD", "CAD", "CHF"]
START_WEEK = "2026-12-28"       # first paper week
FX_Z, TOP = 2.0, 3
STOP_ATR, COST_ATR = 3.0, 0.03
STD_N = 26
IDX = {"XAUUSD": {"sym": "GC=F", "z": 2.0, "name": "Gold"}, "USTEC": {"sym": "NQ=F", "z": 1.5, "name": "Nasdaq-100"}}
FETCH_EVERY = 900
RISK_PCT, EXAMPLE = 1.0, 3000.0
KEEP_WEEKS = 40


def load(path):
    try:
        with open(path, encoding="utf-8") as f:
            return json.load(f)
    except (OSError, ValueError):
        return None


def iso(t):
    return dt.datetime.fromtimestamp(t, dt.timezone.utc).strftime("%Y-%m-%dT%H:%M:%SZ")


def server_dt(t):
    """MT5 server clock for a UTC epoch: New York time + 7 h (server midnight = NY 17:00, DST handled)."""
    u = dt.datetime.fromtimestamp(t, dt.timezone.utc)
    if NY:
        return u.astimezone(NY).replace(tzinfo=None) + dt.timedelta(hours=7)
    return u.replace(tzinfo=None) + dt.timedelta(hours=2)


def monday(d):
    return d - dt.timedelta(days=d.weekday())


def wk_of(day):            # 'YYYY-MM-DD' day -> its Monday 'YYYY-MM-DD'
    return monday(dt.date.fromisoformat(day)).isoformat()


def week_over(mon, now):
    """A week (its Monday date) is over from the Friday close: server Saturday 00:00 = New York Friday 17:00."""
    return server_dt(now) >= dt.datetime.combine(mon, dt.time()) + dt.timedelta(days=5)


def ema(prev, x, n):
    a = 2.0 / (n + 1)
    return x if prev is None else prev + a * (x - prev)


def fold_bar(ind, o, h, l, c):
    """Add one completed D1 bar to a pair's indicator state (EMA20, EMA50, ATR14 as a simple 14-bar mean)."""
    pc = ind.get("c")
    tr = h - l if pc is None else max(h - l, abs(h - pc), abs(l - pc))
    trs = (ind.get("tr") or []) + [tr]
    ind["tr"] = trs[-14:]
    ind["e20"] = ema(ind.get("e20"), c, 20)
    ind["e50"] = ema(ind.get("e50"), c, 50)
    ind["c"] = c


def atr_of(ind):
    t = ind.get("tr") or []
    return sum(t) / len(t) if len(t) == 14 else None


def snapshot(fx, day):
    """End-of-day values kept per week (the last day of a week = its Friday close)."""
    w = fx["wk"].setdefault(wk_of(day), {})
    w["day"] = day
    w["close"] = {p: i["c"] for p, i in fx["ind"].items()}
    w["trend"] = {p: (1 if i["e20"] > i["e50"] else -1 if i["e20"] < i["e50"] else 0) for p, i in fx["ind"].items()}
    w["atr"] = {p: atr_of(i) for p, i in fx["ind"].items()}


def std(xs):
    n = len(xs)
    m = sum(xs) / n
    return math.sqrt(sum((x - m) ** 2 for x in xs) / (n - 1))


def ccy_move(c0, c1):
    """Average log return of each currency against its 7 pairs between two sets of closes."""
    r = {c: 0.0 for c in CCYS}
    for p, v in c1.items():
        if p in c0 and v and c0[p]:
            x = math.log(v / c0[p]) / 7.0
            r[p[:3]] += x
            r[p[3:]] -= x
    return r


def finalize_weeks(fx, cur_week):
    """Turn every finished week's closes into currency moves (one entry per week, oldest first)."""
    done = {w for w, _ in fx["ret"]}
    weeks = sorted(fx["wk"])
    for i, w in enumerate(weeks):
        if w >= cur_week or w in done or i == 0:
            continue
        prev = weeks[i - 1]
        fx["ret"].append([w, ccy_move(fx["wk"][prev]["close"], fx["wk"][w]["close"])])
    fx["ret"].sort()
    fx["ret"] = fx["ret"][-KEEP_WEEKS:]
    for w in weeks[:-4]:       # closes are only needed for the latest weeks
        if any(r[0] == w for r in fx["ret"]):
            fx["wk"].pop(w, None)


def fx_signal(fx, sig_week):
    """Signal at the close of sig_week: currency z, the top-3 pairs and whether each passes the D1 filter."""
    rets = [r for w, r in fx["ret"] if w <= sig_week]
    if len(rets) < STD_N or not any(w == sig_week for w, _ in fx["ret"]):
        return None
    last = rets[-STD_N:]
    z = {c: last[-1][c] / std([r[c] for r in last]) for c in CCYS}
    s = {c: (-z[c] if abs(z[c]) > FX_Z else 0.0) for c in CCYS}
    snap = fx["wk"].get(sig_week) or {}
    cand = []
    for p in sorted(snap.get("close", {})):
        g = s[p[:3]] - s[p[3:]]
        if g != 0:
            cand.append((abs(g), p, 1 if g > 0 else -1, g))
    cand.sort(key=lambda x: (-x[0], x[1]))
    picks = []
    for _, p, d, g in cand[:TOP]:
        tr = (snap.get("trend") or {}).get(p, 0)
        picks.append({"pair": p, "side": "BUY" if d > 0 else "SELL", "gap": round(g, 2), "trend": tr,
                      "take": tr != d, "atr": (snap.get("atr") or {}).get(p)})
    return {"z": {c: round(z[c], 2) for c in CCYS}, "picks": picks, "close": snap.get("day")}


def close_trade(t, px, at, why):
    d = 1 if t["side"] == "BUY" else -1
    t.update(exit=px, exitAt=at, why=why, status="closed")
    t["R"] = round(d * (px - t["entry"]) / (STOP_ATR * t["atr"]) - COST_ATR / STOP_ATR, 3)


def mark(t, px, at):
    d = 1 if t["side"] == "BUY" else -1
    t.update(last=px, lastAt=at)
    t["R"] = round(d * (px - t["entry"]) / (STOP_ATR * t["atr"]) - COST_ATR / STOP_ATR, 3)


def run_fx(out, rows, now):
    fx = out["fx"]
    today = server_dt(now).date().isoformat()
    # 1) completed server days from the price log -> D1 bars -> indicators + end-of-day snapshot
    days = {}
    for r in rows:
        sd = server_dt(r["t"])
        if sd.weekday() >= 5:
            continue
        days.setdefault(sd.date().isoformat(), []).append(r)
    for day in sorted(days):
        if day <= fx["day"] or day >= today:
            continue
        rs = days[day]
        bars = {}
        for p in fx["ind"]:
            xs = [r["p"][p] for r in rs if isinstance(r["p"].get(p), (int, float)) and r["p"][p] > 0]
            if xs:
                bars[p] = (xs[0], max(xs), min(xs), xs[-1])
        if len(bars) < len(fx["ind"]) or not any(b[1] > b[2] for b in bars.values()):
            continue          # holiday / feed gap: no bar (MT5 shows none either)
        for p, b in bars.items():
            fold_bar(fx["ind"][p], *b)
        fx["day"] = day
        snapshot(fx, day)
    sn = server_dt(now).date()
    cur_week = (monday(sn) + dt.timedelta(days=7 if sn.weekday() >= 5 else 0)).isoformat()   # weekend: next week
    finalize_weeks(fx, cur_week)
    # 2) new paper weeks: signal at the close of the week before
    for sig_week, _ in fx["ret"]:
        nw = (dt.date.fromisoformat(sig_week) + dt.timedelta(days=7)).isoformat()
        if nw < START_WEEK or nw in out["weeks"] or nw > cur_week:
            continue
        sig = fx_signal(fx, sig_week)
        if not sig:
            continue
        out["weeks"][nw] = {"fx": sig}
        for pk in sig["picks"]:
            if pk["take"] and pk["atr"]:
                out["trades"].append({"id": "FX-%s-%s" % (nw, pk["pair"]), "mkt": "FX", "week": nw, "pair": pk["pair"],
                                      "side": pk["side"], "sig": pk["gap"], "atr": pk["atr"], "status": "pending"})
    # 3) entries, stops and exits on the logged prices
    for t in out["trades"]:
        if t["mkt"] != "FX" or t["status"] == "closed":
            continue
        d = 1 if t["side"] == "BUY" else -1
        mon = dt.date.fromisoformat(t["week"])
        for r in rows:
            sd = server_dt(r["t"])
            if sd.date() < mon or sd.weekday() >= 5 or r["t"] <= t.get("seen", 0):
                continue
            if monday(sd.date()) != mon:
                break
            px = r["p"].get(t["pair"])
            if not isinstance(px, (int, float)) or px <= 0:
                continue
            t["seen"] = r["t"]
            at = iso(r["t"])
            if t["status"] == "pending":
                t.update(entry=px, entryAt=at, stop=round(px - d * STOP_ATR * t["atr"], 6), status="open")
            if (d > 0 and px <= t["stop"]) or (d < 0 and px >= t["stop"]):
                close_trade(t, t["stop"], at, "STOP")
                break
            mark(t, px, at)
        if t["status"] == "open" and week_over(mon, now):
            close_trade(t, t["last"], t["lastAt"], "FRIDAY")
        elif t["status"] == "pending" and week_over(mon, now):
            t.update(status="closed", why="NO PRICE", R=0.0)


def fetch_daily(sym):
    url = "https://query1.finance.yahoo.com/v8/finance/chart/%s?range=2y&interval=1d" % urllib.request.quote(sym)
    req = urllib.request.Request(url, headers={"User-Agent": "Mozilla/5.0"})
    with urllib.request.urlopen(req, timeout=25) as r:
        res = json.load(r)["chart"]["result"][0]
    off = (res.get("meta") or {}).get("gmtoffset") or 0
    q = res["indicators"]["quote"][0]
    bars = []
    for i, t in enumerate(res["timestamp"]):
        o, h, l, c = q["open"][i], q["high"][i], q["low"][i], q["close"][i]
        if None in (o, h, l, c):
            continue
        bars.append({"d": dt.datetime.fromtimestamp(t + off, dt.timezone.utc).date(), "o": o, "h": h, "l": l, "c": c, "t": t})
    return bars


def run_index(out, now, fetch=fetch_daily):
    st = out.setdefault("idx", {})
    for key, cfg in IDX.items():
        S = st.setdefault(key, {})
        if S.get("fetchedAt") and now - S["fetchedAt"] < FETCH_EVERY:
            continue
        S["fetchedAt"] = now
        try:
            bars = fetch(cfg["sym"])
        except Exception as e:  # noqa: BLE001 - network/format: keep the old trades, retry next time
            print("reversal: fetch failed", cfg["sym"], e)
            continue
        if len(bars) < 60:
            continue
        # ATR14 per bar (as of that bar's close)
        atr, trs = [], []
        for i, b in enumerate(bars):
            pc = bars[i - 1]["c"] if i else None
            trs.append(b["h"] - b["l"] if pc is None else max(b["h"] - b["l"], abs(b["h"] - pc), abs(b["l"] - pc)))
            atr.append(sum(trs[-14:]) / 14 if len(trs) >= 14 else None)
        weeks = {}
        for i, b in enumerate(bars):
            weeks.setdefault(monday(b["d"] + dt.timedelta(days=1 if b["d"].weekday() == 6 else 0)), []).append(i)
        wl = sorted(weeks)
        closes = [bars[weeks[w][-1]]["c"] for w in wl]
        S["last"] = {"px": bars[-1]["c"], "at": iso(bars[-1]["t"])}
        sigs = {}
        for i in range(STD_N + 1, len(wl)):
            nw = wl[i]
            lr = [math.log(closes[j] / closes[j - 1]) for j in range(i - STD_N, i)]
            z = lr[-1] / std(lr)
            sigs[nw.isoformat()] = z
        # next week's signal (week just finished, shown before Monday's open)
        if week_over(wl[-1], now) and len(wl) > STD_N + 1:
            lr = [math.log(closes[j] / closes[j - 1]) for j in range(len(wl) - STD_N, len(wl))]
            sigs[(wl[-1] + dt.timedelta(days=7)).isoformat()] = lr[-1] / std(lr)
        S["z"] = {w: round(z, 2) for w, z in sigs.items() if w >= START_WEEK}
        for w, z in S["z"].items():
            if abs(z) <= cfg["z"]:
                continue
            tid = "%s-%s" % (key, w)
            t = next((x for x in out["trades"] if x["id"] == tid), None)
            if t and t["status"] == "closed":
                continue
            if not t:
                t = {"id": tid, "mkt": key, "week": w, "pair": key, "side": "SELL" if z > 0 else "BUY", "sig": z,
                     "src": cfg["sym"], "status": "pending"}
                out["trades"].append(t)
            idx = weeks.get(dt.date.fromisoformat(w))
            if not idx:
                continue
            a = atr[idx[0] - 1] if idx[0] > 0 else None
            if not a:
                continue
            d = 1 if t["side"] == "BUY" else -1
            b0 = bars[idx[0]]
            t.update(atr=round(a, 4), entry=b0["o"], entryAt=iso(b0["t"]), stop=round(b0["o"] - d * STOP_ATR * a, 4), status="open")
            for j in idx:
                b = bars[j]
                if (d > 0 and b["l"] <= t["stop"]) or (d < 0 and b["h"] >= t["stop"]):
                    close_trade(t, t["stop"], iso(b["t"]), "STOP")
                    break
                mark(t, b["c"], iso(b["t"]))
            if t["status"] == "open" and week_over(dt.date.fromisoformat(w), now):
                close_trade(t, t["last"], t["lastAt"], "FRIDAY")


def main(pub, seed_path, now=None):
    now = now or dt.datetime.now(dt.timezone.utc).timestamp()
    path = os.path.join(pub, "paper_reversal.json")
    out = load(path)
    if not out or not out.get("fx"):
        seed = load(seed_path)
        if not seed:
            print("reversal: no seed")
            return
        out = {"fx": seed["fx"], "weeks": {}, "trades": []}
    rows = sorted((load(os.path.join(pub, "price_log.json")) or {}).get("rows") or [], key=lambda r: r["t"])
    before = json.dumps({k: out.get(k) for k in ("fx", "weeks", "trades", "idx")}, sort_keys=True)
    run_fx(out, rows, now)
    run_index(out, now)
    # next week's FX signal preview (after the Friday close, before the Monday open)
    out["next"] = None
    if out["fx"]["ret"]:
        w = out["fx"]["ret"][-1][0]
        nw = (dt.date.fromisoformat(w) + dt.timedelta(days=7)).isoformat()
        if nw not in out["weeks"]:
            out["next"] = dict(fx_signal(out["fx"], w) or {}, week=nw)
    out["trades"].sort(key=lambda t: (t["week"], t["mkt"], t["pair"]))
    out["rules"] = {"fxZ": FX_Z, "top": TOP, "stopAtr": STOP_ATR, "costAtr": COST_ATR, "std": STD_N,
                    "idx": {k: {"sym": v["sym"], "z": v["z"], "name": v["name"]} for k, v in IDX.items()},
                    "riskPct": RISK_PCT, "example": EXAMPLE, "start": START_WEEK}
    after = json.dumps({k: out.get(k) for k in ("fx", "weeks", "trades", "idx")}, sort_keys=True)
    if after != before or not os.path.exists(path):
        out["updated"] = iso(now)
        with open(path, "w", encoding="utf-8") as f:
            json.dump(out, f, separators=(",", ":"))


if __name__ == "__main__":
    main(sys.argv[1], sys.argv[2])
