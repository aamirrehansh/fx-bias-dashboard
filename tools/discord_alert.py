#!/usr/bin/env python3
"""Discord trade-call cards for NEW 5ers trades (8-Dec-2026, Aamir).

Reads the public 5ers feed (data/live_5ers.json: pair, side, entry, SL, TP only), and for every open position
not posted before, renders a dark/neon card image (headless Chrome) and posts it to the Discord webhook in
env DISCORD_WEBHOOK_5ERS. Nothing from the model (scores, factors, lots, $, risk) is ever shown.

State: <state.json> keeps the keys (pair|open time) already posted. A trade is marked only after Discord
accepted it, so a failed post is retried on the next pass. First run (no state file) posts only trades opened in
the last hour and only records older ones. Trades opened more than MAX_AGE_H hours ago are skipped.

usage:
  discord_alert.py <live_5ers.json> <state.json>          post new trades

DISCORD_WEBHOOK_5ERS may hold several webhook URLs (one per line) to post the same cards to several servers.
  discord_alert.py --sample <out.png> [BUY|SELL|TP|SL]    render a sample card only
  discord_alert.py --test [BUY|SELL]                      post sample cards (open + TP + SL) marked TEST

When a posted trade closes, a result card follows: TP = thanks to ALLAH, SL = thanks + better luck next time.
"""
import datetime as dt, html, json, os, shutil, subprocess, sys, tempfile, urllib.request, uuid

MAX_AGE_H = 6
FIRST_RUN_H = 1
PKT = dt.timezone(dt.timedelta(hours=5))
W, H = 1080, 1080


def pip_size(sym):
    return 0.01 if sym.upper().endswith("JPY") else 0.0001


def digits(sym):
    return 3 if sym.upper().endswith("JPY") else 5


def fmt(sym, v):
    return f"{float(v):.{digits(sym)}f}"


# 9-Dec-2026 (Aamir): PairPulse brand (logo + name) on every card, top-left
BRAND_LOGO = '<svg class="plogo" xmlns="http://www.w3.org/2000/svg" viewBox="0 0 100 100"><defs><linearGradient id="plg" x1="0" y1="0" x2="1" y2="1"><stop offset="0" stop-color="#10283a"/><stop offset="1" stop-color="#090e14"/></linearGradient></defs>\n<rect width="100" height="100" rx="24" fill="url(#plg)"/>\n<circle cx="36" cy="44" r="22" fill="#22d37f" fill-opacity=".9"/>\n<circle cx="64" cy="56" r="22" fill="#6ea8ff" fill-opacity=".85"/>\n<text x="31" y="45" font-family="Segoe UI,Arial" font-weight="800" font-size="22" fill="#06120c" text-anchor="middle" dominant-baseline="middle">€</text>\n<text x="70" y="59" font-family="Segoe UI,Arial" font-weight="800" font-size="22" fill="#071224" text-anchor="middle" dominant-baseline="middle">$</text>\n<path d="M8 52 H30 L36 40 L44 66 L52 30 L58 58 L64 50 H92" fill="none" stroke="#ffffff" stroke-width="4" stroke-linejoin="round" stroke-linecap="round"/></svg>'
BRAND_CSS = (".brand{display:flex;align-items:center;gap:18px}.plogo{width:76px;height:76px;border-radius:18px;"
             "box-shadow:0 0 22px rgba(34,211,127,.35)}.bn{font-size:40px;font-weight:800;letter-spacing:.5px;line-height:1}"
             ".bn b{background:linear-gradient(90deg,#22d37f,#6ea8ff);-webkit-background-clip:text;color:transparent}"
             ".bk{display:flex;align-items:center;gap:10px;font-size:19px;letter-spacing:.28em;font-weight:600;color:#cfd8d6;margin-top:8px}"
             ".bk .dot{width:14px!important;height:14px!important}")
def brand(kind):
    return f'<div class="brand">{BRAND_LOGO}<div><div class="bn">Pair<b>Pulse</b></div><div class="bk"><span class="dot"></span>{kind}</div></div></div>'
AVATAR = "https://aamirrehansh.github.io/fx-bias-dashboard/icons/pp-512.png"


