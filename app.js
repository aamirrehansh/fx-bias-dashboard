/* FX Weekly Bias dashboard — offline PWA. Data: data/weeks.js (window.FXDATA), live: data/live.json (MT5 monitor). */
(function () {
  "use strict";
  const D = window.FXDATA || { weeks: [], ccys: [] };
  const CCYS = D.ccys && D.ccys.length ? D.ccys : ["USD", "EUR", "GBP", "JPY", "CHF", "CAD", "AUD", "NZD"];
  const WEEKS = D.weeks.slice().sort((a, b) => a.id.localeCompare(b.id));
  const SHORT = ["TRADE", "RESERVE", "WATCH"];
  const SCORE_LINE = 25;  // Aamir 26-Nov: conviction line after the parts-based Fund/COT/Macro (backtest 2-27 Nov: ~8 pairs/week, 66% hit)
  const LS = {
    get(k, d) { try { const v = localStorage.getItem(k); return v ? JSON.parse(v) : d; } catch (e) { return d; } },
    set(k, v) { try { localStorage.setItem(k, JSON.stringify(v)); } catch (e) { } }
  };
  /* 6-Dec (Aamir): the dashboard link is shared with colleagues. Account data (balances, $ P/L, lots, risk, OneRoyal and FTMO
     trades) no longer goes to this public repo: the EAs upload to the PRIVATE repo, and a GitHub job (.github/workflows/public-live.yml)
     publishes only the public part here (5ers trades with entry/SL/TP, no $). Owner view = a read-only GitHub key saved on this
     device (About tab) that reads the private repo; without it the app is the public view. */
  /* 17-Dec (Aamir): FTMO hidden from the dashboard for now (Auto-trade card, result history, trade charts, Performance).
     The EA keeps uploading live_ftmo.json; set SHOW_FTMO = true to bring it all back. */
  const SHOW_FTMO = true;
  const PUB_REPO = "aamirrehansh/fx-bias-dashboard", PRIV_REPO = "aamirrehansh/fx-bias-private";
  const ownerKey = () => LS.get("fx_owner_key", "");
  let OWNER = !!ownerKey();
  const ghHdr = (raw) => Object.assign(raw ? { Accept: "application/vnd.github.raw+json" } : {}, OWNER ? { Authorization: "Bearer " + ownerKey() } : {});
  if (!OWNER) {   // public view: drop account data an older version of the app cached on this device
    ["fx_liveF", "fx_live5", "fx_live"].forEach((k) => { try { const v = localStorage.getItem(k); if (v && /"balance"|"lots"|"pl"/.test(v)) localStorage.removeItem(k); } catch (e) { } });
    try { Object.keys(localStorage).filter((k) => /^fx_tc_/.test(k)).forEach((k) => { const v = localStorage.getItem(k); if (/OneRoyal|FTMO|"lots"|"pl"/.test(k + (v || ""))) localStorage.removeItem(k); }); } catch (e) { }
  }
  /* 8-Dec (Aamir): visitor counter for the shared public view (GoatCounter, free, no cookies). Only the page address is sent,
     never model data or account data. A device that has ever unlocked the owner view is not counted (fx_nocount), and
     the stats page lives in Aamir's GoatCounter account, not on this dashboard. Empty GC_CODE = counter off. */
  const GC_CODE = "fxbias-aamir";
  if (OWNER || /[?&]nocount\b/.test(location.search)) LS.set("fx_nocount", 1);   // open the link once with ?nocount to exclude a device
  if (GC_CODE && !OWNER && !LS.get("fx_nocount", 0) && /github\.io$/.test(location.hostname)) {
    try { const sc = document.createElement("script"); sc.async = true; sc.src = "https://gc.zgo.at/count.js";
      sc.setAttribute("data-goatcounter", "https://" + GC_CODE + ".goatcounter.com/count"); document.head.appendChild(sc); } catch (e) { }
  }
  const $ = (s, el) => (el || document).querySelector(s);
  const esc = (s) => String(s == null ? "" : s).replace(/[&<>"]/g, (c) => ({ "&": "&amp;", "<": "&lt;", ">": "&gt;", '"': "&quot;" }[c]));
  const isNum = (v) => typeof v === "number" && isFinite(v);
  const f = (v, d = 1) => (isNum(v) ? v.toFixed(d) : "–");
  const sg = (v, d = 1) => (isNum(v) ? (v > 0 ? "+" : "") + v.toFixed(d) : "–");
  const cls = (v, eps = 0) => (!isNum(v) ? "mut" : v > eps ? "up" : v < -eps ? "dn" : "mut");
  const kfmt = (v) => (!isNum(v) ? "–" : Math.abs(v) >= 1000 ? (v / 1000).toFixed(1) + "k" : v.toFixed(0));
  const pipSize = (pair) => (pair.startsWith("XAU") ? 0.1 : pair.endsWith("JPY") ? 0.01 : 0.0001);
  const dirOf = (b) => (b === "BUY" ? 1 : b === "SELL" ? -1 : 0);
  const today = () => new Date().toISOString().slice(0, 10);

  const state = {
    wk: LS.get("fx_wk", null),
    tab: (/^#(overview|keynews|currencies|factors|pairs|news|history|performance|reviews|about)$/.exec(location.hash) || [])[1] || LS.get("fx_tab", "overview"),   // 9-Dec: #reviews etc. links from the static pages
    pairFilter: LS.get("fx_pf", "short"),
    cotCcy: LS.get("fx_cotccy2", "ALL"),
    factor: LS.get("fx_factor", "fund"),
    live: null, liveErr: null, rates: LS.get("fx_rates", { at: 0, data: {} }),
  };
  // merge the bundled price seed (works offline on first open) with anything fetched later
  if (window.FXRATES && window.FXRATES.data) state.rates.data = Object.assign({}, window.FXRATES.data, state.rates.data || {});
  // open on the current week; an older saved pick doesn't survive a new week being published
  if (!WEEKS.find((w) => w.id === state.wk) || state.wk < currentWeekId()) state.wk = currentWeekId();

  function currentWeekId() {
    const t = today();
    let pick = WEEKS[WEEKS.length - 1];
    for (const w of WEEKS) if (addDays(w.start, -2) <= t && !w.missing) pick = w;  // new plan is current from the Saturday before
    return pick ? pick.id : null;
  }
  const week = () => WEEKS.find((w) => w.id === state.wk);
  const prevWeek = (w) => { const i = WEEKS.indexOf(w); for (let j = i - 1; j >= 0; j--) if (!WEEKS[j].missing) return WEEKS[j]; return null; };
  const isCurrent = (w) => w && w.id === currentWeekId() && today() <= addDays(w.end, 2);
  function addDays(iso, n) { const d = new Date(iso + "T00:00:00Z"); d.setUTCDate(d.getUTCDate() + n); return d.toISOString().slice(0, 10); }

  /* ---------- snapshot: plan + intra-week updates + MT5 live ---------- */
  function snapshot(w) {
    const snaps = (w.updates || []).slice();
    const L = state.live;
    if (L && L.week === w.id) snaps.push({ at: L.at, note: "Live (MT5 monitor)", currencies: L.currencies, pairs: L.pairs, news: L.news, live: true, prices: L.prices });
    snaps.sort((a, b) => String(a.at).localeCompare(String(b.at)));
    const last = snaps[snaps.length - 1];
    const cmap = {}; (w.currencies || []).forEach((c) => (cmap[c.ccy] = Object.assign({}, c, { planStrength: c.strength, planNews: c.news })));
    const pmap = {}; (w.pairs || []).forEach((p) => (pmap[p.pair] = Object.assign({}, p, { planScore: p.score, planBias: p.bias })));
    let news = (w.news || []).map((n) => Object.assign({}, n, { planScore: n.score, planForecast: n.forecast }));
    if (last) {
      (last.currencies || []).forEach((c) => { if (cmap[c.ccy]) Object.assign(cmap[c.ccy], pick(c, ["news", "strength", "rank", "fund", "cot", "seas", "macro"])); });
      (last.pairs || []).forEach((p) => { if (pmap[p.pair]) { pmap[p.pair].score = p.score; pmap[p.pair].bias = p.bias || (p.score >= 0 ? "BUY" : "SELL"); } });
      if (last.news && last.news.length) news = mergeNews(news, last.news);
    }
    // 17-Dec (Aamir): live.json sends no Macro, so with the EA snapshot newest the Macro column fell back to the Sunday value,
    // and for up to an hour after a BabyPips pulse push (the EA reloads plan.csv hourly) its strength still holds the old Macro.
    // Use the pulse Macro and move strength / pair scores by the gap between it and the Macro the EA's strength implies.
    const MP = w.macroPulse && w.macroPulse.at && Array.isArray(w.macroPulse.rows) ? w.macroPulse.rows : null;
    if (MP && w.weights && isNum(w.weights.macro)) {
      const wt = w.weights, live = !!(last && last.live), dM = {};
      MP.forEach((r) => {
        const c = cmap[r.ccy]; if (!c || !isNum(r.macro)) return;
        let was = isNum(c.macro) ? c.macro : 0;
        if (live && isNum(c.strength) && wt.macro) {  // the Macro inside the EA's live strength (Fund/News live, COT/Seas plan, + carry)
          const rest = (wt.fund || 0) * (c.fund || 0) + (wt.cot || 0) * (c.cot || 0) + (wt.seas || 0) * (c.seas || 0) + (wt.news || 0) * (c.news || 0);
          was = (c.strength - (wt.carry ? c.carry || 0 : 0) - 100 * rest) / (100 * wt.macro);
        }
        c.macroPlan = isNum(c.macroPlan) ? c.macroPlan : r.macroPlan;
        c.macro = r.macro;
        if (isNum(c.strength) && Math.abs(r.macro - was) > 0.01) { dM[r.ccy] = 100 * wt.macro * (r.macro - was); c.strength += dM[r.ccy]; c.macroFix = dM[r.ccy]; }
      });
      if (Object.keys(dM).length) {
        Object.values(cmap).filter((c) => isNum(c.strength)).sort((a, b) => b.strength - a.strength).forEach((c, i) => (c.rank = i + 1));
        Object.values(pmap).forEach((p) => { const b = p.base || p.pair.slice(0, 3), q = p.quote || p.pair.slice(3), d = (dM[b] || 0) - (dM[q] || 0);
          if (d && isNum(p.score)) { p.score += d; p.bias = p.score >= 0 ? "BUY" : "SELL"; } });
      }
    }
    // 4-Dec (Aamir): releases the EA missed. Fill actuals from the week's MT5 calendar values (name aliases), then
    // a release still without an actual 2h after its time is flagged "late" (it keeps its Sunday score).
    if (L && L.week === w.id && Array.isArray(L.mt5cal)) news = fillFromMt5Cal(news, L.mt5cal);
    const nowMs = Date.now();
    // Aamir 4-Dec (2nd): don't zero a late release, keep its Sunday score and flag it until the actual is read
    news.forEach((n) => { if (!isNum(n.actual) && nowMs > relTime(n) + STALE_MS) n.stale = true; });
    const sized = isSized(w);
    if (sized) news = news.map(sizedPrep);
    // Re-score currencies/pairs from this news list, so a backfilled or stale release moves strength even before the EA reloads the plan
    if ((last || sized) && w.weights && isNum(w.weights.news)) {
      const lc = {}; ((last && last.currencies) || []).forEach((c) => (lc[c.ccy] = c));
      const nw = w.weights.news, minW = w.weights.newsMinW || 2, dS = {};
      Object.values(cmap).forEach((c) => {
        const rows = news.filter((n) => n.ccy === c.ccy && isNum(n.weight)); if (!rows.length) return;
        let f = rows.reduce((a, n) => a + curScore(n), 0) / Math.max(rows.reduce((a, n) => a + n.weight, 0), minW);
        if (sized) f = Math.max(-1, Math.min(1, f));
        // sized rule: compare with the value now in the snapshot (Sunday plan or the EA's +-1 score), so strength follows the new rule
        const was = sized ? (isNum(c.news) ? c.news : null) : lc[c.ccy] && isNum(lc[c.ccy].news) ? lc[c.ccy].news : null;
        if (was === null || Math.abs(f - was) < 1e-6 || !isNum(c.strength)) return;
        dS[c.ccy] = 100 * nw * (f - was); c.news = f; c.strength += dS[c.ccy]; c.newsFix = dS[c.ccy];
      });
      if (Object.keys(dS).length) {
        const st = Object.values(cmap).filter((c) => isNum(c.strength)).sort((a, b) => b.strength - a.strength); st.forEach((c, i) => (c.rank = i + 1));
        Object.values(pmap).forEach((p) => { const b = p.base || p.pair.slice(0, 3), q = p.quote || p.pair.slice(3), d = (dS[b] || 0) - (dS[q] || 0);
          if (d && isNum(p.score)) { p.score += d; p.bias = p.score >= 0 ? "BUY" : "SELL"; } });
      }
    }
    // 2-Dec (Aamir): Fund Bias follows the live Conditional state from the monitor's Investogenie Pulse
    if (L && L.week === w.id && L.pulse && Array.isArray(L.pulse.rows))
      L.pulse.rows.forEach((r) => { const c = cmap[r.ccy]; if (c && r.condState) { c.condStatePlan = c.condState; c.condState = r.condState; if (isNum(r.plus)) c.condPlus = r.plus; if (isNum(r.minus)) c.condMinus = r.minus; } });
    if (w.weights && w.weights.fundMode === "rank")  // Aamir 26-Nov: bias label from Investogenie direction + Latest/Cond confirmation
      Object.values(cmap).forEach((c) => { c.fundBiasOld = c.fundBias; c.fundBias = fundBiasLabel(c); c.fundBiasSun = c.condStatePlan ? fundBiasLabel(Object.assign({}, c, { condState: c.condStatePlan })) : c.fundBias; });
    return { at: last ? last.at : null, note: last ? last.note : null, live: !!(last && last.live), prices: last && last.prices, ccy: cmap, pairs: pmap, news, snaps };
  }
  // Investogenie change sets direction (|chg| < 2 = NEUTRAL); 2-10 = weak move -> WEAK; otherwise both confirm = STRONG, one = plain, none = WEAK
  // Fund Bias cell: Sunday label -> live label when the live Conditional changed it (Aamir 2-Dec)
  function biasMove(c) { return c.fundBiasSun && c.fundBiasSun !== c.fundBias ? `<span class="mut">${esc(c.fundBiasSun)}</span> → ${biasTxt(c.fundBias)}` : biasTxt(c.fundBias); }
  function fundBiasLabel(c) {
    const L = c.investChg;
    if (!isNum(L) || Math.abs(L) < 2) return "NEUTRAL";
    const side = L > 0 ? "BUY" : "SELL";
    const n = (String(c.latestState).toUpperCase() === "CONFIRM") + (String(c.condState).toUpperCase() === "CONFIRM");
    if (n === 0) return "NEUTRAL";  // Aamir 26-Dec: neither Latest nor Conditional confirms -> NEUTRAL, whatever the change size
    if (Math.abs(L) < 10) return "WEAK " + side;
    return n === 2 ? "STRONG " + side : n === 1 ? side : "WEAK " + side;
  }
  function pick(o, ks) { const r = {}; ks.forEach((k) => { if (o[k] !== undefined && o[k] !== null) r[k] = o[k]; }); return r; }
  // release time in UTC ms (plan times are PKT = UTC+5; "All Day" = end of that day)
  const STALE_MS = 2 * 3600e3;
  function relTime(n) { const m = /^(\d{1,2}):(\d{2})$/.exec(String(n.time || "").trim()); return Date.parse(n.date + "T" + (m ? m[1].padStart(2, "0") + ":" + m[2] : "23:59") + ":00Z") - 5 * 3600e3; }
  // MT5 names that differ from the plan's Forex Factory / MQL5 wording (plan name -> MT5 name, after pnorm)
  const MT5_ALIAS = { "chicago pmi": "mni chicago business barometer" };
  const CTRY = (s) => { s = String(s || "").toLowerCase(); return s === "euro area" || s === "eurozone" ? "european union" : s; };
  function fillFromMt5Cal(news, cal) {
    const used = new Set();
    return news.map((n) => {
      if (isNum(n.actual) || !isNum(n.weight)) return n;
      const t0 = relTime(n), cm = /\(([^)]*)\)/.exec(n.event || ""), want = pnorm(n.event), alias = MT5_ALIAS[want] || want, ctry = CTRY(cm && cm[1]);
      const wt = new Set(alias.split(" "));
      let best = null, bs = 0;
      cal.forEach((v) => {
        if (v.ccy !== n.ccy || used.has(v.id) || !isNum(v.actual)) return;
        if (Math.abs(Date.parse(v.utc) - t0) > 3 * 3600e3 && String(n.time || "") !== "All Day") return;
        if (ctry && CTRY(v.country) !== ctry) return;
        const nm = pnorm(v.name), tk = new Set(nm.split(" "));
        if (KEYTOK.some((k) => wt.has(k) !== tk.has(k))) return;
        const inter = [...wt].filter((x) => tk.has(x)).length, sc = nm === alias ? 1 : Math.min(inter / wt.size, inter / tk.size);
        if (sc > bs) { bs = sc; best = v; }
      });
      if (!best || bs < 0.8) return n;
      used.add(best.id);
      const a = best.actual, fc = isNum(n.forecast) ? n.forecast : null;
      if (fc === null || Math.abs(a - fc) >= 10 * Math.max(1, Math.abs(fc))) return n;   // unit mismatch (same guard as the EA)
      return Object.assign({}, n, { actual: a, liveScore: sgnv(a - fc) * (n.polarity || 1) * n.weight, fcSrc: "MT5 calendar '" + best.name + "' (dashboard match)" });
    });
  }
  function mergeNews(base, upd) {
    // 4-Dec: plan.csv drops commas from names (", FF red," -> " FF red "), so key on the name up to the first "*" only
    const key = (n) => (n.date + "|" + n.ccy + "|" + String(n.event || "").toLowerCase().split("*")[0].replace(/[^a-z0-9]+/g, " ").trim());
    const m = {}; upd.forEach((n) => (m[key(n)] = n));
    return base.map((n) => { const u = m[key(n)]; if (!u) return n; const rel = isNum(u.actual);
      const r = Object.assign({}, n, { actual: rel ? u.actual : n.actual, forecast: rel && isNum(u.forecast) ? u.forecast : n.forecast, liveScore: isNum(u.score) ? u.score : null, fcSrc: rel && u.src ? u.src : n.fcSrc }); if (r.liveScore === null && isNum(u.score) && u.score !== n.score) r.liveScore = u.score; return r; });
  }

  /* ---------- alerts ---------- */
  function alertsFor(w) {
    const s = snapshot(w), out = [];
    if (!s.at) return out;
    Object.values(s.pairs).forEach((p) => {
      if (!SHORT.includes(p.tier)) return;
      if (p.planBias && p.bias !== p.planBias) out.push({ lvl: "dn", pair: p.pair, text: `${p.pair}: bias flipped ${p.planBias} → ${p.bias} (score ${sg(p.planScore)} → ${sg(p.score)}). Consider closing / not entering.` });
      else if (isNum(p.planScore) && isNum(p.score)) {
        const d = Math.abs(p.score) - Math.abs(p.planScore);
        if (Math.abs(p.planScore) >= SCORE_LINE && Math.abs(p.score) < SCORE_LINE) out.push({ lvl: "warn", pair: p.pair, text: `${p.pair}: score fell below ${SCORE_LINE} (${sg(p.planScore)} → ${sg(p.score)}). Conviction reduced.` });
        else if (d <= -15) out.push({ lvl: "warn", pair: p.pair, text: `${p.pair}: score weakened ${sg(p.planScore)} → ${sg(p.score)}.` });
        else if (d >= 15) out.push({ lvl: "ok", pair: p.pair, text: `${p.pair}: score strengthened ${sg(p.planScore)} → ${sg(p.score)}.` });
      }
    });
    if (state.live && state.live.week === w.id) (state.live.alerts || []).forEach((a) => out.push({ lvl: a.level || "warn", pair: a.pair, text: String(a.text || "").replace(/^([A-Z]{6}) (BUY|SELL): price/, "Planned $2 $1: price"), at: a.at }));
    // newest first; timed (live EA) alerts above the untimed snapshot summary
    return out.map((a, i) => ({ a, i })).sort((x, y) => (y.a.at ? Date.parse(y.a.at) : -1) - (x.a.at ? Date.parse(x.a.at) : -1) || y.i - x.i).map((x) => x.a);
  }

  /* ---------- rates (ECB daily via frankfurter.dev, cached for offline) ---------- */
  async function loadRates(force) {
    const r = state.rates;
    const start = addDays(WEEKS[0].start, -7), end = today();
    const fresh = Date.now() - (r.at || 0) < 60 * 60 * 1000;
    if (!force && fresh && r.data && Object.keys(r.data).length) return;
    if (!navigator.onLine) return;
    try {
      const url = `https://api.frankfurter.dev/v1/${start}..${end}?base=USD&symbols=EUR,GBP,JPY,CHF,CAD,AUD,NZD`;
      const res = await fetch(url, { cache: "no-store" });
      if (!res.ok) throw new Error("HTTP " + res.status);
      const j = await res.json();
      state.rates = { at: Date.now(), data: Object.assign({}, (window.FXRATES && window.FXRATES.data) || {}, j.rates || {}) };
      LS.set("fx_rates", state.rates);
      render();
    } catch (e) { console.warn("rates", e); }
  }
  const rateDates = () => Object.keys(state.rates.data || {}).sort();
  function price(pair, date) {
    const rr = state.rates.data[date]; if (!rr) return null;
    const b = pair.slice(0, 3), q = pair.slice(3);
    const rb = b === "USD" ? 1 : rr[b], rq = q === "USD" ? 1 : rr[q];
    return rb && rq ? rq / rb : null;
  }
  function weekDates(w) {
    const ds = rateDates();
    const open = ds.filter((d) => d < w.start).pop();
    const inWeek = ds.filter((d) => d >= w.start && d <= w.end);
    return { open, inWeek, close: inWeek[inWeek.length - 1] };
  }
  function livePrice(w, pair) {
    const s = state.live; if (!s || s.week !== w.id || !s.prices) return null;
    return isNum(s.prices[pair]) ? s.prices[pair] : null;
  }
  function pairResult(w, p) {
    const wd = weekDates(w); if (!wd.open) return null;
    const o = price(p.pair, wd.open); if (!o) return null;
    let c = null, src = "", at = wd.close;
    const lp = isCurrent(w) ? livePrice(w, p.pair) : null;
    if (lp) { c = lp; src = "live"; at = state.live.at; }
    else if (wd.close) { c = price(p.pair, wd.close); src = wd.close >= w.end ? "final" : "so far"; }
    if (!c) return null;
    const dir = dirOf(p.planBias || p.bias);
    const pips = ((c - o) / pipSize(p.pair)) * dir;
    const pct = ((c - o) / o) * 100 * dir;
    const path = wd.inWeek.map((d) => ({ d, v: ((price(p.pair, d) - o) / pipSize(p.pair)) * dir }));
    return { open: o, close: c, pips, pct, src, at, path };
  }
  function ccyRealised(w) {
    const wd = weekDates(w); if (!wd.open || !wd.close) return null;
    const a = state.rates.data[wd.open], b = state.rates.data[wd.close];
    const raw = {}; CCYS.forEach((c) => { raw[c] = c === "USD" ? 0 : -Math.log(b[c] / a[c]) * 100; });
    const m = CCYS.reduce((s, c) => s + raw[c], 0) / CCYS.length;
    const out = {}; CCYS.forEach((c) => (out[c] = raw[c] - m));
    return { v: out, final: wd.close >= w.end };
  }
  function ccyWeekMove(w) {
    // Currency move this week: average log % change of its 7 pairs since the previous Friday close (+ = currency stronger).
    const wd = weekDates(w); if (!wd.open) return null;
    const useLive = isCurrent(w) && state.live && state.live.week === w.id && state.live.prices;
    const acc = {}; CCYS.forEach((c) => (acc[c] = []));
    let nLive = 0;
    for (let i = 0; i < CCYS.length; i++) for (let j = i + 1; j < CCYS.length; j++) {
      const a = CCYS[i], b = CCYS[j];
      const p = (w.pairs || []).find((x) => x.pair === a + b || x.pair === b + a); if (!p) continue;
      const o = price(p.pair, wd.open); if (!o) continue;
      let c = useLive ? livePrice(w, p.pair) : null;
      if (c) nLive++; else if (wd.close) c = price(p.pair, wd.close);
      if (!c) continue;
      const ch = Math.log(c / o) * 100;
      acc[p.pair.slice(0, 3)].push(ch); acc[p.pair.slice(3)].push(-ch);
    }
    const v = {}; CCYS.forEach((c) => (v[c] = acc[c].length ? acc[c].reduce((t, x) => t + x, 0) / acc[c].length : null));
    const rank = {}; CCYS.filter((c) => isNum(v[c])).sort((x, y) => v[y] - v[x]).forEach((c, i) => (rank[c] = i + 1));
    if (!Object.keys(rank).length) return null;
    const src = nLive ? "MT5 live prices" : wd.close && wd.close >= w.end ? "ECB final" : "ECB daily so far, " + wd.close;
    return { v, rank, src };
  }
  // 2-Dec (Aamir): currency move TODAY = avg log % change vs the other 7 since the previous D1 close (MT5 server day).
  // Previous closes come from the monitor's D1 bars (setups); missing crosses are derived through the other pairs.
  function ccyDayMove(w) {
    const L = state.live; if (!isCurrent(w) || !L || L.week !== w.id || !L.prices || !Array.isArray(L.setups)) return null;
    const prev = {};
    L.setups.forEach((r) => { const d = r.bars && r.bars.d1; if (Array.isArray(d) && d.length >= 2 && isNum(d[d.length - 2][4])) prev[r.pair] = d[d.length - 2][4]; });
    const val = { USD: 1 }; let grew = true;          // value of each currency in USD at the previous close
    while (grew) { grew = false; Object.entries(prev).forEach(([p, x]) => { const a = p.slice(0, 3), b = p.slice(3);
      if (val[b] && !val[a]) { val[a] = x * val[b]; grew = true; } else if (val[a] && !val[b]) { val[b] = val[a] / x; grew = true; } }); }
    const acc = {}; CCYS.forEach((c) => (acc[c] = []));
    for (let i = 0; i < CCYS.length; i++) for (let j = i + 1; j < CCYS.length; j++) {
      const a = CCYS[i], b = CCYS[j], pair = isNum(L.prices[a + b]) ? a + b : isNum(L.prices[b + a]) ? b + a : null; if (!pair) continue;
      const A = pair.slice(0, 3), B = pair.slice(3), o = prev[pair] || (val[A] && val[B] ? val[A] / val[B] : null); if (!o) continue;
      const ch = Math.log(L.prices[pair] / o) * 100; acc[A].push(ch); acc[B].push(-ch);
    }
    const v = {}; CCYS.forEach((c) => (v[c] = acc[c].length ? acc[c].reduce((t, x) => t + x, 0) / acc[c].length : null));
    const rank = {}; CCYS.filter((c) => isNum(v[c])).sort((x, y) => v[y] - v[x]).forEach((c, i) => (rank[c] = i + 1));
    return Object.keys(rank).length ? { v, rank } : null;
  }
  function spearman(xs, ys) {
    const rk = (a) => { const idx = a.map((v, i) => [v, i]).sort((p, q) => q[0] - p[0]); const r = []; idx.forEach((e, i) => (r[e[1]] = i + 1)); return r; };
    const rx = rk(xs), ry = rk(ys), n = xs.length; let d2 = 0; for (let i = 0; i < n; i++) d2 += (rx[i] - ry[i]) ** 2;
    return 1 - (6 * d2) / (n * (n * n - 1));
  }
  function weekPerf(w) {
    if (w.missing) return null;
    const s = snapshot(w);
    const plan = (w.pairs || []).filter((p) => p.tier === "TRADE").map((p) => ({ p: s.pairs[p.pair], r: pairResult(w, s.pairs[p.pair]) }));
    const watch = (w.pairs || []).filter((p) => p.tier === "WATCH" || p.tier === "RESERVE").map((p) => ({ p: s.pairs[p.pair], r: pairResult(w, s.pairs[p.pair]) }));
    const all = (w.pairs || []).map((p) => ({ p, r: pairResult(w, Object.assign({}, p, { planBias: p.bias })) })).filter((x) => x.r);
    if (!all.length) return { w, plan, watch, none: true };
    const top5 = all.slice().sort((a, b) => Math.abs(b.p.score) - Math.abs(a.p.score)).slice(0, 5);
    const hit = (arr) => (arr.length ? arr.filter((x) => x.r && x.r.pips > 0).length / arr.filter((x) => x.r).length : null);
    const sum = (arr) => arr.reduce((t, x) => t + (x.r ? x.r.pips : 0), 0);
    const real = ccyRealised(w);
    let rho = null;
    if (real && w.currencies && w.currencies.length === 8) rho = spearman(CCYS.map((c) => (w.currencies.find((x) => x.ccy === c) || {}).strength || 0), CCYS.map((c) => real.v[c]));
    const final = all[0].r.src === "final";
    // 3-Dec (Aamir): bias-only hold = every shortlisted pair (TRADE/WATCH/RESERVE or |plan score| >= 25) held in the bias direction all week,
    // split by whether the plan's D1 Dow trend agreed with the bias (D1 unknown for weeks that stored D1 as a %).
    const sl = (w.pairs || []).filter((p) => SHORT.includes(p.tier) || Math.abs(p.score || 0) >= 25).map((p) => ({ p, r: pairResult(w, Object.assign({}, p, { planBias: p.bias })), d1: (p.tech && p.tech.d1) || p.d1 })).filter((x) => x.r);
    const avgP = (a) => (a.length ? a.reduce((t, x) => t + x.r.pct, 0) / a.length : null);
    const want = (x) => (x.p.bias === "BUY" ? "UP" : "DOWN"), known = (x) => x.d1 === "UP" || x.d1 === "DOWN";
    const dW = sl.filter((x) => known(x) && x.d1 === want(x)), dA = sl.filter((x) => known(x) && x.d1 !== want(x));
    const hold = sl.length ? { n: sl.length, hit: sl.filter((x) => x.r.pips > 0).length / sl.length, avg: avgP(sl), pips: sl.reduce((t, x) => t + x.r.pips, 0), dW: avgP(dW), dWn: dW.length, dA: avgP(dA), dAn: dA.length } : null;
    return { w, plan, watch, all, top5, hold, planHit: hit(plan), planPips: sum(plan), watchHit: hit(watch), allHit: hit(all), top5Hit: hit(top5), top5Pips: sum(top5), rho, real, final };
  }

  /* ---------- small renderers ---------- */
  function pill(v, scale = 100) {
    if (!isNum(v)) return `<span class="pill none">–</span>`;
    const x = v * scale, a = Math.abs(x);
    const c = a < 0.5 ? "" : x > 0 ? (a >= 50 ? "up2" : "up") : a >= 50 ? "dn2" : "dn";
    return `<span class="pill ${c}">${x > 0.5 ? "+" : ""}${Math.round(x)}</span>`;
  }
  function rsiPill(v) {
    if (!isNum(v)) return `<span class="mut">–</span>`;
    if (v <= 20) return `<span class="pill up">${v.toFixed(1)}</span>`;
    if (v >= 80) return `<span class="pill dn">${v.toFixed(1)}</span>`;
    return `<span class="b">${v.toFixed(1)}</span>`;
  }
  function bar(v, max = 100) {
    if (!isNum(v)) return "";
    const w = Math.min(50, (Math.abs(v) / max) * 50);
    const left = v >= 0 ? 50 : 50 - w;
    return `<div class="bar"><i style="left:${left}%;width:${w}%;background:${v >= 0 ? "var(--up)" : "var(--dn)"}"></i></div>`;
  }
  const tier = (t) => `<span class="tier ${t || "NO"}">${t === "NO" || !t ? "—" : t}</span>`;
  const biasTxt = (b) => { const u = String(b || "").toUpperCase(); return `<span class="${u.includes("BUY") || u.includes("BULL") ? "up" : u.includes("SELL") || u.includes("BEAR") ? "dn" : "mut"} b">${esc(b || "–")}</span>`; };
  function flagsFor(c) {
    const out = [];
    const comps = [["Fund", c.fund], ["COT", c.cot], ["Seas", c.seas], ["News", c.news], ["Macro", c.macro]];
    const sgn = Math.sign(c.strength || 0);
    const div = comps.filter(([, v]) => isNum(v) && Math.abs(v) > 0.01 && Math.sign(v) === -sgn).length;
    if (c.cotReversal && /REVERSAL/i.test(c.cotReversal)) out.push(`<span class="tag warn">COT ${esc(c.cotReversal.toLowerCase())}</span>`);
    else if (c.rsiExtreme) out.push(`<span class="tag warn">COT RSI ${esc(c.rsiExtreme.toLowerCase())}</span>`);
    if (c.rsiExtreme === "TOP") out.push(`<span class="tag">Contrarian bearish</span>`);
    if (c.rsiExtreme === "BOTTOM") out.push(`<span class="tag">Contrarian bullish</span>`);
    if (div >= 2) out.push(`<span class="tag warn">${div} divergence</span>`);
    else if (div === 1) out.push(`<span class="tag">${div} divergence</span>`);
    if (c.latestState === "OPPOSE" && c.condState === "OPPOSE") out.push(`<span class="tag dn">Latest+Cond oppose</span>`);
    if (isNum(c.planStrength) && isNum(c.strength) && Math.abs(c.strength - c.planStrength) >= 3) out.push(`<span class="tag info">intra-week ${sg(c.strength - c.planStrength)}</span>`);
    return out.join("");
  }
  function spark(vals, w = 120, h = 28) {
    const v = vals.filter(isNum); if (v.length < 2) return "";
    const mn = Math.min(0, ...v), mx = Math.max(0, ...v), r = mx - mn || 1;
    const pts = vals.map((x, i) => (isNum(x) ? `${(i / (vals.length - 1)) * w},${h - ((x - mn) / r) * h}` : null)).filter(Boolean).join(" ");
    const zy = h - ((0 - mn) / r) * h; const last = v[v.length - 1];
    return `<svg width="${w}" height="${h}" class="chart"><line x1="0" x2="${w}" y1="${zy}" y2="${zy}" stroke="var(--line2)"/><polyline fill="none" stroke="${last >= 0 ? "var(--up)" : "var(--dn)"}" stroke-width="2" points="${pts}"/></svg>`;
  }
  function card(title, sub, body, foot) {
    return `<section class="card"><h2>${title}</h2>${sub ? `<p class="sub">${sub}</p>` : ""}${body}${foot ? `<div class="foot">${foot}</div>` : ""}</section>`;
  }

  /* ---------- views ---------- */
  function vOverview(w) {
    if (w.missing) return missing(w);
    const s = snapshot(w), pw = prevWeek(w);
    const cs = Object.values(s.ccy).sort((a, b) => b.strength - a.strength);
    const short = Object.values(s.pairs).filter((p) => SHORT.includes(p.tier)).sort((a, b) => SHORT.indexOf(a.tier) - SHORT.indexOf(b.tier) || Math.abs(b.planScore) - Math.abs(a.planScore));
    const trades = short.filter((p) => p.tier === "TRADE");
    const risk = trades.reduce((t, p) => t + (p.risk || 0), 0);
    const perf = weekPerf(w);
    // same alert text shown once (earliest kept): the monitor can resend after a restart
    const al = ((xs) => { const seen = new Map(); xs.forEach((a) => { const k = a.text, o = seen.get(k); if (!o || (a.at && o.at && a.at < o.at)) seen.set(k, a); }); return xs.filter((a) => seen.get(a.text) === a); })(alertsFor(w));
    let h = hero(w, cs, trades) + `<div class="grid g4">
      <div class="kpi"><div class="l">Week</div><div class="v">${esc(w.label)}</div><div class="s">${s.at ? (s.live ? "Live MT5 data " : "Updated ") + new Date(s.at).toLocaleString() : "Sunday plan"}</div></div>
      ${(() => { // 3-Dec (Aamir): count the trades the EA actually took this week (OneRoyal), risk from each trade's band; other accounts + the Sunday plan underneath
        const wk = new Date(w.id + "T00:00:00Z").getTime() - 2 * 864e5, inWk = (t) => t && new Date(t).getTime() >= wk;
        const cnt = (F) => { const A = F && F.autoTrade; if (!A || (F.week && F.week !== w.id)) return null; const o = (A.positions || []).filter((p) => inWk(p.since)), c = (A.closed || []).filter((x) => inWk(x.opened));
          const rk = (cm) => { const m = /FXBM \S+ (FULL|LOW|FLIP|TREND)/.exec(cm || ""); return !m ? 0 : m[1] === "FULL" ? A.full : m[1] === "LOW" ? A.low : m[1] === "FLIP" ? A.low : A.full; };
          return { n: o.length + c.length, open: o.length, risk: o.reduce((t, p) => t + (+rk(p.comment) || 0), 0) }; };
        if (!OWNER) { const P = cnt(state.live5); if (P) return `<div class="kpi"><div class="l">EA trades this week</div><div class="v">${P.n} <span class="mut" style="font-size:15px">· ${P.open} open</span></div><div class="s">5ers account · plan: ${trades.length} trade, ${short.filter((p) => p.tier === "WATCH").length} watch</div></div>`; }
        const M = OWNER ? cnt(state.live) : null, F5 = cnt(state.live5), FT = cnt(state.liveF);
        const oth = [F5 && `5ers ${F5.n}`, FT && `FTMO ${FT.n}`].concat((state.liveEW || []).map((E) => { const c = cnt(E); return c && c.n ? `${E.account || "EW"} ${c.n}` : ""; })).filter(Boolean).join(" · ");
        return M ? `<div class="kpi"><div class="l">EA trades this week</div><div class="v">${M.n} <span class="mut" style="font-size:15px">· ${M.open} open · ${M.risk.toFixed(1)}% at risk</span></div><div class="s">OneRoyal${oth ? " · " + oth : ""} · plan: ${trades.length} trade, ${short.filter((p) => p.tier === "WATCH").length} watch</div></div>`
          : `<div class="kpi"><div class="l">Trades / risk</div><div class="v">${trades.length} <span class="mut" style="font-size:15px">· ${(risk * 100).toFixed(1)}%</span></div><div class="s">${short.filter((p) => p.tier === "WATCH").length} watch · ${short.filter((p) => p.tier === "RESERVE").length} reserve</div></div>`; })()}
      <div class="kpi"><div class="l">Strongest / weakest</div><div class="v"><span class="up">${cs[0] ? cs[0].ccy : "–"}</span> <span class="mut" style="font-size:15px">vs</span> <span class="dn">${cs[cs.length - 1] ? cs[cs.length - 1].ccy : "–"}</span></div><div class="s">${cs[0] ? sg(cs[0].strength) : ""} / ${cs.length ? sg(cs[cs.length - 1].strength) : ""}</div></div>
      ${(() => { // 3-Dec (Aamir): result of the trades the EA actually took this week, in pips (open = live price, closed = exit price)
        const wk = new Date(w.id + "T00:00:00Z").getTime() - 2 * 864e5, inWk = (t) => t && new Date(t).getTime() >= wk;
        const pipsOf = (sym, side, a, b) => (side === "BUY" ? b - a : a - b) / (String(sym).startsWith("XAU") ? 0.1 : String(sym).slice(0, 6).endsWith("JPY") ? 0.01 : 0.0001);
        const res = (F) => { const A = F && F.autoTrade; if (!A || (F.week && F.week !== w.id)) return null;
          const o = (A.positions || []).filter((p) => inWk(p.since)).map((p) => ({ pips: pipsOf(p.sym, p.side, +p.open, +p.now), pl: +p.pl || 0, open: true }));
          const c = (A.closed || []).filter((x) => inWk(x.opened)).map((x) => ({ pips: pipsOf(x.sym, x.side, +x.open, +x.close), pl: +x.pl || 0, open: false }));
          const all = o.concat(c); return { all, pips: all.reduce((t, x) => t + x.pips, 0), openP: o.reduce((t, x) => t + x.pips, 0), closedP: c.reduce((t, x) => t + x.pips, 0), pl: all.reduce((t, x) => t + x.pl, 0), ccy: A.ccy || "", won: c.filter((x) => (OWNER ? x.pl > 0 : x.pips > 0)).length, nc: c.length }; };
        if (!OWNER) { const P = res(state.live5); if (P && P.all.length) return `<div class="kpi"><div class="l">EA result this week (5ers)</div><div class="v ${cls(P.pips)}">${sg(P.pips, 1)} pips</div><div class="s">open ${sg(P.openP, 1)}p · closed ${sg(P.closedP, 1)}p (${P.won}/${P.nc} won)</div><div class="disc">5ers prop account · live forward test · <a href="performance-methodology.html">past results do not guarantee future results</a></div></div>`; }
        const M = OWNER ? res(state.live) : null, F5 = res(state.live5), FT = res(state.liveF);
        const oth = [F5 && F5.all.length && `5ers ${sg(F5.pips, 0)}p`, FT && FT.all.length && `FTMO ${sg(FT.pips, 0)}p`].concat((state.liveEW || []).map((E) => { const c = res(E); return c && c.all.length ? `${E.account || "EW"} ${sg(c.pips, 0)}p` : ""; })).filter(Boolean).join(" · ");
        if (M && M.all.length) return `<div class="kpi"><div class="l">EA result this week (OneRoyal)</div><div class="v ${cls(M.pips)}">${sg(M.pips, 1)} pips <span class="mut" style="font-size:15px">· ${(M.pl >= 0 ? "+" : "−") + Math.abs(M.pl).toFixed(2)} ${esc(M.ccy)}</span></div><div class="s">open ${sg(M.openP, 1)}p · closed ${sg(M.closedP, 1)}p (${M.won}/${M.nc} won)${oth ? " · " + oth : ""}</div></div>`;
        // 15-Dec (Aamir): with no EA trade this week this card used to read "Plan result +75 pips, 100% of trades in profit", which looked like
        // real trades. It is a hypothetical bias check: each TRADE pick held in the bias direction from last Friday's close to now. Say so.
        const pr = perf ? perf.plan.filter((x) => x.r) : [], nWin = pr.filter((x) => x.r.pips > 0).length;
        return `<div class="kpi"><div class="l">Bias check · not traded</div><div class="v ${pr.length ? cls(perf.planPips) : "mut"}">${pr.length ? sg(perf.planPips, 0) + " pips" : "–"}</div><div class="s">${pr.length ? `${pr.map((x) => x.p.pair).slice(0, 3).join(", ")}${pr.length > 3 ? "…" : ""} held in the bias direction since Fri close · ${nWin}/${pr.length} moving with the bias · EA took no trade` : "Waiting for price data"}</div></div>`; })()}
    </div>`;
    const isKey = (a) => /NEW SETUP|BIAS FLIPPED/.test(a.text);
    const listAl = al.filter((a) => !isKey(a));
    let ab = "";
    if (listAl.length) ab = listAl.map((a) => `<div class="alert ${a.lvl === "ok" ? "ok" : a.lvl === "info" ? "info" : ""}"><div>${a.lvl === "dn" ? "⛔" : a.lvl === "ok" ? "✅" : "⚠️"}</div><div style="flex:1">${esc(a.text)}${fibLine(w, a.pair || ((/\b([A-Z]{6})\b/.exec(a.text) || [])[1]))}</div>${a.at ? `<time>${new Date(a.at).toLocaleTimeString()}</time>` : ""}</div>`).join("");
    else ab = `<div class="alert ok"><div>✅</div><div>No other changes to the shortlisted pairs since the Sunday plan${s.at ? " (last check " + new Date(s.at).toLocaleString() + ")" : ""}.</div></div>`;
    h += vKeyBox(w, al.filter(isKey));
    h += vAutoTrade(w);
    // 4-Dec (Aamir): the all-trades chart list is gone; each open trade / result row has its own chart › (drawer)
    const LS_ = state.live && state.live.week === w.id && Array.isArray(state.live.setups) ? state.live.setups : null;
    const liveOk = (p) => { const r = LS_ && LS_.find((x) => x.pair === p.pair); return r && (r.entry || r.ready); };
    const shown = LS_ ? short.filter((p) => p.tier === "TRADE" || liveOk(p)) : short;
    const hidden = short.length - shown.length;
    h += `<section class="card" style="margin-top:16px"><h2>This week's shortlist<small>${trades.length} trade${LS_ ? ` · ${shown.length - trades.length} watch ready` : ""} · tap a pair for levels</small></h2><p class="sub">Pips from last Friday's ECB fix to the latest price${state.live ? " (MT5 live)" : ""}.${hidden ? ` Trade pairs always shown; watch pairs only when the live gate is ready or at entry. <span class="click" data-go="pairs" style="color:var(--info);text-decoration:underline;cursor:pointer">${hidden} watch pair${hidden === 1 ? "" : "s"} still waiting · see Pairs</span>` : ""}</p><div class="plan">${shown.map((p) => {
      const r = pairResult(w, p);
      return `<div class="pc" data-pair="${p.pair}"><div class="h"><span class="p">${p.pair}</span><span class="d ${p.planBias}">${p.planBias}</span><span class="spacer"></span>${tier(p.tier)}</div>
        <div class="row"><span class="mut">Score at plan (Sunday)</span><b class="${cls(p.planScore * dirOf(p.planBias))}">${sg(p.planScore)}</b></div>
        <div class="row"><span class="mut">Score now</span><b class="${cls((isNum(p.score) ? p.score : p.planScore) * dirOf(p.planBias))}">${sg(isNum(p.score) ? p.score : p.planScore)}</b></div>
        <div class="row"><span class="mut">Risk</span><b>${p.risk ? (p.risk * 100).toFixed(1) + "%" : "–"}</b></div>
        <div class="row"><span class="mut">${p.planBias === "SELL" ? "Sell" : "Buy"} bias move this week <span style="font-size:10.5px">(not a trade)</span></span><b class="${r ? cls(r.pips) : "mut"}">${r ? sg(r.pips, 0) + " pips" : "–"}</b></div>
        ${r && r.path.length > 1 ? `<div style="margin-top:6px">${spark(r.path.map((x) => x.v), 260, 26)}</div>` : ""}
        <div class="meta">${liveGate(w, p)}${p.timing && p.timing !== "-" ? `<div class="mut" style="font-size:11px">${esc(p.timing)}</div>` : ""}</div></div>`;
    }).join("") || `<div class="empty">No shortlisted pairs this week.</div>`}</div></section>`;
    h += `<div class="grid g2 g2cs" style="margin-top:16px">${card("Alerts", "Shortlisted pairs whose score or bias changed after news releases", ab, state.live ? "" : "Live alerts need the MT5 monitor EA running (see About). Without it, this shows saved intra-week updates only.")}`;
    h += card("Currency strength", "Live score vs the Sunday plan, and last week", `<div class="tw"><table><thead><tr><th>#</th><th>CCY</th><th class="r">${state.live && state.live.week === w.id ? "Live" : "Score"}</th><th>Strength</th><th class="r">Sunday</th><th class="r">Δ since Sun</th><th class="r">Last wk</th><th>Fund Bias</th></tr></thead><tbody>${cs.map((c, i) => {
      const lw = pw && (pw.currencies || []).find((x) => x.ccy === c.ccy);
      const su = (w.currencies || []).find((x) => x.ccy === c.ccy), sun = su && isNum(su.strength) ? su.strength : null, dv = isNum(sun) && isNum(c.strength) ? c.strength - sun : null;
      return `<tr class="click" data-go="currencies"><td class="mut">${i + 1}</td><td class="ccy ${cls(c.strength, 4)}">${c.ccy}</td><td class="r b ${cls(c.strength)}">${sg(c.strength)}</td><td>${bar(c.strength, 70)}</td><td class="r">${isNum(sun) ? sg(sun) : "–"}</td><td class="r b ${isNum(dv) && Math.abs(dv) >= 0.05 ? cls(dv) : "mut"}">${isNum(dv) ? (Math.abs(dv) < 0.05 ? "0.0" : (dv > 0 ? "▲ " : "▼ ") + sg(dv)) : "–"}</td><td class="r mut">${lw ? sg(lw.strength) : "–"}</td><td>${biasMove(c)}</td></tr>`;
    }).join("")}</tbody></table></div>`) + `</div>`;
    h += vSetups(w);
    if (OWNER && w.notes && w.notes.length) h += `<section class="card" style="margin-top:16px"><h2>Notes</h2>${w.notes.map((n) => `<p class="note" style="margin:8px 0">${esc(n)}</p>`).join("")}</section>`;
    return h;
  }

  function vCurrencies(w) {
    if (w.missing) return missing(w);
    const s = snapshot(w), pw = prevWeek(w);
    const cs = Object.values(s.ccy).sort((a, b) => b.strength - a.strength);
    const wt = w.weights || {};
    const pct = (x) => (isNum(x) ? Math.round(x * 100) + "%" : "");
    const mv = ccyWeekMove(w);
    const mvCell = (c) => {
      const x = mv && mv.v[c.ccy]; if (!isNum(x)) return `<span class="mut">–</span>`;
      const sc = c.strength || 0, ok = Math.sign(x) === Math.sign(sc);
      return `<span class="b ${cls(x, 0.02)}">${sg(x, 2)}%</span> <span class="mut" style="font-size:10px">#${mv.rank[c.ccy]}${Math.abs(sc) > 0 ? (ok ? " ✓" : " ✗") : ""}</span>`;
    };
    const dm = ccyDayMove(w);
    const dayCell = (c) => { const x = dm && dm.v[c.ccy]; return isNum(x) ? `<span class="b ${cls(x, 0.02)}">${sg(x, 2)}%</span> <span class="mut" style="font-size:10px">#${dm.rank[c.ccy]}</span>` : `<span class="mut">–</span>`; };
    let h = card("Ranking by layer", `Factor scores −100…+100 · weights Fund ${pct(wt.fund)}, COT ${pct(wt.cot)}, Seas ${pct(wt.seas)}, News ${pct(wt.news)}, Macro ${pct(wt.macro)}${wt.carry ? " · Rate carry ±15 pts" : ""}`,
      `<div class="tw"><table><thead><tr><th>#</th><th>CCY</th><th>Score</th><th class="r">Today</th><th class="r">This week</th><th class="c">Fund</th><th class="c">COT</th><th class="c">Seas</th><th class="c">News</th><th class="c">Macro</th>${wt.carry ? `<th class="c" title="Rate-day carry: points added for 4 weeks after a rate decision that moved the currency 0.5% or more">Carry</th>` : ""}<th>Flags</th></tr></thead><tbody>${cs.map((c, i) => `<tr><td class="mut">${i + 1}</td><td class="ccy ${cls(c.strength, 4)}">${c.ccy}</td><td class="b ${cls(c.strength)}">${sg(c.strength, 1)}</td><td class="r">${dayCell(c)}</td><td class="r">${mvCell(c)}</td><td class="c">${pill(c.fund)}</td><td class="c">${pill(c.cot)}</td><td class="c">${pill(c.seas)}</td><td class="c">${pill(c.news)}${isNum(c.planNews) && c.planNews !== c.news ? `<div class="mut" style="font-size:10px">plan ${Math.round(c.planNews * 100)}</div>` : ""}</td><td class="c">${pill(c.macro)}${isNum(c.macroPlan) && Math.abs(c.macroPlan - c.macro) > 1e-6 ? `<div class="mut" style="font-size:10px">Sun ${Math.round(c.macroPlan * 100)}</div>` : ""}</td>${wt.carry ? `<td class="c">${pill(c.carry || 0, 15)}</td>` : ""}<td class="wrap">${flagsFor(c)}</td></tr>`).join("")}</tbody></table></div>`,
      `Updated · ${s.at ? new Date(s.at).toLocaleString() : w.start + " (Sunday plan)"}` + (dm ? ` · Today = average move against the other 7 since yesterday's MT5 daily close` : "") + (mv ? ` · This week = average move of the currency against the other 7 since last Friday close (${esc(mv.src)}); #rank by move; ✓ = moving with the model score` : ""));
    const rows = cs.map((c) => {
      const lw = pw && (pw.currencies || []).find((x) => x.ccy === c.ccy);
      const ch = lw ? c.strength - lw.strength : null;
      const seas = (c.seas1 || 0) + (c.seas2 || 0);
      return `<tr><td class="ccy">${c.ccy}</td><td class="r b">${sg(c.strength)}</td><td class="r mut">${lw ? sg(lw.strength) : "–"}</td><td class="r ${cls(ch)}">${sg(ch)} ${isNum(ch) ? (ch > 0 ? "▲" : ch < 0 ? "▼" : "–") : ""}</td>
        <td class="r">${f(c.investCurr, 1)}</td><td class="r ${cls(c.investChg)}">${sg(c.investChg, 1)}</td><td class="r ${cls(c.latestNet)}">${sg(c.latestNet, 0)}</td><td class="r ${cls(c.condNet)}">${sg(c.condNet, 0)}</td><td>${biasMove(c)}</td>
        <td class="r ${cls(seas)}">${sg(seas, 0)}</td><td class="r">${kfmt(c.cotCurr)}</td><td class="r mut">${kfmt(c.cotPrev)}</td><td class="r ${cls(c.cotChg)}">${isNum(c.cotChg) ? (c.cotChg > 0 ? "+" : "") + kfmt(c.cotChg) + (c.cotChg > 0 ? " ▲" : " ▼") : "–"}</td>
        <td class="r">${isNum(c.rsi13) ? `${f(c.rsi13, 0)} / ${f(c.rsi26, 0)} / ${f(c.rsi52, 0)}` : "–"}</td><td class="r">${c.rank ? Math.round(c.rank) : "–"}</td></tr>`;
    }).join("");
    h += `<div style="height:16px"></div>` + card("Currency bias", `Investogenie change sets direction; Latest / Conditional (this week's net) confirm · ${esc((w.sources && w.sources.fundamental) || "")}`,
      `<div class="tw fit"><table><thead><tr><th>Currency</th><th class="r">This week</th><th class="r">Last week</th><th class="r">Change</th><th class="r">Investogenie</th><th class="r">Inv. Δ</th><th class="r">Latest net</th><th class="r">Cond net</th><th>Fund Bias</th><th class="r">Seasonality</th><th class="r">Net now</th><th class="r">Net prev</th><th class="r">Net change</th><th class="r">COT RSI 13/26/52</th><th class="r">Rank</th></tr></thead><tbody>${rows}</tbody></table></div>`,
      "Bias = fundamental (Investogenie change vs last week, confirmed by this week's Latest/Conditional net). COT RSI: 20 or below = crowded short (contrarian bullish), 80 or above = crowded long.");
    return h;
  }

  function vInsight(w) {
    const I = window.FXINSIGHT;
    if (!I) return "";
    // running this-week values (MT5 live: [last Fri close, week high, week low, bid]); fallback ECB/live prices via ccyWeekMove
    const L = state.live, run = isCurrent(w) && w.start === I.appliesMonday;
    const wk = run && L && L.week === w.id && L.weekRange ? L.weekRange : null;
    const pipOf = (s) => (s === "USTEC" ? 1 : s === "XAUUSD" ? 0.1 : s.endsWith("JPY") ? 0.01 : 0.0001);
    let mvNow = null, mvSrc = "";
    if (run && wk) {
      const acc = {}; CCYS.forEach((c) => (acc[c] = []));
      for (const [pr, v] of Object.entries(wk)) {
        const a = pr.slice(0, 3), b = pr.slice(3);
        if (!acc[a] || !acc[b] || !(v[0] > 0)) continue;
        const r = Math.log(v[3] / v[0]) * 100; acc[a].push(r); acc[b].push(-r);
      }
      mvNow = {}; CCYS.forEach((c) => (mvNow[c] = acc[c].length ? acc[c].reduce((x, y) => x + y, 0) / acc[c].length : null));
      mvSrc = "MT5 live " + (L.at ? new Date(L.at).toLocaleTimeString([], { hour: "2-digit", minute: "2-digit" }) : "");
    } else if (run) {
      const m = ccyWeekMove(w); if (m) { mvNow = m.v; mvSrc = m.src; }
    }
    const st = I.stretch.map((r) => { const now = mvNow && mvNow[r.ccy], xn = isNum(now) && r["typical %"] ? now / r["typical %"] : null, fs = r["fade side next week"], ok = fs && isNum(now) ? (fs === "BUY" ? now > 0 : now < 0) : null; return `<tr><td class="ccy">${r.ccy}</td><td class="r ${cls(r["move %"])}">${sg(r["move %"], 2)}%</td><td class="r mut">${f(r["typical %"], 2)}%</td><td class="r b ${Math.abs(r["x typical"]) > 2 ? cls(r["x typical"]) : ""}">${sg(r["x typical"], 2)}×</td><td>${r.flag ? `<span class="tag ${r.flag === "STRETCHED" ? "warn" : ""}">${r.flag}</span>` : ""}</td><td class="${r["fade side next week"] === "BUY" ? "up" : r["fade side next week"] === "SELL" ? "dn" : ""} b">${esc(r["fade side next week"] || "")}</td><td class="c">${isNum(r.score) ? pill(r.score / 100) : ""}</td>${run ? `<td class="r b ${cls(now, 0.02)}">${isNum(now) ? sg(now, 2) + "%" : "–"}</td><td class="r">${isNum(xn) ? sg(xn, 2) + "×" : "–"}</td><td class="c">${ok === null ? "" : ok ? '<span class="up b">✓ fading</span>' : '<span class="dn b">✗ extending</span>'}</td>` : ""}</tr>`; }).join("");
    const rg = I.range.map((r) => { const v = wk && wk[r.sym], pp = pipOf(r.sym), so = v ? (v[1] - v[2]) / pp : null, mvp = v ? (v[3] - v[0]) / pp : null, pc = isNum(so) && r["expected week (pips)"] ? (so / r["expected week (pips)"]) * 100 : null; return `<tr><td class="ccy">${r.sym}</td><td class="r b">${f(r["expected week (pips)"], 0)}</td>${wk ? `<td class="r b">${f(so, 0)}</td><td class="r ${isNum(pc) && pc >= 100 ? "dn b" : ""}">${isNum(pc) ? Math.round(pc) + "%" : "–"}</td><td class="r ${cls(mvp)}">${isNum(mvp) ? sg(mvp, 0) : "–"}</td>` : ""}<td class="r">${f(r["last week (pips)"], 0)}</td><td class="r mut">${f(r["10y avg week (pips)"], 0)}</td><td class="r">${f(r["daily ATR14 (pips)"], 0)}</td></tr>`; }).join("");
    return card("Stretch flag (MT5)", `Last week ${esc(I.basedOn)} → applies to ${esc(I.appliesTo)}`, `<div class="tw"><table><thead><tr><th>CCY</th><th class="r">Move vs 7</th><th class="r">Typical swing</th><th class="r">× typical</th><th>Flag</th><th>Fade side</th><th class="c">Score</th>${run ? '<th class="r">This week so far</th><th class="r">× typical now</th><th class="c">Fade working?</th>' : ""}</tr></thead><tbody>${st}</tbody></table></div>`, "A move over 2× the currency's typical weekly swing (last 26 weeks) tends to partly reverse next week: 56% hit, +0.15% average, 2017–2026 MT5 backtest. 1.5–2× = watch. Score = fade side, 100 over 2×, 50 at 1.5–2×; from the 30 Nov plan it replaces Sarmaaya seasonality in the 5% Seasonality slot (Aamir 26-Nov)." + (mvSrc ? ` This week so far = currency move vs the other 7 since last Friday close (${esc(mvSrc)}).` : ""))
      + card("Expected weekly range (MT5)", `Built ${esc(I.built)} from OneRoyal daily bars`, `<div class="tw"><table><thead><tr><th>Symbol</th><th class="r">Expected week</th>${wk ? '<th class="r">Range so far</th><th class="r">% of expected</th><th class="r">Move from Fri close</th>' : ""}<th class="r">Last week</th><th class="r">10y avg week</th><th class="r">Daily ATR14</th></tr></thead><tbody>${rg}</tbody></table></div>`, "Pips (JPY pairs 0.01; gold $0.10; USTEC 1 point). Expected = median weekly high–low of the last 8 weeks. Use for stop and target sizing; it gives no direction." + (wk ? " Range so far / move = this week from MT5 live, refreshed with each monitor upload (~11 min)." : run ? " Range so far appears once FX Bias Monitor (updated 1.08) is uploading." : ""));
  }

  function vFactors(w) {
    if (w.missing) return missing(w);
    const s = snapshot(w);
    const segs = [["fund", "Fundamental"], ["pulse", "Pulse"], ["cot", "COT"], ["seas", "Seasonality"], ["macro", "Macro"]];
    let h = `<div class="toolbar"><div class="seg">${segs.map(([k, l]) => `<button data-factor="${k}" class="${state.factor === k ? "on" : ""}">${l}</button>`).join("")}</div></div>`;
    const cs = CCYS.map((c) => s.ccy[c]).filter(Boolean);
    if (state.factor === "fund") {
      h += card("Fundamental", esc((w.sources && w.sources.fundamental) || ""), `<div class="tw"><table><thead><tr><th>CCY</th><th class="r">Prev Invest</th><th class="r">Curr Invest</th><th class="r">Change</th><th class="r">Strength</th><th class="r">Latest + / −</th><th>Latest</th><th class="r">Cond + / −</th><th>Cond</th><th class="c">Score</th><th>Bias</th></tr></thead><tbody>${cs.map((c) => `<tr><td class="ccy">${c.ccy}</td><td class="r mut">${f(c.investPrev, 2)}</td><td class="r">${f(c.investCurr, 2)}</td><td class="r b ${cls(c.investChg)}">${sg(c.investChg, 2)}</td><td class="r">${f(c.investStrength, 2)}</td><td class="r">${f(c.latestPlus, 0)} / ${f(c.latestMinus, 0)}</td><td>${stateTag(c.latestState)}</td><td class="r">${f(c.condPlus, 0)} / ${f(c.condMinus, 0)}</td><td>${stateTag(c.condState)}</td><td class="c">${pill(c.fund)}</td><td>${biasMove(c)}</td></tr>`).join("")}</tbody></table></div>`, (w.weights && w.weights.fundMode === "rank" ? (() => { const sp = w.weights.fundSplit || { invest: 0.5, latest: 0.25, cond: 0.25 }, pc = (x) => Math.round(x * 100) + "%"; return `Score = ${pc(sp.invest)} Investogenie strength (direction × tier 25/50/75/100 by size of change, 0 under ±2${w.weights.investNeedsConfirm ? "; counts only when Latest or Conditional confirms" : ""}) + ${pc(sp.latest)} Latest strength (net ÷ total) + ${pc(sp.cond)} Conditional strength (net ÷ total), per Aamir ${w.weights.fundSplit ? "21-Dec" : "26-Nov"}. `; })() : "Investogenie change vs last week = primary direction. Latest and Conditional use this week's net only (plus − minus). ") + "Sarmaaya figures are month-to-date and reset on the 1st.");
    } else if (state.factor === "pulse") {
      h += vPulse(w);
    } else if (state.factor === "cot") {
      h += vCOT(w);
    } else if (state.factor === "seas") {
      h += card("Seasonality", "Sarmaaya Seasonality Score 1 and 2 (−10…+10)", `<div class="tw"><table><thead><tr><th>CCY</th><th class="r">Score 1</th><th class="r">Score 2</th><th class="c">Model score</th></tr></thead><tbody>${cs.map((c) => `<tr><td class="ccy">${c.ccy}</td><td class="r ${cls(c.seas1)}">${sg(c.seas1, 0)}</td><td class="r ${cls(c.seas2)}">${sg(c.seas2, 0)}</td><td class="c">${pill(c.seas)}</td></tr>`).join("")}</tbody></table></div>`);
      h += vInsight(w);
    } else if (w.macroPulse && w.macroPulse.rows) {
      h += vMacroPulse(w, cs);
    } else {
      h += card("Macro overlay", esc((w.sources && w.sources.macro) || "Your weekly macro commentary, −2…+2"), `<div class="tw"><table><thead><tr><th>CCY</th><th class="c">Score</th><th>Rationale</th></tr></thead><tbody>${cs.map((c) => `<tr><td class="ccy">${c.ccy}</td><td class="c">${pill(c.macroRaw, 50)}</td><td class="wrap" style="white-space:normal">${esc(c.macroWhy || "")}</td></tr>`).join("")}</tbody></table></div>`);
    }
    return h;
  }
  function vMacroPulse(w, cs) {
    const M = w.macroPulse, start = new Date(w.id + "T00:00:00Z");
    const dn = [0, 1, 2, 3, 4].map((i) => new Date(start.getTime() + i * 864e5).toLocaleDateString("en-GB", { weekday: "short", day: "numeric", timeZone: "UTC" }));
    const dcell = (v) => (v > 0 ? `<span class="tag up">+${v}</span>` : v < 0 ? `<span class="tag dn">−${-v}</span>` : '<span class="mut">·</span>');
    const rows = cs.map((c) => [c, M.rows.find((r) => r.ccy === c.ccy)]).filter((x) => x[1]);
    const asof = M.at ? `Updated ${new Date(M.at).toLocaleString("en-GB", { timeZone: "Asia/Karachi", weekday: "short", day: "numeric", month: "short", hour: "2-digit", minute: "2-digit" })} PKT` : "Sunday scores only";
    // why each daily +1/−1 was given (Aamir 30-Dec): rank of the day + move vs the 8-currency average + BabyPips driver text
    const ord = (n) => n + (n === 1 ? "st" : n === 2 ? "nd" : n === 3 ? "rd" : "th");
    const drv = (e, ccy) => { const m = String(e.drivers || "").replace(/\s*\[auto\]\s*$/, "").split(/;\s*/).find((x) => x.indexOf(ccy + ":") === 0); return m ? m.slice(ccy.length + 1).trim() : ""; };
    const dayWhy = (ccy) => (M.entries || []).filter((e) => e.score && e.score[ccy]).sort((a, b) => String(a.utc).localeCompare(String(b.utc))).map((e) => {
      const v = e.score[ccy], sg = v > 0 ? "+" + v : "−" + -v, dl = dn[e.day] || "";
      if (e.kind !== "recap") return `<div><span class="tag ${v > 0 ? "up" : "dn"}">${dl} ${sg}</span> BabyPips news: ${esc(e.drivers || "")}</div>`;
      let why = v > 0 ? "strongest" : "weakest";
      if (e.rel && isNum(e.rel[ccy])) {
        const o = Object.keys(e.rel).sort((a, b) => (v > 0 ? e.rel[b] - e.rel[a] : e.rel[a] - e.rel[b]));
        const r = e.rel[ccy];
        why = `${ord(o.indexOf(ccy) + 1)} ${why} of 8 in the daily recap (${r > 0 ? "+" : "−"}${Math.abs(r).toFixed(2)}% vs the 8-currency average)`;
      } else why = `among the two ${why} in the daily recap`;
      const d = drv(e, ccy);
      return `<div><span class="tag ${v > 0 ? "up" : "dn"}">${dl} ${sg}</span> ${why}${d ? ": " + esc(d) : ""}.</div>`;
    }).join("");
    const why = (c) => { const d = dayWhy(c.ccy); return `${esc(c.macroWhy || "")}${d ? `<div class="mut" style="margin-top:6px;font-size:.92em;line-height:1.5"><b>Daily pulse:</b>${d}</div>` : ""}`; };
    const tbl = `<div class="tw"><table><thead><tr class="grp"><th></th><th>Sunday</th><th colspan="5">BabyPips daily pulse</th><th colspan="2">Now</th><th></th></tr>
      <tr><th>CCY</th><th class="c">Score</th>${dn.map((d) => `<th class="c">${d}</th>`).join("")}<th class="c">Score</th><th class="c">Model</th><th>Rationale (Sunday + daily)</th></tr></thead>
      <tbody>${rows.map(([c, r]) => `<tr><td class="ccy">${c.ccy}</td><td class="c">${pill(r.sunday, 50)}</td>${r.days.map((v) => `<td class="c">${dcell(v)}</td>`).join("")}<td class="c b">${r.adjRaw !== r.sunday ? `${pill(r.adjRaw, 50)}` : pill(r.adjRaw, 50)}</td><td class="c">${isNum(r.macroPlan) && Math.abs(r.macro - r.macroPlan) > 1e-9 ? `${pill(r.macroPlan)} → ${pill(r.macro)}` : pill(r.macro)}</td><td class="wrap" style="white-space:normal">${why(c)}</td></tr>`).join("")}</tbody></table></div>`;
    const ent = (M.entries || []).slice().sort((a, b) => String(b.utc).localeCompare(String(a.utc)));
    const et = ent.length ? `<div class="tw"><table><thead><tr><th>Posted (PKT)</th><th>Source</th><th>Counted</th><th>Drivers</th></tr></thead><tbody>${ent.map((e) => `<tr><td class="mut">${new Date(e.utc).toLocaleString("en-GB", { timeZone: "Asia/Karachi", weekday: "short", day: "numeric", hour: "2-digit", minute: "2-digit" })}</td><td><a href="${esc(e.url)}" target="_blank" rel="noopener">${e.kind === "recap" ? "Daily recap" : "News"}</a></td><td>${Object.entries(e.score || {}).map(([k, v]) => `<span class="tag ${v > 0 ? "up" : "dn"}">${k} ${v > 0 ? "+" : "−"}${Math.abs(v)}</span>`).join(" ") || '<span class="mut">none</span>'}</td><td class="wrap" style="white-space:normal">${esc(e.drivers || "")}</td></tr>`).join("")}</tbody></table></div>` : `<p class="mut">No BabyPips updates yet this week.</p>`;
    return card("Macro overlay + BabyPips pulse", asof, tbl, `Sunday score = your macro commentary (−2…+2). Each free BabyPips daily recap adds +1 for the two strongest and −1 for the two weakest currencies of the day (move vs USD from its scoreboard, minus the 8-currency average, at least ${M.noise}%), and BabyPips news adds ±1 for a clear policy shift. ${w.weights && w.weights.macroCalc === "blend" ? "Model Macro = 50% Sunday score (÷2) + 50% BabyPips pulse (net ÷ 2, capped ±1), so a full ±100 needs both to agree. Score now shows that value on the −2…+2 scale." : `Score now = Sunday + ${M.step} × pulse, kept within −2…+2. Model = score ÷ 2.`} It flows into strength, pair scores and the MT5 monitor.`)
      + card("BabyPips updates counted", "Free articles only · checked about 4 AM and 6 PM PKT", et);
  }
  function pulseData(w) {
    const L = state.live;
    if (L && L.week === w.id && L.pulse && L.pulse.rows && (!w.pulse || String(L.pulse.at) > String(w.pulse.at))) return Object.assign({ live: true }, L.pulse);
    if (w.pulse) return w.pulse;
    if (!(w.currencies || []).some((c) => isNum(c.condPlus))) return null;
    return { at: null, rows: w.currencies.map((c) => ({ ccy: c.ccy, prevPlus: c.condPlus, prevMinus: c.condMinus, days: [[0, 0], [0, 0], [0, 0], [0, 0], [0, 0]], plus: c.condPlus, minus: c.condMinus,
      lastPct: c.condPlus + c.condMinus ? (100 * c.condPlus) / (c.condPlus + c.condMinus) : null, curPct: c.condPlus + c.condMinus ? (100 * c.condPlus) / (c.condPlus + c.condMinus) : null, gain: 0,
      condStatePrev: c.condState, condState: c.condState, fundPlan: c.fund, fund: c.fund })), events: [] };
  }
  function vPulse(w) {
    const P = pulseData(w);
    if (!P) return card("Investogenie Pulse", "", `<p class="mut">No Conditional counts for this week.</p>`);
    const start = new Date(w.id + "T00:00:00Z");
    const dn = [0, 1, 2, 3, 4].map((i) => { const d = new Date(start.getTime() + i * 864e5); return d.toLocaleDateString("en-GB", { weekday: "short", day: "numeric", timeZone: "UTC" }); });
    const pm = (a) => `<span class="up">${a[0] || 0}</span> / <span class="dn">${a[1] || 0}</span>`;
    const rows = CCYS.map((c) => P.rows.find((r) => r.ccy === c)).filter(Boolean);
    const tbl = `<div class="tw"><table><thead><tr class="grp"><th></th><th colspan="2">Previous (Sunday)</th><th colspan="5">This week + / −</th><th colspan="2">Total</th><th colspan="3">Positive share</th><th colspan="2">Model</th></tr>
      <tr><th>CCY</th><th class="r">+</th><th class="r">−</th>${dn.map((d) => `<th class="c">${d}</th>`).join("")}<th class="r">+</th><th class="r">−</th><th class="r">Last wk</th><th class="r">Now</th><th class="r">Gain</th><th>Cond</th><th class="c">Fund (plan → now)</th></tr></thead>
      <tbody>${rows.map((r) => `<tr><td class="ccy">${r.ccy}</td><td class="r up">${f(r.prevPlus, 0)}</td><td class="r dn">${f(r.prevMinus, 0)}</td>${(r.days || []).map((d) => `<td class="c">${(d[0] || d[1]) ? pm(d) : '<span class="mut">·</span>'}</td>`).join("")}<td class="r b up">${f(r.plus, 0)}</td><td class="r b dn">${f(r.minus, 0)}</td><td class="r mut">${f(r.lastPct, 1)}</td><td class="r">${f(r.curPct, 1)}</td><td class="r b ${cls(r.gain)}">${isNum(r.gain) ? sg(Math.round(r.gain), 0) : "–"}</td><td>${stateTag(r.condState)}${r.condStatePrev && r.condState !== r.condStatePrev ? ` <span class="mut">was ${esc(String(r.condStatePrev).toLowerCase())}</span>` : ""}</td><td class="c">${isNum(r.fund) && isNum(r.fundPlan) && Math.abs(r.fund - r.fundPlan) > 1e-9 ? `${pill(r.fundPlan)} → ${pill(r.fund)}` : pill(r.fund)}</td></tr>`).join("")}</tbody></table></div>`;
    const ev = (P.events || []).slice().sort((a, b) => String(b.utc).localeCompare(String(a.utc)));
    const evt = ev.length ? `<div class="tw"><table><thead><tr><th>Time (PKT)</th><th>CCY</th><th>Event</th><th class="r">Actual</th><th class="r">Previous</th><th class="c">Count</th></tr></thead><tbody>${ev.map((e) => `<tr><td class="mut">${new Date(e.utc).toLocaleString("en-GB", { timeZone: "Asia/Karachi", weekday: "short", hour: "2-digit", minute: "2-digit" })}</td><td class="ccy">${esc(e.ccy)}</td><td>${esc(e.event)}</td><td class="r b">${esc(e.actual)}</td><td class="r mut">${esc(e.previous)}${e.prevFirst ? ` <span style="font-size:11px">(rev. from ${esc(e.prevFirst)})</span>` : ""}</td><td class="c">${e.sign > 0 ? '<span class="tag up">+1</span>' : e.sign < 0 ? '<span class="tag dn">−1</span>' : '<span class="mut">tie</span>'}</td></tr>`).join("")}</tbody></table></div>` : `<p class="mut">No tracked releases yet this week.</p>`;
    const asof = P.at ? `${P.live ? "Live from MT5 monitor" : "Snapshot"} · ${new Date(P.at).toLocaleString("en-GB", { timeZone: "Asia/Karachi", weekday: "short", day: "numeric", month: "short", hour: "2-digit", minute: "2-digit" })} PKT` : "Sunday counts only";
    return card("Investogenie Pulse", asof, tbl, "Same rule as the mentor's Investogenie Pulse sheet. Conditional +/− from Sunday plus each tracked release this week: actual above the previous figure (the revised previous when Forex Factory revised it) = +1, below = −1, tie ignored, flipped for unemployment and claims. Day = PKT date. Total = Sunday + this week (no reset when the month turns). Last wk = Sunday + ÷ Sunday total; Now = total + ÷ total; Gain = (Now ÷ Last wk − 1) × 100. A new Conditional net re-scores the Fundamental layer with the same rules as the workbook, and that flows into strength and pair scores.")
      + card("Releases counted this week", "Tracked event list from Sarmaaya Forex Currency Data (refreshed each Sunday)", evt);
  }
  // Auto-trade card (monitor 1.14): open trades of the EA's magic, trades opened this week, and why each shortlisted pair is / isn't trading
  function vAutoTrade(w) {
    if (!OWNER) { const F = state.live5 && state.live5.autoTrade ? state.live5 : null;
      return F && F.at && Date.now() - new Date(F.at).getTime() < 3 * 86400e3 ? publicTradeBlock(w, F.autoTrade, F.at) : ""; }
    const L = state.live, mcB = "";   // 30-Dec (Aamir): Mentor calls card removed (mentorCallsBlock kept, unused)
    if (!L || L.week !== w.id || !L.autoTrade) return mcB;
    const F = state.live5 && state.live5.autoTrade ? state.live5 : null;
    const fresh = F && F.at && Date.now() - new Date(F.at).getTime() < 3 * 86400e3;
    const T = state.liveF && state.liveF.autoTrade ? state.liveF : null; // 3-Dec: FTMO $100K demo, trend-mode forward test (EA V1.20)
    const freshT = T && T.at && Date.now() - new Date(T.at).getTime() < 3 * 86400e3;
    const ewB = (state.liveEW || []).filter((E) => E.at && Date.now() - new Date(E.at).getTime() < 3 * 86400e3).map((E) => autoTradeBlock(w, E.autoTrade, E.at, false, false, E.ew || {})).join("");
    return mcB + autoTradeBlock(w, L.autoTrade, L.at, true) + (fresh ? autoTradeBlock(w, F.autoTrade, F.at, false) : "") + (freshT ? autoTradeBlock(w, T.autoTrade, T.at, false, true) : "") + ewB;
  }
  // 27-Dec (Aamir): temporary owner-only monitor of the mentor's trade calls (TradeCalls EA), each with an H1 chart
  const mcDp = (p) => (String(p).endsWith("JPY") ? 3 : 5);
  function mentorCallsBlock() {
    const FS = (state.liveTC || []).filter((F) => F && F.at && Date.now() - new Date(F.at).getTime() < 7 * 86400e3);
    if (!FS.length) return "";
    const tagOf = (c) => { const t = c.trade; if (t) return t.open ? ["up", "OPEN"] : [t.profit >= 0 ? "up" : "dn", t.profit >= 0 ? "TP" : "SL"]; return ({ waiting: ["", "WAITING"], armed: ["info", "ARMED"], trigger: ["up", "TRIGGER"], cancelled: ["dn", "CANCELLED"], expired: ["", "EXPIRED"], traded: ["up", "TRADED"] })[c.state] || ["", String(c.state || "").toUpperCase()]; };
    const at = (t) => new Date(t).toLocaleString("en-GB", { timeZone: "Asia/Karachi", weekday: "short", hour: "2-digit", minute: "2-digit" });
    const blocks = FS.map((F, fi) => { const rows = (F.calls || []).map((c, ci) => { const dp = mcDp(c.pair), g = tagOf(c), t = c.trade;
        const tr = t ? `<div class="mut" style="font-size:12px">${t.open ? "Open" : "Closed"} @${(+t.price).toFixed(dp)} · SL ${(+t.sl).toFixed(dp)} · TP ${(+t.tp).toFixed(dp)} · ${(+t.lots).toFixed(2)} lots · <span class="${t.profit >= 0 ? "up" : "dn"}">${sg(t.profit, 2)}</span>${t.exit ? ` · exit ${(+t.exit).toFixed(dp)}` : ""}</div>` : "";
        return `<tr><td class="ccy">${esc(c.pair)}<div><button class="tag info relbtn" data-mc="${fi}|${ci}" title="H1 chart of this call">chart ›</button></div></td><td><span class="tag ${c.side === "BUY" ? "up" : "dn"}">${esc(c.side)}</span></td><td class="r b">${(+c.entry).toFixed(dp)}</td><td class="r">${(+c.arm).toFixed(dp)}</td><td class="r dn">${(+c.sl).toFixed(dp)}</td><td class="r mut">${+c.cancel ? (+c.cancel).toFixed(dp) : "–"}</td><td><span class="tag ${g[0]}">${g[1]}</span><div class="mut" style="font-size:12px">${esc(c.note || "")}</div>${tr}</td></tr>`; }).join("");
      return `<div style="margin-top:8px"><b>${esc(F.account || "")}</b> <span class="mut" style="font-size:12px">risk ${f(F.risk, 2)}% · TP ${f(F.tpR, 1)}R · updated ${esc(at(F.at))} PKT</span>
        <div class="tw"><table><thead><tr><th>Pair</th><th>Side</th><th class="r">Entry (H1 close)</th><th class="r">Arm</th><th class="r">SL level</th><th class="r">Cancel</th><th>Status</th></tr></thead><tbody>${rows}</tbody></table></div></div>`; }).join("");
    return card("Mentor calls", "Temporary: the mentor's shared calls. Arm = price must reach this first; entry = H1 close beyond the entry level; SL beyond the SL level + 0.1 H1 ATR; TP 1R", blocks) + `<div style="height:16px"></div>`;
  }
  function openMcChart(key) {
    const [fi, ci] = key.split("|").map(Number), F = (state.liveTC || []).filter((x) => x && x.at && Date.now() - new Date(x.at).getTime() < 7 * 86400e3)[fi];
    const c = F && (F.calls || [])[ci]; if (!c) return;
    const ch = (F.charts || []).find((x) => x.pair === c.pair), bars = ch && Array.isArray(ch.bars) ? ch.bars.filter((b) => Array.isArray(b) && b.length >= 5).slice(-100) : [];
    const dp = mcDp(c.pair), t = c.trade, W = 860, H = 440, padL = 8, padR = 150, padT = 14, padB = 26;
    const lines = [["Entry", +c.entry, "#6ea8ff"], ["Arm", +c.arm, "#f5c542"], ["SL level", +c.sl, "#ff5c7a"]].concat(+c.cancel ? [["Cancel", +c.cancel, "#9aa3b2"]] : []).concat(t ? [["Fill", +t.price, "#ffffff"], ["SL", +t.sl, "#ff5c7a"], ["TP", +t.tp, "#22d37f"]] : []).filter((x) => isNum(x[1]) && x[1]);
    let svg = `<p class="mut">No H1 bars yet.</p>`;
    if (bars.length) {
      let lo = Math.min(...bars.map((b) => b[3])), hi = Math.max(...bars.map((b) => b[2]));
      lines.forEach((x) => { lo = Math.min(lo, x[1]); hi = Math.max(hi, x[1]); });
      const m = (hi - lo) * 0.05 || 1e-4; lo -= m; hi += m;
      const n = bars.length, cw = (W - padL - padR) / (n + 6), y = (v) => padT + (hi - v) / (hi - lo) * (H - padT - padB);
      let g = "";
      bars.forEach((b, i) => { const x = padL + i * cw + cw / 2, up = b[4] >= b[1], col = up ? "var(--up)" : "var(--dn)";
        g += `<line x1="${x}" x2="${x}" y1="${y(b[2])}" y2="${y(b[3])}" stroke="${col}"/><rect x="${x - cw * 0.35}" y="${Math.min(y(b[1]), y(b[4]))}" width="${cw * 0.7}" height="${Math.max(1, Math.abs(y(b[1]) - y(b[4])))}" fill="${col}"/>`; });
      const LB = []; lines.forEach((x) => { const o = LB.find((q) => Math.abs(q[1] - x[1]) < 1e-9); if (o) o[0] += " / " + x[0]; else LB.push(x.slice()); });   // same price: one line, joined label
      LB.sort((a2, b2) => b2[1] - a2[1]); let lastY = -1e9;
      LB.forEach((x) => { const yy = y(x[1]), ty = Math.max(yy + 4, lastY + 13); lastY = ty; g += `<line x1="${padL}" x2="${W - padR}" y1="${yy}" y2="${yy}" stroke="${x[2]}" stroke-dasharray="5 4"/><text x="${W - padR + 4}" y="${ty}" fill="${x[2]}" font-size="11">${esc(x[0])} ${x[1].toFixed(dp)}</text>`; });
      if (t && t.t0) { const k = bars.findIndex((b) => b[0] * 1000 >= new Date(t.t0).getTime()); if (k >= 0) { const x = padL + k * cw + cw / 2; g += `<line x1="${x}" x2="${x}" y1="${padT}" y2="${H - padB}" stroke="#ffffff" stroke-opacity=".35"/>`; } }
      const d0 = new Date(bars[0][0] * 1000), d1 = new Date(bars[n - 1][0] * 1000), dl = (d) => d.toLocaleString("en-GB", { timeZone: "Asia/Karachi", day: "numeric", month: "short", hour: "2-digit", minute: "2-digit" });
      g += `<text x="${padL}" y="${H - 8}" fill="var(--mut)" font-size="11">${esc(dl(d0))}</text><text x="${W - padR}" y="${H - 8}" fill="var(--mut)" font-size="11" text-anchor="end">${esc(dl(d1))} PKT</text>`;
      svg = `<svg viewBox="0 0 ${W} ${H}" width="100%" style="display:block;background:var(--bg);border:1px solid var(--line);border-radius:12px">${g}</svg>`;
    }
    $("#drawer .panel").classList.add("wide");
    $("#drawer .panel").innerHTML = `<button class="iconbtn close" data-close>Close</button>
      <h2 style="margin:0">${esc(c.pair)} <span class="${c.side === "BUY" ? "up" : "dn"}">${esc(c.side)}</span> <span class="mut" style="font-size:13px">mentor call · ${esc(F.account || "")}</span></h2>
      <p class="mut" style="margin:6px 0 12px">${esc(c.note || c.state || "")} · H1, last MT5 update ${esc(new Date(F.at).toLocaleString("en-GB", { timeZone: "Asia/Karachi", weekday: "short", hour: "2-digit", minute: "2-digit" }))} PKT</p>${svg}
      <p class="mut" style="font-size:12px;margin:10px 0 0">Price must reach Arm first, then an H1 candle close beyond Entry opens the trade at the next H1 open. Reaching Cancel first drops the call.</p>`;
    $("#drawer").classList.add("on");
  }
  // 6-Dec (Aamir): public view = 5ers trades only, with entry / SL / TP and the result in pips. No lots, $, balance or risk.
  const pipsOf = (sym, side, a, b) => (isNum(a) && isNum(b) ? (side === "BUY" ? b - a : a - b) / (String(sym).startsWith("XAU") ? 0.1 : String(sym).slice(0, 6).endsWith("JPY") ? 0.01 : 0.0001) : null);
  function publicTradeBlock(w, A, at) {
    const TT = tradesOf("5ers", A), dp = (s) => (String(s).startsWith("XAU") ? 2 : String(s).slice(0, 6).endsWith("JPY") ? 3 : 5), px = (s, v) => (isNum(+v) && +v ? (+v).toFixed(dp(s)) : "–");
    const cBtn = (T) => (T && tradeAvail(T) ? `<div><button class="tag info relbtn" data-tc="${esc(tcKey(T))}" title="H1 chart of this trade">chart ›</button></div>` : "");
    const tm = (t, d) => (t ? new Date(t).toLocaleString("en-GB", Object.assign({ timeZone: "Asia/Karachi", weekday: "short", hour: "2-digit", minute: "2-digit" }, d ? { day: "numeric", month: "short" } : {})) : "");
    const pp = (v) => (isNum(v) ? `<span class="${v >= 0 ? "up" : "dn"}">${sg(v, 1)}p</span>` : "–");
    const pos = TT.filter((T) => T.open), cl = TT.filter((T) => !T.open);
    const posT = pos.length ? `<div class="tw"><table><thead><tr><th>Pair</th><th>Side</th><th class="r">Entry</th><th class="r">SL</th><th class="r">TP</th><th class="r">Now</th><th class="r">Pips</th><th>Since (PKT)</th></tr></thead><tbody>${pos.map((T) => `<tr><td class="ccy">${esc(T.sym)}${cBtn(T)}</td><td><span class="tag ${T.side === "BUY" ? "up" : "dn"}">${T.side}</span></td><td class="r">${px(T.sym, T.entry)}</td><td class="r dn">${px(T.sym, T.sl)}</td><td class="r up">${px(T.sym, T.tp)}</td><td class="r b">${px(T.sym, T.now)}</td><td class="r b">${pp(pipsOf(T.sym, T.side, T.entry, T.now))}</td><td class="mut">${tm(T.t0)}</td></tr>`).join("")}</tbody></table></div>` : `<div class="mut" style="font-size:13px;margin-top:6px">No open trades.</div>`;
    const wk = new Date(w.id + "T00:00:00Z").getTime() - 2 * 86400e3, thisW = cl.filter((T) => new Date(T.t1).getTime() >= wk);
    const sum = (a) => { const won = a.filter((T) => T.why === "TP" || pipsOf(T.sym, T.side, T.entry, T.close) > 0).length, net = a.reduce((t, T) => t + (pipsOf(T.sym, T.side, T.entry, T.close) || 0), 0); return `${a.length} closed · ${won} won${a.length ? ` (${Math.round((won / a.length) * 100)}%)` : ""} · net <b class="${net >= 0 ? "up" : "dn"}">${sg(net, 1)} pips</b>`; };
    const hKey = "fx_at_hist_pub", hOpen = LS.get(hKey, true) !== false;
    const clT = `<details class="at-st" data-k="${hKey}" ${hOpen ? "open" : ""} style="margin-top:10px"><summary style="cursor:pointer;font-size:13px;padding:6px 2px"><b>Result history</b> <span class="mut">· this week: ${sum(thisW)}${cl.length > thisW.length ? ` · last 35 days: ${sum(cl)}` : ""}</span></summary>${cl.length ? `<div class="tw"><table><thead><tr><th>Closed (PKT)</th><th>Pair</th><th>Side</th><th class="r">Entry</th><th class="r">SL</th><th class="r">TP</th><th>Exit</th><th class="r">Pips</th></tr></thead><tbody>${cl.slice().sort((a, b) => String(b.t1).localeCompare(String(a.t1))).map((T) => `<tr><td class="mut">${tm(T.t1, true)}</td><td class="ccy">${esc(T.sym)}${cBtn(T)}</td><td><span class="tag ${T.side === "BUY" ? "up" : "dn"}">${T.side}</span></td><td class="r">${px(T.sym, T.entry)}</td><td class="r dn">${px(T.sym, T.sl)}</td><td class="r up">${px(T.sym, T.tp)}</td><td><span class="tag ${T.why === "TP" ? "up" : T.why === "SL" ? "dn" : ""}">${esc(T.why || "")}</span></td><td class="r b">${pp(pipsOf(T.sym, T.side, T.entry, T.close))}</td></tr>`).join("")}</tbody></table></div>` : `<div class="mut" style="font-size:12px;margin-top:6px">No closed trades yet.</div>`}<div class="disc">The5ers prop-firm account, automated live forward test. Pips use the platform's fill prices (spread and slippage included; commission and swap not). Full record of every trade on the <a href="#performance" data-tab="performance">Performance</a> tab. Past performance does not guarantee future results.</div></details>`;
    return `<section class="keybox ${pos.length ? "on" : ""}" style="margin-top:16px"><div class="kb-h"><span>🤖 Live trades · 5ers account</span><span class="mut" style="font-weight:500">${A.on === false ? "OFF" : "ON"} · ${pos.length} open</span></div>${posT}${clT}<div class="mut" style="font-size:11.5px;margin-top:8px">Trades the EA takes on the bias plan: after an H1 pullback into the 38.2–61.8% zone, an H1 close back beyond the Fib-break level (23.6% after a 38.2–50% pullback, 38.2% after 50–61.8%, 50% after a 61.8 touch), or an H1 Dow trend flip to the bias with the Alligator open. D1 trend = bias. SL beyond the H1 swing, TP 1R. Results in pips. Closed-trade SL/TP marked from the exit when not recorded.${at ? ` · update ${tm(at)} PKT` : ""}</div></section>`;
  }
  function autoTradeBlock(w, A, at, master, trend, ew) {
    const L = { at };
    const TT = tradesOf(A.account || (master ? "OneRoyal" : trend ? "FTMO" : "5ers"), A);
    const cBtn = (T) => (T && tradeAvail(T) ? `<div><button class="tag info relbtn" data-tc="${esc(tcKey(T))}" title="${T.open ? "Live H1 chart of this trade" : "H1 chart of this trade (frozen one candle after the exit)"}">chart ›</button></div>` : "");
    const copy = !master && A.role === "FOLLOWER", acct = esc(A.account || (master ? "OneRoyal" : "5ers")) + (copy ? " · copies OneRoyal" : master ? "" : ew ? " · Elliott Wave 3" : trend ? " · trend-mode forward test" : " · own signals");
    const pos = Array.isArray(A.positions) ? A.positions : [], op = Array.isArray(A.opened) ? A.opened : [], st = (Array.isArray(A.status) ? A.status : []).map((x) => (ew ? String(x).replace(/, triggered$/, ", entry already used on this count (traded, or fired more than 3 H1 candles ago so too old to take); waiting for a new wave 0-1-2 count") : x));   // 24-Dec (Aamir): EW "triggered" read as a live trigger
    const cur = A.ccy || "", money = (v) => (isNum(v) ? (v >= 0 ? "+" : "−") + Math.abs(v).toFixed(2) + " " + cur : "–");
    const tot = pos.reduce((a, p) => a + (isNum(p.pl) ? p.pl : 0), 0);
    const tm = (t) => (t ? new Date(t).toLocaleString("en-GB", { timeZone: "Asia/Karachi", weekday: "short", hour: "2-digit", minute: "2-digit" }) : "");
    const posT = pos.length ? `<div class="tw"><table><thead><tr><th>Pair</th><th>Side</th><th class="r">Lots</th><th class="r">Open</th><th class="r">SL</th><th class="r">TP</th><th class="r">Now</th><th class="r">P/L</th><th>Since (PKT)</th></tr></thead><tbody>${pos.map((p) => `<tr><td class="ccy">${esc(p.sym)}${cBtn(TT.find((T) => T.open && T.sym === p.sym && T.t0 === p.since))}</td><td><span class="tag ${p.side === "BUY" ? "up" : "dn"}">${p.side}</span></td><td class="r">${p.lots}</td><td class="r">${p.open}</td><td class="r dn">${p.sl}</td><td class="r up">${p.tp}</td><td class="r b">${p.now}</td><td class="r b ${p.pl >= 0 ? "up" : "dn"}">${money(p.pl)}</td><td class="mut">${tm(p.since)}</td></tr>`).join("")}</tbody></table></div>` : `<div class="mut" style="font-size:13px;margin-top:6px">No open auto-trades.</div>`;
    const opT = op.length ? `<div style="margin-top:10px;font-size:13px"><b>${copy ? "Copied this session" : "Opened this session"}</b>${op.slice().reverse().map((o) => `<div class="kb-row ${o.side === "BUY" ? "up" : "dn"}"><span class="kb-ic">🤖</span><div style="flex:1"><b>${esc(o.pair)} ${o.side}</b> ${o.lots} lots @ ${o.price} · <span class="tag">${esc(o.band)} ${o.risk}%</span><br><span class="mut">SL ${o.sl} · TP ${o.tp} · D1 retraced ${isNum(o.d1Ret) ? o.d1Ret.toFixed(0) : "–"}% · ${o.trig === "EW3" ? `Elliott Wave 3 entry (close beyond the 5 candles after wave 2)` : o.trig === "TREND" ? `trend mode: H1 trend = bias` : o.trig === "FLIP" ? `H1 flip + Alligator trigger` : o.trig === "GOLDEN" ? `golden trade: HL / LH sweep + H1 close back (half band)` : o.trig === "COUNTER" ? `counter-trend Fib-break (D1 against the bias), pullback ${isNum(o.trigAt) ? o.trigAt.toFixed(0) : "–"}%` : o.trig === "FIBBREAK" ? `Fib-break trigger, pullback ${isNum(o.trigAt) ? o.trigAt.toFixed(0) : "–"}%` : `trigger at ${isNum(o.trigAt) ? o.trigAt.toFixed(0) : "–"}% of the H1 leg`}</span></div><time>${tm(o.at)}</time></div>`).join("")}</div>` : "";
    // 1.21 (Aamir 3-Dec): result history of closed auto-trades (EA publishes the last 35 days)
    const cl = Array.isArray(A.closed) ? A.closed : null;
    let clT = "";
    if (cl) {
      const wk = new Date(w.id + "T00:00:00Z").getTime() - 2 * 86400e3, thisW = cl.filter((c) => new Date(c.at).getTime() >= wk);
      const sum = (a) => { const net = a.reduce((t, c) => t + (isNum(c.pl) ? c.pl : 0), 0), won = a.filter((c) => c.pl > 0).length; return `${a.length} closed · ${won} won${a.length ? ` (${Math.round((won / a.length) * 100)}%)` : ""} · net <b class="${net >= 0 ? "up" : "dn"}">${money(net)}</b>`; };
      const hKey = "fx_at_hist_" + (A.account || (master ? "m" : "f")), hOpen = LS.get(hKey, true) !== false;
      clT = `<details class="at-st" data-k="${esc(hKey)}" ${hOpen ? "open" : ""} style="margin-top:10px"><summary style="cursor:pointer;font-size:13px;padding:6px 2px"><b>Result history</b> <span class="mut">· this week: ${sum(thisW)}${cl.length > thisW.length ? ` · last 35 days: ${sum(cl)}` : ""}</span></summary>${cl.length ? `<div class="tw"><table><thead><tr><th>Closed (PKT)</th><th>Pair</th><th>Side</th><th class="r">Lots</th><th class="r">Open</th><th class="r">Close</th><th>Exit</th><th class="r">P/L</th></tr></thead><tbody>${cl.map((c) => `<tr><td class="mut">${c.at ? new Date(c.at).toLocaleString("en-GB", { timeZone: "Asia/Karachi", weekday: "short", day: "numeric", month: "short", hour: "2-digit", minute: "2-digit" }) : ""}</td><td class="ccy">${esc(c.sym)}${cBtn(TT.find((T) => !T.open && T.sym === c.sym && T.t0 === c.opened && T.t1 === c.at))}</td><td><span class="tag ${c.side === "BUY" ? "up" : "dn"}">${c.side}</span></td><td class="r">${c.lots}</td><td class="r">${c.open}</td><td class="r">${c.close}</td><td><span class="tag ${c.why === "TP" ? "up" : c.why === "SL" ? "dn" : ""}">${esc(c.why)}</span></td><td class="r b ${c.pl >= 0 ? "up" : "dn"}">${money(c.pl)}</td></tr>`).join("")}</tbody></table></div>` : `<div class="mut" style="font-size:12px;margin-top:6px">No closed auto-trades yet.</div>`}</details>`;
    }
    const nT = st.filter((x) => /TRIGGER|OPENED|in trade/.test(x)).length, nW = st.filter((x) => /waiting/.test(x) && !/TRIGGER/.test(x)).length, nS = st.length - nT - nW;
    const stKey = "fx_at_open_" + (A.account || (master ? "m" : "f")), stOpen = !!LS.get(stKey, false);
    const stT = st.length ? `<details class="at-st" data-k="${esc(stKey)}" ${stOpen ? "open" : ""} style="margin-top:10px"><summary style="cursor:pointer;font-size:13px;padding:6px 2px"><b>Pair status</b> <span class="mut">· ${st.length} pairs · ${nT ? `<span class="warn">${nT} trigger/open</span> · ` : ""}${nW} waiting · ${nS} skipped</span></summary><div class="tw"><table><thead><tr><th>Pair</th><th>Status</th></tr></thead><tbody>${st.map((x) => { const i = x.indexOf(" "), pr = x.slice(0, i), t = x.slice(i + 1), c = /^OPENED|in trade/.test(t) ? "up" : /TRIGGER/.test(t) ? "warn" : /against|flipped|below|failed|beyond/.test(t) ? "mut" : ""; return `<tr><td class="ccy">${esc(pr)}</td><td class="${c}">${esc(t)}</td></tr>`; }).join("")}</tbody></table></div></details>` : `<div class="mut" style="font-size:12px;margin-top:6px">Pair status appears after the next H1 close.</div>`;
    // 15-Dec: FTMO rejected every order with 10017 (trading disabled) / 10044 (close only). Make a broker refusal impossible to miss.
    const RC = { 10017: "trading is disabled on this account", 10044: "the account is close-only", 10018: "market closed", 10019: "not enough money", 10027: "AutoTrading is off in the terminal", 10026: "AutoTrading disabled by the server" };
    const fails = st.map((x) => /order failed (\d+)/.exec(x)).filter(Boolean), fCodes = [...new Set(fails.map((m) => m[1]))];
    const failT = fCodes.length ? `<div class="kb-row dn" style="margin-top:8px"><span class="kb-ic">⛔</span><div style="flex:1"><b>The broker is refusing new orders</b> · ${fCodes.map((c) => `${c}${RC[c] ? ` = ${RC[c]}` : ""}`).join(" · ")}. Triggers fire but no trade can open until this is fixed on the account (for FTMO: trial / demo expired or account ended → start a new one and log the EA into it).</div></div>` : "";
    const head = A.on ? `ON · ${ew ? `RISK ${A.full}% · TP ${isNum(ew.tpR) ? ew.tpR : 1.5}R${isNum(ew.maxDayPct) && ew.maxDayPct > 0 ? ` · day exposure ${isNum(ew.dayRisk) ? ew.dayRisk.toFixed(0) : "–"} / ${isNum(ew.dayLimit) ? ew.dayLimit.toFixed(0) : "–"} ${cur} (${ew.maxDayPct}% cap)` : ""}` : trend ? "TREND" : `FULL ${A.full}% / LOW ${A.low}%`} · ${pos.length} open${pos.length ? " · " + money(tot) : ""}` : "OFF (AutoTradeOn = false)";
    return `<section class="keybox ${pos.length ? "on" : ""}" style="margin-top:16px"><div class="kb-h"><span>🤖 Auto-trade · ${acct}</span><span class="mut" style="font-weight:500">${head}</span></div>${failT}${posT}${clT}${opT}${stT}<div class="mut" style="font-size:11.5px;margin-top:8px">${ew ? `Elliott Wave Planner V4, wave 3 trade only (Aamir 23 Dec). Pairs with Sunday |score| above ${isNum(ew.scoreMin) ? ew.scoreMin : 25}, bias side only; a new entry also needs the live score above ${isNum(ew.scoreMin) ? ew.scoreMin : 25} on that side (live brake${ew.liveBrake === false ? ", feed stale now: Sunday score used" : ""}). Waves 0-1-2 found on H1 (swing 5, wave 2 at least 50% of wave 1, wave 3 must be the longest); entry when an H1 candle closes beyond the high (BUY) / low (SELL) of the 5 candles after wave 2, at the next H1 open. SL 5 pips beyond the start of wave 1, TP ${isNum(ew.tpR) ? ew.tpR : 1.5}R net. News ±30 min, no-hedge guard, open cooling, Friday cutoff.${isNum(ew.maxDayPct) && ew.maxDayPct > 0 ? ` Daily exposure cap: today's closed loss + risk to SL of every open trade on the account + the new trade ≤ ${ew.maxDayPct}% of the day's start balance.` : ""} Backtest 8 plan weeks: 51 trades, 45% win, +0.13R per trade.` : trend ? `Forward test (3 Dec): enters every shortlisted pair (|score| ≥ 25) as soon as the H1 Dow trend agrees with the bias, no pullback wait and no D1 gate, at a fixed small risk. SL beyond the 10-candle H1 swing + 0.1 ATR, TP 1R. Compare with the pullback/flip EAs above and the bias-only hold on Performance.` : `${copy ? "Copies each OneRoyal auto-trade (same pair, side, band, SL and TP) at its own risk. " : master ? "" : "Runs the same rules on its own prices (no copying). "}Triggers: (1) after an H1 pullback into the 38.2–61.8% zone, an H1 body close back beyond the Fib-break level (1.36: deepest 38.2–50% → close beyond 23.6, SL beyond 38.2; deepest 50–61.8% → close beyond 38.2, SL beyond 50; touched 61.8 → close beyond 50, SL beyond 61.8; a 78.6 touch = late; entry next H1 open); (2) 1.18: H1 Dow trend flips to the bias (close beyond the H1 trend-fails level) with the H1 Alligator open the same way (SL beyond the 10-candle H1 swing low/high + 0.1 ATR from 1.19, fixed FLIP risk). D1 trend = bias; 1.29: when the D1 trend is against the bias, trigger (1) only, on the newest bias-direction H1 swing, at the LOW band (counter-trend). FULL band when D1 retraced 23.6–61.8%. SL beyond the H1 swing, TP ${"1R"} net.`} Magic ${A.magic}${isNum(A.balance) ? ` · balance ${A.balance.toFixed(2)} ${cur}` : ""}${L.at ? ` · update ${tm(L.at)} PKT` : ""}.</div></section>`;
  }
  function vKeyBox(w, keyAl) {
    const L = state.live;
    if (!L || L.week !== w.id) return "";
    const entries = (Array.isArray(L.setups) ? L.setups : []).filter((r) => r.entry && r.conv !== false);
    const t = (a) => a.at ? `<time>${new Date(a.at).toLocaleString([], { weekday: "short", hour: "2-digit", minute: "2-digit" })}</time>` : "";
    const pBtn = (pair, side, sl, at) => { const r = (Array.isArray(L.setups) ? L.setups : []).find((x) => x.pair === pair), g = planGone(r, side, at);
      if (g) return `<div style="font-size:12px;margin-top:4px"><span class="tag ${/wick only/.test(g) ? "dn" : "up"}">${/wick only/.test(g) ? "NO TRIGGER" : "TRIGGERED"}</span> <span class="mut">${esc(g)}</span></div>`;
      return r && r.bars && isNum(sl) && at ? `<button class="tag info relbtn" style="margin-top:6px" data-tc="${esc(planKey(pair, side, sl, at))}" title="H1 chart with planned entry, SL and TP (1R), live until one is hit">chart ›</button>` : ""; };
    // 16-Dec: counter-trend entries (H1/D1 against the bias) have no H1 trend-fails SL; the EA's own SL is on the trade chart (Trades), so no setup plan here
    const ctr = (r) => /COUNTER|counter-trend/.test(r.status || "") || r.h1Trend === (r.bias === "BUY" ? "DOWN" : "UP");
    const now = entries.map((r) => `<div class="kb-row up click" data-pair="${esc(r.pair)}"><span class="kb-ic">🎯</span><div style="flex:1"><b>${esc(r.pair)} ${r.bias}</b> <span class="mut">score ${sg(r.score)}</span><br><span>${esc(r.status)}</span>${isNum(r.h1Fail) && !ctr(r) ? ` <span class="mut">· SL beyond ${r.h1Fail}</span>` : ""}${fibLine(w, r.pair)}<div>${ctr(r) ? "" : pBtn(r.pair, r.bias, r.h1Fail, L.at)}</div></div><span class="tag up">ENTRY NOW</span></div>`).join("");
    // NEW SETUP alerts expire once price leaves the entry bracket (H1 pullback 50-61.8%) or crosses the SL level (Aamir 27-Nov)
    const setupState = (a) => {
      const m = /NEW SETUP ([A-Z]{6}) (BUY|SELL)/.exec(a.text); if (!m) return null;
      const pair = m[1], side = m[2], slm = /SL beyond H1 ([0-9.]+)/.exec(a.text), sl = slm ? parseFloat(slm[1]) : null;
      // 4-Dec (Aamir): no trade in the last hours before the weekly close. The EA blocks new entries on Friday from 16:00 UTC (21:00 PKT, FridayCutoffUTC)
      { const d = a.at ? new Date(a.at) : null; if (d && ((d.getUTCDay() === 5 && d.getUTCHours() >= 16) || d.getUTCDay() === 6)) return { exp: true, fake: true, late: true, why: "after the Friday 21:00 PKT cut-off, no new entries before the weekly close" }; }
      // 4-Dec (Aamir): a setup needs an H1 BODY close inside 38.2-61.8 of the bias leg; a wick-only touch (e.g. a news spike) is a false alarm
      const bz = bodyInZone((Array.isArray(L.setups) ? L.setups : []).find((r) => r.pair === pair), side, a.at);
      if (bz && !bz.ok) return { exp: true, fake: true, why: `wick-only touch: ${bz.wick != null ? `wick reached ${bz.wick.toFixed(1)}% but ` : ""}no H1 candle body closed in 38.2–61.8% (deepest close ${bz.close.toFixed(1)}%)` };
      const px = L.prices && isNum(L.prices[pair]) ? L.prices[pair] : null;
      if (isNum(sl) && isNum(px) && (side === "SELL" ? px >= sl : px <= sl)) return { exp: true, why: `price ${px} crossed the SL level ${sl}` };
      const sNow = (Array.isArray(L.setups) ? L.setups : []).find((r) => r.pair === pair);
      if (!sNow) return { exp: true, why: "no longer on the scan (score below threshold)" };
      if (sNow.bias !== side) return { exp: true, why: `bias now ${sNow.bias}` };
      if (isNum(sNow.h1Pct) && (sNow.h1Pct < 38.2 || sNow.h1Pct > 61.8)) return { exp: true, why: `H1 pullback now ${Math.round(sNow.h1Pct)}%, outside 38.2–61.8%` };
      if (!sNow.entry) return { exp: true, why: sNow.status || "entry conditions no longer met" };
      { const g = planGone(sNow, side, a.at); if (g) return /wick only/.test(g) ? { exp: true, fake: true, why: g } : { exp: true, trig: true, why: g }; }
      return { exp: false };
    };
    const hist = keyAl.map((a) => { const st = setupState(a), flip = /BIAS FLIPPED/.test(a.text); return `<div class="kb-row ${flip ? "dn" : st && st.exp && !st.trig ? "exp" : "up"}"><span class="kb-ic">${flip ? "🔄" : st && st.fake ? "🚫" : st && st.trig ? "✅" : st && st.exp ? "⌛" : "🔔"}</span><div style="flex:1">${esc(a.text)}${fibLine(w, (/\b([A-Z]{6})\b/.exec(a.text) || [])[1])}${st && st.exp ? `<div class="mut" style="font-size:12px;margin-top:3px">${st.late ? "No entry" : st.fake ? "False alarm" : st.trig ? "Triggered" : "Expired"}: ${esc(st.why)}</div>` : ""}${(() => { const m = /NEW SETUP ([A-Z]{6}) (BUY|SELL)/.exec(a.text), sl = /SL beyond H1 ([0-9.]+)/.exec(a.text); return m && sl ? `<div>${pBtn(m[1], m[2], parseFloat(sl[1]), a.at)}</div>` : ""; })()}</div>${st ? `<span class="tag ${st.fake ? "dn" : st.trig ? "up" : st.exp ? "" : "up"}">${st.late ? "WEEKLY CLOSE" : st.fake ? "FALSE · WICK ONLY" : st.trig ? "TRIGGERED" : st.exp ? "EXPIRED" : "ACTIVE"}</span>` : ""}${t(a)}</div>`; }).join("");
    const n = entries.length;
    const head = n ? `${n} entry setup${n === 1 ? "" : "s"} ready now` : "No entry setup right now";
    const empty = !now && !hist ? `<div class="mut" style="font-size:13px">The scanner checks every shortlisted pair, plus any pair with a live |score| ≥ 25, at each H1 close. New setups and bias flips will appear here first${L.at ? " · last update " + new Date(L.at).toLocaleTimeString() : ""}.</div>` : "";
    return `<section class="keybox ${n ? "on" : ""}" style="margin-top:16px"><div class="kb-h"><span>🎯 New setups &amp; bias flips</span><span class="mut" style="font-weight:500">${head}</span></div>${now}${hist}${empty}</section>`;
  }
  // Fib in the BIAS direction (Aamir 30-Nov): BUY = swing low -> high, retracement measured down from the high;
  // SELL = swing high -> low, measured up from the low. Leg from MT5 monitor 1.13 (r.d1Leg / r.h1Leg = [lo, hi, loT, hiT]).
  const FIBP = [0, 23.6, 38.2, 50, 61.8, 100];
  // view = true (Fib columns, setup chart, alert line; 15-Dec Aamir): when the trend is AGAINST the bias, draw the Fib in the bias
  // direction to plan the entry. D1: the bias-direction leg (BUY in a downtrend: LL -> pending LH), not the trend down-leg.
  // H1: the newest swing in the bias direction (BUY: lowest H1 low since the pending LH -> highest high after it; SELL mirrored).
  // Trade/plan checks call it without view, so they keep matching the EA.
  function counterSwing(r, tf, buy) {
    const g = r[tf + "Leg"], bars = (r.bars && r.bars[tf] || []).filter((b) => Array.isArray(b) && b.length >= 5);
    if (bars.length < 3 || !Array.isArray(g)) return null;
    const t0 = (buy ? g[3] : g[2]) || 0; let k = -1;   // swing starts at/after the pending LH (BUY) / HL (SELL)
    for (let i = 0; i < bars.length; i++) { const b = bars[i]; if (b[0] < t0) continue; if (k < 0 || (buy ? b[3] < bars[k][3] : b[2] > bars[k][2])) k = i; }
    if (k < 0 || k >= bars.length - 1) return null;   // no rebound yet
    let j = k + 1; for (let i = k + 1; i < bars.length; i++) if (buy ? bars[i][2] > bars[j][2] : bars[i][3] < bars[j][3]) j = i;
    const a = bars[k], b = bars[j];
    return buy ? { lo: a[3], loT: a[0], hi: b[2], hiT: b[0] } : { hi: a[2], hiT: a[0], lo: b[3], loT: b[0] };
  }
  function biasLeg(r, tf, view) {
    const g = r[tf + "Leg"]; if (!Array.isArray(g) || !isNum(g[0]) || !isNum(g[1]) || g[1] <= g[0]) return null;
    const buy = r.bias === "BUY", now = isNum(r.bid) ? r.bid : r.close;
    let lo = g[0], hi = g[1], loT = g[2], hiT = g[3], fromTop = buy, against = false;
    if (view && r[tf + "Trend"] === (buy ? "DOWN" : "UP")) {
      let what = buy ? `${tf.toUpperCase()} up-leg (LL → pending LH)` : `${tf.toUpperCase()} down-leg (HH → pending HL)`;
      if (tf === "h1") { const c = counterSwing(r, tf, buy); if (c && c.hi > c.lo) { ({ lo, hi, loT, hiT } = c); what = buy ? "newest H1 swing low → high" : "newest H1 swing high → low"; } }
      const lvl = (p) => (fromTop ? hi - (hi - lo) * p / 100 : lo + (hi - lo) * p / 100);
      const ret = isNum(now) ? (fromTop ? (hi - now) / (hi - lo) : (now - lo) / (hi - lo)) * 100 : null;
      return { buy, lo, hi, loT, hiT, now, lvl, ret, fromTop, against: false, counter: true, what };
    }
    // Aamir 30-Nov: D1 trend against the bias -> how much of the D1 trend leg has been retraced
    // (BUY in a D1 downtrend: last LH -> LL, measured up from the LL; SELL in a D1 uptrend: last HL -> HH, measured down from the HH)
    const ext = Array.isArray(r.d1Fib) ? r.d1Fib[0] : null, fail = r.d1Fail;
    if (tf === "d1" && isNum(ext) && isNum(fail) && ((buy && r.d1Trend === "DOWN" && fail > ext) || (!buy && r.d1Trend === "UP" && ext > fail))) {
      against = true;
      if (buy) { lo = ext; loT = g[2]; hi = fail; hiT = r.d1FailT; fromTop = false; }
      else { hi = ext; hiT = g[3]; lo = fail; loT = r.d1FailT; fromTop = true; }
    }
    const lvl = (p) => (fromTop ? hi - (hi - lo) * p / 100 : lo + (hi - lo) * p / 100);
    const ret = isNum(now) ? (fromTop ? (hi - now) / (hi - lo) : (now - lo) / (hi - lo)) * 100 : null;
    const what = against ? (buy ? "D1 down-leg (LH → LL)" : "D1 up-leg (HL → HH)") : (buy ? "swing low → high" : "swing high → low");
    return { buy, lo, hi, loT, hiT, now, lvl, ret, fromTop, against, what };
  }
  const zoneOf = (p) => (!isNum(p) ? "" : p < 0 ? "beyond 0 (new extreme)" : p < 23.6 ? "0–23.6" : p < 38.2 ? "23.6–38.2" : p < 50 ? "38.2–50" : p <= 61.8 ? "50–61.8" : p <= 100 ? "61.8–100" : "beyond 100 (leg broken)");
  function fibCell(r, tf) {
    const L = biasLeg(r, tf, true), dp = (r.pair.startsWith("XAU") ? 2 : r.pair.endsWith("JPY") ? 3 : 5);
    if (!L) { const p = r[tf + "Pct"]; return isNum(p) && p ? f(p, 0) + "%" : "–"; }
    const rows = (tf === "d1" ? [1, 2, 3, 4] : [2, 3, 4]).map((k) => ({ px: L.lvl(FIBP[k]), o: 1, t: `<span class="mut">${FIBP[k]}</span> ${L.lvl(FIBP[k]).toFixed(dp)}` }));
    if (isNum(L.now)) rows.push({ px: L.now, o: 0, cls: "now", t: `now ${L.now.toFixed(dp)}` });
    rows.sort((a, b) => (b.px - a.px) || (a.o - b.o));
    const good = isNum(L.ret) && L.ret >= 50 && L.ret <= 61.8;
    return `<div class="fib"><div class="b ${good ? "up" : ""}" title="Fib of the ${L.what}">retraced ${isNum(L.ret) ? f(L.ret, 1) + "%" : "–"}</div><div class="mut" style="font-size:10.5px">${zoneOf(L.ret)}${L.against || L.counter ? ` · of ${L.what}` : ""}</div>${rows.map((x) => `<div${x.cls ? ` class="${x.cls}"` : ""}>${x.t}</div>`).join("")}<div style="font-size:10.5px;max-width:190px;white-space:normal">${revText(r, tf, true)}</div></div>`;
  }

  // First reversal candle in the bias direction since the pullback began (closed bars only; Aamir 30-Nov).
  // Engulfing = opposite-colour previous candle whose body is fully covered by this candle's body.
  // Strong = it also closes beyond the previous candle's high (BUY) / low (SELL) and its body is at least the 20-bar average body.
  // entry levels (Aamir): H1 pullback 50-61.8% (deeper = late); D1 from 23.6% to 61.8%
  const ZONE = { h1: [38.2, 61.8], d1: [23.6, 61.8] };  // Aamir 30-Nov: H1 38.2-61.8, D1 23.6-61.8  // Aamir 30-Nov: D1 levels start from 23.6
  function reversalInfo(r, tf) {
    const L = biasLeg(r, tf), bars = r.bars && r.bars[tf];
    if (!L || !Array.isArray(bars) || bars.length < 3) return null;
    const T = L.fromTop ? L.hiT : L.loT, buy = L.buy, closed = bars.slice(0, -1);
    if (!T || T < closed[0][0]) return { old: true };
    const start = closed.findIndex((b) => b[0] >= T); if (start < 0) return { first: null, strong: null };
    const body = (b) => Math.abs(b[4] - b[1]);
    let first = null, strong = null, failed = null;
    for (let i = Math.max(start + 1, 1); i < closed.length; i++) {
      const b = closed[i], q = closed[i - 1];
      // a later H1/D1 close beyond the pattern's low (BUY) / high (SELL) cancels it; look for the next one after that
      const act = strong || first;
      if (act && (buy ? b[4] < act.x : b[4] > act.x)) { failed = Object.assign({}, act, { failT: b[0], failI: i }); first = null; strong = null; continue; }
      if (strong) continue;
      if (!(buy ? b[4] > b[1] && q[4] < q[1] : b[4] < b[1] && q[4] > q[1])) continue;
      if (!(buy ? b[1] <= q[4] && b[4] >= q[1] : b[1] >= q[4] && b[4] <= q[1])) continue;
      const w = closed.slice(Math.max(0, i - 20), i), avg = w.reduce((a, x) => a + body(x), 0) / (w.length || 1);
      const x = buy ? Math.min(b[3], q[3]) : Math.max(b[2], q[2]);
      const at = (L.fromTop ? (L.hi - x) / (L.hi - L.lo) : (x - L.lo) / (L.hi - L.lo)) * 100;
      if (at < ZONE[tf][0] || at > ZONE[tf][1]) continue;   // Aamir 30-Nov: only at our entry levels
      const e = { i, t: b[0], close: b[4], at, x, strong: (buy ? b[4] > q[2] : b[4] < q[3]) && body(b) >= avg };
      if (!first) first = e;
      if (e.strong) strong = e;
    }
    return { first, strong, failed };
  }
  const barTime = (r, t, tf) => new Date((t - (isNum(r.srvOff) ? r.srvOff : 0)) * 1000).toLocaleString("en-GB", tf === "d1" ? { timeZone: "Asia/Karachi", weekday: "short", day: "numeric", month: "short" } : { timeZone: "Asia/Karachi", weekday: "short", hour: "2-digit", minute: "2-digit" });
  // 2-Dec (Aamir): engulfing is no longer a trigger. Show the auto-trader's own reason (Fib-break 38.2-61.8 or H1 flip + Alligator), from autoTrade.status.
  function revText(r, tf, short) {
    if (tf !== "h1") return "";
    const A = state.live && state.live.autoTrade, st = A && Array.isArray(A.status) ? A.status : [];
    const row = st.find((x) => x.startsWith(r.pair + " ")), t = row ? row.slice(r.pair.length + 1) : null;
    const lbl = short ? "Trigger" : "Trigger (Fib-break 38.2–61.8% or H1 flip + Alligator)";
    if (!t) return `<span class="mut">${lbl}: not on the auto-trade list this week</span>`;
    const c = /TRIGGER|OPENED|in trade/.test(t) ? "up" : /in zone/.test(t) ? "warn" : "mut";
    return `<span class="${c}">${/TRIGGER|OPENED/.test(t) ? '<span class="tag up">TRIGGER</span> ' : ""}${lbl}: ${esc(t)}</span>`;
  }
  // one-line Fib + reversal summary for alerts
  function fibLine(w, pair) {
    const r = liveSetup(w, pair); if (!r) return "";
    const dp = pair.startsWith("XAU") ? 2 : pair.endsWith("JPY") ? 3 : 5, parts = [];
    const H = biasLeg(r, "h1", true), D = biasLeg(r, "d1", true);
    if (H) parts.push(`H1 retraced <b>${f(H.ret, 1)}%</b> (${zoneOf(H.ret)}) · 50 = ${H.lvl(50).toFixed(dp)} · 61.8 = ${H.lvl(61.8).toFixed(dp)}`);
    if (D) parts.push(`${D.against || D.counter ? D.what : "D1"} retraced ${f(D.ret, 1)}%`);
    const rv = [revText(r, "h1"), revText(r, "d1", true)].filter(Boolean).join(" · ");
    return parts.length || rv ? `<div class="fibline">${parts.join(" · ")}${rv ? `<br>${rv}` : ""}</div>` : "";
  }

  /* ---------- setup chart: candles + bias-direction Fib as of the last monitor update ---------- */
  function openChart(pair, tf) {
    const L0 = state.live; if (!L0 || !Array.isArray(L0.setups)) return;
    const r = L0.setups.find((x) => x.pair === pair); if (!r || !r.bars) return;
    tf = tf || state.chartTf || "h1"; state.chartTf = tf;
    let bars = (r.bars[tf] || []).filter((b) => Array.isArray(b) && b.length >= 5);
    const full = bars; let st0 = 0;   // all bars, kept so the Alligator is warmed up before the zoomed window
    const dp = pair.startsWith("XAU") ? 2 : pair.endsWith("JPY") ? 3 : 5, L = biasLeg(r, tf, true), off = isNum(r.srvOff) ? r.srvOff : 0;
    // 16-Dec (Aamir): zoom onto the measured leg (from ~20 bars before it, at least the last 60 bars) so the candles are readable
    { const MIN = tf === "d1" ? 40 : 60;
      if (L && bars.length > MIN) { const t = Math.min(L.loT || Infinity, L.hiT || Infinity), k = bars.findIndex((b) => b[0] >= t);
        if (k > 0) { st0 = Math.max(0, Math.min(k - 20, bars.length - MIN)); bars = bars.slice(st0); } } }
    const W = 860, H = 460, padL = 8, padR = 92, padT = 14, padB = 26;
    let svg = `<p class="mut">No ${tf.toUpperCase()} bars in the last update.</p>`;
    if (bars.length) {
      let lo = Math.min(...bars.map((b) => b[3])), hi = Math.max(...bars.map((b) => b[2]));
      const extra = [];
      if (L) extra.push(L.lo, L.hi);
      extra.filter(isNum).forEach((v) => { lo = Math.min(lo, v); hi = Math.max(hi, v); });
      // the trend-fails level only stretches the scale when it is near; far away it is shown as an off-chart note
      const fail = r[tf + "Fail"], span0 = hi - lo, failIn = isNum(fail) && fail >= lo - span0 * 0.6 && fail <= hi + span0 * 0.6;
      if (failIn) { lo = Math.min(lo, fail); hi = Math.max(hi, fail); }
      const m = (hi - lo) * 0.06 || 1e-4; lo -= m; hi += m;
      const FUT = 8, n = bars.length, cw = (W - padL - padR) / (n + FUT);   // empty bars on the right keep the last candles clear of the labels
      const labs = [];   // right-axis labels, spread apart below so they never overlap
      const X = (i) => padL + cw * (i + 0.5), Y = (v) => padT + (hi - v) / (hi - lo) * (H - padT - padB);
      const idxOf = (t) => { if (!t) return -1; let k = -1; for (let i = 0; i < n; i++) if (bars[i][0] <= t) k = i; return k; };
      let g = "";
      // Fib levels in the bias direction
      if (L) {
        const i0 = Math.max(0, Math.min(idxOf(L.loT), idxOf(L.hiT)));
        const zA = Y(L.lvl(ZONE[tf][0])), zB = Y(L.lvl(ZONE[tf][1]));
        g += `<rect x="${X(i0)}" y="${Math.min(zA, zB)}" width="${W - padR - X(i0)}" height="${Math.abs(zB - zA)}" fill="var(--upbg)"/>`;
        FIBP.forEach((p) => { const y = Y(L.lvl(p)); const key = p === ZONE[tf][0] || p === 61.8;
          g += `<line x1="${X(i0)}" x2="${W - padR}" y1="${y}" y2="${y}" stroke="${p === 0 || p === 100 ? "var(--ink2)" : key ? "var(--up)" : "var(--faint)"}" stroke-width="${key ? 1.2 : 0.8}" ${p === 0 || p === 100 ? "" : 'stroke-dasharray="4 3"'}/>`;
          labs.push({ y, t: `${p} · ${L.lvl(p).toFixed(dp)}` }); });
        const iL = idxOf(L.loT), iH = idxOf(L.hiT);
        if (iL >= 0 && iH >= 0) g += `<line x1="${X(iL)}" y1="${Y(L.lo)}" x2="${X(iH)}" y2="${Y(L.hi)}" stroke="var(--gold)" stroke-width="1.4" stroke-dasharray="2 3"/>`;
      }
      // 18-Dec (Aamir): Williams Alligator on the pair chart too (same as the trade chart): SMMA of the median price, jaw 13/8 blue, teeth 8/5 red, lips 5/3 green, shifted forward like MT5
      if (full.length > 20) {
        const med = full.map((b) => (b[2] + b[3]) / 2);
        const smma = (p) => { const o = []; let v = null; med.forEach((m, i) => { if (i < p - 1) { o.push(null); return; } v = v === null ? med.slice(0, p).reduce((a, x) => a + x, 0) / p : (v * (p - 1) + m) / p; o.push(v); }); return o; };
        [[13, 8, "#3b82f6"], [8, 5, "#ef4444"], [5, 3, "#22c55e"]].forEach(([p, sh, col]) => {
          const pts = [];
          smma(p).forEach((y, i) => { const j = i + sh - st0; if (y === null || j < 0 || j > n - 1 + sh || y < lo || y > hi) return; pts.push(`${X(j).toFixed(1)},${Y(y).toFixed(1)}`); });
          if (pts.length > 1) g += `<polyline fill="none" stroke="${col}" stroke-width="1.4" opacity=".9" points="${pts.join(" ")}"/>`;
        });
      }
      // candles
      bars.forEach((b, i) => { const up = b[4] >= b[1], c = up ? "var(--up)" : "var(--dn)", x = X(i), w = Math.max(1, cw * 0.62);
        g += `<line x1="${x}" x2="${x}" y1="${Y(b[2])}" y2="${Y(b[3])}" stroke="${c}" stroke-width="1"/><rect x="${x - w / 2}" y="${Math.min(Y(b[1]), Y(b[4]))}" width="${w}" height="${Math.max(1, Math.abs(Y(b[1]) - Y(b[4])))}" fill="${c}"/>`; });
      // reversal engulfing candles in the bias direction
      const rv = null;   // 2-Dec: engulfing boxes removed (engulfing is no longer a trigger)
      // box around the engulfing pair (previous candle + engulfing candle), label below it for BUY / above for SELL
      [rv && rv.failed, rv && rv.first, rv && rv.strong].forEach((e, k) => { if (!e || (k === 2 && rv.first === e)) return; const b = bars[e.i], q = bars[e.i - 1]; if (!b || !q) return;
        const buyB = r.bias === "BUY", fail = k === 0, col = fail ? "var(--muted)" : e.strong ? "var(--gold)" : "var(--ink2)";
        const x0 = X(e.i - 1) - cw * 0.45, x1 = X(e.i) + cw * 0.45, yT = Y(Math.max(b[2], q[2])) - 3, yB = Y(Math.min(b[3], q[3])) + 3;
        const ly = buyB ? yB + 13 : yT - 6;
        g += `<rect x="${x0}" y="${yT}" width="${x1 - x0}" height="${yB - yT}" fill="none" stroke="${col}" stroke-width="1.5" rx="2" ${fail ? 'stroke-dasharray="3 2"' : ""}/><text x="${(x0 + x1) / 2}" y="${ly}" font-size="10.5" font-weight="700" fill="${col}" text-anchor="middle">${fail ? "failed" : e.strong ? "TRIGGER" : "engulf"}</text>`; });
      // fail level (structure fails / SL beyond) and pending HL/LH
      if (isNum(fail) && !failIn) { const up = fail > hi, y = up ? padT + 10 : H - padB - 6; g += `<text x="${padL + 4}" y="${y}" font-size="10.5" fill="var(--dn)">${up ? "↑" : "↓"} ${tf.toUpperCase()} trend fails ${fail.toFixed(dp)} (off chart)</text>`; }
      if (failIn) { const y = Y(fail); g += `<line x1="${padL}" x2="${W - padR}" y1="${y}" y2="${y}" stroke="var(--dn)" stroke-width="1" stroke-dasharray="6 4"/><text x="${padL + 4}" y="${y - 4}" font-size="10.5" fill="var(--dn)">${tf.toUpperCase()} trend fails ${fail.toFixed(dp)}</text>`; }
      const pend = r[tf + "Pend"], ip = idxOf(r[tf + "PendT"]);
      if (isNum(pend) && pend && ip >= 0) g += `<circle cx="${X(ip)}" cy="${Y(pend)}" r="4.5" fill="none" stroke="var(--gold)" stroke-width="2"/><text x="${X(ip) + 7}" y="${Y(pend) + 4}" font-size="10.5" fill="var(--gold)">pending ${r[tf + "Trend"] === "UP" ? "HL" : "LH"}</text>`;
      const now = isNum(r.bid) ? r.bid : r.close;
      if (isNum(now)) { const y = Y(now); g += `<line x1="${padL}" x2="${W - padR}" y1="${y}" y2="${y}" stroke="var(--info)" stroke-width="1"/>`; labs.push({ y, now: true, t: now.toFixed(dp) }); }
      // spread the right-axis labels at least 14 px apart (price box keeps its place when it can), with a tick back to the real level
      labs.sort((a, b) => a.y - b.y); const GAP = 14;
      labs.forEach((a, i) => { a.ly = Math.max(a.y, i ? labs[i - 1].ly + GAP : padT); });
      for (let i = labs.length - 1; i >= 0; i--) { const lim = i === labs.length - 1 ? H - padB : labs[i + 1].ly - GAP; if (labs[i].ly > lim) labs[i].ly = lim; }
      labs.forEach((a) => { const tick = Math.abs(a.ly - a.y) > 1 ? `<line x1="${W - padR}" y1="${a.y}" x2="${W - padR + 3}" y2="${a.ly}" stroke="var(--faint)" stroke-width="0.8"/>` : "";
        g += tick + (a.now ? `<rect x="${W - padR + 3}" y="${a.ly - 8}" width="${padR - 4}" height="16" rx="3" fill="var(--info)"/><text x="${W - padR + 7}" y="${a.ly + 4}" font-size="10.5" fill="#06101f" font-weight="700">${a.t}</text>`
          : `<text x="${W - padR + 6}" y="${a.ly + 3.5}" font-size="10.5" fill="var(--ink2)">${a.t}</text>`); });
      // x labels (bar times are broker server time; shown in PKT)
      const step = Math.ceil(n / 7);
      for (let i = 0; i < n; i += step) { const d = new Date((bars[i][0] - off) * 1000);
        g += `<text x="${X(i)}" y="${H - 8}" font-size="10" fill="var(--muted)" text-anchor="middle">${d.toLocaleString("en-GB", tf === "d1" ? { timeZone: "Asia/Karachi", day: "numeric", month: "short" } : { timeZone: "Asia/Karachi", day: "numeric", hour: "2-digit", minute: "2-digit" })}</text>`; }
      svg = `<svg viewBox="0 0 ${W} ${H}" width="100%" style="display:block;background:var(--bg);border:1px solid var(--line);border-radius:12px">${g}</svg>`;
    }
    const seg = `<div class="seg" style="display:inline-flex">${["d1", "h1"].map((k) => `<button class="${k === tf ? "on" : ""}" data-chart="${esc(pair)}" data-ctf="${k}">${k.toUpperCase()}</button>`).join("")}</div>`;
    const at = new Date(L0.at).toLocaleString("en-GB", { timeZone: "Asia/Karachi", weekday: "short", day: "numeric", month: "short", hour: "2-digit", minute: "2-digit" });
    $("#drawer .panel").classList.add("wide");
    $("#drawer .panel").innerHTML = `<button class="iconbtn close" data-close>Close</button>
      <h2 style="margin:0">${esc(pair)} <span class="${r.bias === "BUY" ? "up" : "dn"}">${r.bias}</span> <span class="mut" style="font-size:13px">score ${sg(r.score)}</span></h2>
      <p class="mut" style="margin:6px 0 12px">As of the last MT5 update, ${esc(at)} PKT · ${esc(r.status || "")}</p>
      <div style="display:flex;gap:12px;align-items:center;flex-wrap:wrap;margin-bottom:10px">${seg}
        ${L ? `<span>${L.against || L.counter ? L.what : tf.toUpperCase()} retraced <b class="${L.ret >= 50 && L.ret <= 61.8 ? "up" : ""}">${f(L.ret, 1)}%</b> <span class="mut">(${zoneOf(L.ret)})</span></span>` : `<span class="mut">No ${tf.toUpperCase()} swing in the bias direction yet.</span>`}</div>
      ${svg}
      <p class="mut" style="font-size:12px;margin:10px 0 0">${L ? `Fib of the ${L.what}: 0 = ${L.fromTop ? "the high" : "the low"}, 100 = ${L.fromTop ? "the low" : "the high"}${L.counter ? ` (${tf.toUpperCase()} trend is against the bias, so the Fib is drawn in the bias direction to plan the entry)` : ""}.` : ""} Green band = entry zone (${ZONE[tf][0]}–${ZONE[tf][1]}). Gold dotted line = the measured leg, gold circle = pending ${r[tf + "Trend"] === "UP" ? "HL" : "LH"} (Dow Fib v14), red dashed = ${tf.toUpperCase()} trend-fails level, blue = price at the update. Alligator (${tf.toUpperCase()}): blue jaw 13/8, red teeth 8/5, green lips 5/3. Trigger line below = the auto-trader's current status for this pair.</p>
      <p style="margin:8px 0 0">${revText(r, tf)}</p>`;
    $("#drawer").classList.add("on");
  }
  function vSetups(w) {
    const L = state.live;
    if (!L || L.week !== w.id || !Array.isArray(L.setups)) return "";
    const rows = L.setups.slice().sort((a, b) => (b.entry - a.entry) || (b.ready - a.ready) || Math.abs(b.score) - Math.abs(a.score));
    // 15-Dec (Aamir): the TRIGGER tag came from the old engulfing detector (no longer a trigger since 2-Dec) and showed on pairs the EA
    // does not trade (EURAUD, EURCAD). Show it only when the auto-trader itself reports a trigger / open trade for the pair.
    const atSt = (L.autoTrade && Array.isArray(L.autoTrade.status) ? L.autoTrade.status : []);
    const tag = (r) => { const row = atSt.find((x) => x.startsWith(r.pair + " ")); return (row && /TRIGGER|OPENED|in trade/.test(row) ? '<span class="tag up">TRIGGER</span> ' : "") + tag0(r); };
    const tag0 = (r) => r.entry && r.conv === false ? '<span class="tag warn">entry · low score</span>' : r.entry ? '<span class="tag up">ENTRY</span>' : r.ready ? '<span class="tag gold">ready</span>' : '<span class="tag">wait</span>';
    const body = rows.length ? `<div class="tw"><table><thead><tr><th></th><th>Pair</th><th>Bias</th><th class="r">Score</th><th>D1</th><th class="r">D1 Fib</th><th>H1</th><th class="r">H1 Fib</th><th class="r">SL beyond (H1)</th><th class="wrap">Status</th></tr></thead><tbody>${rows.map((r) => `<tr class="click" data-pair="${esc(r.pair)}"><td>${tag(r)}${r.bars ? `<div><button class="tag info relbtn" data-chart="${esc(r.pair)}" title="Chart with Fib marking as of the last update">chart ›</button></div>` : ""}</td><td class="ccy">${esc(r.pair)}</td><td class="${r.bias === "BUY" ? "up" : "dn"} b">${r.bias}</td><td class="r b ${cls(r.score)}">${sg(r.score)}</td><td class="${r.d1Trend === (r.bias === "BUY" ? "UP" : "DOWN") ? "up" : "dn"}">${esc(r.d1Trend)}</td><td class="r">${fibCell(r, "d1")}</td><td class="${r.h1Trend === (r.bias === "BUY" ? "UP" : "DOWN") ? "up" : "dn"}">${esc(r.h1Trend)}</td><td class="r">${fibCell(r, "h1")}</td><td class="r mut">${isNum(r.h1Fail) ? r.h1Fail : "–"}</td><td class="wrap" style="white-space:normal">${esc(r.status)}</td></tr>`).join("")}</tbody></table></div>` : `<p class="mut">No shortlisted pair or pair with live |score| ≥ 25 right now.</p>`;
    const n = rows.filter((r) => r.entry && r.conv !== false).length;
    return `<div style="margin-top:16px">${card("Live setups", `Scanner · ${n} entry setup${n === 1 ? "" : "s"} · every H1 close · Dow Fib D1 + H1`, body, "Every shortlisted pair, plus any pair with a live |score| ≥ 25, runs the Sunday gate (bias = sign of the live score). A shortlisted pair at entry with |score| < 25 shows as low score and does not push: D1 Dow trend = bias, D1 pullback ≥ 50% (FULL) or 38.2–50% with H1 aligned (LOW). ENTRY = H1 pullback 50–61.8% with H1 aligned, or an H1 close beyond the H1 fail level. Fib columns are drawn in the bias direction (BUY: swing low → high, SELL: high → low): how far price has retraced, and the 38.2 / 50 / 61.8 prices with “now” placed by price. Tap chart › for the candles with the marking. Check the chart before entering.")}</div>`;
  }
  function stateTag(s) { if (!s || s === "n/a") return `<span class="mut">–</span>`; return `<span class="tag ${s === "CONFIRM" ? "up" : s === "OPPOSE" ? "dn" : ""}">${esc(s.toLowerCase())}</span>`; }

  // 30-Dec (Aamir): COT is updated after every CFTC release (Wed + Fri) vs the release before it; show the newest one.
  function cotView(w) {
    const L = w && w.cotLive;
    if (!L || !L.rows) return w;
    const dd = (iso) => { const d = new Date(iso + "T00:00:00Z"); return `${String(d.getUTCDate()).padStart(2, "0")}-${d.toLocaleString("en-GB", { month: "short", timeZone: "UTC" })}-${String(d.getUTCFullYear()).slice(2)}`; };
    return Object.assign({}, w, { cotLiveNote: `Updated ${dd(L.report)} vs ${dd(L.prev)} (Sunday plan: ${L.sundayReport || "–"})`,
      currencies: (w.currencies || []).map((c) => Object.assign({}, c, L.rows[c.ccy] || {})),
      sources: Object.assign({}, w.sources, { cotDates: [dd(L.prev), dd(L.report)] }) });
  }
  function vCOT(w) {
    w = cotView(w);
    const cs = (w.currencies || []).filter((c) => c.cotParts);
    if (!cs.length) return vCOT0(w);
    const pt = (v) => pill(v);
    return card("COT score parts", "50% NC net weekly change (tier by % change: 2/10/25/50% → 25/50/75/100) · 25% COT RSI level, contrarian ((50 − avg 13/26/52) ÷ 50; full ±100 on a reversal) · 25% NC net position rank",
      `<div class="tw"><table><thead><tr><th>CCY</th><th class="r">NC net change</th><th class="c">Change (50%)</th><th class="c">RSI level (25%)</th><th class="c">Rank (25%)</th><th class="c">COT score</th></tr></thead><tbody>${cs.map((c) => `<tr><td class="ccy">${c.ccy}</td><td class="r ${cls(c.cotParts.changePct)}">${sg(c.cotParts.changePct, 1)}%</td><td class="c">${pt(c.cotParts.change)}</td><td class="c">${pt(c.cotParts.rsi)}</td><td class="c">${pt(c.cotParts.rank)}</td><td class="c b">${pt(c.cot)}</td></tr>`).join("")}</tbody></table></div>`) + `<div style="height:16px"></div>` + vCOT0(w);
  }
  function vCOT0(w) {
    const c = state.cotCcy;
    const segBar = `<div class="toolbar"><div class="seg">${["ALL", ...CCYS].map((k) => `<button data-cot="${k}" class="${k === c ? "on" : ""}">${k === "ALL" ? "All" : k}</button>`).join("")}</div></div>`;
    if (c === "ALL") {
      const date = w.sources && w.sources.cotDates && w.sources.cotDates[1];
      const pw = prevWeek(w);
      const rows = CCYS.map((k) => ({ k, r: (w.currencies || []).find((y) => y.ccy === k) || {}, lr: pw && (pw.currencies || []).find((y) => y.ccy === k) }));
      const body = segBar + `<div class="tw"><table><thead><tr class="grp"><th></th><th colspan="4">Net non-commercial</th><th colspan="3">COT RSI</th><th colspan="3">Model</th></tr><tr><th>CCY</th><th class="r">Net</th><th class="r">Prev</th><th class="r">Net Δ</th><th class="r">% Δ</th><th class="r">52</th><th class="r">26</th><th class="r">13</th><th>Signal</th><th class="c">COT score</th><th class="c">Last wk</th></tr></thead><tbody>${rows.map(({ k, r, lr }) => {
        const pc = isNum(r.cotChg) && isNum(r.cotPrev) && r.cotPrev ? (r.cotChg / Math.abs(r.cotPrev)) * 100 : null;
        return `<tr class="click" data-cot="${k}"><td class="ccy b">${k}</td><td class="r">${isNum(r.cotCurr) ? r.cotCurr.toLocaleString() : "–"}</td><td class="r mut">${isNum(r.cotPrev) ? r.cotPrev.toLocaleString() : "–"}</td><td class="r ${cls(r.cotChg)}">${isNum(r.cotChg) ? (r.cotChg > 0 ? "+" : "") + r.cotChg.toLocaleString() : "–"}</td><td class="r ${cls(pc)}">${sg(pc, 1)}${isNum(pc) ? "%" : ""}</td><td class="r">${rsiPill(r.rsi52)}</td><td class="r">${rsiPill(r.rsi26)}</td><td class="r">${rsiPill(r.rsi13)}</td><td>${r.cotReversal ? `<span class="tag warn">${esc(r.cotReversal)}</span>` : r.rsiExtreme ? `<span class="tag">${esc(r.rsiExtreme)}</span>` : ""}</td><td class="c">${pill(r.cot)}</td><td class="c">${lr ? pill(lr.cot) : "–"}</td></tr>`;
      }).join("")}</tbody></table></div>`;
      const hw = WEEKS.filter((x) => !x.missing && x.id <= w.id).slice(-6).reverse().map(cotView);
      const hist = `<div class="tw"><table><thead><tr><th>CCY</th>${hw.map((x) => `<th class="c">${esc((x.sources && x.sources.cotDates && x.sources.cotDates[1]) || x.label)}</th>`).join("")}</tr></thead><tbody>${CCYS.map((k) => `<tr class="click" data-cot="${k}"><td class="ccy b">${k}</td>${hw.map((x) => { const r = (x.currencies || []).find((y) => y.ccy === k) || {}; return `<td class="c">${pill(r.cot)}<div class="mut" style="font-size:11px">${isNum(r.cotChg) ? (r.cotChg > 0 ? "+" : "") + r.cotChg.toLocaleString() : ""}</div></td>`; }).join("")}</tr>`).join("")}</tbody></table></div>`;
      return card(`Weekly COT · all currencies`, `Report ${esc(date || "–")}${w.cotLiveNote ? ` · ${esc(w.cotLiveNote)}` : ""} · plan week ${esc(w.label)} · RSI ≤ 20 bullish extreme · ≥ 80 bearish extreme · tap a currency for its history`, body)
        + `<div style="margin-top:16px">${card("COT score by week", "Latest report first · small number = net change", hist)}</div>`;
    }
    const rows = WEEKS.filter((x) => !x.missing && x.id <= w.id).slice().reverse().map((x) => {
      x = cotView(x);
      const r = (x.currencies || []).find((y) => y.ccy === c) || {};
      const date = x.sources && x.sources.cotDates && x.sources.cotDates[1];
      return { x, r, date };
    });
    const body = segBar + `
      <div class="tw"><table><thead><tr class="grp"><th></th><th colspan="4">Net non-commercial</th><th colspan="3">COT RSI</th><th colspan="3">Model</th></tr><tr><th>Report date</th><th class="r">Net</th><th class="r">Prev</th><th class="r">Net Δ</th><th class="r">% Δ</th><th class="r">52</th><th class="r">26</th><th class="r">13</th><th>Signal</th><th class="c">COT score</th><th>Plan week</th></tr></thead><tbody>${rows.map(({ x, r, date }, i) => {
        const p = isNum(r.cotChg) && isNum(r.cotPrev) && r.cotPrev ? (r.cotChg / Math.abs(r.cotPrev)) * 100 : null;
        return `<tr><td class="b">${esc(date || "–")}${i === 0 ? '<span class="latest">Latest</span>' : ""}</td><td class="r">${isNum(r.cotCurr) ? r.cotCurr.toLocaleString() : "–"}</td><td class="r mut">${isNum(r.cotPrev) ? r.cotPrev.toLocaleString() : "–"}</td><td class="r ${cls(r.cotChg)}">${isNum(r.cotChg) ? (r.cotChg > 0 ? "+" : "") + r.cotChg.toLocaleString() : "–"}</td><td class="r ${cls(p)}">${sg(p, 1)}${isNum(p) ? "%" : ""}</td><td class="r">${rsiPill(r.rsi52)}</td><td class="r">${rsiPill(r.rsi26)}</td><td class="r">${rsiPill(r.rsi13)}</td><td>${r.cotReversal ? `<span class="tag warn">${esc(r.cotReversal)}</span>` : r.rsiExtreme ? `<span class="tag">${esc(r.rsiExtreme)}</span>` : ""}</td><td class="c">${pill(r.cot)}</td><td class="mut">${esc(x.label)}</td></tr>`;
      }).join("")}</tbody></table></div>`;
    return card(`Weekly COT · ${c}`, `Sarmaaya COT Categories, non-commercial · last week first · RSI ≤ 20 bullish extreme · ≥ 80 bearish extreme`, body,
      "Stored per plan week from the model files. Weeks before 9 Nov have no COT RSI; 19–23 Oct stored only Sarmaaya's COT Total. Open interest / long / short columns aren't in the model files, so they aren't shown.");
  }

  function liveGate(w, p) {
    const L = state.live;
    const r = L && L.week === w.id && Array.isArray(L.setups) ? L.setups.find((x) => x.pair === p.pair) : null;
    if (!r) return esc(p.gate || "");
    const tg = r.entry && r.conv === false ? '<span class="tag warn">entry · low score</span>' : r.entry ? '<span class="tag up">ENTRY</span>' : r.ready ? '<span class="tag gold">ready</span>' : '<span class="tag">wait</span>';
    const at = L.at ? new Date(L.at).toLocaleTimeString([], { hour: "2-digit", minute: "2-digit" }) : "";
    return `${tg} <span class="tag info">live ${esc(at)}</span> ${r.bias !== p.planBias ? `<b class="${r.bias === "BUY" ? "up" : "dn"}">${r.bias}</b> ` : ""}${esc(r.status)}<div class="mut" style="font-size:11px">Sunday: ${esc(p.gate || "–")}</div>`;
  }
  const liveSetup = (w, pair) => { const L = state.live; return L && L.week === w.id && Array.isArray(L.setups) ? L.setups.find((x) => x.pair === pair) || null : null; };
  function vPairs(w) {
    if (w.missing) return missing(w);
    const s = snapshot(w);
    let ps = Object.values(s.pairs).sort((a, b) => a.rank - b.rank);
    const fl = state.pairFilter;
    if (fl === "short") ps = ps.filter((p) => SHORT.includes(p.tier));
    else if (fl !== "all") ps = ps.filter((p) => p.tier === fl);
    const segs = [["short", "Shortlist"], ["TRADE", "Trade"], ["WATCH", "Watch"], ["all", "All 28"]];
    const body = `<div class="toolbar"><div class="seg">${segs.map(([k, l]) => `<button data-pf="${k}" class="${fl === k ? "on" : ""}">${l}</button>`).join("")}</div></div>
      <div class="tw"><table><thead><tr><th>#</th><th>Pair</th><th>Bias</th><th class="r">Score</th><th>Strength</th><th class="r">Now</th><th>Elig.</th><th>Gate (Dow Fib D1+H1)</th><th class="r">D1 Fib</th><th class="r">H1 Fib</th><th>Status</th><th class="r">Result (pips, plan side)</th></tr></thead><tbody>${ps.map((p) => {
        const r = pairResult(w, p);
        const su = liveSetup(w, p.pair);
        const moved = isNum(p.score) && p.score !== p.planScore;
        return `<tr class="click" data-pair="${p.pair}"><td class="mut">${p.rank}</td><td class="b">${p.pair}${su && su.bars ? `<div><button class="tag info relbtn" data-chart="${p.pair}" title="Chart with Fib marking as of the last update">chart ›</button></div>` : ""}</td><td>${biasTxt(p.planBias)}</td><td class="r b ${cls(p.planScore)}">${sg(p.planScore)}</td><td>${bar(p.planScore, 80)}</td><td class="r ${moved ? cls(p.score) : "mut"}">${moved ? sg(p.score) : "="}</td><td>${esc(p.elig || "")}</td><td class="wrap" style="white-space:normal;max-width:320px">${liveGate(w, p)}</td><td class="r">${su ? fibCell(su, "d1") : `<span class="mut">–</span>`}</td><td class="r">${su ? fibCell(su, "h1") : `<span class="mut">–</span>`}</td><td>${tier(p.tier)}</td><td class="r ${r ? cls(r.pips) : "mut"}">${r ? sg(r.pips, 0) : "–"}</td></tr>`;
      }).join("") || `<tr><td colspan="12" class="empty">None in this filter.</td></tr>`}</tbody></table></div>`;
    return card("Pairs", "Pair score = base strength − quote strength · tap a row for levels, history and news · Fib in the bias direction and chart › from the last MT5 update (pairs the monitor scans)", body);
  }

  function vNews(w) {
    if (w.missing) return missing(w);
    const s = snapshot(w);
    const days = {};
    s.news.forEach((n, i) => { n._i = i; (days[n.date] = days[n.date] || []).push(n); });
    const short = new Set(Object.values(s.pairs).filter((p) => SHORT.includes(p.tier)).flatMap((p) => [p.base || p.pair.slice(0, 3), p.quote || p.pair.slice(3)]));
    let body = Object.keys(days).sort().map((d) => `<tr><td colspan="9" style="background:var(--bg2);font-weight:700">${new Date(d + "T12:00:00Z").toDateString()}</td></tr>` + days[d].map((n) => {
      const released = isNum(n.actual);
      const sc = curScore(n);
      return `<tr><td class="mut">${esc(n.time || "")}</td><td class="b ${short.has(n.ccy) ? "warn" : ""}">${esc(n.ccy)}</td><td><span class="tag ${n.impact === "High" ? "dn" : n.impact === "Medium" ? "warn" : ""}">${esc(n.impact || "")}</span></td><td class="wrap" style="white-space:normal">${esc(n.event)}</td><td class="r">${f(n.forecast, 2)}</td><td class="r mut">${f(n.previous, 2)}</td><td class="r b ${released ? cls((n.actual - n.forecast) * (n.polarity || 1)) : "mut"}">${released ? f(n.actual, 2) + (n.actSrc ? `<div class="mut" style="font-size:10px;font-weight:400">${esc(n.actSrc)}</div>` : "") : n.stale ? '<span class="tag warn" title="Release time passed over 2h ago and no actual has been read yet. It still counts its Sunday forecast-vs-previous score.">late · no actual</span>' : "pending"}</td><td class="r ${cls(sc)}">${sg(sc, 2)}</td><td>${released ? `<button class="tag up relbtn" data-news="${n._i}" title="Show this release's impact on the model">released ›</button>` : ""}</td></tr>`;
    }).join("")).join("");
    let h = card("News this week", `${OWNER ? esc((w.sources && w.sources.news) || "") + " " : ""}Currencies in your shortlist are highlighted.`,
      `<div class="tw"><table><thead><tr><th>Time (PKT)</th><th>CCY</th><th>Impact</th><th>Event</th><th class="r">Forecast</th><th class="r">Previous</th><th class="r">Actual</th><th class="r">Score</th><th></th></tr></thead><tbody>${body || `<tr><td colspan="9" class="empty">No news list stored for this week.</td></tr>`}</tbody></table></div>`,
      OWNER ? `Before release, score = forecast vs previous. After release, score = actual vs forecast (MT5 monitor or a saved re-score). News is ${Math.round(((w.weights && w.weights.news) || 0) * 100)}% of currency strength.${isSized(w) ? " <b>Sized rule (from 7 Dec):</b> only High-impact releases count. A released score = surprise ÷ that indicator's usual miss (Forex Factory, Oct 2024–Dec 2026), capped ±3, doubled for payrolls/jobs, CPI, PCE and rate decisions. Medium and Low rows show 0. The MT5 EA still trades on the old ±1 scores." : ""} Tap <b>released ›</b> to see what a release did to the currency and pair scores.<br>This tab scores the surprise (actual vs forecast). The Pulse tab counts the same release against the previous figure, like the mentor's Investogenie Pulse, so one release can be +1 here and −1 there (ISM Manufacturing PMI 1 Dec: 55.4 beat the 55.2 forecast but was below the previous 55.5).` : "");
    if (w.caution && w.caution.length) h += `<div style="height:16px"></div>` + card("Event-risk only (not scored)", "No numeric forecast", `<div class="tw"><table><tbody>${w.caution.map((c) => `<tr><td class="mut">${esc(c.date)}</td><td class="b">${esc(c.ccy)}</td><td>${esc(c.impact)}</td><td class="wrap" style="white-space:normal">${esc(c.event)}</td></tr>`).join("")}</tbody></table></div>`);
    return h;
  }

  function vHistory() {
    const ws = WEEKS.slice().reverse();   // 7-Dec (Aamir): newest week in the first column
    const heat = `<div class="tw"><table class="heat"><thead><tr><th>CCY</th>${ws.map((w) => `<th class="c">${esc(w.label.replace(/ 2026/, ""))}</th>`).join("")}</tr></thead><tbody>${CCYS.map((c) => `<tr><td class="ccy">${c}</td>${ws.map((w) => {
      const x = (w.currencies || []).find((y) => y.ccy === c);
      if (!x) return `<td class="h mut">—</td>`;
      const v = x.strength, a = Math.min(1, Math.abs(v) / 60);
      const bg = v >= 0 ? `rgba(34,211,127,${0.08 + a * 0.45})` : `rgba(255,93,98,${0.08 + a * 0.45})`;
      return `<td class="h" style="background:${bg}">${sg(v, 0)}</td>`;
    }).join("")}</tr>`).join("")}</tbody></table></div>`;
    let h = card("Currency strength by week", "Model strength at the Sunday plan (−100…+100)", heat);
    const list = ws.map((w) => {
      if (w.missing) return `<tr><td class="b">${esc(w.label)}</td><td colspan="3" class="mut">No model file saved for this week</td></tr>`;
      const sh = (w.pairs || []).filter((p) => SHORT.includes(p.tier));
      const perf = weekPerf(w);
      const res = (p) => { const r = pairResult(w, Object.assign({}, p, { planBias: p.bias })); return r ? ` <span class="${cls(r.pips)}">${sg(r.pips, 0)}</span>` : ""; };
      return `<tr class="click" data-week="${w.id}"><td class="b">${esc(w.label)}</td><td class="wrap" style="white-space:normal">${sh.filter((p) => p.tier === "TRADE").map((p) => `<span class="tag ${p.bias === "BUY" ? "up" : "dn"}">${p.pair} ${p.bias.toLowerCase()}${res(p)}</span>`).join("") || '<span class="mut">none</span>'}</td><td class="wrap" style="white-space:normal">${sh.filter((p) => p.tier !== "TRADE").map((p) => `<span class="tag">${p.pair} ${p.bias.toLowerCase()}${res(p)}</span>`).join("")}</td><td class="r ${perf && !perf.none ? cls(perf.planPips) : "mut"}">${perf && !perf.none && perf.plan.length ? sg(perf.planPips, 0) : "–"}</td></tr>`;
    }).join("");
    h += `<div style="height:16px"></div>` + card("Weekly plans", "Tap a week to open it · pips = previous Friday → Friday (ECB daily)", `<div class="tw"><table><thead><tr><th>Week</th><th>Trade</th><th>Watch / reserve</th><th class="r">Trade pips</th></tr></thead><tbody>${list}</tbody></table></div>`);
    return h;
  }

  const pctTx = (v) => (isNum(v) ? `<span class="${cls(v, 0.01)}">${sg(v, 2)}%</span>` : `<span class="mut">–</span>`);
  function holdCells(H) {
    if (!H) return `<td class="r mut">–</td><td class="r mut">–</td><td class="r mut">–</td>`;
    return `<td class="r">${Math.round(H.hit * 100)}% · ${pctTx(H.avg)} <span class="mut" style="font-size:10px">(${H.n})</span></td><td class="r">${pctTx(H.dW)} <span class="mut" style="font-size:10px">(${H.dWn})</span></td><td class="r">${pctTx(H.dA)} <span class="mut" style="font-size:10px">(${H.dAn})</span></td>`;
  }
  /* 9-Dec (Aamir, AdSense prep): balanced results. Every closed 5ers trade (wins and losses) with date range, account type,
     what the pips include, and a past-performance note. Ledger file + this week's feed merged, so nothing is missed. */
  function tradeRecord() {
    const rows = new Map();
    ((state.ledger && state.ledger.trades) || []).forEach((r) => rows.set(r.sym + "|" + r.opened, r));
    (((state.live5 || {}).autoTrade || {}).closed || []).forEach((r) => { const k = r.sym + "|" + r.opened; if (!rows.has(k)) rows.set(k, r); });
    const T = Array.from(rows.values()).map((r) => Object.assign({}, r, { pips: pipsOf(r.sym, r.side, +r.open, +r.close) })).sort((a, b) => String(b.opened).localeCompare(String(a.opened)));
    const open = (((state.live5 || {}).autoTrade || {}).positions || []).length;
    const won = T.filter((r) => isNum(r.pips) && r.pips > 0).length, lost = T.filter((r) => isNum(r.pips) && r.pips <= 0).length;
    const net = T.reduce((t, r) => t + (isNum(r.pips) ? r.pips : 0), 0);
    const dt = (x) => (x ? new Date(x).toLocaleDateString([], { day: "numeric", month: "short", year: "numeric" }) : "–");
    const tmx = (x) => (x ? new Date(x).toLocaleString([], { day: "numeric", month: "short", hour: "2-digit", minute: "2-digit" }) : "–");
    const first = T.length ? T[T.length - 1].opened : null;
    const dp = (r) => (String(r.sym).startsWith("XAU") ? 2 : String(r.sym).slice(0, 6).endsWith("JPY") ? 3 : 5);
    const body = !T.length ? `<div class="empty">No closed trades yet.</div>` : `<div class="grid g4">
      <div class="kpi"><div class="l">Closed trades</div><div class="v">${T.length}</div><div class="s">${dt(first)} – ${dt(Date.now())}${open ? ` · ${open} open now` : ""}</div></div>
      <div class="kpi"><div class="l">Won / lost</div><div class="v"><span class="up">${won}</span> / <span class="dn">${lost}</span></div><div class="s">small sample: read with the trade count</div></div>
      <div class="kpi"><div class="l">Net result</div><div class="v ${cls(net)}">${sg(net, 1)} pips</div><div class="s">before commission and swap</div></div>
      <div class="kpi"><div class="l">Account</div><div class="v" style="font-size:17px">The5ers · MT5</div><div class="s">prop-firm account · automated live forward test</div></div>
    </div><div class="tw" style="margin-top:14px"><table><thead><tr><th>Opened</th><th>Closed</th><th>Pair</th><th>Side</th><th>Band</th><th class="r">Entry</th><th class="r">SL</th><th class="r">TP</th><th class="r">Exit</th><th>Result</th><th class="r">Pips</th></tr></thead><tbody>${T.map((r) => `<tr><td class="mut">${tmx(r.opened)}</td><td class="mut">${tmx(r.at)}</td><td class="b">${esc(String(r.sym).slice(0, 6))}</td><td class="${r.side === "BUY" ? "up" : "dn"} b">${esc(r.side)}</td><td class="mut">${esc(r.tier || "–")}</td><td class="r">${f(+r.open, dp(r))}</td><td class="r mut">${r.sl ? f(+r.sl, dp(r)) : "–"}</td><td class="r mut">${r.tp ? f(+r.tp, dp(r)) : "–"}</td><td class="r">${f(+r.close, dp(r))}</td><td><span class="tag ${r.why === "TP" ? "up" : r.why === "SL" ? "dn" : ""}">${esc(r.why || "closed")}</span></td><td class="r b ${cls(r.pips)}">${sg(r.pips, 1)}</td></tr>`).join("")}</tbody></table></div>`;
    return card("Live trade record · 5ers account", "Every closed trade of the public account, wins and losses, newest first. Nothing is removed.", body,
      `Account: The5ers prop-firm account on the firm's MetaTrader 5 server (prop-firm accounts trade firm-provided capital under the firm's rules). Trades are placed automatically by the PairPulse EA; record since ${dt(first)}. Entry and exit are the platform's executed prices, so spread and slippage at the fill are included in the pips; commission and overnight swap are not. Balances, money amounts and position sizes are private. Other accounts the author runs are not shown. <b>Past performance does not guarantee future results.</b> <a href="performance-methodology.html">How results are measured</a>`);
  }
  // 17-Dec (Aamir chose "Paper-track adds and swaps"): what a mid-week add/swap rule would have done. No real trades.
  // ADD = pair off the Sunday shortlist that reaches live score 25+; FLIP = shortlisted pair at 25+ against its Sunday bias.
  // Held from the moment it qualified to the weekly close (latest price while the week runs).
  function vPaperAdds() {
    const P = state.paper || LS.get("fx_paper"); if (!P || !P.weeks) return "";
    const pip = (s) => (s.endsWith("JPY") ? 0.01 : 0.0001), res = (e) => { const d = e.side === "BUY" ? 1 : -1; return { pips: (d * (e.last - e.entry)) / pip(e.pair), pct: d * (e.last / e.entry - 1) * 100 }; };
    const wk = Object.keys(P.weeks).sort().reverse(), all = [];
    const rows = wk.map((k) => { const ev = P.weeks[k].map((e) => Object.assign({ wk: k }, e, res(e))); all.push(...ev);
      const n = ev.length, won = ev.filter((e) => e.pips > 0).length, pips = ev.reduce((t, e) => t + e.pips, 0), avg = n ? ev.reduce((t, e) => t + e.pct, 0) / n : null;
      return `<tr class="grp"><td colspan="9"><b>Week of ${esc(k)}</b> <span class="mut">· ${n} event${n === 1 ? "" : "s"} · ${won}/${n} in profit · ${sg(pips, 0)} pips · avg ${isNum(avg) ? sg(avg, 2) + "%" : "–"}</span></td></tr>` +
        ev.map((e) => `<tr><td><span class="tag ${e.kind === "FLIP" ? "warn" : "info"}">${e.kind === "FLIP" ? "SWAP" : "ADD"}</span></td><td class="ccy">${esc(e.pair)}</td><td><span class="tag ${e.side === "BUY" ? "up" : "dn"}">${e.side}</span></td><td class="mut">${new Date(e.at).toLocaleString("en-GB", { timeZone: "Asia/Karachi", weekday: "short", hour: "2-digit", minute: "2-digit" })}</td><td class="r">${sg(e.sunScore, 0)} <span class="mut">${esc(e.tier || "")}</span></td><td class="r b">${sg(e.score, 0)}</td><td class="r">${e.entry}</td><td class="r b ${cls(e.pips)}">${sg(e.pips, 0)}</td><td class="r ${cls(e.pct, 0.01)}">${sg(e.pct, 2)}%</td></tr>`).join(""); }).join("");
    const n = all.length, won = all.filter((e) => e.pips > 0).length, avg = n ? all.reduce((t, e) => t + e.pct, 0) / n : null;
    return `<div style="height:16px"></div>` + card("Mid-week adds & swaps (paper)", `${n} events over ${wk.length} week${wk.length === 1 ? "" : "s"} · ${n ? Math.round((won / n) * 100) : 0}% in profit · avg ${isNum(avg) ? sg(avg, 2) + "%" : "–"} per event (compare with Bias-only hold above)`,
      n ? `<div class="tw"><table><thead><tr><th>Type</th><th>Pair</th><th>Side</th><th>When (PKT)</th><th class="r">Sunday score</th><th class="r">Live score</th><th class="r">Entry</th><th class="r">Pips</th><th class="r">%</th></tr></thead><tbody>${rows}</tbody></table></div>` : `<div class="empty">No mid-week add or swap yet.</div>`,
      `From 17 Dec the EA also trades these at half band with its normal entry rules (EA 1.31); this card keeps the simple hold-to-close result for comparison. ADD = a pair off the Sunday shortlist whose live score reaches ${P.line || 25} or more; SWAP = a shortlisted pair whose live score reaches ${P.line || 25} or more against its Sunday bias (paper trade in the new direction). Entry = MT5 bid when it first qualified, held to the weekly close (latest price while the week runs); none in the last 3 hours before the close. Compare after 4-6 weeks.`);
  }
  // 21-Dec (Aamir chose "Paper tracker at 5%"): live risk-mood overlay = Nasdaq move since Friday x currency sensitivity.
  // SNAPSHOT rows are scored against the rest of the week; ADD/DROP = pairs the overlay would push over / under the 25 line.
  function vPaperRisk() {
    const P = state.paperRisk || LS.get("fx_paper_risk"); if (!P || !P.weeks) return "";
    const CC = ["USD", "EUR", "GBP", "JPY", "CHF", "CAD", "AUD", "NZD"], PAIRS = [];
    for (let i = 0; i < 8; i++) for (let j = i + 1; j < 8; j++) PAIRS.push([CC[i], CC[j]]);
    const pip = (s) => (s.endsWith("JPY") ? 0.01 : 0.0001), DAY = ["Mon", "Tue", "Wed", "Thu"];
    const px = (m, a, b) => (m[a + b] ? m[a + b] : m[b + a] ? 1 / m[b + a] : null);
    const res = (e) => { const d = e.side === "BUY" ? 1 : -1; return { pips: (d * (e.last - e.entry)) / pip(e.pair), pct: d * (e.last / e.entry - 1) * 100 }; };
    let tH = 0, tN = 0, evAll = [];
    const wk = Object.keys(P.weeks).sort().reverse();
    const rows = wk.map((k) => { const W = P.weeks[k], last = W.last || {};
      const sn = (W.snaps || []).map((s) => { let h = 0, n = 0;
        PAIRS.forEach(([a, b]) => { const d = s.risk[a] - s.risk[b], p0 = px(s.prices, a, b), p1 = px(last, a, b); if (Math.abs(d) < 1e-6 || !p0 || !p1 || p0 === p1) return; n++; if ((d > 0) === (p1 > p0)) h++; });
        tH += h; tN += n; return `${DAY[s.day] || s.day} ${sg(s.move, 1)}% → ${n ? Math.round((h / n) * 100) + "%" : "–"}`; }).join(" · ");
      const ev = (W.events || []).map((e) => Object.assign({}, e, res(e))); evAll.push(...ev);
      const tilt = W.now ? CC.map((c) => `${c} ${sg(W.now.risk[c] * (P.weight || 5), 1)}`).join(" · ") : "";
      return `<tr class="grp"><td colspan="8"><b>Week of ${esc(k)}</b> <span class="mut">· Nasdaq ${W.now ? sg(W.now.move, 2) + "%" : "–"} since Friday${tilt ? " · tilt (pts): " + tilt : ""}${sn ? "<br>Rest-of-week pairs right after each NY close: " + sn : ""}</span></td></tr>` +
        ev.map((e) => `<tr><td><span class="tag ${e.kind === "DROP" ? "warn" : "info"}">${e.kind}</span></td><td class="ccy">${esc(e.pair)}</td><td><span class="tag ${e.side === "BUY" ? "up" : "dn"}">${e.side}</span></td><td class="mut">${new Date(e.at).toLocaleString("en-GB", { timeZone: "Asia/Karachi", weekday: "short", hour: "2-digit", minute: "2-digit" })}</td><td class="r">${sg(e.score, 0)}</td><td class="r b">${sg(e.paper, 0)}</td><td class="r b ${cls(e.pips)}">${sg(e.pips, 0)}</td><td class="r ${cls(e.pct, 0.01)}">${sg(e.pct, 2)}%</td></tr>`).join(""); }).join("");
    const adds = evAll.filter((e) => e.kind === "ADD"), drops = evAll.filter((e) => e.kind === "DROP"), av = (a) => (a.length ? a.reduce((t, e) => t + e.pct, 0) / a.length : null);
    const sub = `Rest-of-week: ${tN ? Math.round((tH / tN) * 100) + "%" : "–"} of ${tN} pair checks right · ADD ${adds.length} avg ${isNum(av(adds)) ? sg(av(adds), 2) + "%" : "–"} · DROP ${drops.length} avg ${isNum(av(drops)) ? sg(av(drops), 2) + "%" : "–"} (negative = overlay helped)`;
    return `<div style="height:16px"></div>` + card("Risk-mood overlay (paper)", sub,
      `<div class="tw"><table><thead><tr><th>Type</th><th>Pair</th><th>Side</th><th>When (PKT)</th><th class="r">Live score</th><th class="r">With overlay</th><th class="r">Pips</th><th class="r">%</th></tr></thead><tbody>${rows}</tbody></table></div>`,
      `Not used by the live score or the EA. Risk mood = Nasdaq-100 move since the prior Friday close × each currency's 10-year sensitivity (AUD +0.99, NZD +0.74, GBP +0.46, CAD +0.05, EUR −0.18, CHF −0.29, JPY −0.76, USD −1.0), full ±${P.weight || 5} points at a ${P.scale || 2}% move. Each NY close Mon–Thu the tilt is checked against the rest of the week (50% = no edge; the 2023–26 backtest gave 47–50%). ADD = a pair the overlay would lift to ${P.line || 25}+; DROP = a pair it would pull under ${P.line || 25} (shows what the live-direction trade made). Held to the weekly close. Compare after 4–6 weeks.`);
  }
  /* ---------- 31-Dec (Aamir): Reversal tab (owner view). Paper tracker of the weekly reversal model from the 31-Dec backtest:
     FX weekly Stretch fade (top 3 pairs, D1 trend against), gold and Nasdaq weekly fades; 3 ATR stop, Monday open to Friday close.
     Paper only: no EA, not in the live score. Data: live branch data/paper_reversal.json (tools/paper_reversal.py). ---------- */
  function vReversal() {
    const P = state.paperRev || LS.get("fx_paper_rev");
    if (!P || !P.rules) return card("Reversal model (paper)", "", `<div class="empty">${navigator.onLine ? "No tracker data yet. It appears after the next live update." : "Offline: no tracker data stored on this device yet."}</div>`);
    const R = P.rules, risk = (R.example * R.riskPct) / 100, CC = ["USD", "EUR", "GBP", "JPY", "AUD", "NZD", "CAD", "CHF"];
    const dp = (s) => (s === "USTEC" ? 1 : s === "XAUUSD" ? 2 : s.endsWith("JPY") ? 3 : 5), pf = (s, v) => (isNum(v) ? (+v).toFixed(dp(s)) : "–");
    const tm = (t) => (t ? new Date(t).toLocaleString("en-GB", { timeZone: "Asia/Karachi", weekday: "short", day: "numeric", month: "short", hour: "2-digit", minute: "2-digit" }) : "–");
    const wl = (w) => new Date(w + "T00:00:00Z").toLocaleDateString("en-GB", { day: "numeric", month: "short", year: "numeric", timeZone: "UTC" });
    const ws = (w) => wl(w).replace(/ \d{4}$/, "");
    const mk = { FX: "FX", XAUUSD: "Gold", USTEC: "Nasdaq" };
    const T = (P.trades || []).slice().sort((a, b) => (a.entryAt || a.week).localeCompare(b.entryAt || b.week));
    const closed = T.filter((t) => t.status === "closed" && t.why !== "NO PRICE"), open = T.filter((t) => t.status === "open");
    let run = 0;
    const runOf = {}; closed.forEach((t) => { run += t.R; runOf[t.id] = run; });
    const totR = run, wins = closed.filter((t) => t.R > 0).length, openR = open.reduce((a, t) => a + (t.R || 0), 0);
    const by = (m) => { const c = closed.filter((t) => t.mkt === m); return `${c.length} · ${sg(c.reduce((a, t) => a + t.R, 0), 2)}R`; };
    let h = `<div class="grid g4">
      <div class="kpi"><div class="l">Closed paper trades</div><div class="v">${closed.length}</div><div class="s">${closed.length ? Math.round((wins / closed.length) * 100) + "% in profit" : "tracking since " + wl(R.start)}${open.length ? ` · ${open.length} open` : ""}</div></div>
      <div class="kpi"><div class="l">Total result</div><div class="v ${cls(totR, 0.001)}">${sg(totR, 2)}R</div><div class="s">FX ${by("FX")} · Gold ${by("XAUUSD")} · Nasdaq ${by("USTEC")}</div></div>
      <div class="kpi"><div class="l">$${R.example.toLocaleString()} example at ${R.riskPct}% risk</div><div class="v ${cls(totR, 0.001)}">$${(R.example + totR * risk).toFixed(2)}</div><div class="s">$${risk.toFixed(0)} risked per trade${open.length ? ` · open trades ${sg(openR * risk, 2)}` : ""}</div></div>
      <div class="kpi"><div class="l">Backtest reference</div><div class="s" style="margin-top:6px">FX ~25 trades/yr +0.07R · Gold ~3/yr +0.19R · Nasdaq ~8/yr +0.06R. About +2.8R a year in all; small samples.</div></div>
    </div>`;
    const zrow = (z) => CC.map((c) => { const v = z ? z[c] : null; return `<td class="r ${isNum(v) && Math.abs(v) > R.fxZ ? "b " + (v > 0 ? "up" : "dn") : "mut"}">${isNum(v) ? sg(v, 2) : "–"}</td>`; }).join("");
    const picks = (pk) => (pk && pk.length ? pk.map((p) => `<span class="tag ${p.take ? (p.side === "BUY" ? "up" : "dn") : ""}">${p.side} ${esc(p.pair)}${p.take ? "" : " · skipped, D1 trend agrees"}</span>`).join(" ") : `<span class="mut">no currency past ±${R.fxZ}</span>`);
    const sigRows = [];
    if (P.next && P.next.z) sigRows.push(`<tr><td class="b">${ws(P.next.week)} <span class="latest">next</span></td>${zrow(P.next.z)}<td>${picks(P.next.picks)}</td></tr>`);
    Object.keys(P.weeks || {}).sort().reverse().forEach((w) => { const f = (P.weeks[w] || {}).fx || {}; sigRows.push(`<tr><td class="b">${ws(w)}</td>${zrow(f.z)}<td>${picks(f.picks)}</td></tr>`); });
    h += `<div style="height:16px"></div>` + card("FX signal by trade week", `Each currency's week move ÷ its usual (26-week) size, at the prior Friday close. Beyond ±${R.fxZ} it is faded; top ${R.top} pairs, traded only against the D1 trend.`,
      `<div class="tw"><table><thead><tr><th>Trade week</th>${CC.map((c) => `<th class="r">${c}</th>`).join("")}<th>Pairs</th></tr></thead><tbody>${sigRows.join("") || `<tr><td colspan="10" class="mut">No week yet.</td></tr>`}</tbody></table></div>`);
    const ix = P.idx || {};
    const irow = Object.keys(R.idx || {}).map((k) => { const z = (ix[k] || {}).z || {}, wk = Object.keys(z).sort().reverse().slice(0, 6), th = R.idx[k].z;
      const zt = wk.map((w) => { const on = Math.abs(z[w]) > th; return `<span class="tag ${on ? (z[w] > 0 ? "dn" : "up") : ""}">${ws(w)}: ${sg(z[w], 2)}${on ? (z[w] > 0 ? " SELL" : " BUY") : ""}</span>`; }).join(" ");
      return `<tr><td class="b">${esc(R.idx[k].name)} <span class="mut">(${esc(R.idx[k].sym)}, ±${th})</span></td><td class="r">${ix[k] && ix[k].last ? pf(k, ix[k].last.px) : "–"}</td><td>${zt || '<span class="mut">waiting for prices</span>'}</td></tr>`; }).join("");
    h += `<div style="height:16px"></div>` + card("Gold and Nasdaq signal by trade week", "Own week move ÷ its 26-week size at the prior Friday close; beyond the line it is faded the next week.",
      `<div class="tw"><table><thead><tr><th>Market</th><th class="r">Last</th><th>Trade week: size of last week's move</th></tr></thead><tbody>${irow}</tbody></table></div>`);
    const rows = T.slice().reverse().map((t) => { const isO = t.status === "open", isP = t.status === "pending", px = isO ? t.last : t.exit;
      const why = isO ? ' <span class="latest">open</span>' : t.why ? ` <span class="tag ${t.why === "STOP" ? "dn" : ""}">${t.why === "FRIDAY" ? "Fri close" : t.why === "STOP" ? "stop" : esc(t.why)}</span>` : "";
      return `<tr><td class="mut">${ws(t.week)}</td><td>${mk[t.mkt] || esc(t.mkt)}</td><td class="ccy">${esc(t.pair)}</td><td><span class="tag ${t.side === "BUY" ? "up" : "dn"}">${t.side}</span></td><td class="mut">${isP ? "waits for Monday open" : tm(t.entryAt)}</td><td class="r">${pf(t.pair, t.entry)}</td><td class="r dn">${pf(t.pair, t.stop)}</td><td class="r">${pf(t.pair, px)}${why}</td><td class="r b ${cls(t.R, 0.001)}">${isP ? "–" : sg(t.R, 2) + "R"}</td><td class="r ${cls(runOf[t.id], 0.001)}">${isNum(runOf[t.id]) ? sg(runOf[t.id], 2) + "R" : ""}</td><td class="r ${cls(t.R, 0.001)}">${isP ? "" : sg(t.R * risk, 2)}</td><td class="r">${isNum(runOf[t.id]) ? "$" + (R.example + runOf[t.id] * risk).toFixed(2) : ""}</td></tr>`; }).join("");
    h += `<div style="height:16px"></div>` + card("Paper trades", `Since ${wl(R.start)} · result in R (risk = ${R.stopAtr} × D1 ATR14) after a ${R.costAtr} ATR cost, like the backtest · $ = R × $${risk.toFixed(0)}`,
      rows ? `<div class="tw"><table><thead><tr><th>Week</th><th>Market</th><th>Pair</th><th>Side</th><th>Entry (PKT)</th><th class="r">Entry</th><th class="r">Stop</th><th class="r">Exit / last</th><th class="r">Result</th><th class="r">Running</th><th class="r">$</th><th class="r">$${R.example.toLocaleString()} example</th></tr></thead><tbody>${rows}</tbody></table></div>` : `<div class="empty">No paper trade yet. Signals are rare: most weeks no currency moves more than ${R.fxZ}× its usual week.</div>`,
      `Paper only: no EA and not part of the live score. FX prices are the MT5 bids from the monitor EA (D1 bars on the MT5 server day; stops checked on prices logged every few minutes, the backtest used H1 highs/lows). Gold and Nasdaq come from Yahoo Finance daily bars of the front futures (GC=F, NQ=F), stops checked on daily highs/lows; the backtest used MT5 XAUUSD and USTEC. Entry = first price of the week (Monday open), exit = last price before the Friday close.${P.updated ? " Updated " + tm(P.updated) + " PKT." : ""}`);
    return h;
  }
  function vPerformance() {
    const ps = WEEKS.map(weekPerf).filter((p) => p && !p.none);
    const rec = tradeRecord() + `<div style="height:16px"></div>`;
    const hyp = `<div style="height:16px"></div><div class="note" style="margin:0 0 12px"><b>Model accuracy below is hypothetical.</b> It checks whether each week's bias pointed the right way, using ECB daily reference rates from the prior Friday to the week's last fix (19 Oct 2026 onward). No orders, spreads, commissions or slippage are involved, and reference rates differ from broker prices. Past performance does not guarantee future results.</div>`;
    if (!ps.length) return rec + card("Performance", "", `<div class="empty">${navigator.onLine ? "Loading price history…" : "Price history not downloaded yet. Connect once to fetch it; it's then stored for offline use."}</div>`);
    const agg = (k) => { let n = 0, h = 0; ps.forEach((p) => p[k].forEach((x) => { if (x.r) { n++; if (x.r.pips > 0) h++; } })); return n ? h / n : null; };
    const allN = ps.reduce((t, p) => t + p.all.length, 0), allH = ps.reduce((t, p) => t + p.all.filter((x) => x.r.pips > 0).length, 0);
    const t5N = ps.reduce((t, p) => t + p.top5.length, 0), t5H = ps.reduce((t, p) => t + p.top5.filter((x) => x.r.pips > 0).length, 0);
    const planPips = ps.reduce((t, p) => t + p.planPips, 0);
    const rhos = ps.map((p) => p.rho).filter(isNum);
    let h = rec + hyp + `<div class="grid g4">
      <div class="kpi"><div class="l">Trade picks in profit (hypothetical)</div><div class="v">${agg("plan") !== null ? Math.round(agg("plan") * 100) + "%" : "–"}</div><div class="s">${ps.reduce((t, p) => t + p.plan.filter((x) => x.r).length, 0)} trades · ${sg(planPips, 0)} pips total</div></div>
      <div class="kpi"><div class="l">Top-5 bias hit rate</div><div class="v">${t5N ? Math.round((t5H / t5N) * 100) + "%" : "–"}</div><div class="s">${t5H}/${t5N} strongest scores right</div></div>
      <div class="kpi"><div class="l">All 28 pairs bias hit rate</div><div class="v">${allN ? Math.round((allH / allN) * 100) + "%" : "–"}</div><div class="s">${allH}/${allN} pair-weeks</div></div>
      <div class="kpi"><div class="l">Currency rank accuracy</div><div class="v ${cls(rhos.length ? rhos.reduce((a, b) => a + b, 0) / rhos.length : null, 0.1)}">${rhos.length ? (rhos.reduce((a, b) => a + b, 0) / rhos.length).toFixed(2) : "–"}</div><div class="s">avg rank correlation (+1 perfect, 0 random)</div></div>
    </div>`;
    { const hs = ps.map((p) => p.hold).filter(Boolean), n = hs.reduce((t, x) => t + x.n, 0);
      const wavg = (k, kn) => { const m = hs.filter((x) => isNum(x[k]) && x[kn]); const c = m.reduce((t, x) => t + x[kn], 0); return c ? { v: m.reduce((t, x) => t + x[k] * x[kn], 0) / c, n: c } : null; };
      const all = wavg("avg", "n"), dw = wavg("dW", "dWn"), da = wavg("dA", "dAn"), hit = n ? hs.reduce((t, x) => t + x.hit * x.n, 0) / n : null;
      h += `<div style="height:16px"></div><div class="grid g4">
        <div class="kpi"><div class="l">Bias-only hold (shortlist)</div><div class="v">${isNum(hit) ? Math.round(hit * 100) + "%" : "–"}</div><div class="s">${n} pair-weeks in profit · avg ${all ? sg(all.v, 2) + "%" : "–"} per pair-week</div></div>
        <div class="kpi"><div class="l">…when D1 agreed</div><div class="v ${dw ? cls(dw.v, 0.01) : ""}">${dw ? sg(dw.v, 2) + "%" : "–"}</div><div class="s">${dw ? dw.n : 0} pair-weeks</div></div>
        <div class="kpi"><div class="l">…when D1 was against</div><div class="v ${da ? cls(da.v, 0.01) : ""}">${da ? sg(da.v, 2) + "%" : "–"}</div><div class="s">${da ? da.n : 0} pair-weeks</div></div>
        <div class="kpi"><div class="l">What it tests</div><div class="s" style="margin-top:6px">Every shortlisted pair held in the bias direction from the prior Friday fix, no technical gate. Compare with the EAs: OneRoyal/5ers (pullback + flip)${SHOW_FTMO ? " and FTMO (trend mode)" : ""}.</div></div>
      </div>`; }
    if (OWNER) h += vPaperAdds() + vPaperRisk();
    // bar chart of weekly trade pips
    const mx = Math.max(10, ...ps.map((p) => Math.abs(p.planPips)), ...ps.map((p) => Math.abs(p.top5Pips)));
    const W = 1000, H = 230, bw = W / ps.length;
    const y0 = H / 2;
    const bars = ps.slice().reverse().map((p, i) => {   // 7-Dec (Aamir): newest week first
      const a = (p.planPips / mx) * (H / 2 - 16), b = (p.top5Pips / mx) * (H / 2 - 16);
      const x = i * bw;
      return `<rect x="${x + bw * 0.18}" width="${bw * 0.3}" y="${a >= 0 ? y0 - a : y0}" height="${Math.abs(a)}" rx="3" fill="${a >= 0 ? "var(--up)" : "var(--dn)"}"/><rect x="${x + bw * 0.52}" width="${bw * 0.3}" y="${b >= 0 ? y0 - b : y0}" height="${Math.abs(b)}" rx="3" fill="${b >= 0 ? "rgba(34,211,127,.45)" : "rgba(255,93,98,.45)"}"/><text x="${x + bw / 2}" y="${H - 2}" text-anchor="middle">${esc(p.w.label.replace(/ 2026/, ""))}</text><text x="${x + bw * 0.33}" y="${a >= 0 ? y0 - a - 4 : y0 + Math.abs(a) + 11}" text-anchor="middle">${Math.round(p.planPips)}</text>`;
    }).join("");
    h += `<div style="height:16px"></div>` + card("Pips per week", "Solid = Trade picks · light = top-5 scores (all directions as predicted)", `<svg class="chart" viewBox="0 0 ${W} ${H}" width="100%" style="max-height:260px" preserveAspectRatio="xMidYMid meet"><line x1="0" x2="${W}" y1="${y0}" y2="${y0}" stroke="var(--line2)"/>${bars}</svg>`);
    const rows = ps.slice().reverse().map((p) => `<tr class="click" data-week="${p.w.id}"><td class="b">${esc(p.w.label)}${p.final ? "" : ' <span class="latest">in progress</span>'}</td><td class="r">${p.plan.filter((x) => x.r).length}</td><td class="r">${p.planHit !== null && p.plan.some((x) => x.r) ? Math.round(p.planHit * 100) + "%" : "–"}</td><td class="r b ${cls(p.planPips)}">${p.plan.length ? sg(p.planPips, 0) : "–"}</td><td class="r">${p.watch.some((x) => x.r) ? Math.round(p.watchHit * 100) + "%" : "–"}</td><td class="r">${Math.round(p.top5Hit * 100)}%</td><td class="r ${cls(p.top5Pips)}">${sg(p.top5Pips, 0)}</td><td class="r">${Math.round(p.allHit * 100)}%</td><td class="r ${cls(p.rho, 0.1)}">${isNum(p.rho) ? p.rho.toFixed(2) : "–"}</td>${holdCells(p.hold)}</tr>`).join("");
    h += `<div style="height:16px"></div>` + card("By week", "Hit = pair moved in the predicted direction from the prior Friday fix to the week's last fix",
      `<div class="tw"><table><thead><tr><th>Week</th><th class="r">Trades</th><th class="r">Trade hit</th><th class="r">Trade pips</th><th class="r">Watch hit</th><th class="r">Top-5 hit</th><th class="r">Top-5 pips</th><th class="r">All-28 hit</th><th class="r">Ccy rank ρ</th><th class="r">Bias-only hold</th><th class="r">D1 with</th><th class="r">D1 against</th></tr></thead><tbody>${rows}</tbody></table></div>`);
    const det = ps.slice().reverse().map((p) => p.plan.concat(p.watch).filter((x) => x.r).map((x) => `<tr><td class="mut">${esc(p.w.label)}</td><td class="b">${x.p.pair}</td><td>${biasTxt(x.p.planBias)}</td><td>${tier(x.p.tier)}</td><td class="r">${f(x.r.open, x.p.pair.endsWith("JPY") ? 3 : 5)}</td><td class="r">${f(x.r.close, x.p.pair.endsWith("JPY") ? 3 : 5)}</td><td class="r b ${cls(x.r.pips)}">${sg(x.r.pips, 0)}</td><td class="r ${cls(x.r.pct)}">${sg(x.r.pct, 2)}%</td><td>${spark(x.r.path.map((q) => q.v), 90, 22)}</td></tr>`).join("")).join("");
    h += `<div style="height:16px"></div>` + card("Shortlisted pairs, every week", "", `<div class="tw"><table><thead><tr><th>Week</th><th>Pair</th><th>Bias</th><th>Tier</th><th class="r">Open</th><th class="r">Close</th><th class="r">Pips</th><th class="r">%</th><th>Path</th></tr></thead><tbody>${det}</tbody></table></div>`,
      "Prices: ECB daily reference rates (~16:00 CET) via frankfurter.dev, cached on this device for offline use; the current week uses MT5 live prices when the monitor EA is running. This measures the model's direction, not your broker fills, entries or stops.");
    return h;
  }


  /* ---------- 3-Dec (Aamir): Trades tab. Every open / closed auto-trade on an H1 chart with Dow Fib v14 structure (HL/LH),
     the bias-direction Fib, entry, SL and TP, and a text box with the trade logic. Bars + structure come from the OneRoyal
     monitor's last update (live.json setups); the 5ers / FTMO feeds carry only their trades, so their charts use those bars too. ---------- */
  function tradesOf(name, A) {
    const out = [], op = Array.isArray(A.opened) ? A.opened : [];
    (A.positions || []).forEach((p) => out.push({ acct: name, open: true, pair: p.sym.slice(0, 6), sym: p.sym, side: p.side, lots: p.lots, entry: +p.open, sl: +p.sl, tp: +p.tp, now: +p.now, pl: p.pl, t0: p.since, comment: p.comment || "", log: op.find((o) => o.pair === p.sym.slice(0, 6) && Math.abs(new Date(o.at) - new Date(p.since)) < 3 * 3600e3), ccy: A.ccy }));
    (A.closed || []).forEach((c) => { const e = +c.open, x = +c.close, d = x - e;   // closed deals carry no SL/TP: rebuild them from the exit (TP = 1R)
      const known = isNum(+c.sl) && +c.sl && isNum(+c.tp) && +c.tp;   // 6-Dec: the public feed carries SL/TP recorded while the trade was open
      const sl = known ? +c.sl : c.why === "SL" ? x : c.why === "TP" ? e - d : null, tp = known ? +c.tp : c.why === "TP" ? x : c.why === "SL" ? e - d : null;
      out.push({ acct: name, open: false, pair: c.sym.slice(0, 6), sym: c.sym, side: c.side, lots: c.lots, entry: e, close: x, sl, tp, approx: !known, pl: c.pl, why: c.why, t0: c.opened, t1: c.at, log: op.find((o) => o.pair === c.sym.slice(0, 6) && Math.abs(new Date(o.at) - new Date(c.opened)) < 3 * 3600e3), comment: /FXBM/.test(c.comment || "") ? c.comment : A.role === "SOLO" && /FTMO/i.test(name) ? "FXBM X TREND TR" : "", ccy: A.ccy }); });
    return out;
  }
  function allTrades() {
    const feeds = OWNER ? [["OneRoyal", state.live], ["5ers", state.live5], ["FTMO", state.liveF]] : [["5ers", state.live5]];
    let out = [];
    feeds.forEach(([acct, F]) => { const A = F && F.autoTrade; if (A) out = out.concat(tradesOf(A.account || acct, A)); });
    if (OWNER) (state.liveEW || []).forEach((F) => { const A = F.autoTrade; if (A) out = out.concat(tradesOf(A.account || "EW", A).map((T) => Object.assign(T, { ewF: F }))); });
    return out;
  }
  /* 4-Dec (Aamir): per-trade chart. Open trade = live (redrawn with every MT5 update). Closed trade = bars up to one H1 candle
     after the exit candle; once that candle has closed the chart (bars + Dow Fib structure) is saved on this device and never changes. */
  const tcKey = (T) => [T.acct, T.sym, T.t0, T.open ? "o" : "c"].join("|");
  // 23-Dec: Elliott Wave trades carry their own H1 bars and wave points (EW feed), not the monitor's setups
  function ewRow(T) {
    const E = T.ewF && T.ewF.ew; if (!E) return null;
    const c = (E.charts || []).find((x) => x.pair === T.pair); if (!c || !Array.isArray(c.bars)) return null;
    const near = (a, b) => a && b && Math.abs(new Date(a) - new Date(b)) < 3 * 3600e3;
    const tr = (E.trades || []).slice().reverse().find((x) => x.pair === T.pair && near(x.at, T.t0));
    const ws = tr ? tr.w : T.open && c.count && c.count.status === 1 ? c.count.w : null;
    return { bars: { h1: c.bars }, srvOff: c.srvOff, ewW: ws || null, ewTrig: tr ? +tr.trig : null, ewCount: c.count };
  }
  function tradeSetup(T) {
    const L0 = state.live, r = T.ewF ? ewRow(T) : L0 && L0.week && Array.isArray(L0.setups) ? L0.setups.find((x) => x.pair === T.pair) : null;
    if (T.open) return { r: r && r.bars ? r : null, mode: "live" };
    const fk = "fx_tc_" + tcKey(T), saved = LS.get(fk, null);
    if (saved && saved.bars) return { r: saved, mode: "frozen" };
    const bars = r && r.bars && Array.isArray(r.bars.h1) ? r.bars.h1.filter((b) => Array.isArray(b) && b.length >= 5) : [];
    if (!bars.length || !T.t1) return { r: null, mode: "none" };
    const off = isNum(r.srvOff) ? r.srvOff : 0, tc = new Date(T.t1).getTime() / 1000 + off;
    let ic = -1; bars.forEach((b, i) => { if (b[0] <= tc) ic = i; });
    if (ic < 0) return { r: null, mode: "gone" };
    const cut = Object.assign({}, r, { bars: { h1: bars.slice(0, ic + 2) } });
    if (bars.length >= ic + 3) {   // the candle after the exit candle has closed: freeze
      LS.set(fk, cut);
      const idx = LS.get("fx_tc_idx", []).filter((k) => k !== fk).concat([fk]);
      while (idx.length > 80) { try { localStorage.removeItem(idx.shift()); } catch (e) { } }
      LS.set("fx_tc_idx", idx);
      return { r: cut, mode: "frozen" };
    }
    return { r: cut, mode: "closing" };
  }
  const tradeAvail = (T) => !!tradeSetup(T).r;
  // 4-Dec (Aamir): one-line BabyPips / COT / seasonal comments per trade
  function bpNote(w, ccy) {
    const M = w.macroPulse; if (!M) return null;
    const r = (M.rows || []).find((x) => x.ccy === ccy);
    let txt = "", at = "";
    (M.entries || []).slice().sort((a, b) => String(a.utc).localeCompare(String(b.utc))).forEach((e) => {
      if (e.kind === "recap") String(e.drivers || "").split(/;\s*/).forEach((seg) => { const i = seg.indexOf(":"); if (i > 0 && seg.slice(0, i).split("/").map((x) => x.trim()).includes(ccy)) { txt = seg.slice(i + 1).trim(); at = e.utc; } });
      else if (e.score && e.score[ccy] !== undefined) { txt = String(e.drivers || ""); at = e.utc; }
    });
    return { score: r ? r.adjRaw : null, net: r ? r.net : null, txt, at };
  }
  const short = (t, n) => (t.length > n ? t.slice(0, n - 1).trim() + "…" : t);
  function fundExtra(w, T, b, q) {
    const B = T.pair.slice(0, 3), Q = T.pair.slice(3, 6), sgn = T.side === "BUY" ? 1 : -1;
    const verdict = (d) => (!isNum(d) || Math.abs(d) < 1e-9 ? "neutral" : d * sgn > 0 ? "supports " + T.side : "against " + T.side);
    // BabyPips
    const nb = bpNote(w, B), nq = bpNote(w, Q);
    const bpTx = (c, n) => `${c} ${n && isNum(n.score) ? sg(n.score, 1) : "–"}${n && n.txt ? ` “${short(n.txt, 46)}”` : ""}`;
    const bp = nb || nq ? `BabyPips: ${bpTx(B, nb)} vs ${bpTx(Q, nq)} → ${verdict(nb && nq && isNum(nb.score) && isNum(nq.score) ? nb.score - nq.score : null)}` : "BabyPips: no pulse this week";
    // COT
    const kf = (v) => (Math.abs(v) >= 1000 ? (v / 1000).toFixed(1) + "k" : String(Math.round(v)));
    const ct = (c, x) => `${c} net ${isNum(x.cotCurr) ? kf(x.cotCurr) : "–"}${x.cotParts && isNum(x.cotParts.changePct) ? ` (${sg(x.cotParts.changePct, 1)}% vs prev report)` : isNum(x.cotChg) ? ` (${sg(x.cotChg, 0)})` : ""}${isNum(x.rsi52) ? `, RSI ${x.rsi52.toFixed(0)}` : ""}`;
    const cot = `COT: ${ct(B, b)} vs ${ct(Q, q)} → ${verdict(isNum(b.cot) && isNum(q.cot) ? b.cot - q.cot : null)}`;
    // Seasonal (insights.js 'seasonal' = 10y % of years up for this month; model score = 50% MT5 stretch + 50% 10y score)
    const I = window.FXINSIGHT, si = (c) => (I && Array.isArray(I.seasonal) ? I.seasonal.find((x) => x.ccy === c) : null);
    const se = (c, x) => { const s0 = si(c); return `${c} ${s0 && isNum(s0.pctUp10y) ? s0.pctUp10y.toFixed(0) + "% yrs up" : ""}${isNum(x.seas) ? ` (${sg(x.seas * 100, 0)})` : ""}`; };
    const seas = `Seasonal (10y): ${se(B, b)} vs ${se(Q, q)} → ${verdict(isNum(b.seas) && isNum(q.seas) ? b.seas - q.seas : null)}`;
    return [bp, cot, seas];
  }
  // 30-Dec (Aamir): plain-language Fundamental box for ordinary traders (no model scores, weights or thresholds)
  const CCY_NAME = { USD: "US dollar", EUR: "euro", GBP: "pound", JPY: "yen", CHF: "Swiss franc", CAD: "Canadian dollar", AUD: "Australian dollar", NZD: "New Zealand dollar", XAU: "gold" };
  function fundPlain(w, T, p, b, q) {
    const B = T.pair.slice(0, 3), Q = T.pair.slice(3, 6), nB = CCY_NAME[B] || B, nQ = CCY_NAME[Q] || Q, sgn = T.side === "BUY" ? 1 : -1, act = T.side === "BUY" ? "buy" : "sell";
    const vd = (d) => (!isNum(d) || Math.abs(d) < 0.05 ? "no clear edge" : d * sgn > 0 ? "supports the " + act : "against the " + act);
    const tone = (v, pos, neg, mid) => (!isNum(v) ? "no data" : v >= 0.4 ? pos : v >= 0.15 ? "slightly " + pos : v <= -0.4 ? neg : v <= -0.15 ? "slightly " + neg : mid);
    // two currencies: "X for the pound, Y for the yen"; same word for both -> say which side is a little better
    const two = (vB, vQ, pos, neg, mid) => {
      const tB = tone(vB, pos, neg, mid), tQ = tone(vQ, pos, neg, mid);
      if (tB !== tQ || !isNum(vB) || !isNum(vQ) || Math.abs(vB - vQ) < 0.05) return `${tB} for the ${nB}, ${tQ} for the ${nQ}`;
      return `${tB} for both, a little better for the ${vB > vQ ? nB : nQ}`;
    };
    const out = [];
    const sc = isNum(p.score) ? p.score : null;
    if (sc === null) out.push(`Overall: no fundamental reading for ${B}/${Q} this week`);
    else {
      const sz = Math.abs(sc) >= 50 ? "strongly" : Math.abs(sc) >= 25 ? "clearly" : "slightly";
      const strong = sc >= 0 ? nB : nQ, weak = sc >= 0 ? nQ : nB;
      out.push(sc * sgn > 0 ? `Overall: fundamentals ${sz} favour this ${act}. The ${strong} looks stronger than the ${weak} right now`
        : `Overall: fundamentals now lean the other way (${sc >= 0 ? "buy" : "sell"}). The ${strong} looks stronger than the ${weak} right now`);
    }
    out.push(`Economic data (last few weeks): ${two(b.fund, q.fund, "positive", "negative", "mixed")} → ${vd(isNum(b.fund) && isNum(q.fund) ? b.fund - q.fund : null)}`);
    if ((isNum(b.news) && b.news) || (isNum(q.news) && q.news))
      out.push(`This week's releases: ${two(b.news, q.news, "better than expected", "worse than expected", "in line")} → ${vd(b.news - q.news)}`);
    const nb = bpNote(w, B), nq = bpNote(w, Q), hd = (n) => (n && n.txt ? ` (“${short(n.txt, 60)}”)` : "");
    out.push(`Market news and central banks: ${tone(b.macro, "supportive", "negative", "neutral")} for the ${nB}${hd(nb)}, ${tone(q.macro, "supportive", "negative", "neutral")} for the ${nQ}${hd(nq)} → ${vd(isNum(b.macro) && isNum(q.macro) ? b.macro - q.macro : null)}`);
    const pos = (c, x) => {
      if (!isNum(x.cotCurr)) return `no data for the ${c}`;
      const dir = x.cotCurr >= 0 ? "long" : "short", chg = isNum(x.cotPrev) ? x.cotCurr - x.cotPrev : null;
      const mv = !isNum(chg) || chg === 0 ? "" : (chg > 0) === (x.cotCurr >= 0) ? `, and adding to it` : `, but cutting it`;
      const ext = isNum(x.rsi52) && x.rsi52 >= 90 ? " (very crowded on the buy side)" : isNum(x.rsi52) && x.rsi52 <= 10 ? " (very crowded on the sell side)" : "";
      return `net ${dir} the ${c}${mv}${ext}`;
    };
    out.push(`Big traders (CFTC report): ${pos(nB, b)}; ${pos(nQ, q)} → ${vd(isNum(b.cot) && isNum(q.cot) ? b.cot - q.cot : null)}`);
    const I = window.FXINSIGHT, si = (c) => (I && Array.isArray(I.seasonal) ? I.seasonal.find((x) => x.ccy === c) : null), sB = si(B), sQ = si(Q);
    if (sB && sQ && isNum(sB.pctUp10y) && isNum(sQ.pctUp10y))
      out.push(`Time of year: the ${nB} rose in this week in ${sB.pctUp10y.toFixed(0)}% of the last 10 years, the ${nQ} in ${sQ.pctUp10y.toFixed(0)}% → ${vd(Math.abs(sB.pctUp10y - sQ.pctUp10y) < 10 ? null : sB.pctUp10y - sQ.pctUp10y)}`);
    return out;
  }
  function fibState(ret) {
    if (!isNum(ret)) return "";
    if (ret < 0) return "beyond the leg end = continuation (new " + "extreme)";
    if (ret < 23.6) return "shallow = continuation";
    if (ret < 38.2) return "pullback starting (23.6–38.2)";
    if (ret <= 61.8) return "retracement in the 38.2–61.8 entry zone";
    if (ret <= 100) return "deep retracement (>61.8, late)";
    return "leg broken (>100)";
  }
  function tradeLogic(w, T, r) {
    const S = snapshot(w), p = S.pairs[T.pair] || {}, b = S.ccy[T.pair.slice(0, 3)] || {}, q = S.ccy[T.pair.slice(3, 6)] || {};
    const m = /FXBM \S+ (FULL|LOW|FLIP|TREND)\s+(FB|FL|TR|EG|CT|GT|DF)?/.exec(T.comment || ""), band = T.log ? T.log.band : m ? m[1] : "";
    const code = T.log ? ({ FIBBREAK: "FB", FLIP: "FL", TREND: "TR", ENGULF: "EG", COUNTER: "CT", GOLDEN: "GT", D1FIB: "DF" })[T.log.trig] : m ? m[2] : "";
    const pip = T.pair.startsWith("XAU") ? 0.1 : T.pair.endsWith("JPY") ? 0.01 : 0.0001, slP = isNum(T.sl) && T.sl ? Math.abs(T.entry - T.sl) / pip : null, tpP = isNum(T.tp) && T.tp ? Math.abs(T.tp - T.entry) / pip : null;
    const stTx = (c) => `${c.ccy || ""} ${isNum(c.strength) ? sg(c.strength) : "–"}${c.fundBias ? ` · Fund ${c.fundBias}` : ""}${isNum(c.macro) ? ` · Macro ${sg(c.macro * 100, 0)}` : ""}`;
    const want = T.side === "BUY" ? "UP" : "DOWN", d1 = r ? r.d1Trend : (p.tech && p.tech.d1), h1 = r ? r.h1Trend : "";
    const dL = r ? biasLeg(Object.assign({}, r, { bias: T.side }), "d1", true) : null, hL = r ? biasLeg(Object.assign({}, r, { bias: T.side }), "h1", true) : null;
    const fundNum = [`Score ${isNum(p.score) ? sg(p.score) : "–"} now (Sunday ${isNum(p.planScore) ? sg(p.planScore) : "–"}) · ${p.tier || "–"}`, `Base ${stTx(b)}`, `Quote ${stTx(q)}`].concat(fundExtra(w, T, b, q));
    const fund = fundPlain(w, T, p, b, q);
    const wt = (t) => (t ? (t === want ? " (with the trade)" : " (against the trade)") : "");
    const entryType = T.plan ? "Setup plan: entry at the open of the H1 candle after the alert, SL = alert's H1 level, TP 1R" : code === "FB" ? `Retracement entry: H1 pullback${T.log && isNum(T.log.trigAt) ? ` ${T.log.trigAt.toFixed(0)}%` : ""} into 38.2–61.8, then close back beyond 23.6 (38.2–50 pullback), 38.2 (50–61.8) or 50 (61.8 touch)` : code === "CT" ? `Counter-trend entry (half band): D1 trend against the bias, H1 pullback${T.log && isNum(T.log.trigAt) ? ` ${T.log.trigAt.toFixed(0)}%` : ""} into 38.2–61.8 of the newest bias-direction H1 swing, then close back beyond 23.6 (38.2–50 pullback), 38.2 (50–61.8) or 50 (61.8 touch)` : code === "FL" ? "Continuation entry: H1 flip to the trade side + Alligator open" : code === "TR" ? "Continuation entry: trend mode, H1 trend = bias" : code === "GT" ? `Golden trade (half band, 2R): first sweep of a Daily ${T.side === "BUY" ? "HL" : "LH"}${T.log && isNum(T.log.gtLvl) ? " " + T.log.gtLvl : ""} against the D1 trend, then a strong engulfing H1 close back` : code === "DF" ? `Daily Fib-break: D1 pullback${T.log && isNum(T.log.trigAt) ? ` ${T.log.trigAt.toFixed(0)}%` : ""} touched 50 or 61.8, then a D1 close back beyond 38.2 or 50 (H1 Fib level not needed)` : code === "EG" ? "Retracement entry: engulfing in the entry zone" : "Entry type not in the closed-trade record";
    const nowFib = hL && isNum(hL.ret) ? ` · ${T.open ? "now" : "at the chart end"} ${hL.ret.toFixed(0)}% of the H1 leg, ${fibState(hL.ret)}` : "";
    const dp = T.pair.startsWith("XAU") ? 2 : T.pair.endsWith("JPY") ? 3 : 5, px = (v) => (isNum(v) && v ? (+v).toFixed(dp) : "–");
    const tech = [`Daily trend: ${d1 || "–"}${wt(d1)}${T.log && isNum(T.log.d1Ret) ? ` · D1 retraced ${T.log.d1Ret.toFixed(0)}% at entry` : dL && isNum(dL.ret) ? ` · D1 retraced ${dL.ret.toFixed(0)}%` : ""}`,
      `H1 trend: ${h1 || "–"}${wt(h1)}`,
      `Fib bias: ${entryType}${nowFib}`,
      `Entry ${px(T.entry)} · SL ${px(T.sl)}${slP != null ? ` (${slP.toFixed(1)}p)` : ""} · TP ${px(T.tp)}${tpP != null ? ` (${tpP.toFixed(1)}p)` : ""} · ${T.approx ? "1R, rebuilt from exit" : slP && tpP ? (tpP / slP).toFixed(1) + "R" : ""}${band ? " · " + band + " band" : ""}${!T.open ? (T.plan ? ` · would hit ${T.why} at ${px(T.close)}` : ` · closed ${T.why || ""} at ${T.close} (${OWNER ? (T.pl >= 0 ? "+" : "−") + Math.abs(T.pl).toFixed(2) + " " + (T.ccy || "") : sg(pipsOf(T.sym, T.side, T.entry, T.close), 1) + " pips"})`) : ""}`];
    // 30-Dec (Aamir): plain-language Technical box (no Fib levels, triggers or SL rules); numbers kept for the owner
    const dirW = (t) => (t === "UP" ? "up" : t === "DOWN" ? "down" : t ? String(t).toLowerCase() : "unclear");
    const withW = (t) => (!t || (t !== "UP" && t !== "DOWN") ? "" : t === want ? ", in the direction of the trade" : ", against the trade");
    const dRet = T.log && isNum(T.log.d1Ret) ? T.log.d1Ret : dL && isNum(dL.ret) ? dL.ret : null;
    const entryPlain = T.plan ? "Setup idea (not a placed trade): price pulled back and gave a signal; entry would be at the next hourly candle"
      : code === "FB" ? "Pullback entry: price moved back against the trend for a while, then turned back in the trade's direction"
      : code === "CT" ? "Early reversal entry (smaller size): the daily trend was still against us, but the hourly chart turned our way after a pullback"
      : code === "FL" ? "Trend-change entry: the hourly trend turned in the trade's direction"
      : code === "TR" ? "Trend entry: the hourly trend already pointed the trade's way"
      : code === "GT" ? "Stop-hunt reversal entry: price ran past an old daily turning point, then closed strongly back"
      : code === "DF" ? "Daily pullback entry: price pulled back on the daily chart, then turned back in the trade's direction"
      : code === "EG" ? "Pullback entry: a strong reversal candle after a pullback" : null;
    const side0 = T.side === "BUY" ? "high" : "low";
    const nowPlain = !hL || !isNum(hL.ret) ? null : hL.ret < 0 ? `price has gone past the last ${side0} (the move is extending)`
      : hL.ret < 23.6 ? `only a small pullback so far (about ${hL.ret.toFixed(0)}% of the last hourly move), so the move is still running`
      : hL.ret <= 61.8 ? `a normal pullback (about ${hL.ret.toFixed(0)}% of the last hourly move)`
      : hL.ret <= 100 ? `a deep pullback (about ${hL.ret.toFixed(0)}% of the last hourly move), the move is losing strength` : "the last hourly move has been fully reversed";
    const whyW = (x) => (/TP/i.test(x || "") ? "the target" : /SL/i.test(x || "") ? "the stop loss" : x || "");
    const rr = T.approx ? 1 : slP && tpP ? tpP / slP : null;
    const lev = `Trade levels: entry ${px(T.entry)}, stop loss ${px(T.sl)}${slP != null ? ` (${slP.toFixed(0)} pips away)` : ""}, target ${px(T.tp)}${tpP != null ? ` (${tpP.toFixed(0)} pips)` : ""}${rr ? `; aiming to make about ${rr.toFixed(1)} times the risk` : ""}${band ? `; ${band === "FULL" ? "full" : "smaller"} position size` : ""}${!T.open ? (T.plan ? ` · would have hit ${whyW(T.why)} at ${px(T.close)}` : ` · closed at ${whyW(T.why)} (${T.close})`) : ""}`;
    const techPlain = [`Daily trend: ${dirW(d1)}${withW(d1)}${isNum(dRet) && dRet > 0 ? `; it has pulled back about ${dRet.toFixed(0)}% of its last move` : ""}`,
      `Hourly trend: ${dirW(h1)}${withW(h1)}`].concat(entryPlain ? [`How the trade was entered: ${entryPlain}`] : [], nowPlain ? [`${T.open ? "Where price is now" : "At the chart end"}: ${nowPlain}`] : [], [lev]);
    // 30-Dec (Aamir): owner view keeps the model numbers, public view shows the plain words
    return OWNER ? { fund: fundNum, tech } : { fund, tech: techPlain };
  }
  function tradeChart(w, T) {
    const S0 = tradeSetup(T), es = entryStruct(T), r = S0.r && es ? Object.assign({}, S0.r, es) : S0.r;
    const lg = tradeLogic(w, T, T.ewF ? null : r);
    if (T.ewF) { const W0 = r && r.ewW, dp0 = T.pair.endsWith("JPY") ? 3 : 5, px0 = (v) => (isNum(+v) && +v ? (+v).toFixed(dp0) : "–"), pip0 = T.pair.endsWith("JPY") ? 0.01 : 0.0001;
      const ewNum = [`Elliott Wave 3 entry: waves 0-1-2 on H1, entry on an H1 close beyond the 5 candles after wave 2`,
        W0 ? `Wave 0 ${px0(W0[0] && W0[0][1])} · wave 1 ${px0(W0[1] && W0[1][1])} · wave 2 ${px0(W0[2] && W0[2][1])}${W0[0] && W0[1] && W0[2] ? ` · wave 2 pulled back ${(Math.abs(W0[1][1] - W0[2][1]) / Math.abs(W0[1][1] - W0[0][1]) * 100).toFixed(0)}% of wave 1` : ""}` : "Wave points not in the EA record for this trade",
        `Entry ${px0(T.entry)} · SL ${px0(T.sl)}${isNum(T.sl) && T.sl ? ` (${(Math.abs(T.entry - T.sl) / pip0).toFixed(1)}p, 5 pips beyond wave 0)` : ""} · TP ${px0(T.tp)}${isNum(T.tp) && T.tp && isNum(T.sl) && T.sl ? ` (${(Math.abs(T.tp - T.entry) / Math.abs(T.entry - T.sl)).toFixed(2)}R)` : ""}${!T.open ? ` · closed ${T.why || ""} at ${T.close}` : ""}`]
      lg.tech = OWNER ? ewNum : [lg.tech[0], "How the trade was entered: wave pattern entry. After a first push and a pullback on the hourly chart, the trade joins the next push when price breaks out",
        `Trade levels: entry ${px0(T.entry)}, stop loss ${px0(T.sl)}${isNum(T.sl) && T.sl ? ` (${(Math.abs(T.entry - T.sl) / pip0).toFixed(0)} pips away, just past the start of the pattern)` : ""}, target ${px0(T.tp)}${isNum(T.tp) && T.tp && isNum(T.sl) && T.sl ? `; aiming to make about ${(Math.abs(T.tp - T.entry) / Math.abs(T.entry - T.sl)).toFixed(1)} times the risk` : ""}${!T.open ? ` · closed at ${/TP/i.test(T.why || "") ? "the target" : /SL/i.test(T.why || "") ? "the stop loss" : T.why || ""} (${T.close})` : ""}`]; }
    let bars = r && r.bars ? (r.bars.h1 || []).filter((b) => Array.isArray(b) && b.length >= 5) : [];
    // 16-Dec (Aamir): the Fib the trade used. Counter-trend (CT) trades measure the newest bias-direction H1 swing (biasLeg view mode)
    const isGT = /\bGT\b/.test(T.comment || "") || (T.log && T.log.trig === "GOLDEN"), gL = isGT && T.log && isNum(+T.log.gtLvl) && +T.log.gtLvl ? +T.log.gtLvl : null;
    const Lg = r && !isGT ? biasLeg(Object.assign({}, r, { bias: T.side }), "h1", true) : null;   // 21-Dec: golden trades show the swept Daily level instead of the H1 Fib
    if (bars.length) {   // zoom: from ~15 bars before the measured leg / the entry (whichever is earlier), at least the last 70 bars
      const off0 = isNum(r.srvOff) ? r.srvOff : 0, legT = Lg && Lg.counter ? Math.min(Lg.loT, Lg.hiT) : Array.isArray(r.h1Leg) ? Math.min(r.h1Leg[2], r.h1Leg[3]) : null;
      const ts = [T.t0 ? new Date(T.t0).getTime() / 1000 + off0 : null, isGT ? null : legT, r.ewW && r.ewW[0] ? new Date(r.ewW[0][0]).getTime() / 1000 + off0 : null, isGT && T.log && T.log.gtSw ? new Date(T.log.gtSw).getTime() / 1000 + off0 - 3 * 3600 : null].filter(Boolean);
      let k = bars.length; ts.forEach((t) => { const i = bars.findIndex((b) => b[0] >= t); if (i >= 0) k = Math.min(k, i); });
      var full = bars, st0 = Math.max(0, Math.min(k - 15, bars.length - 70));
      bars = bars.slice(st0);
    }
    if (!bars.length) return { svg: `<p class="mut" style="font-size:12.5px">${S0.mode === "gone" ? `This trade closed before the oldest H1 bar in the monitor's update and no chart of it was saved on this device.` : `No H1 bars for ${esc(T.pair)} in the monitor's last update (the pair is not on this week's scan).`}</p>`, lg, mode: S0.mode };
    const off = isNum(r.srvOff) ? r.srvOff : 0, dp = T.pair.endsWith("JPY") ? 3 : 5, buy = T.side === "BUY";
    const W = 1000, H = 380, padL = 8, padR = 96, padT = 12, padB = 24, FUT = 14;   // 3-Dec: wider, shorter, 14 empty bars on the right so the live candle and SL/TP sit clear of the labels
    const tU = (iso) => (iso ? new Date(iso).getTime() / 1000 + off : null);   // UTC -> bar (server) time
    const n = bars.length, idxOf = (t) => { if (!t) return -1; let k = -1; for (let i = 0; i < n; i++) if (bars[i][0] <= t) k = i; return k; };
    const i0 = idxOf(tU(T.t0)), i1 = T.open ? n - 1 : Math.max(i0, idxOf(tU(T.t1)));
    let lo = Math.min(...bars.map((b) => b[3])), hi = Math.max(...bars.map((b) => b[2]));
    [T.entry, T.sl, T.tp, T.close, Lg && Lg.lo, Lg && Lg.hi, gL].filter((v) => isNum(v) && v > 0).forEach((v) => { lo = Math.min(lo, v); hi = Math.max(hi, v); });
    // 16-Dec: a far H1 trend-fails level no longer flattens the candles; it becomes an off-chart note
    const sp0 = hi - lo, failIn = isNum(r.h1Fail) && r.h1Fail >= lo - sp0 * 0.6 && r.h1Fail <= hi + sp0 * 0.6;
    if (failIn) { lo = Math.min(lo, r.h1Fail); hi = Math.max(hi, r.h1Fail); }
    const mg = (hi - lo) * 0.05 || 1e-4; lo -= mg; hi += mg;
    const cw = (W - padL - padR) / (n + FUT), X = (i) => padL + cw * (i + 0.5), Y = (v) => padT + ((hi - v) / (hi - lo)) * (H - padT - padB);
    let g = "";
    // Fib of the H1 leg in the trade direction, entry zone 38.2-61.8 shaded
    const labs = [];   // 4-Dec (Aamir): right-axis labels (Fib % and SL/TP/IN/now) are stacked so none overlap
    if (Lg) {
      const s0 = Math.max(0, Math.min(idxOf(Lg.loT), idxOf(Lg.hiT)));
      const zA = Y(Lg.lvl(38.2)), zB = Y(Lg.lvl(61.8));
      g += `<rect x="${X(s0)}" y="${Math.min(zA, zB)}" width="${W - padR - X(s0)}" height="${Math.abs(zB - zA)}" fill="var(--upbg)" opacity=".7"/>`;
      FIBP.forEach((pc) => { const y = Y(Lg.lvl(pc)), key = pc === 38.2 || pc === 61.8;
        g += `<line x1="${X(s0)}" x2="${W - padR}" y1="${y}" y2="${y}" stroke="${pc === 0 || pc === 100 ? "var(--ink2)" : key ? "var(--up)" : "var(--faint)"}" stroke-width="${key ? 1.1 : 0.7}" ${pc === 0 || pc === 100 ? "" : 'stroke-dasharray="4 3"'}/>`;
        labs.push({ y, box: null, txt: `${pc} · ${Lg.lvl(pc).toFixed(dp)}` }); });
    }
    // risk / reward boxes from entry to exit
    if (i0 >= 0) {
      const xa = X(i0) - cw / 2, xb = (T.open ? X(n - 1 + FUT * 0.6) : X(i1) + cw / 2), ye = Y(T.entry);
      if (isNum(T.tp) && T.tp) g += `<rect x="${xa}" y="${Math.min(ye, Y(T.tp))}" width="${xb - xa}" height="${Math.abs(Y(T.tp) - ye)}" fill="var(--up)" opacity=".13"/>`;
      if (isNum(T.sl) && T.sl) g += `<rect x="${xa}" y="${Math.min(ye, Y(T.sl))}" width="${xb - xa}" height="${Math.abs(Y(T.sl) - ye)}" fill="var(--dn)" opacity=".13"/>`;
    }
    // 3-Dec (Aamir): Williams Alligator on H1 (SMMA of the median price: jaw 13/8 blue, teeth 8/5 red, lips 5/3 green), shifted forward like MT5
    if (full && full.length > 20) {
      const med = full.map((b) => (b[2] + b[3]) / 2);
      const smma = (p) => { const o = []; let v = null; med.forEach((m, i) => { if (i < p - 1) { o.push(null); return; } v = v === null ? med.slice(0, p).reduce((a, x) => a + x, 0) / p : (v * (p - 1) + m) / p; o.push(v); }); return o; };
      [[13, 8, "#3b82f6", "Jaw"], [8, 5, "#ef4444", "Teeth"], [5, 3, "#22c55e", "Lips"]].forEach(([p, sh, col, nm]) => {
        const v = smma(p), pts = [];
        v.forEach((y, i) => { const j = i + sh - st0; if (y === null || j < 0 || j > n - 1 + sh) return; pts.push(`${X(j).toFixed(1)},${Y(y).toFixed(1)}`); });
        if (pts.length > 1) g += `<polyline fill="none" stroke="${col}" stroke-width="1.4" opacity=".9" points="${pts.join(" ")}"/>`;
      });
    }
    // candles (4-Dec, Aamir: trade lines go underneath, markers sit outside the candle, so bodies and wicks stay visible)
    g += "%%UNDER%%"; let under = "";
    bars.forEach((b, i) => { const up = b[4] >= b[1], c = up ? "var(--up)" : "var(--dn)", x = X(i), bw = Math.max(1, cw * 0.62);
      g += `<line x1="${x}" x2="${x}" y1="${Y(b[2])}" y2="${Y(b[3])}" stroke="${c}" stroke-width="1"/><rect x="${x - bw / 2}" y="${Math.min(Y(b[1]), Y(b[4]))}" width="${bw}" height="${Math.max(1, Math.abs(Y(b[1]) - Y(b[4])))}" fill="${c}"/>`; });
    // Dow Fib v14 structure: leg ends (HL/HH in an up leg, LH/LL in a down leg), trend-fails level, pending HL/LH
    const tag = (x, y, t, col, below) => `<rect x="${x - 15}" y="${below ? y + 4 : y - 18}" width="30" height="14" rx="3" fill="${col}"/><text x="${x}" y="${below ? y + 14.5 : y - 7.5}" font-size="10" font-weight="700" fill="#06101f" text-anchor="middle">${t}</text>`;
    if (Lg && Lg.counter) {   // the newest bias-direction swing the counter-trend trade measured
      const il = idxOf(Lg.loT), ih = idxOf(Lg.hiT);
      if (il >= 0) g += tag(X(il), Y(Lg.lo), "low", "var(--up)", true);
      if (ih >= 0) g += tag(X(ih), Y(Lg.hi), "high", "var(--dn)", false);
      if (il >= 0 && ih >= 0) g += `<line x1="${X(il)}" y1="${Y(Lg.lo)}" x2="${X(ih)}" y2="${Y(Lg.hi)}" stroke="var(--gold)" stroke-width="1.3" stroke-dasharray="2 3"/>`;
    } else if (isGT) {   // 21-Dec (Aamir): golden trade = swept Daily HL / LH + the sweep candle
      if (gL) { const y = Y(gL), is = T.log && T.log.gtSw ? idxOf(tU(T.log.gtSw)) : -1, xa = is >= 0 ? X(is) - cw : padL;
        g += `<line x1="${xa}" x2="${W - padR}" y1="${y}" y2="${y}" stroke="var(--gold)" stroke-width="1.6" stroke-dasharray="6 3"/><text x="${xa + 4}" y="${buy ? y + 13 : y - 5}" font-size="10" font-weight="700" fill="var(--gold)">Daily ${buy ? "HL" : "LH"} swept (1st time)</text>`;
        labs.push({ y, box: null, txt: `D1 ${buy ? "HL" : "LH"} ${gL.toFixed(dp)}` });
        if (is >= 0) g += tag(X(is), buy ? Y(bars[is][3]) : Y(bars[is][2]), "sweep", "var(--gold)", buy); }
    } else if (Array.isArray(r.h1Leg)) {
      const [glo, ghi, gloT, ghiT] = r.h1Leg, il = idxOf(gloT), ih = idxOf(ghiT), upLeg = gloT < ghiT;
      if (il >= 0) g += tag(X(il), Y(glo), upLeg ? "HL" : "LL", "var(--up)", true);
      if (ih >= 0) g += tag(X(ih), Y(ghi), upLeg ? "HH" : "LH", "var(--dn)", false);
      if (il >= 0 && ih >= 0) g += `<line x1="${X(il)}" y1="${Y(glo)}" x2="${X(ih)}" y2="${Y(ghi)}" stroke="var(--gold)" stroke-width="1.3" stroke-dasharray="2 3"/>`;
    }
    if (isNum(r.h1Fail) && !failIn) { const up = r.h1Fail > hi; g += `<text x="${padL + 4}" y="${up ? padT + 10 : H - padB - 6}" font-size="10" fill="var(--muted)">${up ? "↑" : "↓"} H1 trend fails (${r.h1Trend === "UP" ? "HL" : "LH"}) ${r.h1Fail.toFixed(dp)} (off chart)</text>`; }
    if (isNum(r.h1Fail) && failIn) { const y = Y(r.h1Fail); g += `<line x1="${padL}" x2="${W - padR}" y1="${y}" y2="${y}" stroke="var(--muted)" stroke-width="1" stroke-dasharray="6 4"/><text x="${padL + 4}" y="${y - 4}" font-size="10" fill="var(--muted)">H1 trend fails (${r.h1Trend === "UP" ? "HL" : "LH"}) ${r.h1Fail.toFixed(dp)}</text>`; }
    const ip = idxOf(r.h1PendT); if (isNum(r.h1Pend) && r.h1Pend && ip >= 0 && r.h1Pend >= lo && r.h1Pend <= hi) g += `<circle cx="${X(ip)}" cy="${Y(r.h1Pend)}" r="4.5" fill="none" stroke="var(--gold)" stroke-width="2"/><text x="${X(ip) + 7}" y="${Y(r.h1Pend) + 4}" font-size="10" fill="var(--gold)">pending ${r.h1Trend === "UP" ? "HL" : "LH"}</text>`;
    // 23-Dec: Elliott Wave points 0-1-2 (wave 3 trade) as recorded by the EA at entry
    if (r.ewW && r.ewW.length) {
      const pts = r.ewW.map(([t, v], q) => ({ i: idxOf(tU(t)), v, q })).filter((p) => p.i >= 0 && isNum(p.v));
      if (pts.length > 1) g += `<polyline fill="none" stroke="#3b82f6" stroke-width="2" points="${pts.map((p) => `${X(p.i).toFixed(1)},${Y(p.v).toFixed(1)}`).join(" ")}"/>`;
      pts.forEach((p) => { g += `<circle cx="${X(p.i)}" cy="${Y(p.v)}" r="9" fill="${p.q % 2 ? "#3b82f6" : "#e0452b"}"/><text x="${X(p.i)}" y="${Y(p.v) + 3.5}" font-size="10.5" font-weight="700" fill="#fff" text-anchor="middle">${p.q}</text>`; });
      if (isNum(r.ewTrig) && r.ewTrig) { const y = Y(r.ewTrig), xa = pts.length > 2 ? X(pts[2].i) : padL; g += `<line x1="${xa}" x2="${W - padR}" y1="${y}" y2="${y}" stroke="#d09a00" stroke-width="1.2" stroke-dasharray="5 3"/>`; labs.push({ y, box: null, txt: `trigger ${r.ewTrig.toFixed(dp)}` }); }
    }
    // entry / SL / TP lines and markers
    const lvl = (v, col, txt) => { if (!isNum(v) || !v) return; const y = Y(v), xa = i0 >= 0 ? X(i0) - cw / 2 : padL;
      under += `<line x1="${xa}" x2="${W - padR}" y1="${y}" y2="${y}" stroke="${col}" stroke-width="1.4" opacity=".85"/>`; labs.push({ y, box: col, txt: `${txt} ${v.toFixed(dp)}` }); };
    lvl(T.sl, "var(--dn)", "SL"); lvl(T.tp, "var(--up)", "TP"); lvl(T.entry, "var(--info)", "IN");
    if (T.open && isNum(T.now) && T.now) { const y = Y(T.now); under += `<line x1="${padL}" x2="${W - padR}" y1="${y}" y2="${y}" stroke="var(--gold)" stroke-width="1" stroke-dasharray="3 3"/>`; labs.push({ y, box: "var(--gold)", txt: `now ${T.now.toFixed(dp)}` }); }
    { // stack labels: keep order by price, at least 15 px apart, inside the chart; a short tick joins a moved label to its line
      const gap = 15, top = padT + 7, bot = H - padB - 7;
      labs.sort((a, b) => a.y - b.y || (a.box ? 1 : -1)); labs.forEach((l, i) => { l.yy = Math.max(l.y, top, i ? labs[i - 1].yy + gap : top); });
      for (let i = labs.length - 1; i >= 0; i--) labs[i].yy = Math.min(labs[i].yy, i < labs.length - 1 ? labs[i + 1].yy - gap : bot);
      labs.forEach((l) => { const x0 = W - padR, mv = Math.abs(l.yy - l.y) > 1;
        if (mv) g += `<path d="M${x0} ${l.y} L${x0 + 4} ${l.yy}" stroke="${l.box || "var(--faint)"}" stroke-width="1" fill="none"/>`;
        g += l.box ? `<rect x="${x0 + 4}" y="${l.yy - 7.5}" width="${padR - 5}" height="15" rx="3" fill="${l.box}"/><text x="${x0 + 8}" y="${l.yy + 3.5}" font-size="10" fill="#06101f" font-weight="700">${l.txt}</text>`
          : `<text x="${x0 + 8}" y="${l.yy + 3.5}" font-size="10" fill="var(--ink2)">${l.txt}</text>`; });
    }
    if (i0 >= 0) { const x = X(i0), b = bars[i0];   // arrow below the entry candle's low (BUY) / above its high (SELL)
      if (buy) { const y = Math.max(Y(b[3]), Y(T.entry)) + 4; g += `<path d="M${x} ${y} l-6 10 h12 z" fill="var(--info)"/><text x="${x}" y="${y + 22}" font-size="10.5" font-weight="700" fill="var(--info)" text-anchor="middle">ENTRY</text>`; }
      else { const y = Math.min(Y(b[2]), Y(T.entry)) - 4; g += `<path d="M${x} ${y} l-6 -10 h12 z" fill="var(--info)"/><text x="${x}" y="${y - 14}" font-size="10.5" font-weight="700" fill="var(--info)" text-anchor="middle">ENTRY</text>`; } }
    if (!T.open && isNum(T.close) && i1 >= 0) { const x = X(i1), b = bars[i1], col = T.why === "TP" || (T.why !== "SL" && T.pl > 0) ? "var(--up)" : "var(--dn)";
      const above = T.close >= T.entry, y = above ? Math.min(Y(b[2]), Y(T.close)) - 4 : Math.max(Y(b[3]), Y(T.close)) + 4;   // tag just beyond the exit candle's high / low
      g += above ? `<path d="M${x} ${y} l-5 -8 h10 z" fill="${col}"/><text x="${x}" y="${y - 12}" font-size="10.5" font-weight="700" fill="${col}" text-anchor="middle">${esc(T.why || "EXIT")}</text>`
        : `<path d="M${x} ${y} l-5 8 h10 z" fill="${col}"/><text x="${x}" y="${y + 20}" font-size="10.5" font-weight="700" fill="${col}" text-anchor="middle">${esc(T.why || "EXIT")}</text>`; }
    g = g.replace("%%UNDER%%", under);
    const step = Math.ceil(n / 7);
    for (let i = 0; i < n; i += step) g += `<text x="${X(i)}" y="${H - 8}" font-size="10" fill="var(--muted)" text-anchor="middle">${new Date((bars[i][0] - off) * 1000).toLocaleString("en-GB", { timeZone: "Asia/Karachi", day: "numeric", hour: "2-digit", minute: "2-digit" })}</text>`;
    return { svg: `<svg viewBox="0 0 ${W} ${H}" width="100%" style="display:block;background:var(--bg);border:1px solid var(--line);border-radius:12px">${g}</svg>`, lg, mode: S0.mode };
  }
  /* 4-Dec (Aamir): chart for a NEW SETUP alert. Planned entry = open of the H1 candle after the alert, SL = the alert's
     "SL beyond H1" level, TP = 1R. Live while neither level is hit; once price touches TP or SL it is drawn as closed and
     freezes one H1 candle later, like a real trade. key = plan|PAIR|SIDE|SL|alert time (UTC ISO) */
  /* 7-Dec (Aamir): before the planned entry candle (first H1 after the alert) has opened, the plan has no real entry yet.
     If price is already back beyond the trigger level (22-Dec: 23.6% after a 38.2-50 pullback, 38.2% after 50-61.8) by then, the pullback is over: mark it TRIGGERED (Aamir: the Fib-break has fired) instead of drawing an
     "entry" at the current price (AUDNZD 7 Dec drew one at 19% of the leg). Returns the reason, or "" when the plan stands. */
  function planEntryBar(r, at) {
    const bars = r && r.bars && Array.isArray(r.bars.h1) ? r.bars.h1.filter((b) => Array.isArray(b) && b.length >= 5) : [];
    const off = r && isNum(r.srvOff) ? r.srvOff : 0, tA = new Date(at).getTime() / 1000 + off;
    return { bars, off, k: bars.findIndex((b) => b[0] >= tA - 60) };
  }
  function planGone(r, side, at) {
    if (!r || !at || planEntryBar(r, at).k >= 0) return "";
    const H = biasLeg(Object.assign({}, r, { bias: side }), "h1");
    // 15-Dec: the EA only fires the Fib-break after an H1 BODY close inside 38.2-61.8; a wick-only touch never triggers (AUDNZD 14-15 Dec)
    const bz = bodyInZone(r, side, null);
    // 22-Dec (Aamir, EA 1.36): trigger level depends on the deepest pullback: 38.2-50% -> close back beyond 23.6, 50-61.8% -> beyond 38.2, 61.8-78.6% -> beyond 50
    const tl = bz && isNum(bz.wick) && bz.wick >= 61.8 ? 50 : bz && isNum(bz.wick) && bz.wick >= 50 ? 38.2 : 23.6;
    if (!(H && isNum(H.ret) && H.ret < tl)) return "";
    if (bz && !bz.ok) return `price is back at ${Math.max(0, H.ret).toFixed(0)}% of the H1 leg, but no H1 body closed inside 38.2–61.8% (wick only), so the EA had no Fib-break trigger`;
    return `price broke back to ${Math.max(0, H.ret).toFixed(0)}% of the H1 leg (beyond ${tl}%) = Fib-break condition; check Auto-trade for whether the EA entered`;
  }
  const planKey = (pair, side, sl, at) => ["plan", pair, side, sl, at].join("|");
  function planTrade(key) {
    const [, pair, side, slS, at] = key.split("|"), sl = +slS, L0 = state.live;
    const r = L0 && Array.isArray(L0.setups) ? L0.setups.find((x) => x.pair === pair) : null;
    const { bars, off, k } = planEntryBar(r, at);
    const T = { acct: "Setup plan", plan: true, open: true, pair, sym: pair, side, lots: "", sl, t0: at, comment: "", pl: null, alertAt: at };
    if (k >= 0) { T.entry = bars[k][1]; T.t0 = new Date((bars[k][0] - off) * 1000).toISOString(); }
    else if (r && isNum(r.bid)) { T.entry = r.bid; T.pending = true; T.gone = planGone(r, side, at); }   // entry candle not open yet: drawn at the current price
    if (!isNum(T.entry) || !isNum(sl) || !sl) return T;
    const R = Math.abs(T.entry - sl), buy = side === "BUY"; T.tp = buy ? T.entry + R : T.entry - R;
    if (r && isNum(r.bid)) T.now = r.bid;
    if (k >= 0) for (let i = k; i < bars.length; i++) { const b = bars[i];
      const hitSL = buy ? b[3] <= sl : b[2] >= sl, hitTP = buy ? b[2] >= T.tp : b[3] <= T.tp;
      if (hitSL || hitTP) { T.open = false; T.why = hitSL ? "SL" : "TP"; T.close = hitSL ? sl : T.tp; T.t1 = new Date((b[0] - off) * 1000 + 59 * 60e3).toISOString(); break; } }   // same candle = SL first (worst case)
    return T;
  }
  /* 4-Dec (Aamir): Fib and Dow structure frozen at the entry. Read once from the live branch history (the last live.json
     committed before the entry / alert), then kept on this device. Candles stay live; only the marking is fixed. */
  const SK = ["h1Leg", "h1Fail", "h1FailT", "h1Pend", "h1PendT", "h1Trend", "h1Fib", "d1Leg", "d1Fail", "d1FailT", "d1Pend", "d1PendT", "d1Trend", "d1Fib"];
  const esKey = (T) => "fx_tcs_" + T.pair + "|" + (T.plan ? T.alertAt : T.t0);
  const esBusy = {};
  function entryStruct(T) { const v = LS.get(esKey(T), null); return v && v.h1Leg ? v : null; }
  async function loadEntryStruct(T) {
    const k = esKey(T); if (entryStruct(T) || esBusy[k]) return false;
    const when = T.plan ? T.alertAt : T.t0; if (!when) return false;
    esBusy[k] = "loading";
    try {
      const repo = OWNER && state.ownerSrc === "private" ? PRIV_REPO : PUB_REPO;
      const c = await fetch(`https://api.github.com/repos/${repo}/commits?sha=live&path=data/live.json&until=${encodeURIComponent(new Date(new Date(when).getTime() + 90e3).toISOString())}&per_page=1`, { headers: repo === PRIV_REPO ? ghHdr(false) : {}, cache: "no-store" });
      const cs = c.ok ? await c.json() : null; if (!cs || !cs[0]) throw new Error("no commit");
      const j = repo === PRIV_REPO ? await (await fetch(`https://api.github.com/repos/${repo}/contents/data/live.json?ref=${cs[0].sha}`, { headers: ghHdr(true) })).json()
        : await (await fetch(`https://raw.githubusercontent.com/${repo}/${cs[0].sha}/data/live.json`)).json();
      const r = (j.setups || []).find((x) => x.pair === T.pair); if (!r || !r.h1Leg) throw new Error("pair not scanned");
      const v = { at: j.at }; SK.forEach((f) => { if (r[f] !== undefined) v[f] = r[f]; });
      LS.set(k, v); delete esBusy[k]; return true;
    } catch (e) { esBusy[k] = "failed"; return false; }
  }
  function openTradeChart(key) {
    let T;
    if (key.startsWith("plan|")) T = planTrade(key);
    else { const all = allTrades(), base = key.split("|").slice(0, 3).join("|");
      T = all.find((x) => tcKey(x) === key) || all.find((x) => tcKey(x).startsWith(base + "|")); }   // an open trade that has since closed
    if (!T || (T.plan && !isNum(T.entry))) return;
    const w = week(), C = tradeChart(w, T), plc = (OWNER ? T.pl : pipsOf(T.sym, T.side, T.entry, T.open ? T.now : T.close)) >= 0 ? "up" : "dn", k = T.plan ? key : tcKey(T);
    const tm = (t) => (t ? new Date(t).toLocaleString("en-GB", { timeZone: "Asia/Karachi", weekday: "short", day: "numeric", month: "short", hour: "2-digit", minute: "2-digit" }) : "");
    const upd = state.live && state.live.at ? tm(state.live.at) : "";
    const es = entryStruct(T), ek = esKey(T);
    if (!T.ewF && !es && !esBusy[ek]) loadEntryStruct(T).then((ok) => { const tv = $("#drawer.on [data-tcview]"); if (ok && tv && tv.dataset.tcview === k) openTradeChart(key); });
    const fibNote = T.ewF ? "Waves 0-1-2 as recorded by the Elliott Wave EA at entry; candles from that EA's own broker feed" : es ? `Fib and HL/LH frozen as at ${T.plan ? "the alert" : "entry"} (MT5 update ${tm(es.at)} PKT)` : esBusy[ek] === "failed" ? "Fib and HL/LH from the latest update (the update from the entry time could not be read)" : `Loading the Fib as at ${T.plan ? "the alert" : "entry"}…`;
    const st0 = C.mode === "live" ? `<span class="tag info">LIVE</span> redraws with every MT5 update${upd ? ` · last ${upd} PKT` : ""}`
      : C.mode === "closing" ? `<span class="tag info">LIVE</span> until the H1 candle after the exit closes, then frozen${upd ? ` · last ${upd} PKT` : ""}`
      : C.mode === "frozen" ? `<span class="tag">FROZEN</span> one H1 candle after the exit, saved on this device` : "";
    const st = st0 + ` · ${fibNote}`;
    $("#drawer .panel").classList.add("wide");
    $("#drawer .panel").innerHTML = `<button class="iconbtn close" data-close>Close</button><div data-tcview="${esc(k)}"></div>
      <h2 style="margin:0">${esc(T.pair)} <span class="${T.side === "BUY" ? "up" : "dn"}">${T.side}</span> <span class="mut" style="font-size:13px;font-weight:500">${T.plan ? "setup plan (not a trade)" : OWNER ? `${esc(T.acct)} · ${T.lots} lots` : esc(T.acct) + " account"}</span></h2>
      <p class="mut" style="margin:6px 0 4px">${T.plan ? `Alert ${tm(T.alertAt)} PKT · ${T.pending ? (T.gone ? `<span class="tag ${/wick only/.test(T.gone) ? "dn" : "up"}">${/wick only/.test(T.gone) ? "NO TRIGGER" : "TRIGGERED"}</span> ${esc(T.gone)}` : `<span class="tag warn">ENTRY PENDING</span> entry at the open of the next H1 candle; drawn at the current price until then`) : T.open ? `<span class="tag info">WAITING</span> neither TP nor SL hit yet` : `<span class="tag ${T.why === "TP" ? "up" : "dn"}">would hit ${T.why}</span> ${tm(T.t1)} PKT`}</p><p style="display:none">` : ""}${T.open ? `<span class="tag info">OPEN</span> since ${tm(T.t0)}` : `<span class="tag ${T.why === "TP" ? "up" : T.why === "SL" ? "dn" : ""}">${esc(T.why || "CLOSED")}</span> ${tm(T.t0)} → ${tm(T.t1)}`} PKT · ${OWNER ? `P/L <b class="${plc}">${isNum(T.pl) ? (T.pl >= 0 ? "+" : "−") + Math.abs(T.pl).toFixed(2) : "–"} ${esc(T.ccy || "")}</b>` : `Result <b class="${plc}">${sg(pipsOf(T.sym, T.side, T.entry, T.open ? T.now : T.close), 1)} pips</b>`}</p>
      <p class="mut" style="margin:0 0 12px;font-size:12.5px">${st}</p>
      ${C.svg}
      <div class="grid g2" style="margin-top:12px;gap:12px">${[["Fundamental", C.lg.fund], ["Technical", C.lg.tech]].map(([hd, xs]) => `<div style="background:var(--panel);border:1px solid var(--line2);border-radius:10px;padding:10px 14px"><b>${hd}</b><ul style="margin:6px 0 0;padding-left:18px;font-size:13px;line-height:1.5">${xs.map((x) => `<li>${esc(x)}</li>`).join("")}</ul></div>`).join("")}</div>
      ${T.ewF ? `<p class="mut" style="font-size:12px;margin:10px 0 0">Elliott Wave 3 trade. Numbered circles = waves 0, 1, 2 (blue line); gold dashed = entry trigger (high / low of the 5 candles after wave 2); shaded boxes = risk (red) and reward (green) from entry to exit${T.open ? "; gold dotted = price now" : ""}. Alligator (H1) for reference.</p>` : ""}<p class="mut" style="font-size:12px;margin:10px 0 0;${T.ewF ? "display:none" : ""}">H1 bars and Dow Fib v14 structure from the ${OWNER ? `OneRoyal monitor (${T.acct !== "OneRoyal" && !T.plan ? T.acct + " prices differ slightly" : "same broker"})` : "model monitor (broker prices differ slightly)"}. Green band = 38.2–61.8% entry zone of the H1 leg in the trade direction; gold dotted = that leg; grey dashed = H1 trend-fails (last HL/LH); shaded boxes = risk (red) and reward (green) from entry to exit${T.open ? "; gold dashed = price now" : ""}. Alligator (H1): blue jaw 13/8, red teeth 8/5, green lips 5/3.${T.approx ? " Closed trades carry no SL/TP in the record, so they are rebuilt from the exit at 1R." : ""}</p>`;
    $("#drawer").classList.add("on");
  }
  const SHARE_URL = "https://aamirrehansh.github.io/fx-bias-dashboard/";   // 21-Dec Aamir: shareable link card on About
  const TV_URL = "https://www.tradingview.com/script/8mpUbm6z-Dow-Fib-Structure-LH-HL-Marking-Aamir/";   // Aamir's invite-only indicator, owner view only
  function vAbout() {
    const L = state.live;
    const own = OWNER
      ? `<p class="note"><span class="tag up">OWNER VIEW</span> on this device · data from ${state.ownerSrc === "private" ? "the private repo (all accounts, balances and $ P/L)" : `<b>the public files</b>${state.ownerErr ? " — private repo: " + esc(state.ownerErr) : ""}`}.</p><div class="toolbar"><button class="iconbtn" id="btnOwnerLock">Lock (switch this device to the public view)</button></div>`
      : `<p class="note">Public view: live trades of the 5ers account with entry, SL and TP, results in pips. Account balances, $ P/L, lot sizes and the other accounts are private.</p><details style="margin-top:6px"><summary class="mut" style="cursor:pointer;font-size:12.5px">Owner unlock</summary><div class="toolbar" style="margin-top:8px"><input id="ownerKeyIn" type="password" autocomplete="off" placeholder="read-only GitHub key" style="flex:1;min-width:180px;padding:8px;border-radius:8px;border:1px solid var(--line2);background:var(--panel);color:inherit"><button class="iconbtn" id="btnOwnerSave">Unlock</button></div><p class="mut" style="font-size:11.5px">The key is kept only in this browser. It needs read access to the private data repo.</p></details>`;
    return `<div class="grid g2">` + card("Access", "", own) + card("Live updates and alerts", "", `<div class="kv"><span>Model data</span><span>${esc(D.generated || "")} · ${WEEKS.length} weeks</span><span>MT5 live feed</span><span>${L ? "Last update " + new Date(L.at).toLocaleString() : state.liveErr ? "Not connected (" + esc(state.liveErr) + ")" : "Checking…"}</span><span>Prices</span><span>${state.rates.at ? "Fetched " + new Date(state.rates.at).toLocaleString() : "Not fetched yet"}</span><span>Notifications</span><span>${"Notification" in window ? Notification.permission : "not supported"}</span></div>
      <div class="toolbar"><button class="iconbtn" id="btnNotif">Enable notifications</button><button class="iconbtn" id="btnRefresh">Refresh now</button></div>
      ${OWNER ? `<p class="note">The MT5 <b>FX Bias Monitor</b> EA runs on your PC terminal. It reads news actuals from the MT5 calendar, re-scores the model, and sends a push notification to the MetaTrader app on your phone when a shortlisted pair's bias flips or its score weakens, or when price closes beyond the D1 invalidation level. It also publishes <code>live.json</code> so this dashboard shows the same values on your phone. If the PC is off, the dashboard still works offline with the last saved data.</p>` : ""}`) +
      card("Install on phone and PC", "", `<p class="note"><b>Android (Chrome):</b> open the link → menu ⋮ → <i>Install app</i>.<br><b>iPhone (Safari):</b> Share → <i>Add to Home Screen</i>.<br><b>Windows (Chrome/Edge):</b> install icon in the address bar.<br>After the first open, it works offline. Each Sunday the new week is added automatically the next time you're online.</p>
      ${OWNER ? `<p class="note" style="margin-top:10px">Sarmaaya inputs still need your signed-in browser on Sunday, so the weekly plan is added after the usual routine. Weeks before the merged model (19–23 Oct) show Option 2. 26–30 Oct has no saved model file.</p>` : ""}`) +
      card("Share PairPulse", "Copy the link and send it to anyone", `<div class="toolbar"><input id="shareUrl" readonly value="${SHARE_URL}" style="flex:1;min-width:200px;padding:8px;border-radius:8px;border:1px solid var(--line2);background:var(--panel);color:inherit;font-family:inherit"><button class="iconbtn" id="btnCopyLink">Copy link</button>${navigator.share ? `<button class="iconbtn" id="btnShareLink">Share…</button>` : ""}</div>
      <p class="mut" id="shareMsg" style="font-size:11.5px;margin-top:6px">${OWNER ? "This is the public view link. People who open it see the public view only; your owner key and private data are never part of the link." : "Opens the public PairPulse dashboard."}</p>
      ${OWNER ? `<h3 style="font-size:14px;margin:16px 0 6px">TradingView indicator <span class="tag up">OWNER VIEW</span></h3><p class="mut" style="font-size:12px;margin:0 0 6px">Dow Fib Structure LH/HL Marking (private script)</p><div class="toolbar"><input id="tvUrl" readonly value="${TV_URL}" style="flex:1;min-width:200px;padding:8px;border-radius:8px;border:1px solid var(--line2);background:var(--panel);color:inherit;font-family:inherit"><button class="iconbtn" id="btnCopyTV">Copy link</button><a class="iconbtn" href="${TV_URL}" target="_blank" rel="noopener" style="text-decoration:none">Open</a></div><p class="mut" id="tvMsg" style="font-size:11.5px;margin-top:6px">Only shown on your unlocked devices.</p>` : ""}`) + `</div>`;
  }

  function missing(w) { return card(esc(w.label), "", `<div class="empty">${esc((OWNER && (w.notes || [])[0]) || "No data for this week.")}</div>`); }

  /* ---------- pair drawer ---------- */
  function openPair(pair) {
    $("#drawer .panel").classList.remove("wide");
    const w = week(), s = snapshot(w), p = s.pairs[pair]; if (!p) return;
    const t = p.tech || {};
    const r = pairResult(w, p);
    const hist = WEEKS.filter((x) => !x.missing).map((x) => { const q = (x.pairs || []).find((y) => y.pair === pair); return { w: x, q }; });
    const ccys = [pair.slice(0, 3), pair.slice(3)];
    const news = s.news.filter((n) => ccys.includes(n.ccy));
    const dp = pair.startsWith("XAU") ? 2 : pair.endsWith("JPY") ? 3 : 5;
    $("#drawer .panel").innerHTML = `<button class="iconbtn close" data-close>Close</button><h2 style="margin:0">${pair} ${biasTxt(p.planBias)} ${tier(p.tier)}</h2>
      <p class="mut" style="margin:6px 0 0">${esc(w.label)} · rank ${p.rank} · score ${sg(p.planScore)}${p.score !== p.planScore ? " → now " + sg(p.score) : ""}</p>
      <div class="kv"><span>Gate</span><span>${esc(p.gate || "–")}</span><span>Timing / SL</span><span>${esc(p.timing || "–")}</span><span>Final risk</span><span>${p.risk ? (p.risk * 100).toFixed(2) + "%" : "–"}</span><span>Fund. diff</span><span>${sg(p.fundDiff, 3)} (${esc(p.elig || "")})</span>
      ${t.d1 ? `<span>D1 Dow trend</span><span>${esc(t.d1)}${isNum(t.d1Fail) ? " · fails " + f(t.d1Fail, dp) : ""}${isNum(t.d1Pend) ? " · pending " + t.d1Pend + "%" : ""}</span>` : ""}
      ${t.h1 ? `<span>H1 Dow trend</span><span>${esc(t.h1)}${isNum(t.h1Fail) ? " · fails " + f(t.h1Fail, dp) : ""}${isNum(t.h1Pend) ? " · pending " + t.h1Pend + "%" : ""}</span>` : ""}
      ${t.h4 ? `<span>H4</span><span>${esc(t.h4)}</span>` : ""}
      <span>Plan close</span><span>${f(t.close, dp)}</span>
      <span>Week so far</span><span class="${r ? cls(r.pips) : ""}">${r ? `${sg(r.pips, 0)} pips (${f(r.open, dp)} → ${f(r.close, dp)}, ${r.src})` : "–"}</span></div>
      <h3 style="font-size:14px;margin:18px 0 8px">${ccys.join(" / ")} strength</h3>
      <div class="kv">${ccys.map((c) => { const x = s.ccy[c] || {}; return `<span>${c}</span><span>${sg(x.strength)} · Fund ${pill(x.fund)} COT ${pill(x.cot)} News ${pill(x.news)}</span>`; }).join("")}</div>
      <h3 style="font-size:14px;margin:18px 0 8px">Score history</h3>
      <div class="tw"><table><thead><tr><th>Week</th><th>Bias</th><th class="r">Score</th><th>Tier</th><th class="r">Result</th></tr></thead><tbody>${hist.slice().reverse().map(({ w: x, q }) => { if (!q) return ""; const rr = pairResult(x, Object.assign({}, q, { planBias: q.bias })); return `<tr><td>${esc(x.label)}</td><td>${biasTxt(q.bias)}</td><td class="r ${cls(q.score)}">${sg(q.score)}</td><td>${tier(q.tier)}</td><td class="r ${rr ? cls(rr.pips) : "mut"}">${rr ? sg(rr.pips, 0) : "–"}</td></tr>`; }).join("")}</tbody></table></div>
      <h3 style="font-size:14px;margin:18px 0 8px">News this week</h3>
      ${news.length ? `<div class="tw"><table><tbody>${news.map((n) => `<tr${isNum(n.actual) ? ` class="click" data-news="${s.news.indexOf(n)}"` : ""}><td class="mut">${esc(n.date.slice(5))} ${esc(n.time || "")}</td><td class="b">${n.ccy}</td><td class="wrap" style="white-space:normal">${esc(n.event)}</td><td class="r">${isNum(n.actual) ? "<b>" + f(n.actual, 2) + "</b>" : "f " + f(n.forecast, 2)}</td><td class="r ${cls(curScore(n))}">${sg(curScore(n), 1)}</td></tr>`).join("")}</tbody></table></div>` : `<p class="mut">No scored news.</p>`}`;
    $("#drawer").classList.add("on");
  }


  /* ---------- sized News rule (Aamir 6-Dec, news surprise backtest) ----------
     Only High-impact releases count. Released: z = (actual - FF forecast) x polarity / that indicator's usual miss
     (data/news_scale.js), capped +-3, x2 for tier-1 (payrolls / headline jobs, CPI, PCE, rate decisions).
     Before release: forecast vs previous sign x tier weight. Factor = sum / max(sum of tier weights, newsMinW), capped +-1. */
  const NS = window.NEWS_SCALE || {};
  const RATE_NAME = { USD: "federal funds rate", EUR: "main refinancing rate", GBP: "official bank rate", JPY: "boj policy rate", AUD: "cash rate", NZD: "official cash rate", CAD: "overnight rate", CHF: "snb policy rate" };
  const EU_ADJ = { germany: "german ", france: "french ", italy: "italian ", spain: "spanish ", "euro area": "", eurozone: "" };
  const NEWS_SYN = [[/^nonfarm payrolls$/, "non-farm employment change"], [/^adp nonfarm employment change$/, "adp non-farm employment change"], [/^initial jobless claims$/, "unemployment claims"],
    [/^ism non-manufacturing pmi$/, "ism services pmi"], [/^ism non-manufacturing prices paid$/, "ism services prices"], [/^ism manufacturing prices paid$/, "ism manufacturing prices"],
    [/^philadelphia fed manufacturing index$/, "philly fed manufacturing index"], [/^(hcob|s&p global\/cips|s&p global|jibun bank|au jibun bank) /, ""]];
  function newsScaleFor(n) {
    const raw = String(n.event || "").replace(/\s*\*.*$/, "").trim(), cm = /\(([^)]*)\)\s*$/.exec(raw);
    const ctry = cm ? cm[1].toLowerCase() : "", ccy = n.ccy;
    let nm = raw.replace(/\s*\([^)]*\)\s*$/, "").trim().toLowerCase();
    if (/interest rate decision/.test(nm)) nm = RATE_NAME[ccy] || nm;
    NEWS_SYN.forEach(([re, to]) => (nm = nm.replace(re, to)));
    const pre = ccy === "EUR" && EU_ADJ[ctry] !== undefined ? EU_ADJ[ctry] : "";
    for (const v of ["", "flash ", "final ", "prelim ", "advance ", "revised "]) {
      const k = ccy + "|" + pre + v + nm; if (NS[k]) return { key: k, miss: NS[k][0], medF: NS[k][1] };
    }
    return null;
  }
  const TIER1 = /(non-?farm payrolls|non-farm employment change|^employment change|\bcpi\b|pce price|interest rate decision)/i;
  function sizedPrep(n) {
    if (n.sized) return n;
    const hi = n.impact === "High", ev = String(n.event || "").replace(/\s*\*.*$/, "");
    const t1 = hi && TIER1.test(ev) && !/^adp/i.test(ev);
    const tw = hi ? (t1 ? 2 : 1) : 0, sc = hi ? newsScaleFor(n) : null;
    const pol = n.polarity || 1, fc = isNum(n.planForecast) ? n.planForecast : n.forecast;
    const r = Object.assign({}, n, { sized: true, weightOld: n.weight, weight: tw, tier1: t1, scale: sc, eaScore: n.liveScore, liveScore: null,
      score: hi && isNum(fc) && isNum(n.previous) ? sgnv(fc - n.previous) * pol * tw : 0 });
    if (hi && isNum(n.actual) && isNum(n.forecast)) {
      let z = sgnv(n.actual - n.forecast);
      if (sc) {
        const k = sc.medF > 0 && n.forecast ? Math.round(Math.log10(sc.medF / Math.abs(n.forecast)) / 3) * 3 : 0;
        const d = (n.actual - n.forecast) * Math.pow(10, k);
        z = sc.miss > 0 ? d / sc.miss : 3 * sgnv(d);
      }
      r.z = Math.max(-3, Math.min(3, z * pol)); r.sizedScore = r.z * tw;
    }
    return r;
  }
  const isSized = (w) => !!(w && w.weights && w.weights.newsRule === "sized");

  /* ---------- release drawer: what one news release did to the model ---------- */
  const sgnv = (v) => (v > 0 ? 1 : v < 0 ? -1 : 0);
  // event score before the release = forecast vs previous (the Sunday plan's rule)
  function preScore(n) {
    if (n.sized) return n.score || 0;
    const fc = isNum(n.planForecast) ? n.planForecast : n.forecast;
    if (isNum(fc) && isNum(n.previous) && isNum(n.weight)) return sgnv(fc - n.previous) * (n.polarity || 1) * n.weight;
    return isNum(n.planScore) ? n.planScore : 0;
  }
  // event score after the release = actual vs forecast (MT5 monitor's score when it sent one)
  function postScore(n) {
    if (n.sized) return isNum(n.sizedScore) ? n.sizedScore : isNum(n.actual) ? 0 : (n.score || 0);
    if (isNum(n.liveScore)) return n.liveScore;
    if (isNum(n.actual) && isNum(n.forecast) && isNum(n.weight)) return sgnv(n.actual - n.forecast) * (n.polarity || 1) * n.weight;
    return isNum(n.score) ? n.score : 0;
  }
  const curScore = (n) => (isNum(n.actual) ? postScore(n) : isNum(n.liveScore) ? n.liveScore : (n.score || 0));
  // News factor = sum of event scores / MAX(sum of weights, newsMinW), same as the workbook and the MT5 monitor
  function newsFactor(w, news, ccy, idx, scoreAtIdx) {
    const rows = news.map((n, i) => ({ n, i })).filter(({ n }) => n.ccy === ccy && isNum(n.weight));
    const sw = rows.reduce((a, { n }) => a + n.weight, 0);
    const sum = rows.reduce((a, { n, i }) => a + (i === idx ? scoreAtIdx : curScore(n)), 0);
    const f = sum / Math.max(sw, (w.weights && w.weights.newsMinW) || 2);
    return isSized(w) ? Math.max(-1, Math.min(1, f)) : f;
  }
  function openNews(idx) {
    $("#drawer .panel").classList.remove("wide");
    const w = week(), s = snapshot(w), n = s.news[idx]; if (!n) return;
    const wt = (w.weights && w.weights.news) || 0;
    const c = n.ccy, cur = s.ccy[c] || {};
    const pre = preScore(n), post = postScore(n);
    const fBefore = newsFactor(w, s.news, c, idx, pre), fAfter = newsFactor(w, s.news, c, idx, post);
    const dF = fAfter - fBefore, dS = 100 * wt * dF;
    const stNow = isNum(cur.strength) ? cur.strength : 0, stBefore = stNow - dS;
    const rankOf = (ccy, v) => 1 + Object.values(s.ccy).filter((x) => x.ccy !== ccy && isNum(x.strength) && x.strength > v).length;
    const pol = n.polarity || 1;
    const sur = isNum(n.actual) && isNum(n.forecast) ? n.actual - n.forecast : null;
    const surPct = isNum(sur) && n.forecast ? (100 * sur) / Math.abs(n.forecast) : null;
    const vsPrev = isNum(n.actual) && isNum(n.previous) ? n.actual - n.previous : null;
    const good = isNum(sur) ? sgnv(sur) * pol : 0;
    const verdict = !isNum(sur) ? "–" : good > 0 ? `<span class="tag up">better than forecast · ${c} positive</span>` : good < 0 ? `<span class="tag dn">worse than forecast · ${c} negative</span>` : `<span class="tag">in line with forecast · neutral</span>`;
    const mismatch = isNum(sur) && isNum(n.liveScore) && sgnv(n.liveScore) !== good;
    const dp = 2;
    // pairs that hold this currency
    const rows = Object.values(s.pairs).filter((p) => p.pair.slice(0, 3) === c || p.pair.slice(3) === c).map((p) => {
      const side = p.pair.slice(0, 3) === c ? 1 : -1;
      const after = isNum(p.score) ? p.score : p.planScore, before = after - side * dS;
      return { p, side, before, after, d: after - before };
    }).sort((a, b) => Math.abs(b.after) - Math.abs(a.after));
    const shortRows = rows.filter((r) => SHORT.includes(r.p.tier));
    const otherRows = rows.filter((r) => !SHORT.includes(r.p.tier));
    const flag = (r) => {
      const out = [];
      if (sgnv(r.before) !== sgnv(r.after) && r.before !== 0) out.push(`<span class="tag dn">bias flip</span>`);
      if (Math.abs(r.before) >= SCORE_LINE && Math.abs(r.after) < SCORE_LINE) out.push(`<span class="tag warn">below ${SCORE_LINE}</span>`);
      if (Math.abs(r.before) < SCORE_LINE && Math.abs(r.after) >= SCORE_LINE) out.push(`<span class="tag up">above ${SCORE_LINE}</span>`);
      const pd = dirOf(r.p.planBias);
      if (!out.length && Math.abs(r.d) > 1e-9 && pd) out.push(sgnv(r.d) === pd ? `<span class="tag up">supports plan</span>` : `<span class="tag dn">against plan</span>`);
      return out.join(" ");
    };
    const ptable = (list) => `<div class="tw"><table><thead><tr><th>Pair</th><th>Plan</th><th class="r">Before</th><th class="r">After</th><th class="r">Δ</th><th></th></tr></thead><tbody>${list.map((r) => `<tr class="click" data-pair="${r.p.pair}"><td class="b">${r.p.pair} ${tier(r.p.tier)}</td><td>${biasTxt(r.p.planBias)} <span class="mut">${sg(r.p.planScore)}</span></td><td class="r ${cls(r.before)}">${sg(r.before)}</td><td class="r b ${cls(r.after)}">${sg(r.after)}</td><td class="r ${cls(r.d)}">${sg(r.d, 2)}</td><td class="wrap">${flag(r)}</td></tr>`).join("")}</tbody></table></div>`;
    const sameCcy = s.news.filter((x) => x.ccy === c && isNum(x.weight));
    $("#drawer .panel").innerHTML = `<button class="iconbtn close" data-close>Close</button>
      <h2 style="margin:0">${esc(n.event)}</h2>
      <p class="mut" style="margin:6px 0 0">${esc(c)} · ${esc(new Date(n.date + "T12:00:00Z").toDateString())} ${esc(n.time || "")} PKT · <span class="tag ${n.impact === "High" ? "dn" : n.impact === "Medium" ? "warn" : ""}">${esc(n.impact || "")}</span></p>
      <h3 style="font-size:14px;margin:18px 0 8px">1 · The release</h3>
      <div class="kv">
        <span>Actual</span><span class="b ${cls(good)}">${f(n.actual, dp)}</span>
        <span>Forecast</span><span>${f(n.forecast, dp)}${n.fcSrc ? ` <span class="tag">${esc(n.fcSrc)}</span>` : ""}${isNum(n.planForecast) && Math.abs(n.planForecast - n.forecast) > 1e-9 ? ` <span class="mut">plan (Forex Factory) ${f(n.planForecast, dp)}</span>` : ""}</span>
        <span>Previous</span><span>${f(n.previous, dp)}</span>
        <span>Surprise</span><span class="${cls(good)}">${isNum(sur) ? sg(sur, dp) + (isNum(surPct) ? ` (${sg(surPct, 0)}% of forecast)` : "") : "–"}</span>
        <span>vs previous</span><span>${isNum(vsPrev) ? sg(vsPrev, dp) : "–"}</span>
        <span>Polarity</span><span>${pol > 0 ? "higher is " + c + "-positive" : "lower is " + c + "-positive"}</span>
        <span>Outcome</span><span>${verdict}</span>
        <span>Event score</span><span><span class="${cls(pre)}">${sg(pre, 2)}</span> <span class="mut">before (forecast vs previous)</span> → <b class="${cls(post)}">${sg(post, 2)}</b> <span class="mut">after (actual vs forecast) · weight ${f(n.weight, 2)}</span></span>
      </div>
      ${mismatch ? `<p class="note" style="margin:4px 0 0">The MT5 monitor scored this ${sg(n.liveScore, 2)}, which disagrees with actual vs the forecast shown. ${n.fcSrc ? `Its source was ${esc(n.fcSrc)}.` : "This monitor version doesn't send the forecast it used (V1.10 does). It compares against the MT5 calendar's own forecast when the broker has one, and that can differ from Forex Factory's."}</p>` : ""}
      <h3 style="font-size:14px;margin:18px 0 8px">2 · Impact on ${esc(c)} in the model</h3>
      <div class="tw"><table><thead><tr><th></th><th class="r">Before</th><th class="r">After</th><th class="r">Δ</th></tr></thead><tbody>
        <tr><td>News factor <span class="mut">(−1…+1)</span></td><td class="r">${sg(fBefore, 3)}</td><td class="r b">${sg(fAfter, 3)}</td><td class="r ${cls(dF)}">${sg(dF, 3)}</td></tr>
        <tr><td>News points <span class="mut">(× ${Math.round(wt * 100)}% × 100)</span></td><td class="r">${sg(100 * wt * fBefore, 2)}</td><td class="r b">${sg(100 * wt * fAfter, 2)}</td><td class="r ${cls(dS)}">${sg(dS, 2)}</td></tr>
        <tr><td>${esc(c)} strength</td><td class="r">${sg(stBefore, 2)}</td><td class="r b">${sg(stNow, 2)}</td><td class="r ${cls(dS)}">${sg(dS, 2)}</td></tr>
        <tr><td>${esc(c)} rank <span class="mut">(of ${Object.keys(s.ccy).length})</span></td><td class="r">${rankOf(c, stBefore)}</td><td class="r b">${rankOf(c, stNow)}</td><td></td></tr>
      </tbody></table></div>
      <p class="mut" style="font-size:12px;margin:6px 0 0">News factor = sum of ${esc(c)} event scores ÷ max(total weight ${f(sameCcy.reduce((a, x) => a + x.weight, 0), 1)}, ${f((w.weights && w.weights.newsMinW) || 2, 0)}). ${sameCcy.filter((x) => isNum(x.actual)).length} of ${sameCcy.length} ${esc(c)} events released. Plan News ${sg(cur.planNews, 3)}, plan strength ${sg(cur.planStrength, 2)}. Before/after hold every other factor and release at its current value.</p>
      <h3 style="font-size:14px;margin:18px 0 8px">3 · Shortlisted pairs with ${esc(c)}</h3>
      ${shortRows.length ? ptable(shortRows) : `<p class="mut">No shortlisted pair holds ${esc(c)} this week.</p>`}
      ${otherRows.length ? `<details style="margin-top:12px"><summary class="mut" style="cursor:pointer">Other ${otherRows.length} pairs with ${esc(c)}</summary>${ptable(otherRows)}</details>` : ""}
      <p class="mut" style="font-size:12px;margin:10px 0 0">Pair score = base strength − quote strength, so this release moves every ${esc(c)} pair by ${sg(Math.abs(dS), 2)} points (+ when ${esc(c)} is the base, − when it's the quote). Tap a pair for its full detail.</p>`;
    $("#drawer").classList.add("on");
    $("#drawer .panel").scrollTop = 0;
  }


  /* ---------- 9-Dec (Aamir): public reviews (1-5 stars + comment) ----------
     No server here: a review is sent to a Google Form (no login); Aamir ticks "Approved" in the responses sheet,
     and a published CSV of the approved rows (Name, Stars, Comment, Time) is read back. Empty config = tab says "coming soon". */
  const REVIEWS = {
    form: "https://docs.google.com/forms/d/e/1FAIpQLSeljNKl8mre4KbOyJpYyEWQoZbyZfTn76K289VTEHvB5eYCOA/formResponse", // Google Form "PairPulse review" (Aamir's Drive)
    entry: { name: "entry.792447249", stars: "entry.578244134", text: "entry.1187487898" },
    csv: "https://docs.google.com/spreadsheets/d/e/2PACX-1vQRrH2xxTzrk9dmnGwXst4fMRVyT-gwnOd7YOfwVeo2jiIuTwcfOZWQ7I0TZ6IXHkNomHPqeiVa5UZV/pub?gid=1734005007&single=true&output=csv" // sheet "PairPulse reviews", tab Approved (only ticked rows)
  };
  const revOn = () => !!(REVIEWS.form && REVIEWS.entry.stars && REVIEWS.entry.text);
  let revState = { list: LS.get("fx_reviews", []), loaded: false, pick: 0, sent: LS.get("fx_review_sent", 0), busy: false, err: "" };
  function parseCSV(t) { const rows = []; let r = [], f = "", q = false; for (let i = 0; i < t.length; i++) { const c = t[i];
      if (q) { if (c === '"') { if (t[i + 1] === '"') { f += '"'; i++; } else q = false; } else f += c; }
      else if (c === '"') q = true; else if (c === ",") { r.push(f); f = ""; } else if (c === "\n" || c === "\r") { if (c === "\r" && t[i + 1] === "\n") i++; r.push(f); rows.push(r); r = []; f = ""; } else f += c; }
    if (f || r.length) { r.push(f); rows.push(r); } return rows; }
  function loadReviews() {
    if (!REVIEWS.csv || revState.loading) return; revState.loading = true;
    fetch(REVIEWS.csv + (REVIEWS.csv.includes("?") ? "&" : "?") + "t=" + Date.now()).then((r) => r.ok ? r.text() : Promise.reject(r.status)).then((t) => {
      const rows = parseCSV(t).filter((x) => x.length >= 2), head = (rows.shift() || []).map((h) => h.toLowerCase());
      const ix = (re, d) => { const i = head.findIndex((h) => re.test(h)); return i < 0 ? d : i; };
      const iN = ix(/name/, 0), iS = ix(/star|rating/, 1), iC = ix(/comment|review/, 2), iT = ix(/time|date/, 3);
      revState.list = rows.map((x) => ({ name: (x[iN] || "").trim() || "Anonymous", stars: Math.max(1, Math.min(5, Math.round(+x[iS] || 0))), text: (x[iC] || "").trim(), at: x[iT] || "" }))
        .filter((x) => x.stars && (x.text || x.name)).reverse();
      LS.set("fx_reviews", revState.list); revState.loaded = true; revState.loading = false; if (state.tab === "reviews") render();
    }).catch(() => { revState.loading = false; });
  }
  const starRow = (n, cls = "") => `<span class="stars5 ${cls}">${[1, 2, 3, 4, 5].map((i) => `<i class="${i <= n ? "on" : ""}">★</i>`).join("")}</span>`;
  function vReviews() {
    if (revOn() && !revState.loaded) loadReviews();
    const L = revState.list, n = L.length, avg = n ? L.reduce((t, x) => t + x.stars, 0) / n : 0;
    const cnt = [5, 4, 3, 2, 1].map((s) => [s, L.filter((x) => x.stars === s).length]);
    const summary = `<div class="rv-sum"><div class="rv-avg"><div class="rv-big">${n ? avg.toFixed(1) : "–"}</div>${starRow(Math.round(avg), "lg")}<div class="mut">${n} review${n === 1 ? "" : "s"}</div></div>
      <div class="rv-bars">${cnt.map(([s, c]) => `<div class="rv-bar"><span>${s}★</span><b><i style="width:${n ? (c / n) * 100 : 0}%"></i></b><span class="mut">${c}</span></div>`).join("")}</div></div>`;
    const form = !revOn() ? `<div class="note">Reviews open soon.${OWNER ? " Owner: fill the REVIEWS config in app.js (Google Form + published CSV of approved rows) to switch this on." : ""}</div>`
      : Date.now() - (revState.sent || 0) < 864e5 ? `<div class="alert ok">Thank you! Your review was sent and will appear once approved.</div>`
      : `<div class="rv-form"><div class="rv-pick">${[1, 2, 3, 4, 5].map((i) => `<button type="button" data-star="${i}" class="${i <= revState.pick ? "on" : ""}" aria-label="${i} star">★</button>`).join("")}<span class="mut">${revState.pick ? ["", "Poor", "Fair", "Good", "Very good", "Excellent"][revState.pick] : "Tap to rate"}</span></div>
          <input id="rvName" maxlength="40" placeholder="Your name (optional)">
          <textarea id="rvText" maxlength="600" rows="3" placeholder="Share your experience with PairPulse…"></textarea>
          ${revState.err ? `<div class="alert dn">${esc(revState.err)}</div>` : ""}
          <button class="iconbtn rv-send" id="rvSend" ${revState.busy ? "disabled" : ""}>${revState.busy ? "Sending…" : "Post review"}</button></div>`;
    const list = n ? L.map((x) => `<div class="rv-item"><div class="rv-h"><span class="rv-av">${esc((x.name[0] || "?").toUpperCase())}</span><b>${esc(x.name)}</b>${starRow(x.stars)}<span class="mut rv-t">${esc(x.at.split(" ")[0] || "")}</span></div>${x.text ? `<p>${esc(x.text)}</p>` : ""}</div>`).join("")
      : `<div class="empty">No reviews yet. Be the first!</div>`;
    return `<div class="grid g2">${card("Rate PairPulse", "How useful are the weekly bias and trade calls for you?", summary + form)}${card("What traders say", n ? "Newest first" : "", `<div class="rv-list">${list}</div>`)}</div>`;
  }
  document.addEventListener("click", (e) => {
    const s = e.target.closest("[data-star]"); if (s) { revState.pick = +s.dataset.star; render(); return; }
    if (e.target.closest("#rvSend")) {
      const name = ($("#rvName") || {}).value || "", text = (($("#rvText") || {}).value || "").trim();
      if (!revState.pick) { revState.err = "Please choose 1 to 5 stars."; render(); return; }
      if (text.length < 3) { revState.err = "Please write a short comment."; const keep = name; render(); if ($("#rvName")) $("#rvName").value = keep; return; }
      const fd = new FormData(); if (REVIEWS.entry.name) fd.append(REVIEWS.entry.name, name.trim().slice(0, 40)); fd.append(REVIEWS.entry.stars, String(revState.pick)); fd.append(REVIEWS.entry.text, text.slice(0, 600));
      revState.busy = true; revState.err = ""; render();
      fetch(REVIEWS.form, { method: "POST", mode: "no-cors", body: fd }).then(() => { revState.sent = Date.now(); LS.set("fx_review_sent", revState.sent); })
        .catch(() => { revState.err = "Could not send (offline?). Please try again."; }).finally(() => { revState.busy = false; render(); });
    }
  });

  /* ---------- shell ---------- */
  const TABS = [["overview", "Overview"], ["keynews", "Key news"], ["currencies", "Currencies"], ["factors", "Factors"], ["pairs", "Pairs"], ["news", "News"], ["history", "History"], ["performance", "Performance"], ["reversal", "Reversal"], ["reviews", "Reviews"], ["about", "About"]];
  // 9-Dec (Aamir): PairPulse look: icon per tab (sidebar on desktop, pills on phones)
  const TAB_IC = {
    overview: '<path d="M3 11l9-7 9 7v9a1 1 0 0 1-1 1h-5v-6H9v6H4a1 1 0 0 1-1-1z"/>',
    currencies: '<circle cx="9" cy="9" r="6"/><circle cx="15" cy="15" r="6"/>',
    factors: '<path d="M4 20V10M10 20V4M16 20v-7M22 20H2"/>',
    pairs: '<path d="M7 4L3 8l4 4M3 8h13M17 20l4-4-4-4M21 16H8"/>',
    keynews: '<path d="M13 2L4 14h7l-1 8 9-12h-7z"/>',
    news: '<path d="M4 5h13v14H6a2 2 0 0 1-2-2zM17 9h3v8a2 2 0 0 1-2 2M8 9h5M8 13h5"/>',
    history: '<path d="M3 12a9 9 0 1 0 3-6.7L3 8M3 3v5h5M12 7v5l3 3"/>',
    performance: '<path d="M3 17l6-6 4 4 8-8M15 7h6v6"/>',
    reversal: '<path d="M4 7h13l-3-3M20 17H7l3 3"/>',
    reviews: '<path d="M12 3l2.7 5.6 6.1.9-4.4 4.3 1 6.1L12 17l-5.4 2.9 1-6.1-4.4-4.3 6.1-.9z"/>',
    about: '<circle cx="12" cy="12" r="9"/><path d="M12 11v6M12 7.5v.5"/>'
  };
  const tabIc = (k) => `<svg class="tic" viewBox="0 0 24 24" fill="none" stroke="currentColor" stroke-width="2" stroke-linecap="round" stroke-linejoin="round" aria-hidden="true">${TAB_IC[k] || ""}</svg>`;
  // hero banner on Overview: starfield, pulse line, floating coins, strongest vs weakest
  const STARS = (() => { let s = 7, r = () => ((s = (s * 9301 + 49297) % 233280) / 233280); const o = []; for (let i = 0; i < 70; i++) o.push(`${Math.round(r() * 1400)}px ${Math.round(r() * 260)}px 0 ${r() < 0.15 ? 1 : 0}px rgba(255,255,255,${(0.25 + r() * 0.6).toFixed(2)})`); return o.join(","); })();
  function hero(w, cs, trades) {
    const st = cs[0], wk = cs[cs.length - 1];
    const top = trades[0];
    const coin = (c, x, y, d, col) => `<div class="coin c${"€$£¥".indexOf(c) + 1}" style="left:${x}%;top:${y}%;animation-delay:${d}s;--c:${col}">${c}</div>`;
    return `<section class="hero">
      <div class="stars" style="box-shadow:${STARS}"></div><div class="stars s2" style="box-shadow:${STARS}"></div>
      <svg class="pulse" viewBox="0 0 1000 120" preserveAspectRatio="none" aria-hidden="true"><defs><linearGradient id="hpg" x1="0" x2="1"><stop offset="0" stop-color="#22d37f" stop-opacity="0"/><stop offset=".35" stop-color="#22d37f"/><stop offset=".65" stop-color="#6ea8ff"/><stop offset="1" stop-color="#6ea8ff" stop-opacity="0"/></linearGradient></defs>
        <path d="M0 70 H380 L405 70 L420 30 L440 105 L462 12 L482 86 L498 62 L512 70 H1000" fill="none" stroke="url(#hpg)" stroke-width="3" stroke-linejoin="round"/></svg>
      ${coin("€", 8, 22, 0, "#22d37f")}${coin("$", 84, 18, 1.2, "#6ea8ff")}${coin("£", 76, 62, 2.1, "#c48cff")}${coin("¥", 15, 66, 0.7, "#f2c14e")}
      <div class="hero-in">
        <div class="hero-k">Welcome to</div>
        <div class="hero-t">Pair<b>Pulse</b></div>
        <div class="hero-s">Weekly FX bias · ${esc(w.label)}</div>
        ${st && wk ? `<div class="hero-chips"><span class="hc up">▲ ${esc(st.ccy)} ${sg(st.strength)}</span><span class="hc vs">vs</span><span class="hc dn">▼ ${esc(wk.ccy)} ${sg(wk.strength)}</span>${top ? `<span class="hc pr" data-pair="${esc(top.pair)}">Top call: ${esc(top.pair)} ${esc(top.bias || (top.score >= 0 ? "BUY" : "SELL"))}</span>` : ""}</div>` : ""}
      </div>
    </section>`;
  }
  /* ---------- 10-Dec (Aamir): key-news banner. The week's most important High-impact release still to come: why it matters,
     countdown, then actual vs Forex Factory forecast and the price move it caused (news_impact.json, built every ~2 min by the
     public-live job from the 28-pair MT5 price log). After its result has shown for 3 h the banner rolls to the next one. ---------- */
  const NB_SHOW_MS = 3 * 3600e3;
  const nbKind = (ev) => /interest rate decision|cash rate|rate statement|monetary policy/i.test(ev) ? "rate" : /non-?farm|employment change|unemployment rate|claimant/i.test(ev) ? "jobs" : /\bcpi\b|pce|inflation/i.test(ev) ? "cpi" : /gdp/i.test(ev) ? "gdp" : /pmi|ism/i.test(ev) ? "pmi" : /retail sales/i.test(ev) ? "retail" : "other";
  const NB_RANK = { rate: 10, jobs: 9.5, cpi: 9, gdp: 7, retail: 6.5, pmi: 6.5, other: 6 };
  const NB_CCY = { USD: 2, EUR: 1, JPY: 0.8, GBP: 0.8, AUD: 0.3, CAD: 0.3, CHF: 0.2, NZD: 0 };
  const NB_BANK = { USD: "the Fed", EUR: "the ECB", GBP: "the Bank of England", JPY: "the Bank of Japan", CHF: "the SNB", CAD: "the Bank of Canada", AUD: "the RBA", NZD: "the RBNZ" };
  function nbWhy(kind, ccy) {
    const bank = NB_BANK[ccy] || "the central bank";
    const t = {
      rate: `A rate decision reprices ${ccy} at once: all seven ${ccy} pairs react, and a surprise in the rate or in the guidance on future moves can set the currency's direction for days.`,
      jobs: `Jobs data is the main input to ${bank}'s next rate move, so a big miss or beat moves rate expectations and every ${ccy} pair with them.`,
      cpi: `Inflation decides how long ${bank} keeps rates high. A hotter print usually lifts ${ccy}, a softer one weakens it, across all its pairs.`,
      gdp: `GDP is the broadest read on the economy. A surprise shifts how markets see ${bank}'s next steps.`,
      pmi: `Business surveys are the first look at the month's activity and often move ${ccy} when they cross the 50 line or miss by a wide margin.`,
      retail: `Consumer spending drives most of the economy, so a sharp surprise moves ${ccy} and rate expectations.`,
      other: `A High-impact release for ${ccy}: a clear surprise can move all seven ${ccy} pairs.`,
    }[kind];
    return t + (ccy === "USD" ? " USD sits on one side of most FX trades, so US news moves the whole market, not only USD pairs." : "");
  }
  function nbGroups(w, s) {
    const g = {};
    (s.news || []).filter((n) => n.impact === "High").forEach((n) => {
      const t = relTime(n), k = t + "|" + n.ccy, kind = nbKind(n.event);
      const x = g[k] || (g[k] = { t, ccy: n.ccy, rows: [], score: 0, kind });
      x.rows.push(n); x.rows.sort((a, b) => a.event.length - b.event.length);
      const sc = NB_RANK[kind] + (NB_CCY[n.ccy] || 0);
      if (sc > x.score) { x.score = sc; x.kind = kind; }
    });
    return Object.values(g);
  }
  function nbCountdown(ms) {
    if (ms <= 0) return "due now";
    const s = Math.floor(ms / 1000), d = Math.floor(s / 86400), h = Math.floor((s % 86400) / 3600), m = Math.floor((s % 3600) / 60), x = s % 60;
    return d ? `${d}d ${h}h ${m}m` : h ? `${h}h ${m}m ${String(x).padStart(2, "0")}s` : `${m}m ${String(x).padStart(2, "0")}s`;
  }
  const nbTime = (t) => new Date(t).toLocaleString("en-GB", { timeZone: "Asia/Karachi", weekday: "short", hour: "2-digit", minute: "2-digit" }) + " PKT";
  const nbName = (G) => G.rows.map((n) => n.event.replace(/\s*\([^)]*\)\s*$/, "")).join(" + ");
  const nbCountry = (G) => ((/\(([^)]+)\)\s*$/.exec(G.rows[0].event) || [])[1] || G.ccy);
  function nbImpact(G) {
    const I = state.nImpact; if (!I || !Array.isArray(I.events)) return null;
    return I.events.find((e) => e.ccy === G.ccy && Math.abs(Date.parse(e.utc) - G.t) < 60e3) || null;
  }
  function nbResultRows(G) {
    return G.rows.map((n) => {
      const fc = isNum(n.planForecast) ? n.planForecast : n.forecast, a = n.actual, pol = n.polarity || 1;
      if (!isNum(a)) return `<span class="nb-kv"><b>${esc(n.event.replace(/\s*\([^)]*\)\s*$/, ""))}</b> actual not in yet · forecast ${f(fc, 2)}</span>`;
      const d = isNum(fc) ? (a - fc) * pol : null;
      const verdict = d === null ? "" : Math.abs(a - fc) < 1e-9 ? `<span class="tag">as expected</span>` : d > 0 ? `<span class="tag up">better than forecast</span>` : `<span class="tag dn">worse than forecast</span>`;
      return `<span class="nb-kv"><b>${esc(n.event.replace(/\s*\([^)]*\)\s*$/, ""))}</b> actual <b>${f(a, 2)}</b> vs forecast ${f(fc, 2)} ${verdict}</span>`;
    }).join("");
  }
  function nbMoveText(G, E) {
    if (!E || !isNum(E.ccyMove)) return `<span class="mut">Price reaction appears here within a few minutes of the next live update.</span>`;
    const mins = Math.max(1, Math.round((Date.parse(E.after) - G.t) / 60000));
    const top = E.top ? `${esc(E.top[0])} ${sg(E.top[1], 0)} pips` : "";
    const ratio = isNum(E.market) && isNum((state.nImpact || {}).usualHour) && state.nImpact.usualHour > 0 ? E.market / state.nImpact.usualHour : null;
    const mkt = isNum(E.market) ? ` · whole market ${f(E.market, 2)}% avg move${ratio ? `, <b>${ratio >= 1.15 ? f(ratio, 1) + "× a normal hour" : ratio <= 0.85 ? "quieter than a normal hour" : "about a normal hour"}</b>` : ""}` : "";
    return `<span class="nb-move"><b class="${cls(E.ccyMove, 0.02)}">${esc(G.ccy)} ${sg(E.ccyMove, 2)}%</b> vs the other 7 in the ${E.done ? "first hour" : `first ${mins} min (so far)`}${top ? ` · biggest ${top}` : ""}${mkt}${isNum(E.since) && E.done && Date.now() - G.t > 2 * 3600e3 ? ` · since release ${sg(E.since, 2)}%` : ""}</span>`;
  }
  function nbFeatured(w, s, G) {
    const now = Date.now();
    if (!G.length) return "";
    const byImp = (a, b) => b.score - a.score || a.t - b.t;
    const upcoming = G.filter((g) => g.t > now).sort(byImp);
    const recent = G.filter((g) => g.t <= now && now - g.t < NB_SHOW_MS).sort(byImp);
    const past = G.filter((g) => g.t <= now).sort((a, b) => b.t - a.t);
    const stars = (g) => (g.score >= 10 ? "Very high" : g.score >= 8.5 ? "High" : "Medium-high");
    const shortPairs = (ccy) => Object.values(s.pairs).filter((p) => SHORT.includes(p.tier) && (p.pair.slice(0, 3) === ccy || p.pair.slice(3) === ccy)).map((p) => p.pair);
    const head = (g, label, cdHtml) => `<div class="nb-top"><span class="nb-lab">${label}</span><span class="nb-ccy">${esc(g.ccy)}</span><b class="nb-ev">${esc(nbCountry(g))} · ${esc(nbName(g))}</b><span class="tag ${g.score >= 10 ? "dn" : "warn"}">Importance: ${stars(g)}</span><span class="spacer"></span>${cdHtml}</div>`;
    let h = "";
    if (recent.length) {
      const g = recent[0], E = nbImpact(g);
      h += head(g, "Just released", `<span class="nb-cd mut">${nbTime(g.t)}</span>`);
      h += `<div class="nb-body">${nbResultRows(g)}</div><div class="nb-body">${nbMoveText(g, E)}</div>`;
      const nx = upcoming[0];
      if (nx) h += `<div class="nb-next">Next key release: <b>${esc(nx.ccy)} ${esc(nbName(nx))}</b> · ${nbTime(nx.t)} · in <span data-cd="${nx.t}">${nbCountdown(nx.t - now)}</span></div>`;
    } else if (upcoming.length) {
      const g = upcoming[0], fcs = g.rows.map((n) => `<span class="nb-kv"><b>${esc(n.event.replace(/\s*\([^)]*\)\s*$/, ""))}</b> forecast ${f(isNum(n.planForecast) ? n.planForecast : n.forecast, 2)} · previous ${f(n.previous, 2)}</span>`).join("");
      const sp = shortPairs(g.ccy), I = state.nImpact, nh = I && isNum(I.usualHour) ? ` A normal hour moves the 28 pairs about ${f(I.usualHour, 2)}% on average.` : "";
      h += head(g, "Key release", `<span class="nb-cd">in <b data-cd="${g.t}">${nbCountdown(g.t - now)}</b><small>${nbTime(g.t)}</small></span>`);
      h += `<div class="nb-body">${fcs}</div><p class="nb-why">${esc(nbWhy(g.kind, g.ccy))}${nh}${sp.length ? ` This week's shortlist pairs exposed: <b>${sp.map(esc).join(", ")}</b>.` : ""}</p>`;
      const last = past.find((x) => nbImpact(x) && isNum(nbImpact(x).ccyMove));
      const more = upcoming.slice(1, 3).map((x) => `${esc(x.ccy)} ${esc(nbName(x))} ${nbTime(x.t)}`).join(" · ");
      const lastTxt = last ? `Last: <b>${esc(last.ccy)} ${esc(nbName(last))}</b> moved ${esc(last.ccy)} <b class="${cls(nbImpact(last).ccyMove, 0.02)}">${sg(nbImpact(last).ccyMove, 2)}%</b> in ${nbImpact(last).done ? "the first hour" : "its first minutes"}` : "";
      if (more || lastTxt) h += `<div class="nb-next">${[more ? "Then: " + more : "", lastTxt].filter(Boolean).join(" <span class=\"mut\">|</span> ")}</div>`;
    } else {
      const done = past.map((g) => ({ g, E: nbImpact(g) })).filter((x) => x.E && isNum(x.E.ccyMove)).sort((a, b) => Math.abs(b.E.ccyMove) - Math.abs(a.E.ccyMove));
      if (!done.length) return "";
      const { g, E } = done[0];
      h += head(g, "Week's biggest mover", `<span class="nb-cd mut">${nbTime(g.t)}</span>`);
      h += `<div class="nb-body">${nbResultRows(g)}</div><div class="nb-body">${nbMoveText(g, E)}</div><div class="nb-next">No High-impact releases left this week.</div>`;
    }
    return `<div class="nbanner">${h}</div>`;
  }
  /* 10-Dec (Aamir, 2nd msg): the banner took too much space on every tab. Now its own "Key news" tab in the left column,
     with a red blinking dot while a High-impact release is still to come this week or came out in the last 3 h.
     Tab = the featured release on top, then every High-impact release of the week: upcoming (soonest first), released (latest first). */
  function knState() {
    const w = WEEKS.find((x) => x.id === currentWeekId());
    if (!w || w.missing) return { w, s: null, G: [] };
    const s = snapshot(w); return { w, s, G: nbGroups(w, s) };
  }
  function knBlink() {
    const b = document.querySelector('#tabs [data-tab="keynews"]'); if (!b) return;
    const { G } = knState(), now = Date.now();
    b.classList.toggle("kn-live", G.some((g) => g.t > now - NB_SHOW_MS));
  }
  function vKeyNews() {
    const { w, s, G } = knState();
    if (!w || !G.length) return card("Key news", "High-impact releases this week", `<p class="mut">No High-impact releases stored for this week.</p>`);
    const now = Date.now(), up = G.filter((g) => g.t > now).sort((a, b) => a.t - b.t), rel = G.filter((g) => g.t <= now).sort((a, b) => b.t - a.t);
    const imp = (g) => `<span class="tag ${g.score >= 10 ? "dn" : "warn"}">${g.score >= 10 ? "Very high" : g.score >= 8.5 ? "High" : "Medium-high"}</span>`;
    const tm = (g) => new Date(g.t).toLocaleString("en-GB", { timeZone: "Asia/Karachi", weekday: "short", day: "numeric", hour: "2-digit", minute: "2-digit" });
    const nm = (n) => esc(n.event.replace(/\s*\([^)]*\)\s*$/, ""));
    const fcOf = (n) => (isNum(n.planForecast) ? n.planForecast : n.forecast);
    const verdict = (n) => { const fc = fcOf(n); if (!isNum(n.actual) || !isNum(fc)) return isNum(n.actual) ? "" : `<span class="mut">not in yet</span>`; const d = (n.actual - fc) * (n.polarity || 1); return Math.abs(n.actual - fc) < 1e-9 ? `<span class="tag">as expected</span>` : d > 0 ? `<span class="tag up">better</span>` : `<span class="tag dn">worse</span>`; };
    const moveCell = (g) => { const E = nbImpact(g); if (!E || !isNum(E.ccyMove)) return `<span class="mut">–</span>`; return `<b class="${cls(E.ccyMove, 0.02)}">${sg(E.ccyMove, 2)}%</b>${E.done ? "" : ` <span class="mut">so far</span>`}${E.top ? `<div class="mut" style="font-size:11px">${esc(E.top[0])} ${sg(E.top[1], 0)} pips</div>` : ""}`; };
    const rows = (g, upc) => g.rows.map((n, i) => `<tr${upc && g === up[0] ? ' class="kn-next"' : ""}>${i === 0 ? `<td rowspan="${g.rows.length}" class="mut" style="white-space:nowrap">${tm(g)}</td><td rowspan="${g.rows.length}" class="ccy">${esc(g.ccy)}</td>` : ""}<td class="wrap" style="white-space:normal">${nm(n)}</td>${i === 0 ? `<td rowspan="${g.rows.length}">${imp(g)}</td>` : ""}<td class="r">${f(fcOf(n), 2)}</td><td class="r mut">${f(n.previous, 2)}</td><td class="r b">${isNum(n.actual) ? f(n.actual, 2) : "–"}</td><td>${upc ? "" : verdict(n)}</td>${i === 0 ? `<td rowspan="${g.rows.length}" class="r">${upc ? `in <b data-cd="${g.t}">${nbCountdown(g.t - now)}</b>` : moveCell(g)}</td>` : ""}</tr>`).join("");
    const head = `<thead><tr><th>Time (PKT)</th><th>CCY</th><th>Event</th><th>Importance</th><th class="r">Forecast</th><th class="r">Previous</th><th class="r">Actual</th><th>Result</th><th class="r">Countdown / 1 h move</th></tr></thead>`;
    const sec = (t, n) => `<tr><td colspan="9" style="background:var(--bg2);font-weight:700">${t} <span class="mut" style="font-weight:500">(${n})</span></td></tr>`;
    const body = (up.length ? sec("Upcoming", up.length) + up.map((g) => rows(g, true)).join("") : "") + (rel.length ? sec("Released · latest first", rel.length) + rel.map((g) => rows(g, false)).join("") : "");
    const I = state.nImpact;
    return nbFeatured(w, s, G) + `<div style="height:16px"></div>` + card("High-impact news this week", `${G.length} release time${G.length === 1 ? "" : "s"} · forecasts from Forex Factory · move = the currency's average % change against the other 7 in the first hour after release, and its biggest pair${I && isNum(I.usualHour) ? ` · a normal hour moves the 28 pairs ${f(I.usualHour, 2)}% on average` : ""}`, `<div class="tw"><table>${head}<tbody>${body}</tbody></table></div>`);
  }
  setInterval(() => {   // tick the countdowns; rebuild the Key news tab when one reaches zero or every minute
    let roll = false;
    document.querySelectorAll("main [data-cd]").forEach((c) => { const ms = +c.dataset.cd - Date.now(); if (ms <= 0) roll = true; c.textContent = nbCountdown(ms); });
    if (new Date().getSeconds() === 0 || roll) { knBlink(); if (state.tab === "keynews" && !$("#drawer.on")) render(); }
  }, 1000);
  function render() {
    if (state.tab === "trades" || (state.tab === "reversal" && !OWNER)) state.tab = "overview";
    const w = week();
    $("#weekSel").innerHTML = WEEKS.slice().reverse().map((x) => `<option value="${x.id}" ${x.id === state.wk ? "selected" : ""}>${esc(x.label)}${x.id === currentWeekId() ? " · current" : ""}${x.missing ? " (no file)" : ""}</option>`).join("");
    const nAl = w ? alertsFor(w).filter((a) => a.lvl !== "ok").length : 0;
    $("#tabs").innerHTML = TABS.filter(([k]) => k !== "reversal" || OWNER).map(([k, l]) => `<button data-tab="${k}" class="${state.tab === k ? "on" : ""}">${tabIc(k)}<span class="tl">${l}</span>${k === "overview" && nAl ? `<span class="badge">${nAl}</span>` : ""}${k === "keynews" ? `<i class="kn-dot"></i>` : ""}</button>`).join("");
    const live = $("#liveDot");
    live.className = "status-dot " + (state.live && Date.now() - new Date(state.live.at).getTime() < 3 * 3600e3 ? "on" : navigator.onLine ? "" : "off");
    live.querySelector("span").textContent = state.live && Date.now() - new Date(state.live.at).getTime() < 3 * 3600e3 ? "Live" : navigator.onLine ? "Online" : "Offline";
    let html = "";
    if (!w) html = `<div class="empty">No data.</div>`;
    else if (state.tab === "overview") html = vOverview(w);
    else if (state.tab === "currencies") html = vCurrencies(w);
    else if (state.tab === "factors") html = vFactors(w);
    else if (state.tab === "pairs") html = vPairs(w);
    else if (state.tab === "news") html = vNews(w);
    else if (state.tab === "keynews") html = vKeyNews();
    else if (state.tab === "history") html = vHistory();
    else if (state.tab === "performance") html = vPerformance();
    else if (state.tab === "reversal") html = vReversal();
    else if (state.tab === "reviews") html = vReviews();
    else html = vAbout();
    $("#main").innerHTML = html;
    dataInfo();
    knBlink();
    fitTables();
  }
  /* 9-Dec (Aamir, AdSense prep): first-screen line under the header: last update time, data sources, Live / Delayed / Market closed */
  function dataInfo() {
    const el = $("#dataInfo"); if (!el) return;
    const L = state.live, at = L && L.at ? new Date(L.at) : null, now = new Date(), age = at ? (now - at) / 60000 : null;
    const d = now.getUTCDay(), hr = now.getUTCHours();
    const closed = d === 6 || (d === 5 && hr >= 22) || (d === 0 && hr < 22);   // FX week: Sunday ~22:00 UTC to Friday ~22:00 UTC
    const ago = (m) => (m < 1 ? "just now" : m < 60 ? Math.round(m) + " min ago" : m < 48 * 60 ? Math.round(m / 60) + " h ago" : Math.round(m / 1440) + " days ago");
    const st = closed ? ["off", "Market closed"] : age !== null && age <= 20 ? ["on", "Live"] : ["dly", "Delayed"];
    const when = at ? `Last update ${at.toLocaleString([], { weekday: "short", day: "numeric", month: "short", hour: "2-digit", minute: "2-digit", timeZoneName: "short" })} (${ago(age)})` : `Weekly plan of ${esc((week() || {}).label || "")}${D.generated ? " · built " + esc(D.generated) : ""}`;
    el.innerHTML = `<span class="ds ${st[0]}"><i></i>${st[1]}</span><span>${when}</span><span class="mut">Sources: third-party economic data, CFTC COT reports, Forex Factory calendar, BabyPips market recap, MT5 broker prices${closed ? "" : st[0] === "dly" ? " · live feed paused, values may be out of date" : ""}</span>`;
  }
  // freeze table headers while scrolling: sticky needs the wrapper not to be a scroll box, so only tables that fit get it
  function fitTables() {
    const hd = $("header.top"); if (hd) document.documentElement.style.setProperty("--hh", hd.offsetHeight + "px");
    document.querySelectorAll("main .tw").forEach((el) => { el.classList.remove("fit"); if (el.scrollWidth <= el.clientWidth + 1) el.classList.add("fit"); });
  }
  window.addEventListener("resize", () => { clearTimeout(fitTables._t); fitTables._t = setTimeout(fitTables, 150); });

  document.addEventListener("click", (e) => {
    const tc = e.target.closest("[data-tc]"); if (tc) { openTradeChart(tc.dataset.tc); return; }
    const mc = e.target.closest("[data-mc]"); if (mc) { openMcChart(mc.dataset.mc); return; }
    const t = e.target.closest("[data-chart],[data-news],[data-tab],[data-pair],[data-pf],[data-factor],[data-cot],[data-week],[data-go],[data-close],#btnNotif,#btnRefresh,#btnOwnerSave,#btnOwnerLock,#btnCopyLink,#btnCopyTV,#btnShareLink,#drawer");
    if (!t) return;
    if (t.id === "btnOwnerSave") { const v = ($("#ownerKeyIn") || {}).value; if (v && v.trim()) { LS.set("fx_owner_key", v.trim()); LS.set("fx_nocount", 1); OWNER = true; state.ownerSrc = null; loadLive(); render(); } return; }
    if (t.id === "btnOwnerLock") { try { localStorage.removeItem("fx_owner_key"); ["fx_live", "fx_live5", "fx_liveF", "fx_liveEW1", "fx_liveEW5", "fx_liveEWF"].forEach((k) => localStorage.removeItem(k)); Object.keys(localStorage).filter((k) => /^fx_tc_/.test(k)).forEach((k) => localStorage.removeItem(k)); } catch (e) { } location.reload(); return; }
    if (t.id === "drawer" && e.target === t) return t.classList.remove("on");
    if (t.dataset.close !== undefined) return $("#drawer").classList.remove("on");
    if (t.id === "btnNotif") { if ("Notification" in window) Notification.requestPermission().then(render); return; }
    if (t.id === "btnRefresh") { loadLive(); loadRates(true); return; }
    if (t.id === "btnCopyLink" || t.id === "btnCopyTV") {
      const tv = t.id === "btnCopyTV", url = tv ? TV_URL : SHARE_URL;
      const msg = (x) => { const m = $(tv ? "#tvMsg" : "#shareMsg"); if (m) m.textContent = x; };
      const fb = () => { const i = $(tv ? "#tvUrl" : "#shareUrl"); if (i) { i.select(); try { document.execCommand("copy"); msg("Link copied."); } catch (e) { msg("Select the link and copy it."); } } };
      if (navigator.clipboard && navigator.clipboard.writeText) navigator.clipboard.writeText(url).then(() => msg("Link copied: " + url), fb); else fb();
      return;
    }
    if (t.id === "btnShareLink") { navigator.share({ title: "PairPulse", text: "PairPulse weekly FX bias dashboard", url: SHARE_URL }).catch(() => { }); return; }
    if (t.dataset.tab) { state.tab = t.dataset.tab; LS.set("fx_tab", state.tab); render(); window.scrollTo(0, 0); }
    else if (t.dataset.go) { state.tab = t.dataset.go; LS.set("fx_tab", state.tab); render(); }
    else if (t.dataset.chart) openChart(t.dataset.chart, t.dataset.ctf);
    else if (t.dataset.news !== undefined) openNews(+t.dataset.news);
    else if (t.dataset.pair) openPair(t.dataset.pair);
    else if (t.dataset.pf) { state.pairFilter = t.dataset.pf; LS.set("fx_pf", state.pairFilter); render(); }
    else if (t.dataset.factor) { state.factor = t.dataset.factor; LS.set("fx_factor", state.factor); render(); }
    else if (t.dataset.cot) { state.cotCcy = t.dataset.cot; LS.set("fx_cotccy2", state.cotCcy); render(); }
    else if (t.dataset.week) { state.wk = t.dataset.week; LS.set("fx_wk", state.wk); state.tab = "overview"; render(); window.scrollTo(0, 0); }
  });
  document.addEventListener("change", (e) => { if (e.target.id === "weekSel") { state.wk = e.target.value; LS.set("fx_wk", state.wk); render(); } });
  document.addEventListener("keydown", (e) => { if (e.key === "Escape") $("#drawer").classList.remove("on"); });

  /* ---------- live feed (MT5 monitor → data/live.json) ---------- */
  // 2-Dec (Aamir): the monitor's setup scanner still uses the old zone rule (any H1 pullback 38.2-61.8% = ENTRY,
  // H1 close beyond its fail level = "entry trigger"). The auto-trader's per-pair status is the real rule
  // (Fib-break / H1 flip + Alligator), so ENTRY and setup status follow autoTrade.status, and the old
  // "the entry trigger. Check the setup." alerts are dropped.
  // H1 body closes in the bias leg's 38.2-61.8 zone between the leg end and time t (UTC ISO; default = now).
  // Returns null when the bars/leg are missing, else { ok, close: deepest close %, wick: deepest wick % }.
  function bodyInZone(r, side, t) {
    if (!r || !r.bars || !Array.isArray(r.bars.h1) || !Array.isArray(r.h1Leg)) return null;
    const [lo, hi, loT, hiT] = r.h1Leg, buy = side === "BUY", end = buy ? hiT : loT, off = isNum(r.srvOff) ? r.srvOff : 0;
    if (!(hi > lo) || !isNum(end)) return null;
    const tE = t ? new Date(t).getTime() / 1000 + off : Infinity;
    const ret = (v) => (buy ? (hi - v) / (hi - lo) : (v - lo) / (hi - lo)) * 100;
    let ok = false, dc = -1e9, dw = -1e9, n = 0;
    r.bars.h1.forEach((b) => { if (!Array.isArray(b) || b[0] < end || b[0] + 3600 > tE) return;   // closed candles only
      n++; const c = ret(b[4]), w = ret(buy ? b[3] : b[2]); dc = Math.max(dc, c); dw = Math.max(dw, w); if (c >= 38.2 && c <= 61.8) ok = true; });
    if (!n) return null;
    return { ok, close: dc, wick: dw };
  }
  function alignLive(j) {
    const A = j.autoTrade, st = A && Array.isArray(A.status) ? A.status : null;
    if (Array.isArray(j.alerts)) j.alerts = j.alerts.filter((a) => !/the entry trigger\. Check the setup/.test(String(a.text || "")));
    if (!st || !Array.isArray(j.setups)) return j;
    const m = {}; st.forEach((x) => { const i = x.indexOf(" "); if (i > 0) m[x.slice(0, i)] = x.slice(i + 1); });
    j.setups.forEach((r) => {
      const t = m[r.pair];
      if (t === undefined) { if (r.entry) { r.entry = false; r.ready = true; r.status = "not on the auto-trade list (" + (r.status || "") + ")"; } return; }
      const go = /TRIGGER|OPENED|in trade/.test(t);
      r.scanStatus = r.status; r.status = "Auto-trade: " + t;
      r.entry = go; if (!go) r.ready = /waiting/.test(t) && /in zone|TRIGGER/.test(t);
    });
    return j;
  }
  // 3-Dec: the GitHub API allows 60 calls/hour per network without sign-in; with 3 feeds polled every 5 min from phone + PC it runs out
  // and the app fell back to old cached data. Fall back to raw.githubusercontent.com (no API limit, ~5 min CDN cache).
  // 6-Dec: owner view reads the private repo with the saved key (5000 calls/hour, no raw fallback needed); if the private
  // repo doesn't answer yet (before the EAs are switched to it) it falls back to the public files.
  // Same rules as tools/publish_public.py (the public files are already stripped; this only guards older or cached copies).
  function scrubStatus(st) { return Array.isArray(st) ? st.map((x) => (/risk|lot|\$|balance|equity|margin/i.test(x) ? x.split(" ")[0] + " skipped (size)" : x)) : []; }
  function publicFeed(j) {
    const A = j && j.autoTrade; if (!A) return null;
    const keep = (o, ks) => { const r = {}; ks.forEach((k) => { if (o[k] !== undefined) r[k] = o[k]; }); return r; };
    return { week: j.week, at: j.at, autoTrade: { account: "5ers", on: A.on, public: true, status: scrubStatus(A.status),
      positions: (A.positions || []).map((p) => keep(p, ["sym", "side", "open", "sl", "tp", "now", "since"])),
      closed: (A.closed || []).map((c) => keep(c, ["sym", "side", "open", "close", "sl", "tp", "why", "opened", "at"])) } };
  }
  async function fetchLiveFile(name) {
    if (OWNER) {
      try {
        const res = await fetch(`https://api.github.com/repos/${PRIV_REPO}/contents/data/${name}?ref=live`, { headers: ghHdr(true), cache: "no-store" });
        state.ownerErr = res.ok ? null : res.status === 401 ? "key rejected (expired or wrong)" : res.status === 404 ? "private repo or file not found (key needs read access to " + PRIV_REPO + ")" : "GitHub error " + res.status;
        if (res.ok) { state.ownerSrc = "private"; return await res.json(); }
      } catch (e) { state.ownerErr = "offline"; }
      state.ownerSrc = "public";
    }
    const api = [`https://api.github.com/repos/${PUB_REPO}/contents/data/${name}?ref=live`, { headers: { Accept: "application/vnd.github.raw+json" }, cache: "no-store" }];
    const raw = [`https://raw.githubusercontent.com/${PUB_REPO}/live/data/${name}?t=${Date.now()}`, { cache: "no-store" }];
    const order = Date.now() < (state.apiBlockedUntil || 0) ? [raw] : [api, raw];
    for (const [u, o] of order) {
      try { const res = await fetch(u, o); if (res.ok) return await res.json(); if (u === api[0] && (res.status === 403 || res.status === 429)) state.apiBlockedUntil = Date.now() + 30 * 60e3; } catch (e) { }
    }
    return null;
  }

  // 3-Dec (Aamir): Forex Factory refuses the EA, so take only the release ACTUALS from the MT5 (MQL5) calendar and run them through
  // the same Pulse model: tracked Forex Factory events from the plan, actual vs (revised) previous, polarity, Sunday counts + this week.
  // The EA (1.23) publishes every released MT5 value of the week as live.json "mt5cal"; names are matched here (fixes need no EA reload).
  let planCache = null, mapCache = null;
  async function planInfo() {
    if (planCache && Date.now() - planCache.t < 30 * 60e3) return planCache;
    const out = { t: Date.now(), T: [], F: {}, fs0: 2, week: "" };
    try {
      const r = await fetch("data/plan.csv?t=" + Date.now(), { cache: "no-store" }); if (!r.ok) return planCache || out;
      (await r.text()).split(/\r?\n/).forEach((ln) => { const f = ln.split(","); if (f[0] === "WEEK") out.week = f[1]; else if (f[0] === "T" && f.length >= 4) out.T.push({ ccy: f[1], pol: parseFloat(f[2]) || 1, name: f.slice(3).join(",").trim() }); else if ((f[0] === "F" || f[0] === "FR") && f.length >= 6) out.F[f[1]] = { L: parseFloat(f[2]), cp: parseFloat(f[4]), cm: parseFloat(f[5]) }; else if (f[0] === "FS") out.fs0 = parseFloat(f[1]) || 2; });
    } catch (e) { return planCache || out; }
    try { const r = await fetch("data/pulse/mt5_map.json?t=" + Date.now(), { cache: "no-store" }); if (r.ok) mapCache = (await r.json()).map || {}; } catch (e) { }
    planCache = out; return out;
  }
  const pnorm = (s) => { let r = String(s || "").toLowerCase(); const st = r.indexOf("*"); if (st >= 0) r = r.slice(0, st); r = r.replace(/\([^)]*\)/g, " ").replace(/[&/.\-,']/g, " ");
    r = (" " + r.replace(/\s+/g, " ") + " ").replace(/ non farm /g, " nonfarm ");
    for (let i = 0; i < 3; i++) r = r.replace(/ (prelim|preliminary|flash|final|advance|revised|estimate|hcob|s p global|cips|procure ch|caixin|au jibun bank|jibun bank|judo bank|boe|boj|nsa|s a|sa) /g, " ");
    return r.replace(/\s+/g, " ").trim(); };
  const ADJ = { germany: "german", france: "french", italy: "italian", spain: "spanish" };
  const KEYTOK = ["core", "m", "q", "y", "german", "french", "italian", "spanish", "services", "manufacturing", "construction", "composite"];
  // flash/prelim vs final releases share one MT5 name: tell them apart by the day of the month they come out
  const phaseOf = (name) => (/\b(flash|prelim|preliminary|advance)\b/i.test(name) ? "early" : /\b(final|revised)\b/i.test(name) ? "late" : "");
  function valPhase(v) {
    const n = String(v.name).toLowerCase(), dom = new Date(new Date(v.utc).getTime() + 5 * 3600e3).getUTCDate();
    if (/\bpmi\b/.test(n)) return dom <= 10 ? "late" : "early";
    if (/\b(cpi|hicp)\b/.test(n)) return dom <= 7 || dom >= 25 ? "early" : "late";
    if (/industrial production/.test(n)) return dom <= 3 || dom >= 25 ? "early" : "late";
    return "";
  }
  function matchTracked(T, v) {
    const key = (v.ccy + "|" + v.name + "|" + (v.country || "")).toLowerCase();
    if (mapCache && Object.prototype.hasOwnProperty.call(mapCache, key)) { const n = mapCache[key]; return n ? T.find((t) => t.ccy === v.ccy && t.name.toLowerCase() === n.toLowerCase()) || null : null; }
    const base = pnorm(v.name), adj = v.ccy === "EUR" ? ADJ[String(v.country || "").toLowerCase()] : "";
    const nm = adj ? adj + " " + base : base, tk = new Set(nm.split(" ")), vp = valPhase(v);
    let best = null, bs = 0;
    T.forEach((t) => {
      if (t.ccy !== v.ccy) return;
      const want = pnorm(t.name), wt = new Set(want.split(" "));
      if (KEYTOK.some((k) => wt.has(k) !== tk.has(k))) return;
      const tp = phaseOf(t.name); if (tp && vp && tp !== vp) return;
      const inter = [...wt].filter((x) => tk.has(x)).length, s = want === nm ? 1 : Math.min(inter / wt.size, inter / tk.size);
      if (s > bs) { bs = s; best = t; }
    });
    return bs >= 0.8 ? best : null;
  }
  async function pulseFromMt5(j) {
    const P = await planInfo(); if (!P.T.length || P.week !== j.week) return null;
    const wStart = new Date(j.week + "T00:00:00Z").getTime() - 5 * 3600e3, days = {}, evs = [], seen = new Set(), unmatched = [];
    CCYS.forEach((c) => (days[c] = [[0, 0], [0, 0], [0, 0], [0, 0], [0, 0]]));
    (j.mt5cal || []).forEach((v) => {
      if (seen.has(v.id)) return; seen.add(v.id);
      const t = new Date(v.utc).getTime(), d = Math.floor((t - wStart) / 864e5); if (d < 0 || d > 4 || !days[v.ccy]) return;
      const prev = isNum(v.rev) ? v.rev : v.prev; if (!isNum(v.actual) || !isNum(prev)) return;
      const tr = matchTracked(P.T, v); if (!tr) { unmatched.push(v.ccy + " " + v.name + (v.country ? " (" + v.country + ")" : "")); return; }
      const sign = Math.sign(v.actual - prev) * (tr.pol < 0 ? -1 : 1);
      if (sign > 0) days[v.ccy][d][0]++; else if (sign < 0) days[v.ccy][d][1]++;
      evs.push({ utc: v.utc, day: d, ccy: v.ccy, event: tr.name, actual: String(+v.actual.toFixed(2)), previous: String(+prev.toFixed(2)), prevFirst: isNum(v.rev) && isNum(v.prev) ? String(+v.prev.toFixed(2)) : "", sign, src: "MT5", mt5: v.name });
    });
    const old = j.pulse && Array.isArray(j.pulse.rows) ? j.pulse.rows : [];
    const st = (L, net) => (!isNum(L) || Math.abs(L) < P.fs0 ? "n/a" : net === 0 ? "FLAT" : Math.sign(net) === Math.sign(L) ? "CONFIRM" : "OPPOSE");
    const rows = CCYS.map((c) => {
      const F = P.F[c] || { cp: 0, cm: 0 }, dd = days[c], dp = dd.reduce((a, x) => a + x[0], 0), dm = dd.reduce((a, x) => a + x[1], 0);
      const plus = F.cp + dp, minus = F.cm + dm, last = F.cp + F.cm ? (100 * F.cp) / (F.cp + F.cm) : null, cur = plus + minus ? (100 * plus) / (plus + minus) : null, o = old.find((r) => r.ccy === c) || {};
      return { ccy: c, prevPlus: F.cp, prevMinus: F.cm, days: dd, plus, minus, lastPct: last, curPct: cur, gain: last && cur != null ? (cur / last - 1) * 100 : null, condStatePrev: st(F.L, F.cp - F.cm), condState: st(F.L, plus - minus), fundPlan: o.fundPlan, fund: o.fund };
    });
    return { at: j.at, rows, events: evs, src: "MT5 calendar (dashboard)", unmatched };
  }
  async function loadLive() {
    let j = null;
    try {
      // MT5 monitor commits live.json to the 'live' branch; the contents API is not CDN-cached.
      j = await fetchLiveFile("live.json");
      if (!j) throw new Error("none");
      if (!OWNER && j.autoTrade) j.autoTrade = { status: scrubStatus(j.autoTrade.status) };   // public view never keeps account fields
      LS.set("fx_live", j);
      state.liveErr = null;
    } catch (e) { state.liveErr = navigator.onLine ? "no live file yet" : "offline"; j = LS.get("fx_live", null); }
    const prevAlerts = new Set(LS.get("fx_seen", []));
    // 3-Dec: Forex Factory refuses the EA (403), so after an EA reload its Pulse comes back empty. Use the last good Pulse
    // (data/pulse_last.json, same week) until the EA has a fresh one, and keep any fresh one as the new fallback.
    if (j && j.week && Array.isArray(j.mt5cal) && j.mt5cal.length && !(j.pulse && (j.pulse.events || []).some((e) => !e.src))) {
      try { const p = await pulseFromMt5(j); if (p) j.pulse = p; } catch (e) { }
    }
    if (j && j.week) {
      const good = (p) => p && Array.isArray(p.rows) && p.rows.some((r) => r.condState);
      if (good(j.pulse)) LS.set("fx_pulse_good", Object.assign({}, j.pulse, { week: j.week }));
      else {
        let fb = LS.get("fx_pulse_good", null);
        if (!fb || fb.week !== j.week) { try { const r = await fetch("data/pulse_last.json?t=" + Date.now(), { cache: "no-store" }); if (r.ok) fb = await r.json(); } catch (e) { } }
        if (good(fb) && fb.week === j.week) j.pulse = Object.assign({}, fb, { stale: true });
      }
    }
    state.live = j && j.week ? alignLive(j) : null;
    // 1.15: second account (5ers FOLLOWER) publishes its own auto-trades to live_5ers.json
    { let j5 = await fetchLiveFile("live_5ers.json"); if (j5 && !OWNER) j5 = publicFeed(j5); if (j5) { state.live5 = j5; LS.set("fx_live5", j5); } else state.live5 = state.live5 || LS.get("fx_live5", null); }
    // 9-Dec (AdSense prep): permanent public record of every closed 5ers trade (written by tools/publish_public.py)
    try { const r = await fetch(`https://raw.githubusercontent.com/${PUB_REPO}/live/data/ledger_5ers.json?t=${Date.now()}`, { cache: "no-store" }); if (r.ok) { state.ledger = await r.json(); LS.set("fx_ledger5", state.ledger); } } catch (e) { }
    if (!state.ledger) state.ledger = LS.get("fx_ledger5", null);
    // 10-Dec (Aamir): key-news banner price reaction (tools/news_impact.py via the public-live job)
    try { const r = await fetch(`https://raw.githubusercontent.com/${PUB_REPO}/live/data/news_impact.json?t=${Date.now()}`, { cache: "no-store" }); if (r.ok) { state.nImpact = await r.json(); LS.set("fx_nimpact", state.nImpact); } } catch (e) { }
    // 17-Dec (Aamir): paper tracker of mid-week adds / swaps (tools/paper_adds.py via the public-live job)
    if (OWNER) try { const r = await fetch(`https://raw.githubusercontent.com/${PUB_REPO}/live/data/paper_adds.json?t=${Date.now()}`, { cache: "no-store" }); if (r.ok) { state.paper = await r.json(); LS.set("fx_paper", state.paper); } } catch (e) { }
    // 21-Dec (Aamir): paper tracker of the live risk-mood overlay (tools/paper_risk.py via the public-live job)
    if (OWNER) try { const r = await fetch(`https://raw.githubusercontent.com/${PUB_REPO}/live/data/paper_risk.json?t=${Date.now()}`, { cache: "no-store" }); if (r.ok) { state.paperRisk = await r.json(); LS.set("fx_paper_risk", state.paperRisk); } } catch (e) { }
    // 31-Dec (Aamir): paper tracker of the weekly reversal model (tools/paper_reversal.py via the public-live job), owner tab
    if (OWNER) try { const r = await fetch(`https://raw.githubusercontent.com/${PUB_REPO}/live/data/paper_reversal.json?t=${Date.now()}`, { cache: "no-store" }); if (r.ok) { state.paperRev = await r.json(); LS.set("fx_paper_rev", state.paperRev); } } catch (e) { }
    if (!state.nImpact) state.nImpact = LS.get("fx_nimpact", null);
    // 23-Dec (Aamir): Elliott Wave 3 EA (OneRoyal + 5ers) publishes live_ew_oneroyal.json / live_ew_5ers.json (owner view); 30-Dec FTMO copy live_ew_ftmo.json
    if (OWNER) { const ew = []; for (const [f, k] of [["live_ew_oneroyal.json", "fx_liveEW1"], ["live_ew_5ers.json", "fx_liveEW5"], ["live_ew_ftmo.json", "fx_liveEWF"]]) { const j = await fetchLiveFile(f); if (j && j.autoTrade) { LS.set(k, j); ew.push(j); } else { const o = LS.get(k, null); if (o) ew.push(o); } } state.liveEW = ew; } else state.liveEW = [];
    // 27-Dec (Aamir): mentor trade calls EA (PairPulse TradeCalls 1.01) publishes live_tc_oneroyal.json / live_tc_5ers.json (owner view, temporary)
    if (OWNER) { const tc = []; for (const [f, k] of [["live_tc_oneroyal.json", "fx_liveTC1"], ["live_tc_5ers.json", "fx_liveTC5"]]) { const j = await fetchLiveFile(f); if (j && Array.isArray(j.calls)) { LS.set(k, j); tc.push(j); } else { const o = LS.get(k, null); if (o) tc.push(o); } } state.liveTC = tc; } else state.liveTC = [];
    if (OWNER && SHOW_FTMO) { const jF = await fetchLiveFile("live_ftmo.json"); if (jF) { state.liveF = jF; LS.set("fx_liveF", jF); } else state.liveF = state.liveF || LS.get("fx_liveF", null); } else state.liveF = null;
    const w = WEEKS.find((x) => x.id === currentWeekId());
    if (w) {
      const fresh = alertsFor(w).filter((a) => a.lvl !== "ok").filter((a) => !prevAlerts.has(a.text));
      if (fresh.length && "Notification" in window && Notification.permission === "granted") {
        const reg = navigator.serviceWorker && (await navigator.serviceWorker.getRegistration());
        fresh.slice(0, 3).forEach((a) => { const o = { body: a.text, tag: a.pair || a.text, icon: "icons/pp-192.png" }; if (reg) reg.showNotification("PairPulse alert", o); else new Notification("PairPulse alert", o); });
      }
      LS.set("fx_seen", Array.from(new Set([...prevAlerts, ...fresh.map((a) => a.text)])).slice(-200));
    }
    render();
    const tv = $("#drawer.on [data-tcview]"); if (tv) openTradeChart(tv.dataset.tcview);   // keep an open trade chart live
    else openMapLink();
  }

  /* 10-Dec (Aamir): Discord trade-call / result cards link to the "PairPulse Trade Map" of that 5ers trade:
     #map/<PAIR>/<open time yyyymmddHHMM UTC> opens the trade's H1 chart with its Fundamental and Technical points.
     Tried after each live load until the trade is found; if it never is (too old), the Overview with the live trades stays. */
  let mapLink = /^#map\/([A-Za-z]{6})\/(\d{12})$/.exec(location.hash);
  function openMapLink() {
    if (!mapLink) return;
    const pair = mapLink[1].toUpperCase(), ts = mapLink[2], stamp = (t) => String(t || "").replace(/\D/g, "").slice(0, 12);
    const hits = allTrades().filter((T) => T.pair.toUpperCase() === pair && stamp(T.t0) === ts);
    const T = hits.find((x) => /5ers/i.test(x.acct) && x.open) || hits.find((x) => /5ers/i.test(x.acct)) || hits[0];
    if (!T) { if (state.live5) mapLink = null; return; }
    mapLink = null;
    openTradeChart(tcKey(T));
  }
  if (mapLink) state.tab = "overview";
  window.addEventListener("hashchange", () => { const m = /^#map\/([A-Za-z]{6})\/(\d{12})$/.exec(location.hash); if (m) { mapLink = m; openMapLink(); } });

  // Auto-trade pair status: remember expanded / collapsed per account
  document.addEventListener("toggle", (e) => { const d = e.target; if (d && d.classList && d.classList.contains("at-st")) LS.set(d.dataset.k, d.open); }, true);
  if ("serviceWorker" in navigator && location.protocol.startsWith("http")) navigator.serviceWorker.register("sw.js").catch(() => { });
  // a new version took over (sw.js skipWaiting + claim): reload once so the new app.js/styles.css are used straight away
  if ("serviceWorker" in navigator && navigator.serviceWorker.controller) { let reloaded = false; navigator.serviceWorker.addEventListener("controllerchange", () => { if (!reloaded) { reloaded = true; location.reload(); } }); }
  window.addEventListener("online", () => { loadLive(); loadRates(); render(); });
  window.addEventListener("offline", render);
  render();
  loadLive();
  loadRates();
  // 21-Dec (Aamir): while any trade is open, check the live feed every minute (the EAs then upload every minute too); else every 5 min
  const anyOpen = () => [state.live, state.live5, state.liveF].concat(state.liveEW || []).some((F) => F && F.autoTrade && (F.autoTrade.positions || []).length);
  (function livePoll() { setTimeout(async () => { if (!document.hidden || !anyOpen()) { try { await loadLive(); } catch (e) { } } livePoll(); }, (anyOpen() ? 60 : 300) * 1000); })();
  document.addEventListener("visibilitychange", () => { if (!document.hidden && anyOpen()) loadLive(); });
  setInterval(() => loadRates(), 60 * 60 * 1000);
})();