def card_html(t, test=False):
    sym = t["sym"].upper()
    buy = t["side"].upper() == "BUY"
    e, sl, tp = float(t["open"]), float(t["sl"]), float(t["tp"])
    ps = pip_size(sym)
    tp_p, sl_p = abs(tp - e) / ps, abs(e - sl) / ps
    rr = tp_p / sl_p if sl_p else 0
    acc = "#3ef0a8" if buy else "#ff5c7a"
    acc2 = "#a6ffd9" if buy else "#ffb3c1"
    acc_dk = "#0d6e4c" if buy else "#7a1f33"
    word = "BUY" if buy else "SELL"
    sub = "Long position opened" if buy else "Short position opened"
    try:
        when = dt.datetime.strptime(t["since"], "%Y-%m-%dT%H:%M:%SZ").replace(tzinfo=dt.timezone.utc).astimezone(PKT)
        when_s = when.strftime("%d %b %Y · %H:%M PKT")
    except Exception:
        when_s = ""
    # ladder: SL / Entry / TP circles sit under their price boxes
    arrow = ('<path d="M12 19V5M5 12l7-7 7 7"/>' if buy else '<path d="M12 5v14M5 12l7 7 7-7"/>')
    test_chip = '<div class="chip warn">TEST</div>' if test else ""
    tr = t.get("tier", "")
    tier_chip = (f'<div class="chip {"acc" if tr.startswith("Full") else "half"}">{html.escape(tr)}</div>' if tr else "")
    return f"""<!DOCTYPE html><html><head><meta charset="utf-8">
<link rel="preconnect" href="https://fonts.googleapis.com"><link rel="preconnect" href="https://fonts.gstatic.com" crossorigin>
<link href="https://fonts.googleapis.com/css2?family=Outfit:wght@400;500;600;700;800;900&display=block" rel="stylesheet">
<style>
*{{box-sizing:border-box;margin:0;padding:0}}
html,body{{width:{W}px;height:{H}px;overflow:hidden}}
body{{font-family:'Outfit','DejaVu Sans',sans-serif;color:#fff;background:#05080a;position:relative}}
.bg{{position:absolute;inset:0;background:
 radial-gradient(900px 600px at 10% 0%, {acc}26, transparent 60%),
 radial-gradient(700px 500px at 100% 100%, {acc}1c, transparent 60%),
 linear-gradient(180deg,#071110,#030505)}}
.grid{{position:absolute;inset:0;opacity:.07;background-image:linear-gradient(#fff 1px,transparent 1px),linear-gradient(90deg,#fff 1px,transparent 1px);background-size:54px 54px}}
.wrap{{position:absolute;inset:0;padding:58px 62px}}
.top{{display:flex;justify-content:space-between;align-items:center}}{BRAND_CSS}
.lbl{{display:flex;align-items:center;gap:16px;font-weight:600;letter-spacing:.24em;font-size:26px;color:#cfd8d6}}
.dot{{width:22px;height:22px;border-radius:50%;background:{acc};box-shadow:0 0 18px {acc},0 0 4px {acc}}}
.chips{{display:flex;gap:14px}}
.chip{{padding:12px 24px;border-radius:14px;font-weight:700;font-size:26px;border:2px solid #3a3f42;background:#0b0e0f}}
.chip.acc{{border-color:{acc};background:{acc_dk};color:{acc2};box-shadow:0 0 22px {acc}55}}
.chip.half{{border-color:{acc}99;color:{acc2};background:#0b0e0f}}
.chip.warn{{border-color:#e8b93a;color:#ffd36a;background:#2b220a}}
.dir{{display:flex;align-items:center;gap:30px;margin-top:40px}}
.tile{{width:106px;height:106px;border-radius:24px;background:linear-gradient(160deg,{acc2},{acc});display:flex;align-items:center;justify-content:center;box-shadow:0 0 34px {acc}66;border:2px solid {acc2}}}
.tile svg{{width:58px;height:58px;stroke:#04140d;stroke-width:3;fill:none;stroke-linecap:round;stroke-linejoin:round}}
.word{{font-size:46px;font-weight:800;letter-spacing:.42em;color:{acc};text-shadow:0 0 18px {acc}99}}
.sub{{font-size:27px;color:#c9d2d0;margin-top:6px;font-weight:500}}
.pair{{font-size:198px;font-weight:900;line-height:1;margin-top:22px;letter-spacing:-2px;
 background:linear-gradient(180deg,#ffffff 0%,{acc2} 45%,{acc} 100%);-webkit-background-clip:text;color:transparent;
 filter:drop-shadow(0 0 22px {acc}77)}}
.row{{display:flex;gap:22px;margin-top:38px}}
.box{{flex:1;text-align:center;border-radius:28px;padding:26px 28px;background:linear-gradient(180deg,#1a1e1f,#0c0f10);border:2px solid #2a3032}}
.box.e{{border-color:#4a5355}}
.box .k{{font-size:22px;letter-spacing:.2em;color:#9aa5a3;font-weight:600}}
.box .v{{font-size:50px;font-weight:700;margin-top:14px;letter-spacing:.5px}}
.box .p{{font-size:25px;font-weight:600;margin-top:6px}}
.tp .v,.tp .p{{color:#3ef0a8;text-shadow:0 0 14px #3ef0a855}}
.sl .v,.sl .p{{color:#ff5c7a;text-shadow:0 0 14px #ff5c7a55}}
.e .p{{color:#9aa5a3}}
.lad{{position:relative;height:110px;margin:34px 0 0}}
.line{{position:absolute;top:28px;left:15.9%;right:15.9%;height:5px;border-radius:3px;background:linear-gradient(90deg,#ff5c7a 0%,#ff5c7a 50%,#3ef0a8 50%,#3ef0a8 100%);opacity:.85}}
.n{{position:absolute;top:0;transform:translateX(-50%);text-align:center}}
.n i{{display:block;width:60px;height:60px;border-radius:50%;margin:0 auto;border:4px solid;background:#0b0e0f}}
.n b{{display:block;font-size:26px;font-weight:600;margin-top:10px;white-space:nowrap}}
.n.s i{{border-color:#ff5c7a;box-shadow:0 0 18px #ff5c7a88}} .n.s b{{color:#ff8aa0}}
.n.en i{{border-color:#fff;background:#fff;box-shadow:0 0 18px #ffffff88}} .n.en b{{color:#fff}}
.n.t i{{border-color:#3ef0a8;background:#0d6e4c;box-shadow:0 0 18px #3ef0a888}} .n.t b{{color:#3ef0a8}}
.foot{{position:absolute;left:62px;right:62px;bottom:52px;border-radius:24px;padding:22px 30px;border:2px solid #8a6a1c;
 background:linear-gradient(90deg,#2a210b,#171206);display:flex;align-items:center;gap:20px;font-size:27px;font-weight:600;color:#f3c24f}}
.foot svg{{width:40px;height:40px;stroke:#f3c24f;fill:none;stroke-width:2;flex:none}}
</style></head><body><div class="bg"></div><div class="grid"></div><div class="wrap">
<div class="top">{brand("TRADE CALL")}
<div class="chips">{test_chip}<div class="chip">H1</div>{tier_chip}</div></div>
<div class="dir"><div class="tile"><svg viewBox="0 0 24 24">{arrow}</svg></div>
<div><div class="word">{word}</div><div class="sub">{html.escape(sub)}{(' · ' + html.escape(when_s)) if when_s else ''}</div></div></div>
<div class="pair">{html.escape(sym)}</div>
<div class="row">
<div class="box sl"><div class="k">STOP LOSS</div><div class="v">{fmt(sym, sl)}</div><div class="p">−{sl_p:.1f} pips</div></div>
<div class="box e"><div class="k">ENTRY</div><div class="v">{fmt(sym, e)}</div><div class="p">Market</div></div>
<div class="box tp"><div class="k">TAKE PROFIT</div><div class="v">{fmt(sym, tp)}</div><div class="p">+{tp_p:.1f} pips</div></div>
</div>
<div class="lad"><div class="line"></div>
<div class="n s" style="left:15.9%"><i></i><b>SL</b></div>
<div class="n en" style="left:50%"><i></i><b>Entry</b></div>
<div class="n t" style="left:84.1%"><i></i><b>TP</b></div></div>
<div class="foot"><svg viewBox="0 0 24 24"><path d="M12 3 2 21h20L12 3z"/><path d="M12 10v5M12 18v.5"/></svg>
Educational only · Not financial advice · Manage your own risk</div>
</div></body></html>"""


def close_html(c, test=False):
    """Result card when a posted trade closes (8-Dec-2026, Aamir): TP = thanks to ALLAH, SL = thanks + better luck."""
    sym = c["sym"].upper()
    buy = c["side"].upper() == "BUY"
    e, x = float(c["open"]), float(c["close"])
    pips = (x - e if buy else e - x) / pip_size(sym)
    why = str(c.get("why", "")).upper()
    win = why == "TP" or (why != "SL" and pips > 0)
    acc, acc2 = ("#3ef0a8", "#a6ffd9") if win else ("#ff5c7a", "#ffb3c1")
    title = {"TP": "TAKE PROFIT HIT", "SL": "STOP LOSS HIT"}.get(why, "TRADE CLOSED")
    if win:
        l1, l2 = "Alhamdulillah", "All praise and thanks belong to ALLAH ALMIGHTY"
    else:
        l1, l2 = "Alhamdulillah in every condition", "Better luck next time, In sha ALLAH"
    try:
        when = dt.datetime.strptime(c["at"], "%Y-%m-%dT%H:%M:%SZ").replace(tzinfo=dt.timezone.utc).astimezone(PKT)
        when_s = when.strftime("%d %b %Y · %H:%M PKT")
    except Exception:
        when_s = ""
    icon = ('<path d="M5 12.5l4.5 4.5L19 7.5"/>' if win else '<path d="M7 7l10 10M17 7L7 17"/>')
    test_chip = '<div class="chip warn">TEST</div>' if test else ""
    return f"""<!DOCTYPE html><html><head><meta charset="utf-8">
<link href="https://fonts.googleapis.com/css2?family=Outfit:wght@400;500;600;700;800;900&family=Amiri:wght@700&display=block" rel="stylesheet">
<style>
*{{box-sizing:border-box;margin:0;padding:0}}
html,body{{width:{W}px;height:{H}px;overflow:hidden}}
body{{font-family:'Outfit','DejaVu Sans',sans-serif;color:#fff;background:#05080a;position:relative}}
.bg{{position:absolute;inset:0;background:radial-gradient(900px 600px at 10% 0%, {acc}26, transparent 60%),radial-gradient(700px 500px at 100% 100%, {acc}1c, transparent 60%),linear-gradient(180deg,#071110,#030505)}}
.grid{{position:absolute;inset:0;opacity:.07;background-image:linear-gradient(#fff 1px,transparent 1px),linear-gradient(90deg,#fff 1px,transparent 1px);background-size:54px 54px}}
.wrap{{position:absolute;inset:0;padding:58px 62px}}
.top{{display:flex;justify-content:space-between;align-items:center}}{BRAND_CSS}
.lbl{{display:flex;align-items:center;gap:16px;font-weight:600;letter-spacing:.24em;font-size:26px;color:#cfd8d6}}
.dot{{width:22px;height:22px;border-radius:50%;background:{acc};box-shadow:0 0 18px {acc}}}
.chips{{display:flex;gap:14px}}
.chip{{padding:12px 24px;border-radius:14px;font-weight:700;font-size:26px;border:2px solid #3a3f42;background:#0b0e0f}}
.chip.warn{{border-color:#e8b93a;color:#ffd36a;background:#2b220a}}
.dir{{display:flex;align-items:center;gap:30px;margin-top:40px}}
.tile{{width:106px;height:106px;border-radius:24px;background:linear-gradient(160deg,{acc2},{acc});display:flex;align-items:center;justify-content:center;box-shadow:0 0 34px {acc}66;border:2px solid {acc2}}}
.tile svg{{width:62px;height:62px;stroke:#04140d;stroke-width:3;fill:none;stroke-linecap:round;stroke-linejoin:round}}
.word{{font-size:44px;font-weight:800;letter-spacing:.2em;color:{acc};text-shadow:0 0 18px {acc}99}}
.sub{{font-size:27px;color:#c9d2d0;margin-top:6px;font-weight:500}}
.pair{{font-size:170px;font-weight:900;line-height:1;margin-top:22px;letter-spacing:-2px;background:linear-gradient(180deg,#ffffff 0%,{acc2} 45%,{acc} 100%);-webkit-background-clip:text;color:transparent;filter:drop-shadow(0 0 22px {acc}77)}}
.row{{display:flex;gap:22px;margin-top:34px}}
.box{{flex:1;text-align:center;border-radius:28px;padding:24px 20px;background:linear-gradient(180deg,#1a1e1f,#0c0f10);border:2px solid #2a3032}}
.box .k{{font-size:22px;letter-spacing:.2em;color:#9aa5a3;font-weight:600}}
.box .v{{font-size:48px;font-weight:700;margin-top:12px}}
.box.r{{border-color:{acc}aa;box-shadow:0 0 24px {acc}33}} .box.r .v{{color:{acc};text-shadow:0 0 14px {acc}66}}
.dua{{position:absolute;left:62px;right:62px;bottom:52px;border-radius:28px;padding:30px 30px 34px;text-align:center;
 border:2px solid #b8902a;background:linear-gradient(90deg,#2a210b,#171206,#2a210b);box-shadow:0 0 30px #f3c24f22}}
.ar{{font-family:'Amiri',serif;font-size:84px;color:#f7d77a;line-height:1.1;text-shadow:0 0 16px #f3c24f55}}
.l1{{font-size:40px;font-weight:700;color:#f3c24f;margin-top:4px}}
.l2{{font-size:29px;font-weight:500;color:#e9d9a8;margin-top:4px}}
</style></head><body><div class="bg"></div><div class="grid"></div><div class="wrap">
<div class="top">{brand("TRADE RESULT")}<div class="chips">{test_chip}<div class="chip">{'BUY' if buy else 'SELL'}</div></div></div>
<div class="dir"><div class="tile"><svg viewBox="0 0 24 24">{icon}</svg></div>
<div><div class="word">{title}</div><div class="sub">Closed{(' · ' + html.escape(when_s)) if when_s else ''}</div></div></div>
<div class="pair">{html.escape(sym)}</div>
<div class="row">
<div class="box"><div class="k">ENTRY</div><div class="v">{fmt(sym, e)}</div></div>
<div class="box"><div class="k">EXIT</div><div class="v">{fmt(sym, x)}</div></div>
<div class="box r"><div class="k">RESULT</div><div class="v">{'+' if pips >= 0 else '−'}{abs(pips):.1f} pips</div></div>
</div>
<div class="dua"><div class="ar">الحمد لله</div><div class="l1">{html.escape(l1)}</div><div class="l2">{html.escape(l2)}</div></div>
</div></body></html>""", win, pips


def chrome():
    for c in (os.environ.get("CHROME"), "google-chrome", "chromium", "chromium-browser", "/opt/pw-browsers/chromium"):
        if c and (shutil.which(c) or os.path.exists(c)):
            p = shutil.which(c) or c
            if os.path.isdir(p):
                for root, _, files in os.walk(p):
                    if "chrome" in files:
                        return os.path.join(root, "chrome")
                continue
            return p
    raise SystemExit("no Chrome/Chromium found")


def render(t, out_png, test=False, page=None):
    d = tempfile.mkdtemp()
    f = os.path.join(d, "card.html")
    with open(f, "w", encoding="utf-8") as fh:
        fh.write(page or card_html(t, test))
    subprocess.run([chrome(), "--headless=new", "--no-sandbox", "--disable-gpu", "--hide-scrollbars",
                    "--force-device-scale-factor=1", f"--window-size={W},{H}", "--virtual-time-budget=6000",
                    f"--screenshot={out_png}", "file://" + f], check=True, capture_output=True, timeout=90)
    shutil.rmtree(d, ignore_errors=True)


SITE = "https://aamirrehansh.github.io/fx-bias-dashboard/"


def map_line(sym, opened):
    """10-Dec-2026 (Aamir): guiding line with a small link to the trade's PairPulse Trade Map (app opens #map/PAIR/yyyymmddHHMM).
    <url> inside the masked link stops Discord adding a big preview under the card."""
    ts = "".join(ch for ch in str(opened or "") if ch.isdigit())[:12]
    url = SITE + (f"#map/{sym.upper()[:6]}/{ts}" if len(ts) == 12 else "#overview")
    return f"\n-# 🧭 To understand this trade call, visit [PairPulse Trade Map](<{url}>), which explains the fundamental and technical points."


def open_text(t, test=False):
    sym, side = t["sym"].upper(), t["side"].upper()
    icon = "🟢" if side == "BUY" else "🔴"
    tr = f"  ·  {t['tier']}" if t.get("tier") else ""
    return (f"{'[TEST] ' if test else ''}{icon} **{side} {sym}**{tr}  ·  Entry `{fmt(sym, t['open'])}`  ·  "
            f"TP `{fmt(sym, t['tp'])}`  ·  SL `{fmt(sym, t['sl'])}`" + map_line(sym, t.get("since")))


def close_text(c, win, pips, test=False):
    sym, why = c["sym"].upper(), str(c.get("why", "")).upper()
    res = f"{'+' if pips >= 0 else '−'}{abs(pips):.1f} pips"
    t = "[TEST] " if test else ""
    if why == "TP" or (why != "SL" and win):
        head = "✅ **TP HIT**" if why == "TP" else "✅ **CLOSED IN PROFIT**"
        return f"{t}{head} {sym}  ·  {res}\n🤲 Alhamdulillah! All praise and thanks to ALLAH ALMIGHTY 🌙✨🙏" + map_line(sym, c.get("opened"))
    head = "❌ **SL HIT**" if why == "SL" else "⚪ **CLOSED**"
    return f"{t}{head} {sym}  ·  {res}\n🤲 Alhamdulillah in every condition. Better luck next time, In sha ALLAH 🌙💪🍀" + map_line(sym, c.get("opened"))


def post(hooks, text, png):
    """Send to every webhook (8-Dec-2026: secret may list several, one per line). True if any accepted it."""
    if isinstance(hooks, str):
        hooks = [hooks]
    ok = False
    for i, h in enumerate(hooks):
        try:
            ok = post_one(h, text, png) or ok
        except Exception as ex:
            print(f"webhook #{i + 1} failed ->", type(ex).__name__, str(ex)[:120])
    return ok


def post_one(hook, text, png):
    payload = {"content": text, "username": "PairPulse", "avatar_url": AVATAR, "allowed_mentions": {"parse": []},
               "attachments": [{"id": 0, "filename": "trade.png"}]}
    b = uuid.uuid4().hex
    with open(png, "rb") as fh:
        img = fh.read()
    body = (f"--{b}\r\nContent-Disposition: form-data; name=\"payload_json\"\r\nContent-Type: application/json\r\n\r\n"
            + json.dumps(payload) + f"\r\n--{b}\r\nContent-Disposition: form-data; name=\"files[0]\"; filename=\"trade.png\"\r\n"
            "Content-Type: image/png\r\n\r\n").encode() + img + f"\r\n--{b}--\r\n".encode()
    req = urllib.request.Request(hook, data=body, method="POST",
                                 headers={"Content-Type": f"multipart/form-data; boundary={b}", "User-Agent": "fx-trade-call/1.0"})
    with urllib.request.urlopen(req, timeout=30) as r:
        return 200 <= r.status < 300


SAMPLE = {"BUY": {"sym": "EURUSD", "side": "BUY", "open": 1.16245, "sl": 1.16045, "tp": 1.16445, "since": "2026-12-08T09:00:00Z", "tier": "Full band"},
          "SELL": {"sym": "GBPJPY", "side": "SELL", "open": 208.412, "sl": 208.812, "tp": 208.012, "since": "2026-12-08T09:00:00Z", "tier": "Half band"}}


SAMPLE_CLOSE = [dict(SAMPLE["BUY"], close=1.16445, why="TP", opened=SAMPLE["BUY"]["since"], at="2026-12-08T13:20:00Z"),
                dict(SAMPLE["SELL"], close=208.812, why="SL", opened=SAMPLE["SELL"]["since"], at="2026-12-08T12:05:00Z")]


def latest_closed():
    """Most recent closed 5ers trade with SL/TP from the public feed (for --test), or None."""
    try:
        url = "https://raw.githubusercontent.com/aamirrehansh/fx-bias-dashboard/live/data/live_5ers.json"
        with urllib.request.urlopen(urllib.request.Request(url, headers={"User-Agent": "fx-trade-call/1.0"}), timeout=20) as r:
            cl = (json.load(r).get("autoTrade") or {}).get("closed") or []
        cl = [c for c in cl if all(c.get(k) for k in ("sym", "side", "open", "close", "sl", "tp", "opened", "at"))]
        return max(cl, key=lambda c: c["at"]) if cl else None
    except Exception:
        return None


def main(a):
    if a and a[0] == "--sample":
        k = (a[2] if len(a) > 2 else "BUY").upper()
        if k in ("TP", "SL"):
            c = SAMPLE_CLOSE[0 if k == "TP" else 1]
            render(c, a[1], page=close_html(c)[0])
        else:
            render(SAMPLE[k], a[1])
        return 0
    hook = [h for h in os.environ.get("DISCORD_WEBHOOK_5ERS", "").replace(",", " ").split() if h.startswith("http")]
    if a and a[0] == "--test":
        if not hook:
            raise SystemExit("DISCORD_WEBHOOK_5ERS not set")
        png = os.path.join(tempfile.mkdtemp(), "trade.png")
        real = latest_closed()
        if real and not a[1:]:   # 10-Dec: the latest real 5ers trade (marked TEST) so the Trade Map link opens a real trade
            o = {k: real[k] for k in ("sym", "side", "open", "sl", "tp")}
            o["since"] = real["opened"]
            render(o, png, test=True)
            post(hook, open_text(o, True), png)
            page, win, pips = close_html(real, test=True)
            render(real, png, page=page)
            post(hook, close_text(real, win, pips, True), png)
            print("test cards posted for", real["sym"], real["opened"])
            return 0
        for s in (a[1:] or ["BUY", "SELL"]):
            render(SAMPLE[s.upper()], png, test=True)
            post(hook, open_text(SAMPLE[s.upper()], True), png)
        for c in SAMPLE_CLOSE:
            page, win, pips = close_html(c, test=True)
            render(c, png, page=page)
            post(hook, close_text(c, win, pips, True), png)
        print("test cards posted")
        return 0
    if not hook:
        print("DISCORD_WEBHOOK_5ERS not set, no Discord alerts")
        return 0
    feed, state_path = a[0], a[1]
    try:
        A = json.load(open(feed, encoding="utf-8")).get("autoTrade") or {}
        positions, closed = A.get("positions") or [], A.get("closed") or []
    except (OSError, ValueError):
        return 0
    try:
        sent = json.load(open(state_path, encoding="utf-8"))
        first = False
    except (OSError, ValueError):
        sent, first = {"sent": []}, True
    order = list(sent.get("sent", []))
    done = set(order)
    now = dt.datetime.now(dt.timezone.utc)
    changed = first
    for p in positions:
        if not all(p.get(k) for k in ("sym", "side", "open", "sl", "tp", "since")):
            continue  # wait until SL/TP are set
        key = f"{p['sym']}|{p['since']}"
        if key in done:
            continue
        try:
            age = (now - dt.datetime.strptime(p["since"], "%Y-%m-%dT%H:%M:%SZ").replace(tzinfo=dt.timezone.utc)).total_seconds() / 3600
        except ValueError:
            age = 0
        if first and age > FIRST_RUN_H:  # first run: only trades from the last hour are posted
            done.add(key); order.append(key); continue
        if age > MAX_AGE_H:
            done.add(key); order.append(key); changed = True; print("old trade, not posted:", key); continue
        png = os.path.join(tempfile.mkdtemp(), "trade.png")
        try:
            render(p, png)
            if post(hook, open_text(p), png):
                done.add(key); order.append(key); changed = True; print("posted", key)
        except Exception as ex:  # retry next pass
            print("Discord post failed for", key, "->", type(ex).__name__, str(ex)[:200])
    # result cards: only for trades whose opening card was posted
    for c in closed:
        if not all(c.get(k) for k in ("sym", "side", "open", "close", "opened")):
            continue
        okey, ckey = f"{c['sym']}|{c['opened']}", f"C|{c['sym']}|{c['opened']}"
        if ckey in done:
            continue
        if first or okey not in done:
            if first:
                done.add(ckey); order.append(ckey)
            continue
        png = os.path.join(tempfile.mkdtemp(), "result.png")
        try:
            page, win, pips = close_html(c)
            render(c, png, page=page)
            if post(hook, close_text(c, win, pips), png):
                done.add(ckey); order.append(ckey); changed = True; print("posted", ckey)
        except Exception as ex:
            print("Discord post failed for", ckey, "->", type(ex).__name__, str(ex)[:200])
    if changed:
        sent["sent"] = order[-300:]
        with open(state_path, "w", encoding="utf-8") as fh:
            json.dump(sent, fh, separators=(",", ":"))
    return 0


if __name__ == "__main__":
    sys.exit(main(sys.argv[1:]))
