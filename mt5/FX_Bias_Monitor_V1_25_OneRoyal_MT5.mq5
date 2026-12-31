//+------------------------------------------------------------------+
//| FX_Bias_Monitor_V1_25_OneRoyal_MT5.mq5                          |
//| File name V1_25 = EA version 1.30 (Aamir 8-Dec: new name to reattach).|
//| V1.40 (31-Dec, Aamir): CURRENCY CAP - no new entry when either   |
//| currency is already in MaxPerCurrency (2) open trades on the     |
//| account (all EAs + manual, either direction, 28 FX pairs only).  |
//| Plus a NO STOP LOSS alert when one of its trades has no SL after |
//| the rollover window and no saved key (nothing is changed).       |
//| V1.34 (21-Dec, Aamir): GOLDEN TRADE = mentor GBPUSD video rules|
//| (replaces the 1.33 with-trend version). Any Daily HL / LH marked |
//| in the D1 lookback, old trends too, swept for the FIRST time     |
//| (a level wicked before is dead). Within 24 H1 bars an H1 candle  |
//| closes back beyond it as a strong engulfing (closes beyond the   |
//| previous candle's body, body >= 1 x H1 ATR14). Only AGAINST the  |
//| 2-broken D1 trend, in the Sunday bias direction. SL sweep extreme|
//| + 2 pips (min 8), TP 2R, LOW (half) band, comment GT. Backtest   |
//| 8y: +0.10R/trade (348). Inputs GoldenTP_R, GoldenBodyATR,        |
//| GoldenWindowBars. Needs DowFibEngine_v14.mqh with HistCount().   |
//| V1.33 (20-Dec, Aamir): GOLDEN TRADE (mentor 9-Dec session) at   |
//| the LOW (half) band. One of the latest two Dow HL / LH (D1, or  |
//| H1 when the H1 trend = bias) is swept by a wick and an H1 candle|
//| closes back on the trend side: enter next H1 open with the bias.|
//| Needs 2-broken D1 = bias. SL beyond the sweep extreme + 2 pips  |
//| (min 8), TP 1R. Comment code GT. Input UseGoldenTrade.          |
//| Backtest 20-Dec shortlists 19 Oct-19 Dec: 31 trades -0.03R.     |
//| V1.32 (18-Dec, Aamir): FLIP + COUNTER-TREND at "1 broken".     |
//| Flip and counter-trend entries read a second D1/H1 engine whose |
//| trend changes after ONE broken HL / LH (same sustain, or the 2nd |
//| breaks); Fib-break / engulf keep the indicator's 2-broken trend. |
//| Flip: 1-broken D1 = bias, 1-broken H1 turns to bias. Counter:    |
//| 2-broken D1 against AND 1-broken D1 against; H1 check / leg from |
//| the 1-broken H1. Backtest 8y: flip -0.14 -> -0.06R/trade, mix    |
//| -0.126 -> -0.106R; shortlists 19 Oct-14 Dec 0R -> +5.5R (22 tr). |
//| Input FlipCtBroken (1 = new, 2 = as 1.31). Needs the updated     |
//| DowFibEngine_v14.mqh (SetBroken).                                |
//| V1.30 (16-Dec, Aamir): RATE-DAY CARRY. plan.csv K,<ccy>,<pts> |
//| rows (+-15 pts = 0.15 x +-1) are added to each currency strength.|
//| Carry = sign of the currency's move over the 25h after its own |
//| rate decision when that move is >= 0.5%, held 4 weeks.         |
//| Backtest 16-Dec: picks 50% -> 55% right. Old plans: no K rows.  |
//| V1.29 (16-Dec, Aamir): COUNTER-TREND entry at the LOW (half) band.|
//| When the D1 trend is AGAINST the bias the pair is no longer     |
//| skipped: the Fib-break trigger (38.2-61.8 zone, SL beyond the   |
//| Fib level past the deepest point, TP 1R) runs on the newest H1  |
//| swing in the bias direction (BUY: lowest H1 low since the H1    |
//| swing high, up to the highest high after it; SELL mirrored),    |
//| or on the normal H1 bias leg when H1 already agrees. Backtest   |
//| 16-Dec: newest-swing part -0.17R/trade, so CounterNewestSwing = |
//| false (counter trades only after H1 turns to the bias). Risk =  |
//| RiskLowPct, comment code CT, no flip/engulf. Input UseCounterTrend.|
//| V1.27 (7-Dec, Aamir): ROLLOVER-WICK FILTER. The first H1 bar     |
//| after server midnight (rollover / week open) counts only from   |
//| the previous close to its close for HL/LH, Fib legs, Fib-break  |
//| depth and the flip swing SL (spread spikes made fake swings:    |
//| CADCHF 4-Dec HL 0.59579, AUDNZD 7-Dec low). Input IgnoreRollWicks.|
//| Needs the updated DowFibEngine_v14.mqh. Backtest 2y: flip +0.024 |
//| -> +0.049R, Fib-break -0.091 -> -0.089R, 3% fewer swings.        |
//| V1.26 (7-Dec, Aamir): rollover SL lift. Broker SL taken off open |
//| trades 2h before the daily close (Mon-Thu) until DayOpenCoolMin  |
//| after the open, then put back (closed at market if price is past |
//| it). Skips RollSLSkipPairs. Inputs RollSLOff/BeforeMin/SkipPairs.|
//| V1.25 (6-Dec, Aamir): sized High-only News, same as dashboard:  |
//|   plan W row 8th field 1 + "NZ,<usual miss>" after each N row.   |
//|   Released High row = (actual-forecast) x pol / usual miss, cap  |
//|   +-3, x tier weight (2 = jobs/CPI/PCE/rates); Med/Low weight 0. |
//|   News factor capped +-1. Pulse, Macro, trading rules unchanged. |
//| V1.24b (4-Dec, Aamir): NO-HEDGE GUARD. Before every entry (own  |
//|   trigger, trend mode, FOLLOWER copy) the EA checks ALL open     |
//|   positions and pending orders on that symbol (any magic,        |
//|   manual too, other EAs) and skips the entry if one points the   |
//|   other way (5ers: hedging = hard breach). Always on, no input.  |
//|   Week counters FXBT_ now per magic; MaxTradesPerPairWeek def 3.|
//| V1.24 (4-Dec): Forex Factory read again (plain User-Agent; the    |
//|   Chrome UA was Cloudflare-blocked), actuals within ~2 min of     |
//|   release incl. events the MT5 calendar never fills (N/D).        |
//| V1.23 (3-Dec): publishes the week's released MT5 calendar values   |
//|   (mt5cal) so the dashboard can rebuild the Pulse without FF.    |
//| V1.22 (3-Dec): Pulse falls back to the MT5 calendar (actual vs   |
//|   revised previous) when Forex Factory refuses (HTTP 403).       |
//| V1.21 (Aamir 3-Dec): publishes closed auto-trades (last 35 days) |
//|   for the dashboard result history. Trading logic unchanged.     |
//| V1.19: FLIP stop = lowest low (BUY) / highest high (SELL) of the  |
//|   flip candle + previous 10 H1 candles, -/+ 0.1 ATR (Aamir 2-Dec; |
//|   backtest: 53 vs 84 pips median, +0.037R vs +0.015R).            |
//| V1.18: H1 FLIP trigger (Aamir 2-Dec, after the missed USDJPY):  |
//|   H1 Dow trend flips to the bias direction (H1 close beyond its  |
//|   trend-fails 'neckline') with D1 aligned and the H1 Alligator   |
//|   open the same way (lips>teeth>jaw) = trigger, next H1 open.    |
//|   SL beyond the new H1 trend-fails level (+ATR buffer), TP 1R,   |
//|   fixed FlipRiskPct. Fib-break trigger unchanged.                 |
//| V1.17: FIB-BREAK trigger (Aamir 2-Dec) REPLACES engulfing:      |
//|   pullback into the H1 38.2-61.8% zone, then an H1 BODY close    |
//|   back beyond the next Fib level toward the trend = trigger;     |
//|   enter at the next H1 open, SL beyond the Fib level just past   |
//|   the deepest point (+ATR buffer), TP 1R. Deeper than 61.8 = no.  |
//| V1.17: Pulse = mentor's sheet. Each tracked release: actual vs  |
//|   REVISED previous (Forex Factory 'revision' when given), and    |
//|   the total is always Sunday +/- plus every release this week    |
//|   (no month-turn reset). Positive share = total + / total.       |
//| V1.16: AccountRole SOLO (5ers) = runs the same model and the same |
//|   auto-trade rules on its OWN prices; no copying, no signals or   |
//|   alerts (only its own TRADE OPENED push); -> live_5ers.json.     |
//| V1.15: two accounts. AccountRole MASTER (OneRoyal) = everything  |
//|   below; FOLLOWER (5ers) = only copies the MASTER's auto-trades   |
//|   (same pair/side/band/SL/TP, own risk %), no signals or alerts,  |
//|   publishes its open trades to live_5ers.json for the dashboard.  |
//| Live monitor for the weekly Sarmaaya bias model.                 |
//| V1.14: optional AUTO-TRADE (input AutoTradeOn, default OFF):     |
//|   shortlisted pair, live bias = plan, D1 Dow trend = bias, strong |
//|   engulfing on a closed H1 bar inside the H1 38.2-61.8% zone =    |
//|   market entry. FULL band (D1 23.6-61.8%) RiskFullPct, else       |
//|   RiskLowPct. SL beyond the H1 Dow Fib swing, TP 1R net.          |
//|   One trade per pair, magic TradeMagic. Needs Algo Trading ON.    |
//|  - downloads this week's plan (data/plan.csv) from GitHub        |
//|  - reads news actuals from the MT5 economic calendar             |
//|  - re-scores News -> currency strength -> 28 pair scores         |
//|  - V1.04: Investogenie Pulse - counts tracked Forex Factory       |
//|    releases (actual vs previous) into Conditional +/- and        |
//|    re-scores the Fundamental layer live                          |
//|  - V1.05: setup scanner - every H1 close, all 28 pairs with a     |
//|    live |score| >= ScanMinScore run the Dow Fib gate (D1 + H1,   |
//|    DowFibEngine_v14.mqh = Aamir's TradingView indicator v14) and  |
//|    push NEW SETUP alerts. Needs DowFibEngine_v14.mqh next to it. |
//|  - V1.07: shortlist always gated live; push only if |score|>=50|
//|  - V1.08: Saturday export of last 21 D1 bars to FXDaily\recent    |
//|  - V1.08: defaults ConvictionLine/ScanMinScore 25 (26-Nov rescale)|
//|  - V1.08: plan "FR" rows = Fund is raw Investogenie rank; Pulse  |
//|    still counts Conditional but no longer rewrites Fund         |
//|  - V1.10: live.json news rows carry the forecast each release was |
//|    scored against ("forecast") and where it came from ("src")    |
//|  - V1.11: score = MT5 actual vs Forex Factory forecast (plan);  |
//|    MT5 calendar forecast only when the plan has none           |
//|  - V1.12: setups carry D1/H1 Fib prices (0/23.6/38.2/50/61.8/100) |
//|  - V1.13: Fib leg in the bias direction + recent D1/H1 bars per  |
//|    setup (dashboard chart). Works with the stock DowFibEngine_v14 |
//|  - push alerts (MetaTrader app) when a shortlisted pair's bias   |
//|    flips / score weakens, or price breaks the invalidation level |
//|  - writes live.json (MQL5\Files common) and optionally commits   |
//|    it to the 'live' branch so the dashboard app shows it.        |
//| Setup: Tools > Options > Expert Advisors > Allow WebRequest for: |
//|   https://raw.githubusercontent.com                              |
//|   https://api.github.com                                         |
//|   https://www.forexfactory.com   (actuals fallback, V1.02)        |
//| Tools > Options > Notifications: enable + your MetaQuotes ID.    |
//| V1.38 (27-Dec, Aamir): (1) Investogenie counts in Fund only when |
//| Latest or Conditional confirms its direction (plan row FI = its  |
//| share, 0.35); a live Pulse that turns Conditional to confirm (or |
//| away) adds / removes that part mid-week. (2) FULL band only when  |
//| the pair is STRONG BUY vs STRONG SELL in the trade direction      |
//| (|Investogenie chg| >= 10 and Latest + live Conditional confirm, |
//| both currencies); every other entry = LOW (half) band. Input      |
//| UseStrongBand (false = old D1-zone band rule).                   |
//| V1.37 (24-Dec, Aamir): no entry AGAINST the live fundamental    |
//| bias. A BUY is blocked only when the base currency is a sell and |
//| the quote currency a buy (SELL the other way round), e.g. GBPNZD |
//| SELL with GBP buy / NZD sell. Buy/buy, sell/sell and pairs with a|
//| neutral currency still trade on the live score. Currency bias = |
//| live Fund score (moves with the Conditional Pulse), neutral when |
//| |Fund| < FundNeutralPts. Plan row FC = Conditional share of Fund |
//| (0.40 from the 28 Dec plan; 0.25 when missing). Input           |
//| BlockOppositeFund. Covers plan pairs, live adds/swaps, golden.   |
//| Attach to ONE chart (any symbol, any timeframe).                 |
//+------------------------------------------------------------------+
#property copyright "FX28 weekly model"
#property version   "1.40"
#include "DowFibEngine_v14.mqh"
#include <Trade\Trade.mqh>
#property strict

input string PlanURL        = "https://raw.githubusercontent.com/aamirrehansh/fx-bias-dashboard/main/data/plan.csv";
input int    CheckSeconds   = 60;      // news / price check interval
input int    PlanRefreshMin = 60;      // re-download plan every N minutes
input string SymbolSuffix   = "";      // broker suffix, e.g. ".r" (blank = auto-detect)
input bool   PushAlerts     = true;    // SendNotification to the MetaTrader mobile app
input bool   PopupAlerts    = true;    // terminal Alert() popup
input bool   TradeAlertsOnly = true;   // 1.34 (Aamir 21-Dec): phone push + popup ONLY for trade opened / closed (everything else -> log + dashboard)
input bool   PushKeyOnly    = true;    // 1.06: phone push + popup only for NEW SETUP and BIAS FLIPPED (all else -> log + app)
input double ScoreAlertDrop = 15.0;    // alert if |score| weakens by this much vs plan
input double ConvictionLine = 25.0;    // alert if |score| falls below this (from above)
input bool   AlertWatchPairs= true;    // include WATCH / RESERVE pairs in alerts
input string GitHubToken    = "";      // fine-grained token: Contents read/write on fx-bias-private (blank = no upload)
input string GitHubRepo     = "aamirrehansh/fx-bias-private";   // 6-Dec: account data goes to the PRIVATE repo
input string GitHubBranch   = "live";
input int    PublishMinutes = 10;      // upload live.json at most every N minutes (and on any alert)
input int    OpenTradePublishSec = 60; // 1.35 (Aamir 21-Dec): while one of this EA's trades is open, upload every N seconds (0 = off)
input bool   UseForexFactory= true;    // read actuals from forexfactory.com when the MT5 calendar has none
input int    FFPollSeconds  = 90;      // FF poll interval while a released event is still missing
input bool   UsePulse       = true;    // V1.04: live Conditional (Investogenie Pulse) from Forex Factory
input int    PulsePollSec   = 180;     // Pulse: FF poll interval (seconds)
input bool   PulsePush      = true;    // push when a currency's Conditional state / fundamental score changes
input bool   PulseToFund    = true;    // 1.31: live Pulse (Conditional net/total) moves 25% of Fund during the week
input bool   ScanSetups     = true;    // V1.05: scan all 28 pairs for new setups at every H1 close
input double ScanMinScore   = 25.0;    // scanner: min |live pair score|
input bool   SetupPush      = true;    // scanner: push NEW SETUP alerts
input double D1FibMin       = 23.6;    // Dow Fib D1: min retracement for HL / LH (%)
input int    D1Swing        = 5;       // Dow Fib D1: swing confirmation bars
input int    D1Days         = 730;     // Dow Fib D1: lookback days
input double H1FibMin       = 38.2;    // Dow Fib H1: min retracement for HL / LH (%)
input int    H1Swing        = 5;       // Dow Fib H1: swing confirmation bars
input int    H1Days         = 120;     // Dow Fib H1: lookback days
input int    DFBreakBars    = 2;       // Dow Fib: closes beyond HL / LH to end trend
input double DFBreakBuf     = 0.5;     // Dow Fib: break buffer x ATR
input string CheckAsOfUTC   = "2026.11.21 19:50";   // one-off check vs Sunday TradingView read (blank = off)
input bool   WeeklyD1Export = true;    // 1.08: every Saturday export the last D1ExportDays daily bars (28 pairs + XAUUSD + USTEC) to Common\Files\FXDaily\recent
input int    D1ExportDays   = 21;      // calendar days per weekly export (only new days are appended to the 10y history)
input int    ChartD1Bars    = 90;      // 1.13: D1 bars sent per setup for the dashboard chart
input int    ChartH1Bars    = 150;     // 1.13: H1 bars sent per setup for the dashboard chart
input double MaxH1PullbackPct = 61.8;  // H1 entry zone top (deeper = late)
input double MinH1PullbackPct = 38.2;  // 1.14 (Aamir 30-Nov): H1 entry zone bottom (was 50)
input group "=== 1.14 AUTO-TRADE (OneRoyal trial) ==="
input bool   AutoTradeOn    = false;   // 1.14: open trades automatically (also needs Algo Trading ON)
input double RiskFullPct    = 2.0;     // FULL band risk % of balance (D1 retracement in its 23.6-61.8 zone)
input double RiskLowPct     = 1.0;     // LOW band risk % of balance (D1 retracement outside that zone)
input bool   TradeWatchPairs= true;    // trade WATCH/RESERVE shortlist pairs too (false = TRADE tier only)
input bool   UseLiveAdds    = true;    // 1.31 (Aamir 17-Dec): a pair off the Sunday shortlist whose live score reaches ScanMinScore is traded in the live direction, half band
input bool   BlockOppositeFund = true;  // 1.37 (Aamir 24-Dec): no BUY of a sell-bias ccy against a buy-bias ccy (or SELL the other way), from the live Fund score
input bool   UseStrongBand  = true;    // 1.38 (Aamir 27-Dec): FULL band only for STRONG BUY vs STRONG SELL pairs (trade direction), all others LOW
input double FundNeutralPts = 5.0;     // 1.37: live Fund score within +/- this (points, x100) = NEUTRAL currency (never blocks)
input bool   UseLiveSwaps   = true;    // 1.31 (Aamir 17-Dec): a shortlisted pair whose live score reaches ScanMinScore AGAINST its Sunday bias is traded in the new direction, half band
input long   TradeMagic     = 20261114;// magic number of the monitor's trades
input double H1ZoneMin      = 38.2;    // trigger zone on the H1 bias leg (%)
input double H1ZoneMax      = 61.8;
input double D1ZoneMin      = 23.6;    // D1 zone for the FULL band (%)
input double D1ZoneMax      = 61.8;
input int    TriggerMaxAgeBars = 3;    // take a strong engulfing trigger up to N closed H1 bars old (covers cooling / news waits)
input bool   UseEngulfTrigger  = false;  // 1.17: OFF (Aamir 2-Dec: Fib-break replaces engulfing); true = engulfing can also open trades
input bool   UseFibBreakTrigger= true;   // 1.17 (Aamir 2-Dec): H1 body close back beyond the next Fib level opens trades
input bool   FibBreakShallow   = true;   // 1.36 (Aamir 22-Dec, mentor 9-Dec video): touched 38.2 -> close beyond 23.6, SL 38.2; touched 50 -> close beyond 38.2, SL 50; touched 61.8 -> close beyond 50, SL 61.8
input double FibBreakLatePct   = 78.6;   // 1.36: with FibBreakShallow, a pullback that touches this level = late, no trade (mentor: 78.6 only with fundamentals)
input bool   UseFlipTrigger    = true;   // 1.18 (Aamir 2-Dec): H1 trend flip to the bias direction (close beyond H1 trend-fails) opens trades
input bool   FlipNeedAlligator = true;   // 1.18: flip only when the H1 Alligator (13/8/5 SMMA median, shift 8/5/3) is open in the bias direction
input double FlipRiskPct       = 1.0;    // 1.18: fixed risk % for FLIP trades (OneRoyal trial 1%)
input bool   UseCounterTrend   = true;   // 1.29 (Aamir 16-Dec): D1 trend against the bias -> Fib-break on the newest H1 bias-direction swing at RiskLowPct (half band)
input bool   CounterNewestSwing= false;  // 1.29: also trade the newest bias-direction H1 swing while H1 is still AGAINST the bias (backtest 16-Dec: -0.17R/trade, off)
input int    FlipCtBroken      = 1;      // 1.32 (Aamir 18-Dec): flip + counter-trend use a trend that changes after this many broken HL / LH (1 = new, 2 = as before)
input bool   UseD1FibBreak     = true;   // 1.39 (Aamir 27-Dec): Daily Fib-break - D1 pullback touches a level, then a D1 CLOSE back beyond the next level = entry, whatever the H1 Fib says (61.8 touch -> close beyond 50, SL beyond 61.8)
input double D1FBZoneMin       = 50.0;   // 1.39: Daily pullback must reach this level first (50 touch -> close beyond 38.2; 61.8 touch -> close beyond 50); 78.6 touch = late
input int    D1FBMaxAgeH1      = 12;     // 1.39: take a Daily trigger up to N H1 bars after that D1 close (day-open cooling / news waits)
input bool   UseGoldenTrade    = true;   // 1.34 (Aamir 21-Dec): mentor golden trade - FIRST sweep of a Daily HL / LH + strong engulfing H1 close back, AGAINST the D1 trend, with the bias, LOW (half) band
input double GoldenTP_R        = 2.0;    // 1.34: golden trade TP in R (backtest: 2R counter-trend +0.10R/trade)
input double GoldenBodyATR     = 1.0;    // 1.34: engulfing close-back candle body >= this x H1 ATR(14)
input int    GoldenWindowBars  = 24;     // 1.34: the close back must come within this many H1 bars of the first sweep
input double GoldenSLBufPips   = 2.0;    // 1.33: golden trade SL beyond the sweep extreme by this many pips
input double GoldenMinSLPips   = 8.0;    // 1.33: golden trade minimum SL distance in pips
input double CounterMinATR     = 1.0;    // 1.29: that H1 swing must be at least this x H1 ATR(14) tall
input int    FlipSwingBars     = 10;     // 1.19: FLIP SL beyond the extreme of the flip candle + this many previous H1 candles (0 = new H1 trend-fails level)
input double SLBufferATR    = 0.10;    // SL beyond the H1 leg's 100% swing by this x H1 ATR(14)
input double TP_R           = 1.0;     // TP in R, net of commission (Aamir 1-Dec: start with 1R)
input double CommissionPerLot = 7.0;   // round-turn commission per lot in account currency (counted in risk and TP)
input int    MaxTradesPerPairWeek = 3; // entries per pair per plan week (1.24b: 3, next one only after the previous closed)
input int    MaxOpenTrades  = 4;       // open trades by this EA at once
input int    MaxPerCurrency = 2;       // Ccy cap (Aamir 31-Dec): max open trades holding one currency, whole account (all EAs + manual, either direction). 0 = off
input int    WeekOpenCoolMin= 180;     // no new entry in the first N minutes after week open
input int    DayOpenCoolMin = 120;     // no new entry in the first N minutes after each day open (server)
input int    NewsBlockMin   = 30;      // no new entry within N minutes of High news for either currency (0 = off). No pre-news exit.
input double MaxSpreadPctSL = 15.0;    // skip while spread > this % of the SL distance (0 = off)
input int    FridayCutoffUTC= 16;      // no new entries on Friday from this UTC hour
input int    SlippagePoints = 20;
input group "=== 1.26 rollover SL lift (Aamir 7-Dec) ==="
input bool   RollSLOff      = true;    // 1.26: take the broker SL off open trades around the daily close (spread spike) and put it back after the day-open cooling
input int    RollSLBeforeMin= 120;     // 1.26: SL comes off this many minutes before the daily close (server midnight), Mon-Thu. Back on DayOpenCoolMin after the open (Mon-Fri)
input string RollSLSkipPairs= "EURUSD,USDJPY,GBPUSD";   // 1.26: tight-spread pairs that keep their SL through the rollover
input bool   IgnoreRollWicks= true;    // 1.27: ignore the spread-spike wicks of the first H1 bar after server midnight when finding HL/LH and Fib legs (TradingView-like structure)
input int    TradeRetryMin  = 5;       // re-check minutes while a trigger waits on cooling / news / spread
input group "=== 1.15 two accounts (OneRoyal = MASTER, 5ers = FOLLOWER) ==="
input string AccountRole    = "MASTER";   // MASTER: model, signals, alerts, auto-trade. SOLO: same model + auto-trade on THIS account's prices, no signals/alerts (only its own trade pushes). FOLLOWER: copies the MASTER's trades
input string AccountLabel   = "OneRoyal"; // shown on the dashboard
input string LiveFileName   = "live.json";// file on the 'live' branch (FOLLOWER: live_5ers.json)
input int    CopyMaxAgeMin  = 20;         // FOLLOWER: copy a MASTER trade only within N minutes of it opening
input double CopyMaxSlipR   = 0.25;       // FOLLOWER: skip if price moved more than this x R from the MASTER entry

//--- model data
string   CCY[8] = {"USD","EUR","GBP","JPY","CHF","CAD","AUD","NZD"};
double   cFund[8], cCot[8], cSeas[8], cNewsPlan[8], cMacro[8], cStrPlan[8];
double   cCarry[8];                // 1.30: rate-day carry points per currency (plan K rows), added to strength
double   cNews[8], cStr[8];
double   wFund=0.4, wCot=0.2, wSeas=0.1, wNews=0.15, wMacro=0.15, newsMinW=2.0;
string   gWeekId="", gWeekEnd="", gWeekLabel="";
string   gPlanText="";

//--- V1.04 Pulse / Fundamental
double   gFS[19];                  // Settings B11..B14, B15..B18, B21..B26, B27..B31
bool     gHasF=false;
bool     gFundRaw=false;   // 1.08: Fund from plan C rows (raw Investogenie rank), Pulse is display only
double   fInv[8], fLat[8], fCP[8], fCM[8];   // Investogenie change, Latest net, Sunday Cond+/-
double   cFundPlan[8];
double   gInvShare=0;          // 1.38: Investogenie share of Fund (plan row FI; 0 = rule off)
double   gCondShare=0.25;      // 1.37: Conditional share of Fund (plan row FC; 0.40 from the 28 Dec plan)
string   gBaseMonth="";
string   tCcy[], tName[]; double tPol[];
int      pDay[8][5][2];            // Pulse counts per currency / weekday / (+,-)
int      pNew[8][2];               // releases after the month turned
int      pPlus[8], pMinus[8];
string   pState[8], pStatePrev[8];
string   gPulseEv[];               // JSON event objects
datetime gLastPulse=0, gPulseAt=0, gFFAt=0;
string   gFFPage="";

//--- V1.05 scanner
struct SetupRow
{
   string pair, sym, want, status, d1Trend, h1Trend;
   double score, d1Fail, d1Pct, d1Ext, h1Fail, h1Pct, band, close;
   double d1F[6], h1F[6];   // 1.12: Fib prices at 0 / 23.6 / 38.2 / 50 / 61.8 / 100 % of the leg the gate measures (HH/LL -> last HL/LH)
   double d1Pend, h1Pend;   // 1.12: pending HL / LH price (its depth on that ladder = the pullback %)
   double d1Lo, d1Hi, h1Lo, h1Hi, bid;          // 1.13: leg in the BIAS direction (BUY: swing low -> high, SELL: high -> low)
   datetime d1LoT, d1HiT, h1LoT, h1HiT, d1PendT, h1PendT, d1FailT, h1FailT;
   bool   entry, ready, shortl, conv;
   datetime since;
};
SetupRow gSetups[];
datetime gLastScanBar=0;
string   gCheckJson="";
bool     gCheckDone=false;

struct NewsRow
{
   datetime tUtc;        // release time (UTC)
   string   date, time, ccy, impact, name;
   double   pol, w, fc, pv, planScore;
   bool     matched, released, diagDone;
   ulong    valueId;
   double   actual, score;
   double   usedFc;       // 1.10: forecast the release was scored against
   double   miss;         // 1.25: usual miss in plan units (NZ row); EMPTY_VALUE = old rule, -1 = no table entry
   string   src;          // 1.10: MT5 / ForexFactory
};
NewsRow  gNews[];
bool     gNewsSized=false;   // 1.25: plan W row field 8 = 1

struct PairRow
{
   string pair, bias, tier, sym, d1Trend, h1Trend;
   double planScore, risk, d1Fail, h1Fail;
   double score;
   string lastState;     // for de-duplicating alerts
   bool   invalidSent, slSent, turnSent, entrySent;
};
PairRow  gPairs[];

string   gAlerts[];          // JSON alert objects for live.json (newest last)
string   gPushQueue[];
datetime gLastPush=0, gLastPlan=0, gLastPublish=0, gLastFF=0;
bool     gFFWarned=false;
bool     gPulseMt5Said=false;   // 1.22
string   gMt5Cal[];             // 1.23: this week's released MT5 calendar values (dashboard computes the Pulse from them)
bool     gDirty=true;
string   gLiveSha="";

//+------------------------------------------------------------------+
int CcyIdx(const string c){ for(int i=0;i<8;i++) if(CCY[i]==c) return i; return -1; }
double Num(const string s){ string t=s; StringTrimLeft(t); StringTrimRight(t); if(t=="") return EMPTY_VALUE; return StringToDouble(t); }
double Sgn(const double v){ return v>0 ? 1.0 : (v<0 ? -1.0 : 0.0); }
string D2S(const double v,const int d){ if(v==EMPTY_VALUE) return "null"; return DoubleToString(v,d); }
string JsonEsc(const string s){ string r=s; StringReplace(r,"\\","\\\\"); StringReplace(r,"\"","\\\""); return r; }
string IsoUtc(const datetime t){ MqlDateTime m; TimeToStruct(t,m); return StringFormat("%04d-%02d-%02dT%02d:%02d:%02dZ",m.year,m.mon,m.day,m.hour,m.min,m.sec); }
int    ServerOffset(){ return (int)(TimeTradeServer()-TimeGMT()); }   // seconds, server - UTC

//+------------------------------------------------------------------+
int OnInit()
{
   g_DF_RollFix=IgnoreRollWicks;   // 1.27
   if(IsFollower())
   {
      PrintFormat("FX Bias Monitor %s: FOLLOWER - copies the MASTER's auto-trades (risk FULL %.2f%% / LOW %.2f%%, magic %I64d). No signals or alerts from this terminal.",AccountLabel,RiskFullPct,RiskLowPct,TradeMagic);
      if(GitHubToken=="") Print("FOLLOWER needs GitHubToken to read the MASTER's live.json");
      EventSetTimer(MathMax(10,MathMin(CheckSeconds,30)));
      OnTimer();
      return(INIT_SUCCEEDED);
   }
   if(!LoadPlan(true))
      Print("FX Bias Monitor: no plan yet (will retry). Check WebRequest URLs in Tools > Options > Expert Advisors.");
   EventSetTimer(MathMax(10,CheckSeconds));
   OnTimer();
   return(INIT_SUCCEEDED);
}
void OnDeinit(const int reason){ EventKillTimer(); Comment(""); }
void OnTick(){}

//+------------------------------------------------------------------+
//+------------------------------------------------------------------+
//| 1.08 weekly D1 export (same format as FX_Export_D1_History.mq5)  |
//+------------------------------------------------------------------+
string gD1ExportWeek="";
string D1Resolve(const string base)
{
   if(base=="USTEC")
   {
      string al[]={"USTEC","NAS100","US100","NDX100","USTECH","NQ100"};
      for(int j=0;j<ArraySize(al);j++){ string r=ResolveSymbol(al[j]); if(r!="" && SymbolInfoInteger(r,SYMBOL_DIGITS)>0) return r; }
      return "";
   }
   return ResolveSymbol(base);
}
void WeeklyExport()
{
   MqlDateTime m; TimeToStruct(TimeTradeServer(),m);
   if(m.day_of_week!=6) return;                                  // Saturday (server time)
   string wk=TimeToString(TimeTradeServer(),TIME_DATE);
   if(gD1ExportWeek==wk) return;
   string list[]={"EURUSD","GBPUSD","AUDUSD","NZDUSD","USDJPY","USDCHF","USDCAD","EURGBP","EURAUD","EURNZD","EURJPY","EURCHF","EURCAD",
                  "GBPAUD","GBPNZD","GBPJPY","GBPCHF","GBPCAD","AUDNZD","AUDJPY","AUDCHF","AUDCAD","NZDJPY","NZDCHF","NZDCAD","CADJPY","CADCHF","CHFJPY","XAUUSD","USTEC"};
   datetime from=TimeCurrent()-(datetime)((long)D1ExportDays*86400);
   int ok=0;
   int s=FileOpen("FXDaily\\recent\\_summary.csv",FILE_WRITE|FILE_TXT|FILE_ANSI|FILE_COMMON);
   if(s!=INVALID_HANDLE) FileWriteString(s,"symbol,bars,first,last,server\r\n");
   for(int i=0;i<ArraySize(list);i++)
   {
      string sym=D1Resolve(list[i]); if(sym=="") continue;
      MqlRates r[]; int got=CopyRates(sym,PERIOD_D1,from,TimeCurrent(),r);
      if(got<=0) continue;
      int dg=(int)SymbolInfoInteger(sym,SYMBOL_DIGITS);
      int h=FileOpen("FXDaily\\recent\\"+list[i]+"_D1.csv",FILE_WRITE|FILE_TXT|FILE_ANSI|FILE_COMMON);
      if(h==INVALID_HANDLE) continue;
      FileWriteString(h,"date,open,high,low,close,tick_volume\r\n");
      for(int k=0;k<got;k++)
         FileWriteString(h,StringFormat("%s,%s,%s,%s,%s,%I64d\r\n",TimeToString(r[k].time,TIME_DATE),DoubleToString(r[k].open,dg),DoubleToString(r[k].high,dg),
                         DoubleToString(r[k].low,dg),DoubleToString(r[k].close,dg),r[k].tick_volume));
      FileClose(h); ok++;
      if(s!=INVALID_HANDLE) FileWriteString(s,StringFormat("%s,%d,%s,%s,%s\r\n",list[i],got,TimeToString(r[0].time,TIME_DATE),TimeToString(r[got-1].time,TIME_DATE),AccountInfoString(ACCOUNT_SERVER)));
   }
   if(s!=INVALID_HANDLE) FileClose(s);
   if(ok>=ArraySize(list)-1){ gD1ExportWeek=wk; PrintFormat("FX Bias Monitor: weekly D1 export done, %d symbols -> Common\\Files\\FXDaily\\recent",ok); }
   else PrintFormat("FX Bias Monitor: weekly D1 export got %d of %d symbols, will retry",ok,ArraySize(list));
}

void OnTimer()
{
   RollSLGuard();   // 1.26
   if(IsFollower()){ FollowMaster(); WriteLive(); FollowerPanel(); FlushPush(); return; }
   if(WeeklyD1Export && !IsSolo()) WeeklyExport();
   if(TimeGMT()-gLastPlan >= PlanRefreshMin*60) LoadPlan(false);
   if(ArraySize(gPairs)>0)
   {
      MatchNews();
      UpdateNews();
      if(UseForexFactory) UpdateFromFF();
      if(UsePulse) UpdatePulse();
      if(ScanSetups) ScanAll(false);
      Recompute();
      AutoTrade();
      if(CheckAsOfUTC!="" && !gCheckDone && !IsSolo()) RunCheck();
      Recompute();
      CheckAlerts();
      CheckPrices();
      WriteLive();
      Panel();
   }
   FlushPush();
}

//+------------------------------------------------------------------+
//| Plan download / parse                                            |
//+------------------------------------------------------------------+
bool HttpGet(const string url,string &body)
{
   char data[], res[]; string rh;
   ResetLastError();
   int code=WebRequest("GET",url,"User-Agent: FXBiasMonitor\r\nCache-Control: no-cache\r\n",8000,data,res,rh);
   if(code!=200){ if(code==-1) PrintFormat("WebRequest error %d for %s (add the URL in Tools > Options > Expert Advisors)",GetLastError(),url); return false; }
   body=CharArrayToString(res,0,WHOLE_ARRAY,CP_UTF8);
   return true;
}

bool LoadPlan(const bool first)
{
   gLastPlan=TimeGMT();
   string txt="";
   string url=PlanURL+"?t="+IntegerToString((long)TimeGMT());
   if(HttpGet(url,txt))
   {
      int h=FileOpen("FXBias\\plan.csv",FILE_WRITE|FILE_TXT|FILE_COMMON|FILE_ANSI);
      if(h!=INVALID_HANDLE){ FileWriteString(h,txt); FileClose(h); }
   }
   else
   {
      int h=FileOpen("FXBias\\plan.csv",FILE_READ|FILE_TXT|FILE_COMMON|FILE_ANSI);
      if(h==INVALID_HANDLE) return false;
      while(!FileIsEnding(h)) txt+=FileReadString(h)+"\n";
      FileClose(h);
   }
   if(txt==gPlanText) return true;           // unchanged
   gPlanText=txt;
   return ParsePlan(txt);
}

bool ParsePlan(const string txt)
{
   string lines[]; int n=StringSplit(txt,'\n',lines);
   if(n<5) return false;
   ArrayResize(gNews,0); ArrayResize(gPairs,0);
   ArrayResize(tCcy,0); ArrayResize(tName,0); ArrayResize(tPol,0); gHasF=false; gFundRaw=false; gCondShare=0.25; gInvShare=0;
   ArrayInitialize(cCarry,0);
   double defFS[19]={2,10,25,50,0.25,0.5,0.75,1,1,0.75,0.5,0.5,0.25,0,3,0.25,0.25,0.125,0.375};
   ArrayCopy(gFS,defFS);
   for(int i=0;i<n;i++)
   {
      string ln=lines[i]; StringReplace(ln,"\r","");
      if(ln=="") continue;
      string f[]; int k=StringSplit(ln,',',f);
      if(k<2) continue;
      if(f[0]=="WEEK" && k>=4){ gWeekId=f[1]; gWeekEnd=f[2]; gWeekLabel=f[3]; }
      else if(f[0]=="W" && k>=6){ wFund=Num(f[1]); wCot=Num(f[2]); wSeas=Num(f[3]); wNews=Num(f[4]); wMacro=Num(f[5]); if(k>=7 && Num(f[6])!=EMPTY_VALUE) newsMinW=Num(f[6]); gNewsSized=(k>=8 && StringToInteger(f[7])==1); }
      else if(f[0]=="K" && k>=3){ int c=CcyIdx(f[1]); double v=Num(f[2]); if(c>=0 && v!=EMPTY_VALUE) cCarry[c]=v; }   // 1.30 rate-day carry (points)
      else if(f[0]=="NZ" && k>=2){ int m=ArraySize(gNews); if(m>0){ double v=Num(f[1]); gNews[m-1].miss=(v==EMPTY_VALUE ? -1 : v); } }
      else if(f[0]=="C" && k>=8)
      {
         int c=CcyIdx(f[1]); if(c<0) continue;
         cFund[c]=Num(f[2]); cCot[c]=Num(f[3]); cSeas[c]=Num(f[4]); cNewsPlan[c]=Num(f[5]); cMacro[c]=Num(f[6]); cStrPlan[c]=Num(f[7]);
      }
      else if(f[0]=="FC" && k>=2){ double v=Num(f[1]); if(v!=EMPTY_VALUE && v>0 && v<=1) gCondShare=v; }
      else if(f[0]=="FI" && k>=2){ double v=Num(f[1]); if(v!=EMPTY_VALUE && v>0 && v<=1) gInvShare=v; }   // 1.38
      else if(f[0]=="FS" && k>=20){ for(int j=0;j<19;j++){ double v=Num(f[j+1]); if(v!=EMPTY_VALUE) gFS[j]=v; } }
      else if((f[0]=="F" || f[0]=="FR") && k>=7)
      {
         int c=CcyIdx(f[1]); if(c<0) continue;
         fInv[c]=Num(f[2]); fLat[c]=Num(f[3]); fCP[c]=Num(f[4]); fCM[c]=Num(f[5]); gBaseMonth=f[6]; gHasF=true;
         if(f[0]=="FR") gFundRaw=true;
      }
      else if(f[0]=="T" && k>=4)
      {
         string nm=f[3]; for(int j=4;j<k;j++) nm+=","+f[j];
         StringTrimLeft(nm); StringTrimRight(nm); StringToLower(nm);
         int m=ArraySize(tName); ArrayResize(tName,m+1); ArrayResize(tCcy,m+1); ArrayResize(tPol,m+1);
         tName[m]=nm; tCcy[m]=f[1]; tPol[m]=Num(f[2]); if(tPol[m]==EMPTY_VALUE) tPol[m]=1;
      }
      else if(f[0]=="N" && k>=11)
      {
         NewsRow r;
         r.date=f[1]; r.time=f[2]; r.ccy=f[3]; r.impact=f[4];
         r.pol=Num(f[5]); r.w=Num(f[6]); r.fc=Num(f[7]); r.pv=Num(f[8]); r.planScore=Num(f[9]);
         r.name=f[10]; for(int j=11;j<k;j++) r.name+=" "+f[j];
         if(r.pol==EMPTY_VALUE) r.pol=1; if(r.w==EMPTY_VALUE) r.w=0.5; if(r.planScore==EMPTY_VALUE) r.planScore=0;
         string dd=r.date; StringReplace(dd,"-",".");
         r.tUtc=StringToTime(dd+" "+(r.time=="" ? "00:00" : r.time))-5*3600;   // PKT = UTC+5
         r.matched=false; r.released=false; r.diagDone=false; r.valueId=0; r.actual=EMPTY_VALUE; r.score=r.planScore; r.usedFc=EMPTY_VALUE; r.src=""; r.miss=EMPTY_VALUE;
         int m=ArraySize(gNews); ArrayResize(gNews,m+1); gNews[m]=r;
      }
      else if(f[0]=="P" && k>=8)
      {
         PairRow p;
         p.pair=f[1]; p.bias=f[2]; p.tier=f[3]; p.planScore=Num(f[4]); p.risk=Num(f[5]); p.d1Fail=Num(f[6]); p.h1Fail=Num(f[7]);
         p.d1Trend=(k>=9 ? f[8] : ""); p.h1Trend=(k>=10 ? f[9] : "");
         p.score=p.planScore; p.lastState=""; p.invalidSent=false; p.slSent=false; p.turnSent=false; p.entrySent=false;
         p.sym=ResolveSymbol(p.pair);
         if(GlobalVariableCheck(GvName(p.pair,"st"))) p.lastState=StFromCode((int)GlobalVariableGet(GvName(p.pair,"st")));
         int m=ArraySize(gPairs); ArrayResize(gPairs,m+1); gPairs[m]=p;
      }
   }
   for(int c=0;c<8;c++){ cFundPlan[c]=cFund[c]; pState[c]=""; pStatePrev[c]=""; pPlus[c]=(int)fCP[c]; pMinus[c]=(int)fCM[c]; }
   gLastPulse=0; ArrayResize(gPulseEv,0);
   if(gHasF && !gFundRaw)
      for(int c=0;c<8;c++)
      {
         string st; double y=FundScore(fInv[c],fLat[c],fCP[c]-fCM[c],st);
         if(MathAbs(y-cFundPlan[c])>1e-6) PrintFormat("Note: %s fundamental from plan %.4f, recomputed %.4f",CCY[c],cFundPlan[c],y);
      }
   PrintFormat("FX Bias Monitor: plan %s loaded, %d news rows, %d pairs, %d Pulse events tracked",gWeekLabel,ArraySize(gNews),ArraySize(gPairs),ArraySize(tName));
   Queue(StringFormat("FX Bias: plan loaded for %s (%d shortlisted pairs)",gWeekLabel,CountShort()));
   gDirty=true;
   Recompute();
   return ArraySize(gPairs)>0;
}

int CountShort(){ int c=0; for(int i=0;i<ArraySize(gPairs);i++) if(IsShort(gPairs[i].tier)) c++; return c; }
bool IsShort(const string t){ if(t=="TRADE") return true; if(AlertWatchPairs && (t=="WATCH" || t=="RESERVE")) return true; return false; }

string ResolveSymbol(const string pair)
{
   string s=pair+SymbolSuffix;
   if(SymbolSelect(s,true)) return s;
   int tot=SymbolsTotal(false);
   for(int i=0;i<tot;i++)
   {
      string nm=SymbolName(i,false);
      if(StringFind(nm,pair)==0 && StringLen(nm)<=StringLen(pair)+4){ SymbolSelect(nm,true); return nm; }
   }
   return "";
}

//+------------------------------------------------------------------+
//| News matching against the MT5 economic calendar                  |
//+------------------------------------------------------------------+
string NormName(const string s)
{
   string r=s; StringToLower(r);
   int p=StringFind(r,"*"); if(p>=0) r=StringSubstr(r,0,p);
   // drop "(...)" groups (country, notes)
   while(true){ int a=StringFind(r,"("); if(a<0) break; int b=StringFind(r,")",a); if(b<0) break; r=StringSubstr(r,0,a)+" "+StringSubstr(r,b+1); }
   StringReplace(r,"&"," "); StringReplace(r,"/"," "); StringReplace(r,"-"," "); StringReplace(r,"."," ");
   while(StringFind(r,"  ")>=0) StringReplace(r,"  "," ");
   StringTrimLeft(r); StringTrimRight(r);
   return r;
}
string CountryOf(const string s)
{
   int a=StringFind(s,"("); if(a<0) return "";
   int b=StringFind(s,")",a); if(b<0) return "";
   string c=StringSubstr(s,a+1,b-a-1); StringToLower(c);
   if(c=="euro area" || c=="eurozone") c="european union";
   return c;
}
double Similar(const string a,const string b)
{
   string ta[], tb[]; int na=StringSplit(a,' ',ta), nb=StringSplit(b,' ',tb);
   if(na==0 || nb==0) return 0;
   int common=0;
   for(int i=0;i<na;i++) for(int j=0;j<nb;j++) if(ta[i]==tb[j]){ common++; break; }
   return (double)common/MathMax(na,nb);
}

void MatchNews()
{
   int off=ServerOffset();
   for(int i=0;i<ArraySize(gNews);i++)
   {
      if(gNews[i].matched) continue;
      if(gNews[i].tUtc > TimeGMT()+2*86400) continue;           // match close to the date only
      MqlCalendarValue vals[];
      datetime t0=gNews[i].tUtc+off-3*3600, t1=gNews[i].tUtc+off+3*3600;
      if(CalendarValueHistory(vals,t0,t1,NULL,gNews[i].ccy)<=0) continue;
      string want=NormName(gNews[i].name), wantC=CountryOf(gNews[i].name);
      double best=0; ulong bestId=0;
      for(int v=0;v<ArraySize(vals);v++)
      {
         MqlCalendarEvent ev; if(!CalendarEventById(vals[v].event_id,ev)) continue;
         string nm=NormName(ev.name);
         double s=Similar(want,nm);
         if(StringFind(nm,want)>=0 || StringFind(want,nm)>=0) s=MathMax(s,0.8);
         if(wantC!="")
         {
            MqlCalendarCountry co; if(CalendarCountryById(ev.country_id,co)){ string cn=co.name; StringToLower(cn); if(cn==wantC) s+=0.2; else s-=0.3; }
         }
         double dt=MathAbs((double)(vals[v].time-(gNews[i].tUtc+off)))/3600.0;
         s-=0.05*dt;
         if(s>best){ best=s; bestId=vals[v].id; }
      }
      if(best>=0.55)
      {
         gNews[i].matched=true; gNews[i].valueId=bestId;
         MqlCalendarValue mv; MqlCalendarEvent me;
         if(CalendarValueById(bestId,mv) && CalendarEventById(mv.event_id,me))
            PrintFormat("Matched: %s (%s) -> MT5 '%s' %s, actual %s",gNews[i].name,gNews[i].ccy,me.name,TimeToString(mv.time),(mv.actual_value==LONG_MIN?"none yet":DoubleToString(mv.actual_value/1e6,2)));
      }
      else if(gNews[i].tUtc<TimeGMT()-1800 && !gNews[i].diagDone){ PrintFormat("Not matched in MT5 calendar: %s (%s) %s %s PKT",gNews[i].name,gNews[i].ccy,gNews[i].date,gNews[i].time); gNews[i].diagDone=true; }
   }
}

void UpdateNews()
{
   for(int i=0;i<ArraySize(gNews);i++)
   {
      if(!gNews[i].matched || gNews[i].released) continue;
      MqlCalendarValue v;
      if(!CalendarValueById(gNews[i].valueId,v)){ if(!gNews[i].diagDone){ PrintFormat("News %s: CalendarValueById failed (%d)",gNews[i].name,GetLastError()); gNews[i].diagDone=true; } continue; }
      bool has=(v.actual_value!=LONG_MIN);
      if(!has)
      {
         // past release time + 30 min and still no actual: log once so we can see what MT5 holds
         if(!gNews[i].diagDone && TimeGMT()>gNews[i].tUtc+1800)
         {
            MqlCalendarEvent ev; CalendarEventById(v.event_id,ev);
            PrintFormat("News %s (%s): matched MT5 '%s' at %s server, no actual yet (forecast %s, prev %s)",gNews[i].name,gNews[i].ccy,ev.name,TimeToString(v.time),
                        (v.forecast_value==LONG_MIN?"-":DoubleToString(v.forecast_value/1e6,2)),(v.prev_value==LONG_MIN?"-":DoubleToString(v.prev_value/1e6,2)));
            gNews[i].diagDone=true;
         }
         continue;
      }
      double act=v.actual_value/1e6;
      double s=0, ufc=EMPTY_VALUE; string usrc="MT5";
      // 1.11 (Aamir 30-Nov): forecast = Forex Factory (plan) first; MT5's own forecast only if the plan has none
      //       or its scale doesn't match the MT5 actual (unit mismatch, e.g. K vs units)
      if(gNews[i].fc!=EMPTY_VALUE && MathAbs(act-gNews[i].fc)<10*MathMax(1.0,MathAbs(gNews[i].fc)))
        { ufc=gNews[i].fc; s=Sgn(act-ufc)*gNews[i].pol*gNews[i].w; usrc="Forex Factory (plan)"; }
      else if(v.forecast_value!=LONG_MIN)
        { ufc=v.forecast_value/1e6; s=Sgn(act-ufc)*gNews[i].pol*gNews[i].w; usrc="MT5 calendar (no FF forecast)"; }
      else if(v.impact_type==CALENDAR_IMPACT_POSITIVE){ s= gNews[i].w; usrc="MT5 impact flag"; }
      else if(v.impact_type==CALENDAR_IMPACT_NEGATIVE){ s=-gNews[i].w; usrc="MT5 impact flag"; }
      ApplyRelease(i,act,s,usrc,ufc);
   }
}

// 1.25: sized High-only News (Aamir 6-Dec). s = sign x pol x w from the caller; w is already the tier weight (0 for Med/Low).
double SizedScore(const int i,const double act,const double s,const double ufc)
{
   if(!gNewsSized || gNews[i].miss==EMPTY_VALUE) return s;
   if(gNews[i].w<=0) return 0;
   // usual miss is in plan units: only size against the plan forecast (same scale); otherwise keep sign x tier weight
   if(ufc==EMPTY_VALUE || gNews[i].fc==EMPTY_VALUE || ufc!=gNews[i].fc || gNews[i].miss<0) return s;
   double d=(act-ufc)*gNews[i].pol;
   double z=(gNews[i].miss>0 ? d/gNews[i].miss : 3.0*Sgn(d));
   return MathMax(-3.0,MathMin(3.0,z))*gNews[i].w;
}

void ApplyRelease(const int i,const double act,const double s0,const string src,const double ufc=EMPTY_VALUE)
{
   double s=SizedScore(i,act,s0,ufc);
   {
      gNews[i].released=true; gNews[i].actual=act; gNews[i].score=s; gNews[i].usedFc=ufc; gNews[i].src=src;
      gDirty=true; gLastPublish=0;
      PrintFormat("Released (%s): %s %s actual %s -> event score %+.2f",src,gNews[i].ccy,gNews[i].name,DoubleToString(act,2),s);
      int c=CcyIdx(gNews[i].ccy);
      double before=(c>=0 ? cStr[c] : 0);
      Recompute();
      bool recent=(TimeGMT()-gNews[i].tUtc < 2*3600);   // no push storm for older releases at start-up
      if(c>=0 && recent && CcyInShort(gNews[i].ccy))
         Queue(StringFormat("%s %s: actual %s vs f %s -> event %+.1f, %s strength %+.1f -> %+.1f",
               gNews[i].ccy,gNews[i].name,DoubleToString(act,2),(gNews[i].fc==EMPTY_VALUE?"-":DoubleToString(gNews[i].fc,2)),s,gNews[i].ccy,before,cStr[c]));
   }
}
//+------------------------------------------------------------------+
//| Forex Factory fallback: calendar page embeds the events as JSON   |
//+------------------------------------------------------------------+
string FFField(const string chunk,const string key)
{
   string k="\""+key+"\":";
   int p=StringFind(chunk,k); if(p<0) return "";
   p+=StringLen(k);
   if(StringGetCharacter(chunk,p)=='"')
   {
      int e=StringFind(chunk,"\"",p+1); if(e<0) return "";
      string v=StringSubstr(chunk,p+1,e-p-1); StringReplace(v,"\\/","/"); return v;
   }
   int e1=StringFind(chunk,",",p), e2=StringFind(chunk,"}",p);
   int e=(e1<0 ? e2 : (e2<0 ? e1 : MathMin(e1,e2))); if(e<0) return "";
   return StringSubstr(chunk,p,e-p);
}
double FFNum(const string v)
{
   string t=v; StringReplace(t,"%",""); StringReplace(t,"K",""); StringReplace(t,"M",""); StringReplace(t,"B",""); StringReplace(t,"T","");
   StringReplace(t,"<",""); StringReplace(t,">",""); StringReplace(t,",",""); StringTrimLeft(t); StringTrimRight(t);
   if(t=="") return EMPTY_VALUE;
   return StringToDouble(t);
}
string FFNorm(const string s)
{
   string r=" "+NormName(s)+" ";
   string stop[]={"s p","s","p","global","cips","flash","prelim","final","german","french","spanish","italian","au","jibun","bank","boj","cb","the","of","fed","initial","jobless","unemployment","index"};
   for(int i=0;i<ArraySize(stop);i++) StringReplace(r," "+stop[i]+" "," ");
   StringTrimLeft(r); StringTrimRight(r);
   return r;
}

// EUR events: our name says (Germany)/(France)/..., FF prefixes German/French/...
bool SameCountry(const string ours,const string ff)
{
   string c=CountryOf(ours), f=ff; StringToLower(f);
   string adj[]={"german","french","spanish","italian"}, cty[]={"germany","france","spain","italy"};
   for(int k=0;k<4;k++)
   {
      bool ffHas=(StringFind(f,adj[k])==0);
      if(c==cty[k]) return ffHas;                 // ours is Germany -> FF must say German
      if(ffHas && c!="" ) return false;           // FF is German but ours is another country
   }
   if(c=="european union") { for(int k=0;k<4;k++) if(StringFind(f,adj[k])==0) return false; }
   return true;
}

void UpdateFromFF()
{
   bool need=false;
   for(int i=0;i<ArraySize(gNews);i++) if(!gNews[i].released && gNews[i].tUtc<=TimeGMT()-60 && gNews[i].tUtc>TimeGMT()-6*86400) { need=true; break; }
   if(!need || TimeGMT()-gLastFF<FFPollSeconds) return;
   gLastFF=TimeGMT();
   string page="";
   if(!FetchFF(page,30)) return;
   string chunks[]; int n=StringSplit(page,'{',chunks);
   int got=0;
   for(int i=0;i<ArraySize(gNews);i++)
   {
      if(gNews[i].released || gNews[i].tUtc>TimeGMT()-60) continue;
      string want=FFNorm(gNews[i].name);
      double best=-1; string bAct="", bFc="";
      for(int c=0;c<n;c++)
      {
         if(StringFind(chunks[c],"\"dateline\":")<0 || StringFind(chunks[c],"\"actual\":")<0) continue;
         if(FFField(chunks[c],"currency")!=gNews[i].ccy) continue;
         long dl=StringToInteger(FFField(chunks[c],"dateline"));
         double dt=MathAbs((double)(dl-(long)gNews[i].tUtc));
         if(dt>300) continue;                                   // same release slot only (FR 13:15 vs DE 13:30 PKT)
         string act=FFField(chunks[c],"actual"); if(act=="") continue;
         string ffn=FFField(chunks[c],"name");
         if(!SameCountry(gNews[i].name,ffn)) continue;
         double sc=Similar(want,FFNorm(ffn))-dt/3600.0;
         if(sc>best){ best=sc; bAct=act; bFc=FFField(chunks[c],"forecast"); }
      }
      if(best<0.34) continue;
      double a=FFNum(bAct), f=FFNum(bFc);
      if(a==EMPTY_VALUE) continue;
      if(gNews[i].fc!=EMPTY_VALUE && MathAbs(a-gNews[i].fc)<10*MathMax(1.0,MathAbs(gNews[i].fc))) f=gNews[i].fc;   // 1.24: plan (Sunday FF) forecast first, same as the MT5 path
      else if(f==EMPTY_VALUE) f=gNews[i].fc;
      double s=(f==EMPTY_VALUE ? 0 : Sgn(a-f)*gNews[i].pol*gNews[i].w);
      ApplyRelease(i,a,s,"ForexFactory",f);
      got++;
   }
   if(got>0){ Recompute(); CheckAlerts(); }
}

bool FetchFF(string &page,const int maxAge)
{
   if(gFFPage!="" && TimeGMT()-gFFAt<maxAge){ page=gFFPage; return true; }
   char data[], res[]; string rh;
   // 1.24 (4-Dec): plain UA. Cloudflare 403s a Chrome UA that lacks a browser TLS fingerprint, but serves "FXBiasMonitor" (tested from Aamir PC)
   string hdr="User-Agent: FXBiasMonitor\r\nAccept: text/html\r\nCache-Control: no-cache\r\n";
   ResetLastError();
   int code=WebRequest("GET","https://www.forexfactory.com/calendar?week=this",hdr,15000,data,res,rh);
   if(code!=200)
   {
      if(!gFFWarned){ PrintFormat("Forex Factory fetch failed: HTTP %d err %d (add https://www.forexfactory.com to WebRequest URLs)",code,GetLastError()); gFFWarned=true; }
      return false;
   }
   gFFPage=CharArrayToString(res,0,WHOLE_ARRAY,CP_UTF8); gFFAt=TimeGMT();
   page=gFFPage;
   return true;
}

//+------------------------------------------------------------------+
//| V1.04 Investogenie Pulse -> Conditional -> Fundamental            |
//| Each tracked release this week: actual vs previous, + above,     |
//| - below, tie ignored, flipped for unemployment/claims (T rows).  |
//| Sunday Cond+/- (F rows) + this week's counts = live Conditional. |
//+------------------------------------------------------------------+
double FFVal(const string v)
{
   string t=v; StringReplace(t,",",""); StringReplace(t,"<",""); StringReplace(t,">",""); StringTrimLeft(t); StringTrimRight(t);
   if(t=="") return EMPTY_VALUE;
   double m=1; ushort last=StringGetCharacter(t,StringLen(t)-1);
   if(last=='K') m=1e3; else if(last=='M') m=1e6; else if(last=='B') m=1e9; else if(last=='T') m=1e12;
   StringReplace(t,"%",""); StringReplace(t,"K",""); StringReplace(t,"M",""); StringReplace(t,"B",""); StringReplace(t,"T","");
   if(t=="" || t=="-") return EMPTY_VALUE;
   return StringToDouble(t)*m;
}

string PktMonth(const datetime utc){ MqlDateTime m; TimeToStruct(utc+5*3600,m); return StringFormat("%04d-%02d",m.year,m.mon); }

double FundScore(const double L,const double O,const double P,string &condState)
{
   double M=(MathAbs(L)<gFS[0] ? 0 : Sgn(L));
   double N=0;
   if(MathAbs(L)>=gFS[0]) N=(MathAbs(L)<gFS[1] ? gFS[4] : (MathAbs(L)<gFS[2] ? gFS[5] : (MathAbs(L)<gFS[3] ? gFS[6] : gFS[7])));
   string Q=(M==0 ? "n/a" : (O==0 ? "FLAT" : (Sgn(O)==M ? "CONFIRM" : "OPPOSE")));
   string R=(M==0 ? "n/a" : (P==0 ? "FLAT" : (Sgn(P)==M ? "CONFIRM" : "OPPOSE")));
   condState=R;
   int C=(Q=="CONFIRM" ? 1 : 0)+(R=="CONFIRM" ? 1 : 0), Op=(Q=="OPPOSE" ? 1 : 0)+(R=="OPPOSE" ? 1 : 0);
   double U=0;
   if(M!=0) U=(C==2 ? gFS[8] : (C==1&&Op==0 ? gFS[9] : (C==1&&Op==1 ? gFS[10] : (C==0&&Op==0 ? gFS[11] : (C==0&&Op==1 ? gFS[12] : gFS[13])))));
   double V=((Q=="CONFIRM" && MathAbs(O)>=gFS[14]) || (R=="CONFIRM" && MathAbs(P)>=gFS[14])) ? gFS[15] : 0;
   if(M!=0) return M*N*MathMin(1.0,U+V);
   if(Sgn(O)*Sgn(P)<0) return 0;
   double base=((O!=0 && P!=0) ? gFS[16] : ((O!=0 || P!=0) ? gFS[17] : 0));
   return Sgn(O+P)*MathMin(gFS[18],base*((MathAbs(O)>=gFS[14] || MathAbs(P)>=gFS[14]) ? 2 : 1));
}

int TrackedIdx(const string ccy,const string name)
{
   string n=name; StringTrimLeft(n); StringTrimRight(n); StringToLower(n);
   for(int i=0;i<ArraySize(tName);i++) if(tCcy[i]==ccy && tName[i]==n) return i;
   return -1;
}

// 1.22 (3-Dec): Forex Factory now answers 403 to MT5, so the Pulse falls back to the MT5 calendar.
// Tracked names are Forex Factory wording; MT5 events are matched by normalised name (EUR members get the
// country adjective, e.g. "German"), the same core / period words required on both sides.
string PulseNorm(const string s)
{
   string r=NormName(s);
   StringReplace(r,"non farm","nonfarm"); StringReplace(r,"prelim ",""); StringReplace(r,"flash ",""); StringReplace(r,"final ","");
   StringReplace(r,"preliminary ",""); StringReplace(r,"s a ",""); StringReplace(r,"nsa ","");
   StringTrimLeft(r); StringTrimRight(r);
   return r;
}
bool HasTok(const string s,const string t){ return StringFind(" "+s+" "," "+t+" ")>=0; }
int TrackedMT5(const string ccy,const string mtName,const string country)
{
   string cands[2]; cands[0]=PulseNorm(mtName); cands[1]="";
   if(ccy=="EUR")
   {
      string adj=(country=="germany"?"german":(country=="france"?"french":(country=="italy"?"italian":(country=="spain"?"spanish":""))));
      if(adj!="") cands[1]=adj+" "+cands[0];
   }
   int best=-1; double bs=0;
   for(int i=0;i<ArraySize(tName);i++)
   {
      if(tCcy[i]!=ccy) continue;
      string want=PulseNorm(tName[i]);
      for(int k=0;k<2;k++)
      {
         string nm=cands[k]; if(nm=="") continue;
         if(ccy=="EUR" && k==0 && cands[1]!="") continue;              // a member-state release must carry its country
         bool okTok=true; string toks[]={"core","m","q","y","german","french","italian","spanish","services","manufacturing"};
         for(int t=0;t<ArraySize(toks);t++) if(HasTok(want,toks[t])!=HasTok(nm,toks[t])){ okTok=false; break; }
         if(!okTok) continue;
         double s=(want==nm ? 1.0 : MathMin(Similar(want,nm),Similar(nm,want)));
         if(s>bs){ bs=s; best=i; }
      }
   }
   return (bs>=0.75 ? best : -1);
}

void UpdatePulse()
{
   if(!gHasF || ArraySize(tName)==0 || gWeekId=="") return;
   if(TimeGMT()-gLastPulse<PulsePollSec) return;
   gLastPulse=TimeGMT();
   string page="";
   if(!FetchFF(page,60)) page="";                              // 1.22: MT5 calendar fallback below
   string wid=gWeekId; StringReplace(wid,"-",".");
   datetime wStart=StringToTime(wid+" 00:00")-5*3600;          // Monday 00:00 PKT
   for(int c=0;c<8;c++){ pNew[c][0]=0; pNew[c][1]=0; for(int d=0;d<5;d++){ pDay[c][d][0]=0; pDay[c][d][1]=0; } }
   int oldN=ArraySize(gPulseEv);
   string evs[]; string seen="|";
   string chunks[]; int n=StringSplit(page,'{',chunks);
   for(int c=0;c<n;c++)
   {
      if(StringFind(chunks[c],"\"dateline\":")<0 || StringFind(chunks[c],"\"previous\":")<0) continue;
      string ccy=FFField(chunks[c],"currency"); int ci=CcyIdx(ccy); if(ci<0) continue;
      long dl=StringToInteger(FFField(chunks[c],"dateline"));
      if(dl<(long)wStart || dl>(long)TimeGMT()) continue;
      int d=(int)((dl-(long)wStart)/86400); if(d<0 || d>4) continue;
      string nm=FFField(chunks[c],"name");
      int ti=TrackedIdx(ccy,nm); if(ti<0) continue;
      string act=FFField(chunks[c],"actual"), prv0=FFField(chunks[c],"previous"), rev=FFField(chunks[c],"revision");
      string prv=(rev!="" ? rev : prv0);                       // 1.17: compare with the revised previous (mentor's sheet)
      double a=FFVal(act), p=FFVal(prv);
      if(a==EMPTY_VALUE || p==EMPTY_VALUE) continue;
      string key=ccy+nm+IntegerToString(dl)+"|"; if(StringFind(seen,"|"+key)>=0) continue; seen+=key;
      int sg=(int)(Sgn(a-p)*tPol[ti]);
      if(sg>0) pDay[ci][d][0]++; else if(sg<0) pDay[ci][d][1]++;
      string j=StringFormat("{\"utc\":\"%s\",\"day\":%d,\"ccy\":\"%s\",\"event\":\"%s\",\"actual\":\"%s\",\"previous\":\"%s\",\"prevFirst\":\"%s\",\"sign\":%d}",
                            IsoUtc((datetime)dl),d,ccy,JsonEsc(nm),JsonEsc(act),JsonEsc(prv),JsonEsc(rev!="" ? prv0 : ""),sg);
      int m=ArraySize(evs); ArrayResize(evs,m+1); evs[m]=j;
   }
   {                                                           // 1.23 (Aamir 3-Dec): publish every released MT5 value of the week
      int off=ServerOffset(), nc=0; string cal[];
      for(int ci=0;ci<8;ci++)
      {
         MqlCalendarValue vals[];
         if(CalendarValueHistory(vals,wStart+off,TimeGMT()+off,NULL,CCY[ci])<=0) continue;
         for(int v=0;v<ArraySize(vals);v++)
         {
            if(vals[v].actual_value==LONG_MIN) continue;
            MqlCalendarEvent ev; if(!CalendarEventById(vals[v].event_id,ev)) continue;
            string cn=""; MqlCalendarCountry co; if(CalendarCountryById(ev.country_id,co)) cn=co.name;
            ArrayResize(cal,nc+1);
            cal[nc++]=StringFormat("{\"id\":%I64u,\"utc\":\"%s\",\"ccy\":\"%s\",\"country\":\"%s\",\"name\":\"%s\",\"imp\":%d,\"actual\":%s,\"prev\":%s,\"rev\":%s}",
                                   vals[v].id,IsoUtc((datetime)((long)vals[v].time-off)),CCY[ci],JsonEsc(cn),JsonEsc(ev.name),(int)ev.importance,
                                   DoubleToString(vals[v].actual_value/1e6,4),(vals[v].prev_value==LONG_MIN ? "null" : DoubleToString(vals[v].prev_value/1e6,4)),
                                   (vals[v].revised_prev_value==LONG_MIN ? "null" : DoubleToString(vals[v].revised_prev_value/1e6,4)));
         }
      }
      if(nc!=ArraySize(gMt5Cal)){ gDirty=true; gLastPublish=0; }
      ArrayResize(gMt5Cal,nc); for(int i=0;i<nc;i++) gMt5Cal[i]=cal[i];
   }
   if(page=="")                                                // 1.22: Pulse from the MT5 calendar
   {
      int off=ServerOffset(), unm=0;
      for(int ci=0;ci<8;ci++)
      {
         MqlCalendarValue vals[];
         if(CalendarValueHistory(vals,wStart+off,TimeGMT()+off,NULL,CCY[ci])<=0) continue;
         for(int v=0;v<ArraySize(vals);v++)
         {
            if(vals[v].actual_value==LONG_MIN) continue;
            bool hasRev=(vals[v].revised_prev_value!=LONG_MIN);
            if(!hasRev && vals[v].prev_value==LONG_MIN) continue;
            MqlCalendarEvent ev; if(!CalendarEventById(vals[v].event_id,ev)) continue;
            string cn=""; MqlCalendarCountry co; if(CalendarCountryById(ev.country_id,co)){ cn=co.name; StringToLower(cn); }
            long dl=(long)vals[v].time-off;
            int d=(int)((dl-(long)wStart)/86400); if(d<0 || d>4) continue;
            int ti=TrackedMT5(CCY[ci],ev.name,cn); if(ti<0){ unm++; continue; }
            string key=IntegerToString((long)vals[v].id)+"|"; if(StringFind(seen,"|"+key)>=0) continue; seen+=key;
            double a=vals[v].actual_value/1e6, p=(hasRev ? vals[v].revised_prev_value : vals[v].prev_value)/1e6;
            int sg=(int)(Sgn(a-p)*tPol[ti]);
            if(sg>0) pDay[ci][d][0]++; else if(sg<0) pDay[ci][d][1]++;
            string j=StringFormat("{\"utc\":\"%s\",\"day\":%d,\"ccy\":\"%s\",\"event\":\"%s\",\"actual\":\"%s\",\"previous\":\"%s\",\"prevFirst\":\"%s\",\"sign\":%d,\"src\":\"MT5\"}",
                                  IsoUtc((datetime)dl),d,CCY[ci],JsonEsc(tName[ti]),DoubleToString(a,2),DoubleToString(p,2),(hasRev && vals[v].prev_value!=LONG_MIN ? DoubleToString(vals[v].prev_value/1e6,2) : ""),sg);
            int m=ArraySize(evs); ArrayResize(evs,m+1); evs[m]=j;
         }
      }
      if(!gPulseMt5Said){ PrintFormat("Pulse: Forex Factory unavailable, using the MT5 calendar (%d tracked releases matched, %d other releases ignored)",ArraySize(evs),unm); gPulseMt5Said=true; }
   }
   ArrayResize(gPulseEv,ArraySize(evs)); for(int i=0;i<ArraySize(evs);i++) gPulseEv[i]=evs[i];
   gPulseAt=TimeGMT();
   bool changed=false;
   for(int c=0;c<8;c++)
   {
      int dp=0, dm=0; for(int d=0;d<5;d++){ dp+=pDay[c][d][0]; dm+=pDay[c][d][1]; }
      pPlus[c]=(int)fCP[c]+dp;                 // 1.17: Sunday + this week, no month-turn reset (mentor's sheet)
      pMinus[c]=(int)fCM[c]+dm;
      string st; double before=cFund[c];
      double y=FundScore(fInv[c],fLat[c],pPlus[c]-pMinus[c],st);
      if(pStatePrev[c]==""){ string s0; FundScore(fInv[c],fLat[c],fCP[c]-fCM[c],s0); pStatePrev[c]=s0; }
      if(gFundRaw)                             // 1.31 (17-Dec, Aamir): live Pulse moves the Conditional 25% of Fund
      {
         double s0=(fCP[c]+fCM[c]>0 ? (fCP[c]-fCM[c])/(fCP[c]+fCM[c]) : 0);
         double s1=(pPlus[c]+pMinus[c]>0 ? (double)(pPlus[c]-pMinus[c])/(pPlus[c]+pMinus[c]) : 0);
         y=(PulseToFund ? cFundPlan[c]+gCondShare*(s1-s0) : cFundPlan[c]);   // 1.37: share from plan row FC
         if(PulseToFund && gInvShare>0)          // 1.38: Investogenie part on/off as the confirmation changes
            y+=gInvShare*InvPart(fInv[c])*((InvConfirmed(c,pPlus[c]-pMinus[c])?1:0)-(InvConfirmed(c,fCP[c]-fCM[c])?1:0));
      }
      cFund[c]=y;
      if(MathAbs(y-before)>1e-9) changed=true;
      if(pState[c]!="" && (st!=pState[c] || MathAbs(y-before)>1e-9))
      {
         string msg=StringFormat("%s Pulse: Conditional %d/%d (net %+d) %s -> %s, fundamental %+.3f -> %+.3f",CCY[c],pPlus[c],pMinus[c],pPlus[c]-pMinus[c],pState[c],st,before,y);
         if(PulsePush && CcyInShort(CCY[c])) Queue(msg); else Print(msg);
         AddPulseAlert(CCY[c],msg);
      }
      pState[c]=st;
   }
   if(ArraySize(gPulseEv)!=oldN){ gDirty=true; gLastPublish=0; PrintFormat("Pulse: %d tracked releases this week",ArraySize(gPulseEv)); }
   if(changed){ Recompute(); CheckAlerts(); }
}

void AddPulseAlert(const string ccy,const string text)
{
   string j=StringFormat("{\"at\":\"%s\",\"level\":\"info\",\"pair\":\"%s\",\"text\":\"%s\"}",IsoUtc(TimeGMT()),ccy,JsonEsc(text));
   int n=ArraySize(gAlerts); ArrayResize(gAlerts,n+1); gAlerts[n]=j;
   if(n+1>30){ for(int i=0;i<n;i++) gAlerts[i]=gAlerts[i+1]; ArrayResize(gAlerts,30); }
   gDirty=true; gLastPublish=0;
}

string Mt5CalJson(){ string j="["; for(int i=0;i<ArraySize(gMt5Cal);i++) j+=(i?",":"")+gMt5Cal[i]; return j+"]"; }

string PulseJson()
{
   if(!gHasF) return "null";
   string j="{\"at\":\""+IsoUtc(gPulseAt)+"\",\"rows\":[";
   for(int c=0;c<8;c++)
   {
      double pp=fCP[c], pm=fCM[c];
      double last=(pp+pm>0 ? 100.0*pp/(pp+pm) : EMPTY_VALUE), cur=(pPlus[c]+pMinus[c]>0 ? 100.0*pPlus[c]/(pPlus[c]+pMinus[c]) : EMPTY_VALUE);
      double gain=((last!=EMPTY_VALUE && last>0 && cur!=EMPTY_VALUE) ? (cur/last-1)*100 : EMPTY_VALUE);
      string dd=""; for(int d=0;d<5;d++) dd+=StringFormat("%s[%d,%d]",(d?",":""),pDay[c][d][0],pDay[c][d][1]);
      j+=StringFormat("%s{\"ccy\":\"%s\",\"prevPlus\":%d,\"prevMinus\":%d,\"days\":[%s],\"plus\":%d,\"minus\":%d,\"lastPct\":%s,\"curPct\":%s,\"gain\":%s,\"condStatePrev\":\"%s\",\"condState\":\"%s\",\"fundPlan\":%s,\"fund\":%s}",
                      (c?",":""),CCY[c],(int)pp,(int)pm,dd,pPlus[c],pMinus[c],D2S(last,2),D2S(cur,2),D2S(gain,2),pStatePrev[c],pState[c],D2S(cFundPlan[c],4),D2S(cFund[c],4));
   }
   j+="],\"events\":[";
   for(int i=0;i<ArraySize(gPulseEv);i++) j+=(i?",":"")+gPulseEv[i];
   j+="]}";
   return j;
}

//+------------------------------------------------------------------+
//| V1.05 setup scanner (same gate as the Sunday plan, gate_dowfib)  |
//|  D1 Dow trend = bias, D1 close not beyond D1 trend-fails;        |
//|  D1 pending >=50% FULL, 38.2-50% LOW only with H1 aligned;       |
//|  >100% = check chart. ENTRY when H1 with us and H1 pullback      |
//|  50-100%, or H1 against us and H1 closes beyond its fail level.  |
//+------------------------------------------------------------------+
const double FIBP[6]={0,23.6,38.2,50,61.8,100};
// 1.13: bar time of a swing price (newest closed bar whose low/high equals it) - works with the stock DowFibEngine_v14.mqh
datetime SwingTime(const string sym,const ENUM_TIMEFRAMES tf,const double px,const bool isLow)
{
   if(px==EMPTY_VALUE || px<=0) return 0;
   double tol=SymbolInfoDouble(sym,SYMBOL_POINT)*0.5;
   int n=MathMin(Bars(sym,tf)-1,(tf==PERIOD_D1 ? 800 : 3000));
   for(int k=1;k<=n;k++){ double v=(isLow ? DFLow(sym,tf,k) : DFHigh(sym,tf,k)); if(MathAbs(v-px)<=tol) return iTime(sym,tf,k); }
   return 0;
}
// 1.13: the leg measured in the bias direction (Aamir 30-Nov). BUY: low -> high, retracement measured down from the high;
// SELL: high -> low, measured up from the low. With the trend: last HL/LH -> HH/LL; against it: the HH/LL -> best price since.
// The far end is extended to the best price reached since (incl. the forming bar), so "now" is measured against the real swing.
void BiasLeg(CDowFibEngine &e,const string sym,const ENUM_TIMEFRAMES tf,const bool buy,double &lo,double &hi,datetime &loT,datetime &hiT)
{
   lo=EMPTY_VALUE; hi=EMPTY_VALUE; loT=0; hiT=0;
   int tr=e.Trend(); if(tr==0) return;
   datetime extT=SwingTime(sym,tf,e.Extreme(),tr==-1), failT=SwingTime(sym,tf,e.FailLevel(),tr==1);
   bool with=((buy && tr==1) || (!buy && tr==-1));
   datetime start;
   if(with)
   {
      if(buy){ lo=e.FailLevel(); loT=failT; hi=e.Extreme(); hiT=extT; start=loT; }
      else   { hi=e.FailLevel(); hiT=failT; lo=e.Extreme(); loT=extT; start=hiT; }
   }
   else
   {
      if(buy){ lo=e.Extreme(); loT=extT; hi=lo; hiT=loT; start=loT; }
      else   { hi=e.Extreme(); hiT=extT; lo=hi; loT=hiT; start=hiT; }
   }
   if(start<=0) return;
   int sh=iBarShift(sym,tf,start,false); if(sh<0) return;
   if(buy){ int k=DFHighest(sym,tf,sh+1,0); if(k>=0 && DFHigh(sym,tf,k)>hi){ hi=DFHigh(sym,tf,k); hiT=iTime(sym,tf,k); } }
   else   { int k=DFLowest(sym,tf,sh+1,0);   if(k>=0 && DFLow(sym,tf,k)<lo){ lo=DFLow(sym,tf,k);  loT=iTime(sym,tf,k); } }
}
string BarsJson(const string sym,const ENUM_TIMEFRAMES tf,const int n,const int dg)
{
   MqlRates rt[]; ArraySetAsSeries(rt,false);
   int got=CopyRates(sym,tf,0,n,rt); if(got<=0) return "[]";
   string j="[";
   for(int k=0;k<got;k++) j+=StringFormat("%s[%I64d,%s,%s,%s,%s]",(k?",":""),(long)rt[k].time,DoubleToString(rt[k].open,dg),DoubleToString(rt[k].high,dg),DoubleToString(rt[k].low,dg),DoubleToString(rt[k].close,dg));
   return j+"]";
}
string LegJson(const double lo,const double hi,const datetime loT,const datetime hiT,const int dg)
{ return StringFormat("[%s,%s,%I64d,%I64d]",D2S(lo,dg),D2S(hi,dg),(long)loT,(long)hiT); }
string FibJson(const double &v[],const int dg){ string j="["; for(int k=0;k<6;k++) j+=(k?",":"")+D2S(v[k],dg); return j+"]"; }
string TrendTxt(const int t){ return t==1 ? "UP" : (t==-1 ? "DOWN" : "-"); }

bool EvalPair(const string sym,const string pair,const double score,SetupRow &r,const datetime asOf)
{
   r.pair=pair; r.sym=sym; r.score=score; r.want=(score>=0 ? "UP" : "DOWN");
   r.entry=false; r.ready=false; r.band=0; r.status="";
   CDowFibEngine d1(D1FibMin,D1Swing,D1Days,true,true,DFBreakBars,DFBreakBuf,true,true);
   CDowFibEngine h1(H1FibMin,H1Swing,H1Days,true,true,DFBreakBars,DFBreakBuf,true,true);
   bool ok1=d1.Build(sym,PERIOD_D1,asOf), ok2=h1.Build(sym,PERIOD_H1,asOf);
   r.d1Trend=TrendTxt(d1.Trend()); r.h1Trend=TrendTxt(h1.Trend());
   r.d1Fail=d1.FailLevel(); r.d1Pct=(d1.HasPending()?d1.PendingPct():0); r.d1Ext=d1.Extreme();
   r.h1Fail=h1.FailLevel(); r.h1Pct=(h1.HasPending()?h1.PendingPct():0);
   for(int k=0;k<6;k++)
   {
      r.d1F[k]=(d1.Trend()!=0 ? d1.FibLevel(FIBP[k],false) : EMPTY_VALUE);
      r.h1F[k]=(h1.Trend()!=0 ? h1.FibLevel(FIBP[k],false) : EMPTY_VALUE);
   }
   r.d1Pend=(d1.HasPending() ? d1.Pending() : EMPTY_VALUE);
   r.h1Pend=(h1.HasPending() ? h1.Pending() : EMPTY_VALUE);
   bool buyB=(r.want=="UP");
   BiasLeg(d1,sym,PERIOD_D1,buyB,r.d1Lo,r.d1Hi,r.d1LoT,r.d1HiT);
   BiasLeg(h1,sym,PERIOD_H1,buyB,r.h1Lo,r.h1Hi,r.h1LoT,r.h1HiT);
   r.d1PendT=(d1.HasPending()?SwingTime(sym,PERIOD_D1,d1.Pending(),d1.Trend()==1):0); r.h1PendT=(h1.HasPending()?SwingTime(sym,PERIOD_H1,h1.Pending(),h1.Trend()==1):0);
   r.d1FailT=SwingTime(sym,PERIOD_D1,r.d1Fail,d1.Trend()==1); r.h1FailT=SwingTime(sym,PERIOD_H1,r.h1Fail,h1.Trend()==1);
   r.bid=SymbolInfoDouble(sym,SYMBOL_BID);
   int sh=(asOf>0 ? iBarShift(sym,PERIOD_H1,asOf,false)+1 : 1);
   r.close=iClose(sym,PERIOD_H1,sh);
   double d1c=iClose(sym,PERIOD_D1,(asOf>0 ? iBarShift(sym,PERIOD_D1,asOf,false)+1 : 1));
   if(!ok1 || !ok2){ r.status="no history (open the "+sym+" H1/D1 chart once)"; return false; }
   if(r.d1Trend!=r.want){ r.status="D1 "+r.d1Trend+" (against)"; return true; }
   bool upW=(r.want=="UP");
   if(r.d1Fail>0 && ((upW && d1c<r.d1Fail) || (!upW && d1c>r.d1Fail))){ r.status="D1 closed beyond trend-fails"; return true; }
   bool h1ok=(r.h1Trend==r.want);
   double pct=r.d1Pct;
   if(pct>100){ r.status=StringFormat("D1 pending %.0f%% (>100%%, check chart)",pct); return true; }
   if(pct>=50) r.band=1.0;
   else if(pct>=38.2 && h1ok) r.band=0.5;
   else if(pct>=38.2){ r.status=StringFormat("D1 pullback %.0f%%, needs H1 reversal",pct); r.ready=true; }
   else { r.status="D1 pullback <38.2% (stretched)"; return true; }
   if(r.band==0 && !h1ok)
   {  // 38.2-50% without H1: an H1 close beyond its fail level is the reversal
      if(r.h1Fail>0 && ((upW && r.close>r.h1Fail) || (!upW && r.close<r.h1Fail))){ r.band=0.5; r.entry=true; r.status=StringFormat("ENTRY: H1 closed beyond %s (reversal), D1 pullback %.0f%% LOW",DoubleToString(r.h1Fail,(int)SymbolInfoInteger(sym,SYMBOL_DIGITS)),pct); }
      return true;
   }
   r.ready=true;
   int dg=(int)SymbolInfoInteger(sym,SYMBOL_DIGITS);
   string bandTxt=(r.band>=1 ? "FULL" : "LOW");
   if(h1ok)
   {
      if(r.h1Pct>MaxH1PullbackPct && r.h1Pct<=100) r.status=StringFormat("D1 %s ok, H1 pullback %.0f%% late (>%.1f%%, too close to SL), no entry",bandTxt,r.h1Pct,MaxH1PullbackPct);
      else if(r.h1Pct>=MinH1PullbackPct && r.h1Pct<=100){ r.entry=true; r.status=StringFormat("ENTRY: H1 pullback %.0f%%, D1 pullback %.0f%% %s",r.h1Pct,pct,bandTxt); }
      else if(r.h1Pct>100) r.status=StringFormat("D1 %s ok, H1 pending %.0f%% (>100%%, check)",bandTxt,r.h1Pct);
      else r.status=StringFormat("D1 %s ok, wait H1 pullback >=%.1f%%",bandTxt,MinH1PullbackPct);
   }
   else
   {
      if(r.h1Fail>0 && ((upW && r.close>r.h1Fail) || (!upW && r.close<r.h1Fail))){ r.entry=true; r.status=StringFormat("ENTRY: H1 closed beyond %s, D1 pullback %.0f%% %s",DoubleToString(r.h1Fail,dg),pct,bandTxt); }
      else r.status=StringFormat("D1 %s ok, wait H1 close %s %s",bandTxt,(upW?"above":"below"),DoubleToString(r.h1Fail,dg));
   }
   return true;
}

void ScanAll(const bool force)
{
   if(ArraySize(gPairs)==0 || !IsTradeWeek()) return;
   string ref=""; for(int i=0;i<ArraySize(gPairs);i++) if(gPairs[i].sym!=""){ ref=gPairs[i].sym; break; }
   if(ref=="") return;
   datetime bar=iTime(ref,PERIOD_H1,0);
   if(!force && bar==gLastScanBar) return;
   gLastScanBar=bar;
   SetupRow prev[]; ArrayResize(prev,ArraySize(gSetups)); for(int i=0;i<ArraySize(gSetups);i++) prev[i]=gSetups[i];
   ArrayResize(gSetups,0);
   int nEntry=0;
   for(int i=0;i<ArraySize(gPairs);i++)
   {
      if(gPairs[i].sym=="") continue;
      bool sl=IsShort(gPairs[i].tier);
      bool cv=(MathAbs(gPairs[i].score)>=ScanMinScore);
      if(!sl && !cv) continue;                 // 1.07: shortlist always scanned; others only with |score| >= ScanMinScore
      SetupRow r;
      EvalPair(gPairs[i].sym,gPairs[i].pair,gPairs[i].score,r,0);
      r.shortl=sl; r.conv=cv;
      r.since=TimeGMT();
      bool was=false;
      for(int k=0;k<ArraySize(prev);k++) if(prev[k].pair==r.pair && prev[k].want==r.want){ if(prev[k].entry && r.entry) r.since=prev[k].since; was=prev[k].entry; if(!r.entry && prev[k].ready==r.ready && prev[k].status==r.status) r.since=prev[k].since; break; }
      if(!was && r.entry && GlobalVariableCheck(GvName(r.pair,"e"+r.want))) was=true;   // already alerted before a restart
      if(r.entry) GlobalVariableSet(GvName(r.pair,"e"+r.want),1); else if(GlobalVariableCheck(GvName(r.pair,"e"+r.want))) GlobalVariableDel(GvName(r.pair,"e"+r.want));
      int m=ArraySize(gSetups); ArrayResize(gSetups,m+1); gSetups[m]=r;
      if(r.entry && r.conv) nEntry++;
      if(r.entry && !was && !r.conv)
      {
         string bias=(r.want=="UP" ? "BUY" : "SELL");
         string msg=StringFormat("%s %s at entry but live score %+.1f is below %.0f (low conviction): %s",r.pair,bias,r.score,ScanMinScore,r.status);
         AddAlert("info",r.pair,msg);
         gDirty=true;
      }
      else if(r.entry && !was)
      {
         string bias=(r.want=="UP" ? "BUY" : "SELL");
         int dg=(int)SymbolInfoInteger(r.sym,SYMBOL_DIGITS);
         string msg=StringFormat("NEW SETUP %s %s (%s, score %+.1f): %s. SL beyond H1 %s, invalid on D1 close beyond %s.",
                                 r.pair,bias,gPairs[i].tier,r.score,r.status,DoubleToString(r.h1Fail,dg),DoubleToString(r.d1Fail,dg));
         string j=StringFormat("{\"at\":\"%s\",\"level\":\"ok\",\"pair\":\"%s\",\"text\":\"%s\"}",IsoUtc(TimeGMT()),r.pair,JsonEsc(msg));
         int n=ArraySize(gAlerts); ArrayResize(gAlerts,n+1); gAlerts[n]=j;
         if(n+1>30){ for(int a=0;a<n;a++) gAlerts[a]=gAlerts[a+1]; ArrayResize(gAlerts,30); }
         if(SetupPush) Queue(msg,true); else Print(msg);
         gDirty=true; gLastPublish=0;
      }
   }
   bool missing=false; for(int i=0;i<ArraySize(gSetups);i++) if(StringFind(gSetups[i].status,"no history")==0) missing=true;
   if(missing) gLastScanBar=0;   // history still downloading: retry on the next timer tick
   PrintFormat("Scanner: %d pairs (shortlist + |score| >= %.0f), %d entry setups",ArraySize(gSetups),ScanMinScore,nEntry);
   gDirty=true;
}

string SetupsJson()
{
   string j="[";
   for(int i=0;i<ArraySize(gSetups);i++)
   {
      SetupRow r=gSetups[i];
      int dg=(int)SymbolInfoInteger(r.sym,SYMBOL_DIGITS);
      j+=StringFormat("%s{\"pair\":\"%s\",\"bias\":\"%s\",\"score\":%s,\"entry\":%s,\"ready\":%s,\"shortlist\":%s,\"conv\":%s,\"band\":%s,\"status\":\"%s\",\"d1Trend\":\"%s\",\"d1Fail\":%s,\"d1Pct\":%s,\"h1Trend\":\"%s\",\"h1Fail\":%s,\"h1Pct\":%s,\"close\":%s,\"since\":\"%s\",\"d1Fib\":%s,\"h1Fib\":%s,\"d1Pend\":%s,\"h1Pend\":%s}",
                      (i?",":""),r.pair,(r.want=="UP"?"BUY":"SELL"),D2S(r.score,2),(r.entry?"true":"false"),(r.ready?"true":"false"),(r.shortl?"true":"false"),(r.conv?"true":"false"),D2S(r.band,2),JsonEsc(r.status),
                      r.d1Trend,D2S(r.d1Fail,dg),D2S(r.d1Pct,1),r.h1Trend,D2S(r.h1Fail,dg),D2S(r.h1Pct,1),D2S(r.close,dg),IsoUtc(r.since),FibJson(r.d1F,dg),FibJson(r.h1F,dg),D2S(r.d1Pend,dg),D2S(r.h1Pend,dg));
      // 1.13: bias-direction legs, swing times and recent bars for the dashboard chart (bar times = broker server time)
      j=StringSubstr(j,0,StringLen(j)-1)+StringFormat(",\"bid\":%s,\"d1Leg\":%s,\"h1Leg\":%s,\"d1PendT\":%I64d,\"h1PendT\":%I64d,\"d1FailT\":%I64d,\"h1FailT\":%I64d,\"srvOff\":%d,\"bars\":{\"d1\":%s,\"h1\":%s}}",
                      D2S(r.bid,dg),LegJson(r.d1Lo,r.d1Hi,r.d1LoT,r.d1HiT,dg),LegJson(r.h1Lo,r.h1Hi,r.h1LoT,r.h1HiT,dg),(long)r.d1PendT,(long)r.h1PendT,(long)r.d1FailT,(long)r.h1FailT,ServerOffset(),
                      BarsJson(r.sym,PERIOD_D1,ChartD1Bars,dg),BarsJson(r.sym,PERIOD_H1,ChartH1Bars,dg));
   }
   return j+"]";
}

// one-off: structure as of CheckAsOfUTC for all 28 pairs (compare with the Sunday TradingView read)
void RunCheck()
{
   gCheckDone=true;
   if(ArraySize(gPairs)==0) return;
   string t=CheckAsOfUTC; StringTrimLeft(t); StringTrimRight(t);
   datetime asUtc=StringToTime(t); if(asUtc<=0) return;
   datetime asSrv=asUtc+ServerOffset();
   string j="{\"asOfUtc\":\""+IsoUtc(asUtc)+"\",\"rows\":[";
   int n=0;
   for(int i=0;i<ArraySize(gPairs);i++)
   {
      string sym=gPairs[i].sym; if(sym=="") continue;
      CDowFibEngine d1(D1FibMin,D1Swing,D1Days,true,true,DFBreakBars,DFBreakBuf,true,true);
      CDowFibEngine h1(H1FibMin,H1Swing,H1Days,true,true,DFBreakBars,DFBreakBuf,true,true);
      d1.Build(sym,PERIOD_D1,asSrv); h1.Build(sym,PERIOD_H1,asSrv);
      int dg=(int)SymbolInfoInteger(sym,SYMBOL_DIGITS);
      j+=StringFormat("%s{\"pair\":\"%s\",\"d1\":[\"%s\",%s,%s,%s],\"h1\":[\"%s\",%s,%s,%s]}",(n?",":""),gPairs[i].pair,
                      TrendTxt(d1.Trend()),D2S(d1.FailLevel(),dg),D2S(d1.HasPending()?d1.PendingPct():0,1),D2S(d1.Extreme(),dg),
                      TrendTxt(h1.Trend()),D2S(h1.FailLevel(),dg),D2S(h1.HasPending()?h1.PendingPct():0,1),D2S(h1.Extreme(),dg));
      PrintFormat("Check %s as of %s UTC | D1 %s | H1 %s",gPairs[i].pair,t,d1.Describe(dg),h1.Describe(dg));
      n++;
   }
   gCheckJson=j+"]}";
   gDirty=true; gLastPublish=0;
}

//+------------------------------------------------------------------+
//| V1.14 AUTO-TRADE (OneRoyal trial, Aamir 1-Dec)                   |
//|  Checked at every H1 close for each shortlisted pair:            |
//|   1. live score still in the plan direction, |score|>=ScanMinScore|
//|   2. D1 Dow trend (v14) = bias, last D1 close not beyond D1 fails |
//|   3. TRIGGER = strong engulfing in the bias direction on a closed |
//|      H1 bar whose low (BUY) / high (SELL) sits in the H1 entry    |
//|      zone 38.2-61.8% of the H1 bias leg (same rule as dashboard). |
//|      A later close beyond its low/high cancels it.                |
//|   4. Band: D1 retracement 23.6-61.8% = FULL (RiskFullPct), any   |
//|      other D1 depth up to 100% = LOW (RiskLowPct)                 |
//|   5. Market order. SL beyond the H1 leg's 100% (Dow Fib swing)    |
//|      + SLBufferATR x H1 ATR. TP = TP_R x R, net of commission.    |
//|      Lots so that SL loss + commission = risk % of balance.      |
//|  Guards: one open trade per pair, MaxTradesPerPairWeek, max open, |
//|  no entry 3h after week open / 2h after day open, no entry        |
//|  around High news of either currency, spread cap, Friday cutoff.  |
//|  No pre-news exit (swing trades). SL/TP only.                    |
//+------------------------------------------------------------------+
CTrade   gTrade;
datetime gLastTradeBar=0, gTradeRetryAt=0, gLastFollow=0;
bool IsFollower(){ string r=AccountRole; StringToUpper(r); return r=="FOLLOWER"; }
bool IsSolo(){ string r=AccountRole; StringToUpper(r); return r=="SOLO"; }   // 1.16: independent second account (no copying)
string   gTradeLog[];                 // JSON rows for live.json
string   gTradeStat[];                // per pair status line for the panel

string TrGv(const string pair,const string k){ return "FXBT_"+gWeekId+"_"+IntegerToString(TradeMagic)+"_"+pair+"_"+k; }   // 1.24b: per magic
string TrGvOld(const string pair,const string k){ return "FXBT_"+gWeekId+"_"+pair+"_"+k; }   // pre-1.24b key (no magic)
// 1.24b: carry this week's count / last trigger over from the old terminal-wide key once
void TrGvMigrate(const string pair,const string k)
{
   if(GlobalVariableCheck(TrGv(pair,k)) || !GlobalVariableCheck(TrGvOld(pair,k))) return;
   if(GlobalVariableCheck(TrGv(pair,"mig_"+k))) return;
   GlobalVariableSet(TrGv(pair,k),GlobalVariableGet(TrGvOld(pair,k)));
   GlobalVariableSet(TrGv(pair,"mig_"+k),1);
}

// 1.24b (Aamir 4-Dec): 5ers treats hedging as a hard breach and other EAs (M1/M5 scalpers) and
// manual trades share the account. Before ANY entry look at every open position and pending
// order on the symbol, whatever its magic, and refuse if one points the other way.
bool HedgeBlocked(const string sym,const bool buy,string &why)
{
   why="";
   for(int i=PositionsTotal()-1;i>=0;i--)
   {
      ulong tk=PositionGetTicket(i); if(tk==0) continue;
      if(PositionGetString(POSITION_SYMBOL)!=sym) continue;
      bool pBuy=(PositionGetInteger(POSITION_TYPE)==POSITION_TYPE_BUY);
      if(pBuy==buy) continue;
      long mg=PositionGetInteger(POSITION_MAGIC);
      why=StringFormat("opposite %s position open (#%s, %s)",(pBuy?"BUY":"SELL"),(string)tk,(mg==0?"manual":"magic "+IntegerToString(mg)));
      return true;
   }
   for(int i=OrdersTotal()-1;i>=0;i--)
   {
      ulong tk=OrderGetTicket(i); if(tk==0) continue;
      if(OrderGetString(ORDER_SYMBOL)!=sym) continue;
      ENUM_ORDER_TYPE t=(ENUM_ORDER_TYPE)OrderGetInteger(ORDER_TYPE);
      bool oBuy =(t==ORDER_TYPE_BUY  || t==ORDER_TYPE_BUY_LIMIT  || t==ORDER_TYPE_BUY_STOP  || t==ORDER_TYPE_BUY_STOP_LIMIT);
      bool oSell=(t==ORDER_TYPE_SELL || t==ORDER_TYPE_SELL_LIMIT || t==ORDER_TYPE_SELL_STOP || t==ORDER_TYPE_SELL_STOP_LIMIT);
      if(buy ? !oSell : !oBuy) continue;
      long mg=OrderGetInteger(ORDER_MAGIC);
      why=StringFormat("opposite %s pending order (#%s, %s)",(oBuy?"BUY":"SELL"),(string)tk,(mg==0?"manual":"magic "+IntegerToString(mg)));
      return true;
   }
   return false;
}

// Ccy cap (Aamir 31-Dec): no more than MaxPerCurrency open positions (plus pending orders) may hold
// the same currency on the whole account - every EA and manual trades, either direction. Only the
// 28 major FX pairs count (gold, indices etc. are ignored). 0 = off.
bool CcyIsMajor(const string c){ return StringFind(",AUD,CAD,CHF,EUR,GBP,JPY,NZD,USD,",","+c+",")>=0; }
bool CcySplit(const string sym,string &b,string &q)
{
   string s=sym; StringToUpper(s); if(StringLen(s)<6) return false;
   b=StringSubstr(s,0,3); q=StringSubstr(s,3,3);
   return CcyIsMajor(b) && CcyIsMajor(q) && b!=q;
}
bool CcyCapBlocked(const string sym,string &why)
{
   why=""; if(MaxPerCurrency<=0) return false;
   string b,q; if(!CcySplit(sym,b,q)) return false;
   int nb=0, nq=0; string lb="", lq="";
   for(int i=PositionsTotal()-1;i>=0;i--)
   {
      ulong tk=PositionGetTicket(i); if(tk==0) continue;
      string s=PositionGetString(POSITION_SYMBOL), pb, pq; if(!CcySplit(s,pb,pq)) continue;
      string tag=StringSubstr(s,0,6)+(PositionGetInteger(POSITION_TYPE)==POSITION_TYPE_BUY?" buy":" sell");
      if(pb==b || pq==b){ nb++; lb+=(lb==""?"":", ")+tag; }
      if(pb==q || pq==q){ nq++; lq+=(lq==""?"":", ")+tag; }
   }
   for(int i=OrdersTotal()-1;i>=0;i--)
   {
      ulong tk=OrderGetTicket(i); if(tk==0) continue;
      string s=OrderGetString(ORDER_SYMBOL), pb, pq; if(!CcySplit(s,pb,pq)) continue;
      string tag=StringSubstr(s,0,6)+" pending";
      if(pb==b || pq==b){ nb++; lb+=(lb==""?"":", ")+tag; }
      if(pb==q || pq==q){ nq++; lq+=(lq==""?"":", ")+tag; }
   }
   if(nb>=MaxPerCurrency){ why=StringFormat("%s already in %d open trade(s): %s",b,nb,lb); return true; }
   if(nq>=MaxPerCurrency){ why=StringFormat("%s already in %d open trade(s): %s",q,nq,lq); return true; }
   return false;
}

int OpenOurs(const string sym,int &total)
{
   int n=0; total=0;
   for(int i=PositionsTotal()-1;i>=0;i--)
   {
      ulong tk=PositionGetTicket(i); if(tk==0) continue;
      if(PositionGetInteger(POSITION_MAGIC)!=TradeMagic) continue;
      total++;
      if(PositionGetString(POSITION_SYMBOL)==sym) n++;
   }
   return n;
}

//+------------------------------------------------------------------+
//| 1.26 (Aamir 7-Dec): rollover SL lift. Swing trades held over the  |
//| daily close lose their SL to the rollover spread spike. From      |
//| RollSLBeforeMin before the close (server midnight, Mon-Thu; never |
//| Friday, so the SL stays on over the weekend) until DayOpenCoolMin |
//| after the open, the broker SL is removed (real SL kept in a      |
//| terminal Global Variable FXRS_<ticket>, survives restarts). After |
//| the window the SL goes back; if price is already past it, the    |
//| trade is closed at market. Tight pairs (RollSLSkipPairs) keep SL. |
//| No SL protection in the window if the terminal is offline.       |
//+------------------------------------------------------------------+

// 1.40 (31-Dec): a trade of this EA with NO SL outside the rollover window and no saved
// rollover key (e.g. the terminal Global Variables were lost on a VPS move / restart, or the SL was
// cleared by hand) is NOT changed - it only raises one alert per ticket per day, with the SL the
// trade was opened with, so it can be set by hand.
void NoSLWarn(const ulong tk,const string pair,const int dg)
{
   static string done="";
   MqlDateTime m; TimeToStruct(TimeTradeServer(),m);
   string id=StringFormat("|%I64u_%d%02d%02d|",tk,m.year,m.mon,m.day);
   if(StringFind(done,id)>=0) return;
   done+=id; if(StringLen(done)>4000) done=id;
   double open_sl=0;
   if(HistorySelectByPosition(tk))
      for(int d=0;d<HistoryDealsTotal();d++){ ulong dl=HistoryDealGetTicket(d); if(dl>0 && HistoryDealGetInteger(dl,DEAL_ENTRY)==DEAL_ENTRY_IN){ open_sl=HistoryDealGetDouble(dl,DEAL_SL); break; } }
   if(!PositionSelectByTicket(tk)) return;
   string msg=StringFormat("%s %s #%I64u has NO STOP LOSS after the rollover window (no saved SL found; SL at entry was %s). Please set it by hand.",AccountLabel,pair,tk,(open_sl>0 ? DoubleToString(open_sl,dg) : "unknown"));
   Print(msg); TradeAlert(pair,msg);
}

bool RollWindow()
{
   MqlDateTime m; TimeToStruct(TimeTradeServer(),m);
   int mins=m.hour*60+m.min;
   if(m.day_of_week>=1 && m.day_of_week<=4 && mins>=1440-RollSLBeforeMin) return true;   // before the close, Mon-Thu
   if(m.day_of_week>=1 && m.day_of_week<=5 && mins<DayOpenCoolMin) return true;           // after the open (cooling)
   return false;
}
bool RollSkip(const string sym)
{
   string pr=StringSubstr(sym,0,6); StringToUpper(pr);
   string lst=","+RollSLSkipPairs+","; StringToUpper(lst); StringReplace(lst," ","");
   return StringFind(lst,","+pr+",")>=0;
}
double RollRealSL(const ulong tk){ string k="FXRS_"+IntegerToString((long)tk); return GlobalVariableCheck(k) ? GlobalVariableGet(k) : 0; }
void RollSLGuard()
{
   if(!RollSLOff) return;
   bool win=RollWindow();
   static datetime lastClean=0;
   for(int i=PositionsTotal()-1;i>=0;i--)
   {
      ulong tk=PositionGetTicket(i); if(tk==0 || PositionGetInteger(POSITION_MAGIC)!=TradeMagic) continue;
      string sym=PositionGetString(POSITION_SYMBOL), pair=StringSubstr(sym,0,6), key="FXRS_"+IntegerToString((long)tk);
      double sl=PositionGetDouble(POSITION_SL), tp=PositionGetDouble(POSITION_TP);
      bool buy=(PositionGetInteger(POSITION_TYPE)==POSITION_TYPE_BUY);
      int dg=(int)SymbolInfoInteger(sym,SYMBOL_DIGITS);
      if(!SymbolInfoInteger(sym,SYMBOL_TRADE_MODE)) continue;
      gTrade.SetExpertMagicNumber((ulong)TradeMagic);
      gTrade.SetDeviationInPoints(SlippagePoints);
      if(win)
      {
         if(sl<=0 || GlobalVariableCheck(key) || RollSkip(sym)) continue;
         if(gTrade.PositionModify(tk,0,tp))
         {
            GlobalVariableSet(key,sl);
            string msg=StringFormat("%s %s: SL %s removed for the daily rollover, goes back after the day-open cooling",AccountLabel,pair,DoubleToString(sl,dg));
            Print(msg); TradeNote(pair,"in trade, SL off for rollover (real SL "+DoubleToString(sl,dg)+")"); gLastPublish=0;
         }
         else PrintFormat("RollSL %s: SL removal failed %u %s",pair,gTrade.ResultRetcode(),gTrade.ResultRetcodeDescription());
      }
      else if(GlobalVariableCheck(key))
      {
         double real=NormalizeDouble(GlobalVariableGet(key),dg);
         if(sl>0){ GlobalVariableDel(key); continue; }          // SL already set again (by hand): leave it
         MqlTick t; if(!SymbolInfoTick(sym,t)) continue;
         double stops=SymbolInfoInteger(sym,SYMBOL_TRADE_STOPS_LEVEL)*SymbolInfoDouble(sym,SYMBOL_POINT);
         bool past=(buy ? t.bid<=real+stops : t.ask>=real-stops);
         if(past)
         {
            if(gTrade.PositionClose(tk))
            {
               GlobalVariableDel(key);
               string msg=StringFormat("%s %s closed at market after the rollover: price %s already past the SL %s",AccountLabel,pair,DoubleToString(buy?t.bid:t.ask,dg),DoubleToString(real,dg));
               Print(msg); TradeAlert(pair,msg); gLastPublish=0;
            }
            else PrintFormat("RollSL %s: close failed %u %s",pair,gTrade.ResultRetcode(),gTrade.ResultRetcodeDescription());
         }
         else if(gTrade.PositionModify(tk,real,tp))
         {
            GlobalVariableDel(key);
            PrintFormat("%s %s: SL %s back on after the rollover",AccountLabel,pair,DoubleToString(real,dg));
            TradeNote(pair,"in trade, SL back on ("+DoubleToString(real,dg)+")"); gLastPublish=0;
         }
         else PrintFormat("RollSL %s: SL restore failed %u %s, retrying",pair,gTrade.ResultRetcode(),gTrade.ResultRetcodeDescription());
      }
      else if(sl<=0) NoSLWarn(tk,pair,dg);   // 1.40: no SL, no rollover key -> alert only
   }
   if(TimeGMT()-lastClean>3600)   // drop keys of trades that have closed
   {
      lastClean=TimeGMT();
      for(int g=GlobalVariablesTotal()-1;g>=0;g--)
      {
         string nm=GlobalVariableName(g); if(StringFind(nm,"FXRS_")!=0) continue;
         ulong tk=(ulong)StringToInteger(StringSubstr(nm,5));
         if(!PositionSelectByTicket(tk)) GlobalVariableDel(nm);
      }
   }
}

bool InCooling(const string sym)
{
   datetime now=TimeTradeServer();
   datetime d0=iTime(sym,PERIOD_D1,0); if(d0<=0) return true;
   MqlDateTime m; TimeToStruct(now,m);
   // first D1 bar of the week = week open (Monday, or Sunday on some servers)
   datetime w0=iTime(sym,PERIOD_W1,0);
   datetime wOpen=d0; int k=0;
   while(k<3){ datetime t=iTime(sym,PERIOD_D1,k); if(t<=0 || t<w0) break; wOpen=t; k++; }
   if(now-wOpen < WeekOpenCoolMin*60) return true;
   if(now-d0 < DayOpenCoolMin*60) return true;
   return false;
}

bool NewsNear(const string pair,string &why)
{
   if(NewsBlockMin<=0) return false;
   string b=StringSubstr(pair,0,3), q=StringSubstr(pair,3,3);
   for(int i=0;i<ArraySize(gNews);i++)
   {
      if(gNews[i].impact!="High") continue;
      if(gNews[i].ccy!=b && gNews[i].ccy!=q) continue;
      if(MathAbs((double)(TimeGMT()-gNews[i].tUtc)) <= NewsBlockMin*60.0){ why=gNews[i].ccy+" "+gNews[i].name; return true; }
   }
   return false;
}

// leg in the bias direction (same as dashboard biasLeg for H1 / D1 with the trend)
struct TrLeg { double lo, hi; datetime loT, hiT; bool ok; };
TrLeg LegOf(CDowFibEngine &e,const string sym,const ENUM_TIMEFRAMES tf,const bool buy)
{
   TrLeg L; double lo,hi; datetime loT,hiT;
   BiasLeg(e,sym,tf,buy,lo,hi,loT,hiT);
   L.lo=lo; L.hi=hi; L.loT=loT; L.hiT=hiT;
   L.ok=(L.lo!=EMPTY_VALUE && L.hi!=EMPTY_VALUE && L.hi>L.lo);
   return L;
}
double RetOf(const TrLeg &L,const bool buy,const double px){ return (buy ? (L.hi-px)/(L.hi-L.lo) : (px-L.lo)/(L.hi-L.lo))*100.0; }
// 1.29 COUNTER-TREND leg (same as the dashboard's H1 Fib when the trend is against the bias):
// BUY: lowest closed-H1 low since the bias leg's swing high (L.hiT), then the highest high after it. SELL mirrored.
TrLeg CounterLeg(const string sym,const TrLeg &L,const bool buy,const double atr,string &note)
{
   TrLeg C; C.ok=false; C.lo=EMPTY_VALUE; C.hi=EMPTY_VALUE; C.loT=0; C.hiT=0; note="";
   datetime T=(buy ? L.hiT : L.loT); if(T<=0){ note="no H1 swing yet"; return C; }
   int shT=iBarShift(sym,PERIOD_H1,T,false); if(shT<1){ note="H1 swing just formed"; return C; }
   int k=(buy ? DFLowest(sym,PERIOD_H1,shT,1) : DFHighest(sym,PERIOD_H1,shT,1));   // closed bars from the swing to the last close
   if(k<2){ note="no bounce in the bias direction yet"; return C; }
   int j=(buy ? DFHighest(sym,PERIOD_H1,k-1,1) : DFLowest(sym,PERIOD_H1,k-1,1));
   if(j<1){ note="no bounce in the bias direction yet"; return C; }
   if(buy){ C.lo=DFLow(sym,PERIOD_H1,k); C.loT=iTime(sym,PERIOD_H1,k); C.hi=DFHigh(sym,PERIOD_H1,j); C.hiT=iTime(sym,PERIOD_H1,j); }
   else   { C.hi=DFHigh(sym,PERIOD_H1,k); C.hiT=iTime(sym,PERIOD_H1,k); C.lo=DFLow(sym,PERIOD_H1,j); C.loT=iTime(sym,PERIOD_H1,j); }
   if(!(C.hi>C.lo)){ note="no bias-direction H1 swing"; return C; }
   if(atr>0 && C.hi-C.lo<CounterMinATR*atr){ note=StringFormat("bias-direction H1 swing only %.1f ATR",(C.hi-C.lo)/atr); return C; }
   C.ok=true; return C;
}

// port of app.js reversalInfo(): latest valid STRONG engulfing in the zone since the pullback began.
// returns closed-bar shift of the trigger (1 = last closed bar), 0 = none; x = its low (BUY) / high (SELL)
int StrongEngulf(const string sym,const ENUM_TIMEFRAMES tf,const TrLeg &L,const bool buy,const double zLo,const double zHi,double &x,double &at,string &note)
{
   note="";
   datetime T=(buy ? L.hiT : L.loT); if(T<=0){ note="no swing time"; return 0; }
   int shT=iBarShift(sym,tf,T,false); if(shT<1){ note="pullback just started"; return 0; }
   int n=MathMin(shT+22,Bars(sym,tf)-1);
   MqlRates r[]; ArraySetAsSeries(r,false);
   int got=CopyRates(sym,tf,1,n,r); if(got<3){ note="no bars"; return 0; }   // closed bars only, oldest first
   DFFixRates(r,tf);   // 1.27
   int start=-1; for(int i=0;i<got;i++) if(r[i].time>=T){ start=i; break; }
   if(start<0) return 0;
   int sI=-1, fI=-1; double sX=0, sAt=0, fX=0; bool failed=false;
   for(int i=MathMax(start+1,1);i<got;i++)
   {
      double bo=r[i].open, bc=r[i].close, qo=r[i-1].open, qc=r[i-1].close;
      int aI=(sI>=0 ? sI : fI); double aX=(sI>=0 ? sX : fX);
      if(aI>=0 && (buy ? bc<aX : bc>aX)){ sI=-1; fI=-1; failed=true; continue; }
      if(sI>=0) continue;
      if(!(buy ? (bc>bo && qc<qo) : (bc<bo && qc>qo))) continue;
      if(!(buy ? (bo<=qc && bc>=qo) : (bo>=qc && bc<=qo))) continue;
      double sum=0; int c=0; for(int k=MathMax(0,i-20);k<i;k++){ sum+=MathAbs(r[k].close-r[k].open); c++; }
      double avg=(c>0 ? sum/c : 0);
      double xx=(buy ? MathMin(r[i].low,r[i-1].low) : MathMax(r[i].high,r[i-1].high));
      double a=RetOf(L,buy,xx);
      if(a<zLo || a>zHi) continue;
      bool strong=((buy ? bc>r[i-1].high : bc<r[i-1].low) && MathAbs(bc-bo)>=avg);
      if(fI<0){ fI=i; fX=xx; }
      if(strong){ sI=i; sX=xx; sAt=a; }
   }
   if(sI<0){ note=(fI>=0 ? "engulfing in zone, not strong yet" : (failed ? "earlier trigger failed, waiting for a new one" : "no engulfing in zone yet")); return 0; }
   x=sX; at=sAt;
   return got-sI;          // r[got-1] is shift 1
}

// 1.17 FIB-BREAK (Aamir 2-Dec). BUY: after the H1 swing high, track the deepest pullback (wick).
// Once it is inside zLo..zHi, an H1 candle whose BODY closes above the next Fib level back toward the
// trend (the level just above the deepest point) is the trigger; entry at the next H1 open.
// SL ref = the Fib level just past the deepest point (61.8 for a 55% low, 50 for a 45% low).
// 1.36 (Aamir 22-Dec): levels moved one step toward the trend. Deepest 38.2-50%: close back beyond 23.6, SL ref 38.2;
// deepest 50-61.8%: close back beyond 38.2, SL ref 50; deepest 61.8-78.6% (mentor USDJPY example): close back beyond 50,
// SL ref 61.8; touching FibBreakLatePct (78.6) = late (input FibBreakShallow; false = the 1.17-1.35 levels above).
// A pullback deeper than zHi kills the setup (late). A later close beyond the SL ref cancels a trigger
// (1.36: with the shallow levels a wick beyond the SL ref also cancels it, as that price would have hit the SL).
// returns closed-bar shift of the trigger (1 = last closed bar), 0 = none; slPx = SL reference price
int FibBreak(const string sym,const ENUM_TIMEFRAMES tf,const TrLeg &L,const bool buy,const double zLo,const double zHi,double &slPx,double &at,string &note)
{
   note="";
   static double LV[6]={23.6,38.2,50.0,61.8,78.6,100.0};
   datetime T=(buy ? L.hiT : L.loT); if(T<=0){ note="no swing time"; return 0; }
   int shT=iBarShift(sym,tf,T,false); if(shT<1){ note="pullback just started"; return 0; }
   int n=MathMin(shT+2,Bars(sym,tf)-1);
   MqlRates r[]; ArraySetAsSeries(r,false);
   int got=CopyRates(sym,tf,1,n,r); if(got<2){ note="no bars"; return 0; }
   DFFixRates(r,tf);   // 1.27
   int start=-1; for(int i=0;i<got;i++) if(r[i].time>=T){ start=i; break; }
   if(start<0) return 0;
   double rng=L.hi-L.lo; if(rng<=0) return 0;
   double deep=0; int tI=-1; double tSl=0, tAt=0;
   for(int i=start;i<got;i++)
   {
      double d=RetOf(L,buy,(buy ? r[i].low : r[i].high));
      if(d>deep) deep=d;
      if(FibBreakShallow ? deep>=zHi : deep>zHi){ note=StringFormat("pullback %.0f%% deeper than %.1f%%, late",deep,zHi); return 0; }
      if(tI>=0 && (buy ? r[i].close<tSl : r[i].close>tSl)){ tI=-1; }          // closed back beyond the SL level: cancel
      if(tI>=0 && FibBreakShallow && (buy ? r[i].low<tSl : r[i].high>tSl)){ tI=-1; }   // 1.36: wick through the SL level: cancel
      if(deep<zLo) continue;
      double nx=-1, sv=-1;
      for(int k=5;k>=0;k--) if(LV[k]<deep){ nx=LV[k]; break; }
      for(int k=0;k<6;k++) if(LV[k]>=deep){ sv=LV[k]; break; }
      if(FibBreakShallow)                                                    // 1.36: one level shallower each
      {
         sv=-1; nx=-1;
         for(int k=5;k>=0;k--) if(LV[k]<=deep){ sv=LV[k]; if(k>0) nx=LV[k-1]; break; }
      }
      if(nx<0 || sv<0) continue;
      double nxPx=(buy ? L.hi-rng*nx/100.0 : L.lo+rng*nx/100.0);
      double svPx=(buy ? L.hi-rng*sv/100.0 : L.lo+rng*sv/100.0);
      bool body=(buy ? (r[i].close>nxPx && r[i].close>r[i].open) : (r[i].close<nxPx && r[i].close<r[i].open));
      bool prevIn=(i==0 ? true : (buy ? r[i-1].close<=nxPx : r[i-1].close>=nxPx));
      if(body && prevIn){ tI=i; tSl=svPx; tAt=deep; }
   }
   if(tI<0){ note=(deep>=zLo ? StringFormat("in zone (deepest %.0f%%), waiting for H1 body close beyond the next Fib level",deep) : StringFormat("pullback %.0f%%, not in the %.1f-%.1f%% zone yet",deep,zLo,zHi)); return 0; }
   slPx=tSl; at=tAt;
   return got-tI;
}

// 1.34 GOLDEN TRADE (mentor GBPUSD video, Aamir 21-Dec). Levels = every Daily HL / LH the D1 engine marked
// (HistCount, old trends too). BUY: an HL (side +1) whose FIRST H1 wick below it (after the day it was marked)
// is followed within GoldenWindowBars by an H1 candle that closes back above it as a strong bullish engulfing
// (close > open, close above the previous candle's body, body >= GoldenBodyATR x ATR14 of the previous bars).
// Only the first qualifying candle counts. SELL mirrored on an LH. Returns the closed-bar shift (1..maxAge) of
// the most recent trigger, 0 = none; ext = sweep extreme (lowest low / highest high from the sweep to the trigger).
int GoldenTrigger(const string sym,const bool buy,CDowFibEngine &d1,const int maxAge,double &ext,string &tx,double &lvl,datetime &swT)
{
   int side=(buy ? 1 : -1);
   if(d1.Trend()==side){ tx="D1 with the bias (golden = against the D1 trend only)"; return 0; }
   int nl=d1.HistCount();
   if(nl==0){ tx="no Daily HL / LH"; return 0; }
   datetime from=d1.HistConf(0);
   for(int k=1;k<nl;k++) if(d1.HistConf(k)<from) from=d1.HistConf(k);
   MqlRates r[]; ArraySetAsSeries(r,false);
   int got=CopyRates(sym,PERIOD_H1,from,TimeCurrent(),r);
   if(got<50){ tx="no H1 history"; return 0; }
   DFFixRates(r,PERIOD_H1);
   int last=got-2;                                                       // newest CLOSED bar (got-1 = forming)
   if(last<20){ tx="no H1 history"; return 0; }
   int win=MathMax(GoldenWindowBars,1);
   int bestJ=-1; double bestE=0, bestL=0; datetime bestS=0; int cand=0;
   for(int k=0;k<nl;k++)
   {
      if(d1.HistSide(k)!=side) continue;
      double L=d1.HistPrice(k); if(L<=0) continue;
      datetime av=d1.HistConf(k)+86400;                                  // from the day after it was marked
      int i0=0; while(i0<=last && r[i0].time<av) i0++;
      if(i0==0 || i0>last) continue;                                     // H1 data must start before the level
      int s=-1;
      for(int i=i0;i<=last;i++){ if(buy ? r[i].low<L : r[i].high>L){ s=i; break; } }
      if(s<0) continue;                                                  // never swept yet
      if(last-s>win+maxAge) continue;                                    // first sweep too long ago
      cand++;
      double ex=(buy ? r[s].low : r[s].high);
      for(int i=s;i<=MathMin(last,s+win-1);i++)
      {
         ex=(buy ? MathMin(ex,r[i].low) : MathMax(ex,r[i].high));
         double o=r[i].open, c=r[i].close, po=r[i-1].open, pc=r[i-1].close;
         if(buy ? c<=L : c>=L) continue;
         double sum=0; int na=0;
         for(int q=i-14;q<i;q++){ if(q<1) continue; double tr=MathMax(r[q].high,r[q-1].close)-MathMin(r[q].low,r[q-1].close); sum+=tr; na++; }
         double atr=(na>0 ? sum/na : 0);
         bool eng=(buy ? (c>o && c>MathMax(po,pc)) : (c<o && c<MathMin(po,pc)));
         if(!eng || MathAbs(c-o)<GoldenBodyATR*atr) continue;
         if(i>bestJ){ bestJ=i; bestE=ex; bestL=L; bestS=r[s].time; }
         break;                                                          // only the first qualifying close back
      }
   }
   if(bestJ<0){ tx=(cand>0 ? StringFormat("%d fresh Daily level(s) swept, no strong engulfing close back",cand) : "no fresh Daily HL / LH swept"); return 0; }
   int sh=last-bestJ+1;
   if(sh>maxAge){ tx="golden close back too old"; return 0; }
   ext=bestE; lvl=bestL; swT=bestS; tx="D1 old level";
   return sh;
}

// 1.18 H1 Alligator at closed bar 'shift': lips(5,sh3) > teeth(8,sh5) > jaw(13,sh8) for BUY (reverse for SELL)
bool AlligatorOpen(const string sym,const int shift,const bool buy)
{
   int N=400;
   MqlRates r[]; ArraySetAsSeries(r,false);
   int got=CopyRates(sym,PERIOD_H1,shift,N,r); if(got<60) return false;     // oldest first, r[got-1] = bar 'shift'
   double j=0,t=0,l=0, jv[],tv[],lv[]; ArrayResize(jv,got); ArrayResize(tv,got); ArrayResize(lv,got);
   for(int i=0;i<got;i++)
   {
      double m=(r[i].high+r[i].low)/2.0;
      if(i==0){ j=m; t=m; l=m; } else { j=(j*12.0+m)/13.0; t=(t*7.0+m)/8.0; l=(l*4.0+m)/5.0; }
      jv[i]=j; tv[i]=t; lv[i]=l;
   }
   int e=got-1;
   double J=jv[e-8], T=tv[e-5], L=lv[e-3];
   return (buy ? (L>T && T>J) : (L<T && T<J));
}

// 1.18 H1 FLIP: closed-bar shift (1..maxAge) where the H1 Dow trend turned to the bias side, 0 = none.
// trend after bar k = engine built from bars closed by the open of bar k-1.
int TrendAfter(const string sym,const int k)
{
   CDowFibEngine e(H1FibMin,H1Swing,H1Days,true,true,DFBreakBars,DFBreakBuf,true,true);
   e.SetBroken(FlipCtBroken);                                                    // 1.32
   datetime asOf=iTime(sym,PERIOD_H1,k-1); if(asOf<=0) return 0;
   if(!e.Build(sym,PERIOD_H1,asOf)) return 0;
   return e.Trend();
}
int FlipBar(const string sym,const bool buy,const int maxAge,string &note)
{
   int side=(buy?1:-1);
   int tPrev=TrendAfter(sym,1);
   if(tPrev!=side){ note="H1 trend not with bias, waiting for H1 flip"; return 0; }
   for(int k=1;k<=maxAge;k++)
   {
      int tBefore=TrendAfter(sym,k+1);
      if(tBefore==-side) return k;
      if(tBefore!=side) break;
   }
   note="H1 already with bias (no fresh flip)";
   return 0;
}

double LossPerLot(const string sym,const double dist)
{
   double ts=SymbolInfoDouble(sym,SYMBOL_TRADE_TICK_SIZE), tv=SymbolInfoDouble(sym,SYMBOL_TRADE_TICK_VALUE_LOSS);
   if(tv<=0) tv=SymbolInfoDouble(sym,SYMBOL_TRADE_TICK_VALUE);
   if(ts<=0 || tv<=0) return 0;
   return dist/ts*tv;
}

string gLiveTag="";                    // 1.31: "LIVE ADD BUY: " while AutoTrade looks at a live pick
void TradeNote(const string pair,const string st0)
{
   string st=gLiveTag+st0;
   int n=ArraySize(gTradeStat);
   for(int i=0;i<n;i++) if(StringFind(gTradeStat[i],pair+" ")==0){ gTradeStat[i]=pair+" "+st; return; }
   ArrayResize(gTradeStat,n+1); gTradeStat[n]=pair+" "+st;
}

// 1.38: Investogenie part (sign x tier, 0 inside the dead-band)
double InvPart(const double L)
{
   double a=MathAbs(L); if(a<gFS[0]) return 0;
   return Sgn(L)*(a<gFS[1] ? gFS[4] : (a<gFS[2] ? gFS[5] : (a<gFS[3] ? gFS[6] : gFS[7])));
}
// 1.38: Latest or the given Conditional net confirms the Investogenie direction
bool InvConfirmed(const int c,const double condNet)
{
   double s=Sgn(fInv[c]); if(MathAbs(fInv[c])<gFS[0]) return false;
   return (fLat[c]!=0 && Sgn(fLat[c])==s) || (condNet!=0 && Sgn(condNet)==s);
}
// 1.38: STRONG label side: +1 STRONG BUY, -1 STRONG SELL, 0 other (|chg| >= 10, Latest and live Conditional both confirm)
int StrongSide(const int c)
{
   if(c<0 || !gHasF || MathAbs(fInv[c])<gFS[1]) return 0;
   double s=Sgn(fInv[c]), cn=pPlus[c]-pMinus[c];
   return (fLat[c]!=0 && Sgn(fLat[c])==s && cn!=0 && Sgn(cn)==s) ? (int)s : 0;
}
bool StrongPair(const string pair,const bool buy)
{
   int b=StrongSide(CcyIdx(StringSubstr(pair,0,3))), q=StrongSide(CcyIdx(StringSubstr(pair,3,3)));
   return buy ? (b==1 && q==-1) : (b==-1 && q==1);
}
// 1.37: live fundamental bias of a currency: +1 buy, -1 sell, 0 neutral (live Fund score, x100, vs FundNeutralPts)
int FundSide(const string ccy)
{
   int c=CcyIdx(ccy); if(c<0) return 0;
   double v=100.0*cFund[c];
   return (v>=FundNeutralPts ? 1 : (v<=-FundNeutralPts ? -1 : 0));
}
string FundSideTx(const int s){ return (s>0 ? "buy" : (s<0 ? "sell" : "neutral")); }
// 1.37 (Aamir 24-Dec): true only when the trade is fully opposite: BUY = buying a sell-bias base against a buy-bias quote
bool FundOpposes(const string pair,const bool buy,string &tx)
{
   string b=StringSubstr(pair,0,3), q=StringSubstr(pair,3,3);
   int sb=FundSide(b), sq=FundSide(q);
   int cb=CcyIdx(b), cq=CcyIdx(q);
   tx=StringFormat("%s %s %+.0f, %s %s %+.0f",b,FundSideTx(sb),(cb>=0 ? 100.0*cFund[cb] : 0),q,FundSideTx(sq),(cq>=0 ? 100.0*cFund[cq] : 0));
   return (buy ? (sb<0 && sq>0) : (sb>0 && sq<0));
}

void AutoTrade()
{
   if(!AutoTradeOn || ArraySize(gPairs)==0 || !IsTradeWeek()) return;
   string ref=""; for(int i=0;i<ArraySize(gPairs);i++) if(gPairs[i].sym!=""){ ref=gPairs[i].sym; break; }
   if(ref=="") return;
   // week lock: only the plan's own week
   string ws=gWeekId, we=gWeekEnd; StringReplace(ws,"-","."); StringReplace(we,"-",".");
   datetime wS=StringToTime(ws+" 00:00")-5*3600-12*3600, wE=StringToTime(we+" 23:59")-5*3600;   // plan Monday (PKT) minus 12h .. plan Friday end (PKT)
   if(TimeGMT()<wS || TimeGMT()>wE){ return; }
   MqlDateTime g; TimeToStruct(TimeGMT(),g);
   if(g.day_of_week==5 && g.hour>=FridayCutoffUTC) return;
   if(!TerminalInfoInteger(TERMINAL_TRADE_ALLOWED) || !MQLInfoInteger(MQL_TRADE_ALLOWED)){ static bool w=false; if(!w){ Print("AutoTrade: Algo Trading is off in the terminal / EA settings, no orders sent"); w=true; } return; }
   datetime bar=iTime(ref,PERIOD_H1,0);
   if(bar==gLastTradeBar && (gTradeRetryAt==0 || TimeGMT()<gTradeRetryAt)) return;
   bool retry=false;
   for(int i=0;i<ArraySize(gPairs);i++)
   {
      PairRow p=gPairs[i];
      gLiveTag="";
      if(p.sym=="") continue;
      bool planned=(IsShort(p.tier) && (TradeWatchPairs || p.tier=="TRADE"));
      string nowDir=(p.score>=0 ? "BUY" : "SELL");
      string live="";                                                              // 1.31: "ADD" / "SWAP" = live Pulse + Macro + News pick
      if(!planned)
      {
         if(!UseLiveAdds || MathAbs(p.score)<ScanMinScore) continue;
         live="ADD"; p.bias=nowDir;
      }
      else if(nowDir!=p.bias)
      {
         if(!UseLiveSwaps || MathAbs(p.score)<ScanMinScore){ TradeNote(p.pair,"live bias flipped, no trade"); continue; }
         live="SWAP"; p.bias=nowDir;
      }
      if(MathAbs(p.score)<ScanMinScore){ TradeNote(p.pair,StringFormat("score %+.1f below %.0f",p.score,ScanMinScore)); continue; }
      bool buy=(p.bias=="BUY");
      gLiveTag=(live!="" ? StringFormat("LIVE %s %s (Sunday %+.1f): ",live,p.bias,p.planScore) : "");
      int tot=0; if(OpenOurs(p.sym,tot)>0){ TradeNote(p.pair,"in trade"); continue; }
      string fbx="";
      if(BlockOppositeFund && FundOpposes(p.pair,buy,fbx)){ TradeNote(p.pair,"against fundamental bias ("+fbx+"), no trade"); continue; }
      TrGvMigrate(p.pair,"n"); TrGvMigrate(p.pair,"t");
      int done=(GlobalVariableCheck(TrGv(p.pair,"n")) ? (int)GlobalVariableGet(TrGv(p.pair,"n")) : 0);
      if(done>=MaxTradesPerPairWeek){ TradeNote(p.pair,StringFormat("%d trade(s) taken this week",done)); continue; }
      if(tot>=MaxOpenTrades){ TradeNote(p.pair,"max open trades reached"); continue; }
      // structure
      CDowFibEngine d1(D1FibMin,D1Swing,D1Days,true,true,DFBreakBars,DFBreakBuf,true,true);
      CDowFibEngine h1(H1FibMin,H1Swing,H1Days,true,true,DFBreakBars,DFBreakBuf,true,true);
      if(!d1.Build(p.sym,PERIOD_D1) || !h1.Build(p.sym,PERIOD_H1)){ TradeNote(p.pair,"no history"); retry=true; continue; }
      // 1.32: second engine pair for flip + counter-trend (trend change after FlipCtBroken broken HL / LH)
      CDowFibEngine d1b(D1FibMin,D1Swing,D1Days,true,true,DFBreakBars,DFBreakBuf,true,true);
      CDowFibEngine h1b(H1FibMin,H1Swing,H1Days,true,true,DFBreakBars,DFBreakBuf,true,true);
      d1b.SetBroken(FlipCtBroken); h1b.SetBroken(FlipCtBroken);
      if(!d1b.Build(p.sym,PERIOD_D1) || !h1b.Build(p.sym,PERIOD_H1)){ TradeNote(p.pair,"no history"); retry=true; continue; }
      int side=(buy?1:-1);
      bool fbOK=(d1.Trend()==side);                                               // Fib-break / engulf: 2-broken D1 with the bias
      bool d1bWith=(d1b.Trend()==side);
      bool flipOK=(UseFlipTrigger && d1bWith);                                     // 1.32 flip: 1-broken D1 with the bias
      bool ct=false;                                                               // 1.29 counter-trend (D1 against the bias; 1.32: on both engines)
      double gtExt=0, gtLvl=0; datetime gtSw=0; string gtTx="";
      int gsh=0;
      if(UseGoldenTrade && !fbOK) gsh=GoldenTrigger(p.sym,buy,d1,TriggerMaxAgeBars,gtExt,gtTx,gtLvl,gtSw);   // 1.34 golden trade (against the 2-broken D1)
      TrLeg LH, LD; LH.ok=false; LD.ok=false; LH.lo=0; LH.hi=0; LD.lo=0; LD.hi=0;
      double x=0, at=0; string note="", kind="";
      int sh=0;
      double fbSl=0, fbAt=0; string fbNote="";
      if(gsh>0){ sh=gsh; kind="GOLDEN"; }
      else
      {
      if(!fbOK && d1bWith && !flipOK){ TradeNote(p.pair,"D1 trend "+TrendTxt(d1.Trend())+" against bias (1-broken D1 with, flip off)"+(UseGoldenTrade ? "; golden: "+gtTx : "")); continue; }
      if(!fbOK && !d1bWith)
      {
         if(!UseCounterTrend){ TradeNote(p.pair,"D1 trend "+TrendTxt(d1.Trend())+" against bias"+(UseGoldenTrade ? "; golden: "+gtTx : "")); continue; }
         ct=true;
      }
      double d1c=iClose(p.sym,PERIOD_D1,1), dF=(fbOK ? d1.FailLevel() : d1b.FailLevel());
      if(!ct && dF>0 && ((buy && d1c<dF) || (!buy && d1c>dF)))
      {
         if(!fbOK){ TradeNote(p.pair,"D1 closed beyond trend-fails"); continue; }
         fbOK=false;                                                               // 2-broken D1 failed: only a flip on the 1-broken engines can still trade
         double dFb=d1b.FailLevel();
         if(!flipOK || (dFb>0 && ((buy && d1c<dFb) || (!buy && d1c>dFb)))){ TradeNote(p.pair,"D1 closed beyond trend-fails"); continue; }
      }
      if(ct) LH=LegOf(h1b,p.sym,PERIOD_H1,buy); else LH=LegOf(h1,p.sym,PERIOD_H1,buy);
      if(fbOK) LD=LegOf(d1,p.sym,PERIOD_D1,buy); else LD=LegOf(d1b,p.sym,PERIOD_D1,buy);
      if(ct)
      {
         if(h1b.Trend()!=side)                                                     // H1 against too: newest bias-direction H1 swing
         {
            if(!CounterNewestSwing){ TradeNote(p.pair,"counter-trend (D1 "+TrendTxt(d1.Trend())+"): waiting for the H1 trend to turn to the bias"); continue; }
            string cn=""; TrLeg CL=CounterLeg(p.sym,LH,buy,h1b.Atr(),cn);
            if(!CL.ok){ TradeNote(p.pair,"counter-trend (D1 "+TrendTxt(d1.Trend())+"): "+cn); continue; }
            LH=CL;
         }
         if(!LH.ok){ TradeNote(p.pair,"counter-trend: no H1 leg"); continue; }
      }
      else if(fbOK && (!LH.ok || !LD.ok)){ TradeNote(p.pair,"no H1/D1 leg"); continue; }
      // 1.29: counter-trend = Fib-break only (no engulf / flip), half band; 1.32: Fib-break / engulf only when the 2-broken D1 agrees
      if(fbOK && UseEngulfTrigger){ sh=StrongEngulf(p.sym,PERIOD_H1,LH,buy,H1ZoneMin,H1ZoneMax,x,at,note); if(sh>0) kind="ENGULF"; }
      if(!fbOK && !ct) fbNote="D1 "+TrendTxt(d1.Trend())+" (2 broken), flip only";
      int fsh=(((fbOK && UseFibBreakTrigger) || ct) ? FibBreak(p.sym,PERIOD_H1,LH,buy,H1ZoneMin,(FibBreakShallow ? MathMax(H1ZoneMax,FibBreakLatePct) : H1ZoneMax),fbSl,fbAt,fbNote) : 0);
      if(fsh>0 && (sh<=0 || fsh<sh)){ sh=fsh; at=fbAt; kind="FIBBREAK"; }     // the more recent trigger wins
      string dfNote="";
      if(fbOK && UseD1FibBreak && LD.ok)                                          // 1.39 Daily Fib-break (H1 Fib level not needed)
      {
         double dSl=0, dAt=0;
         int dsh=FibBreak(p.sym,PERIOD_D1,LD,buy,D1FBZoneMin,FibBreakLatePct,dSl,dAt,dfNote);
         if(dsh>0)
         {
            datetime dClose=(dsh>=2 ? iTime(p.sym,PERIOD_D1,dsh-1) : iTime(p.sym,PERIOD_D1,0));   // the D1 trigger candle's close = next day open
            int hsh=iBarShift(p.sym,PERIOD_H1,dClose,false)+1;                    // as an H1 shift: the H1 bar that closed at that day open
            if(hsh>=1 && hsh<=D1FBMaxAgeH1 && (sh<=0 || hsh<sh)){ sh=hsh; at=dAt; kind="D1FIB"; fbSl=dSl; }
            else if(hsh>D1FBMaxAgeH1) dfNote=StringFormat("D1 trigger %s too old",TimeToString(dClose,TIME_DATE));
         }
      }
      string flNote="";
      if(flipOK && !ct)                                                           // 1.18 H1 flip + Alligator (1.32: 1-broken engines)
      {
         int flp=FlipBar(p.sym,buy,TriggerMaxAgeBars,flNote);
         if(flp>0 && FlipNeedAlligator && !AlligatorOpen(p.sym,flp,buy)){ flNote="H1 flip but Alligator not open"; flp=0; }
         if(flp>0 && (sh<=0 || flp<sh)){ sh=flp; at=0; kind="FLIP"; }
      }
      if(sh<=0 && ct){ TradeNote(p.pair,"counter-trend (D1 "+TrendTxt(d1.Trend())+"), waiting: "+fbNote+(UseGoldenTrade ? "; golden: "+gtTx : "")); continue; }
      if(sh<=0)
      {
         string w="";
         if(UseEngulfTrigger && fbOK) w=note;
         if(UseFibBreakTrigger) w+=(w!="" ? "; " : "")+fbNote;
         if(UseD1FibBreak && fbOK && dfNote!="") w+=(w!="" ? "; " : "")+"D1: "+dfNote;
         if(UseFlipTrigger) w+=(w!="" ? "; " : "")+"flip: "+flNote;
         if(UseGoldenTrade && !fbOK) w+=(w!="" ? "; " : "")+"golden: "+gtTx;
         TradeNote(p.pair,"waiting: "+w); continue;
      }
      }                                                                            // 1.34: end of the non-golden triggers
      datetime trigT=iTime(p.sym,PERIOD_H1,sh);
      string trigKey=TrGv(p.pair,"t");
      if(GlobalVariableCheck(trigKey) && (datetime)GlobalVariableGet(trigKey)==trigT){ TradeNote(p.pair,"trigger already used"); continue; }
      if(sh>(kind=="D1FIB" ? D1FBMaxAgeH1 : TriggerMaxAgeBars)){ TradeNote(p.pair,StringFormat("trigger %s too old (%d bars)",TimeToString(trigT),sh)); continue; }
      string why="";
      if(InCooling(p.sym)){ TradeNote(p.pair,"TRIGGER, waiting: spread cooling after day/week open"); retry=true; continue; }
      if(NewsNear(p.pair,why)){ TradeNote(p.pair,"TRIGGER, waiting: High news "+why); retry=true; continue; }
      // prices
      MqlTick tk; if(!SymbolInfoTick(p.sym,tk)){ retry=true; continue; }
      double px=(buy ? tk.ask : tk.bid);
      double hRet=RetOf(LH,buy,(buy?tk.bid:tk.ask));
      if(kind!="FLIP" && kind!="GOLDEN" && kind!="D1FIB" && (hRet<0 || hRet>100)){ TradeNote(p.pair,StringFormat("TRIGGER but price left the H1 leg (%.0f%%)",hRet)); continue; }
      double dRet=(LD.ok ? RetOf(LD,buy,(buy?tk.bid:tk.ask)) : 0);
      if(!ct && dRet>100){ TradeNote(p.pair,StringFormat("D1 retracement %.0f%% (beyond 100)",dRet)); continue; }
      bool full=(!ct && dRet>=D1ZoneMin && dRet<=D1ZoneMax);                      // 1.29: counter-trend is always the LOW (half) band
      if(UseStrongBand) full=(!ct && StrongPair(p.pair,buy));                       // 1.38 (Aamir 27-Dec): FULL only STRONG BUY vs STRONG SELL
      double riskPct=(full ? RiskFullPct : RiskLowPct);
      if(kind=="FLIP") riskPct=FlipRiskPct;                                       // 1.18: fixed risk for flips
      if(kind=="GOLDEN"){ full=false; riskPct=RiskLowPct; }                      // 1.33/1.34: golden trade = LOW (half) band
      if(live!=""){ full=false; riskPct=MathMin(riskPct,RiskLowPct); }           // 1.31: live adds / swaps = half band
      string bandTx=(kind=="FLIP" ? "FLIP" : (full?"FULL":"LOW"));
      int dg=(int)SymbolInfoInteger(p.sym,SYMBOL_DIGITS);
      double atr=h1.Atr(); if(atr<=0) atr=0;
      double slRef=((kind=="FIBBREAK" || kind=="D1FIB") ? fbSl : (kind=="FLIP" ? h1b.FailLevel() : (buy ? LH.lo : LH.hi)));
      if(kind=="FLIP" && FlipSwingBars>0)                                          // 1.19: flip SL at the 10-candle swing
      {
         int ix=(buy ? DFLowest(p.sym,PERIOD_H1,FlipSwingBars+1,sh) : DFHighest(p.sym,PERIOD_H1,FlipSwingBars+1,sh));
         if(ix>=0) slRef=(buy ? DFLow(p.sym,PERIOD_H1,ix) : DFHigh(p.sym,PERIOD_H1,ix));
      }   // 1.17 Fib-break: beyond the Fib level past the deepest point; 1.18 flip: beyond the new H1 trend-fails level
      if((kind=="FIBBREAK" || kind=="D1FIB") && (buy ? tk.bid<=fbSl : tk.ask>=fbSl)){ TradeNote(p.pair,"FIB-BREAK trigger but price is back beyond its SL level"); continue; }
      if(kind=="D1FIB"){ double da=d1.Atr(); if(da>0) atr=da; }                   // 1.39: Daily trigger -> SL buffer in D1 ATR
      double sl=(buy ? slRef-SLBufferATR*atr : slRef+SLBufferATR*atr+(tk.ask-tk.bid));
      sl=NormalizeDouble(sl,dg);
      if(kind=="GOLDEN")                                                          // 1.33: SL beyond the sweep extreme + buffer, min distance
      {
         double pip=SymbolInfoDouble(p.sym,SYMBOL_POINT)*((dg==3 || dg==5) ? 10.0 : 1.0);
         sl=(buy ? gtExt-GoldenSLBufPips*pip : gtExt+GoldenSLBufPips*pip+(tk.ask-tk.bid));
         if(MathAbs(px-sl)<GoldenMinSLPips*pip) sl=(buy ? px-GoldenMinSLPips*pip : px+GoldenMinSLPips*pip);
         sl=NormalizeDouble(sl,dg);
      }
      double dist=MathAbs(px-sl);
      if(dist<=0 || (buy && sl>=tk.bid) || (!buy && sl<=tk.ask)){ TradeNote(p.pair,"bad SL"); continue; }
      double spr=tk.ask-tk.bid;
      if(MaxSpreadPctSL>0 && spr>dist*MaxSpreadPctSL/100.0){ TradeNote(p.pair,StringFormat("TRIGGER, waiting: spread %.1f%% of SL",spr/dist*100)); retry=true; continue; }
      double lossLot=LossPerLot(p.sym,dist)+CommissionPerLot;
      double riskMoney=AccountInfoDouble(ACCOUNT_BALANCE)*riskPct/100.0;
      if(lossLot<=0){ TradeNote(p.pair,"no tick value"); continue; }
      double step=SymbolInfoDouble(p.sym,SYMBOL_VOLUME_STEP), vmin=SymbolInfoDouble(p.sym,SYMBOL_VOLUME_MIN), vmax=SymbolInfoDouble(p.sym,SYMBOL_VOLUME_MAX);
      double lots=MathFloor(riskMoney/lossLot/step)*step;
      lots=MathMin(lots,vmax);
      if(lots<vmin){ TradeNote(p.pair,StringFormat("risk %.2f%% too small for min lot (needs %.2f)",riskPct,vmin*lossLot)); continue; }
      // TP: TP_R x R net of commission
      double ts=SymbolInfoDouble(p.sym,SYMBOL_TRADE_TICK_SIZE), tvp=SymbolInfoDouble(p.sym,SYMBOL_TRADE_TICK_VALUE_PROFIT);
      if(tvp<=0) tvp=SymbolInfoDouble(p.sym,SYMBOL_TRADE_TICK_VALUE);
      double tpR=(kind=="GOLDEN" ? GoldenTP_R : TP_R);                            // 1.34: golden trade TP 2R
      double tpDist=(tpR*lossLot+CommissionPerLot)/(tvp/ts)*1.0;
      double tp=NormalizeDouble(buy ? px+tpDist : px-tpDist,dg);
      string cmt=StringFormat("FXBM %s %s %s %s",p.pair,bandTx,(ct?"CT":(kind=="FIBBREAK"?"FB":(kind=="FLIP"?"FL":(kind=="GOLDEN"?"GT":(kind=="D1FIB"?"DF":"EG"))))),StringSubstr(gWeekId,5));
      if(live!="") cmt+=(live=="ADD" ? " AD" : " SW");                            // 1.31 live pick tag (after the week, parsers unchanged)
      string hw="";
      if(CcyCapBlocked(p.sym,hw))                                                 // 1.40 currency cap (any magic / manual)
      {
         TradeNote(p.pair,"TRIGGER, BLOCKED (currency cap "+IntegerToString(MaxPerCurrency)+"): "+hw);
         static string lastCc=""; if(lastCc!=p.pair+hw){ PrintFormat("AutoTrade %s %s blocked, currency cap: %s",(buy?"BUY":"SELL"),p.pair,hw); lastCc=p.pair+hw; }
         retry=true; continue;
      }
      if(HedgeBlocked(p.sym,buy,hw))                                              // 1.24b no-hedge guard (any magic / manual)
      {
         TradeNote(p.pair,"TRIGGER, BLOCKED (no hedge): "+hw);
         static string lastHw=""; if(lastHw!=p.pair+hw){ PrintFormat("AutoTrade %s %s blocked, no hedging: %s",(buy?"BUY":"SELL"),p.pair,hw); lastHw=p.pair+hw; }
         retry=true; continue;
      }
      gTrade.SetExpertMagicNumber((ulong)TradeMagic);
      gTrade.SetDeviationInPoints(SlippagePoints);
      gTrade.SetTypeFillingBySymbol(p.sym);
      bool ok=(buy ? gTrade.Buy(lots,p.sym,0,sl,tp,cmt) : gTrade.Sell(lots,p.sym,0,sl,tp,cmt));
      uint rc=gTrade.ResultRetcode();
      if(ok && (rc==TRADE_RETCODE_DONE || rc==TRADE_RETCODE_PLACED || rc==TRADE_RETCODE_DONE_PARTIAL))
      {
         GlobalVariableSet(trigKey,(double)trigT);
         GlobalVariableSet(TrGv(p.pair,"n"),done+1);
         double fill=gTrade.ResultPrice(); if(fill<=0) fill=px;
         string msg=StringFormat("%s%sTRADE OPENED %s %s %.2f lots @ %s (%s band %.1f%%, D1 %.0f%%, %s trigger H1 %s at %.0f%% of leg). SL %s, TP %s (%.1fR net).",
                    (IsSolo()?AccountLabel+" ":""),(live!="" ? "LIVE "+live+" " : ""),(buy?"BUY":"SELL"),p.pair,lots,DoubleToString(fill,dg),bandTx,riskPct,dRet,(ct?"COUNTER-TREND":kind),TimeToString(trigT,TIME_DATE|TIME_MINUTES),at,DoubleToString(sl,dg),DoubleToString(tp,dg),tpR);
         TradeNote(p.pair,"OPENED "+bandTx+" "+(ct?"COUNTER":kind));
         string j=StringFormat("{\"at\":\"%s\",\"pair\":\"%s\",\"side\":\"%s\",\"lots\":%s,\"price\":%s,\"sl\":%s,\"tp\":%s,\"band\":\"%s\",\"risk\":%s,\"d1Ret\":%s,\"trigAt\":%s,\"trig\":\"%s\",\"live\":\"%s\"%s}",
                    IsoUtc(TimeGMT()),p.pair,(buy?"BUY":"SELL"),DoubleToString(lots,2),DoubleToString(fill,dg),DoubleToString(sl,dg),DoubleToString(tp,dg),bandTx,D2S(riskPct,2),(LD.ok?D2S(dRet,1):"null"),D2S(at,1),(ct?"COUNTER":kind),live,
                    (kind=="GOLDEN" ? StringFormat(",\"gtLvl\":%s,\"gtSw\":\"%s\"",DoubleToString(gtLvl,dg),IsoUtc(gtSw-(datetime)(((long)(TimeCurrent()-TimeGMT())+1800)/3600*3600))) : ""));   // 1.34: swept Daily level + sweep bar (UTC) for the dashboard chart
         int n=ArraySize(gTradeLog); ArrayResize(gTradeLog,n+1); gTradeLog[n]=j;
         TradeAlert(p.pair,msg);
         tot++;
      }
      else
      {
         PrintFormat("AutoTrade %s: order failed retcode %u %s",p.pair,rc,gTrade.ResultRetcodeDescription());
         TradeNote(p.pair,StringFormat("order failed %u",rc)); retry=true;
      }
   }
   gLiveTag="";
   gLastTradeBar=bar;
   gTradeRetryAt=(retry ? TimeGMT()+TradeRetryMin*60 : 0);   // a pair waiting on cooling / news / spread / history: look again in a few minutes
}

//+------------------------------------------------------------------+
//| 1.15 FOLLOWER: copy the MASTER's auto-trades (from its live.json) |
//| Same pair / side / band, MASTER's SL and TP prices, own risk %.   |
//+------------------------------------------------------------------+
datetime IsoToUtc(const string iso){ string t=iso; StringReplace(t,"T"," "); StringReplace(t,"Z",""); StringReplace(t,"-","."); return StringToTime(t); }

void FollowMaster()
{
   if(!AutoTradeOn || GitHubToken=="" || TimeGMT()-gLastFollow<30) return;
   gLastFollow=TimeGMT();
   string url="https://api.github.com/repos/"+GitHubRepo+"/contents/data/live.json?ref="+GitHubBranch+"&t="+IntegerToString((long)TimeGMT());
   string hdr="Authorization: Bearer "+GitHubToken+"\r\nAccept: application/vnd.github.raw+json\r\nUser-Agent: FXBiasMonitor\r\nCache-Control: no-cache\r\n";
   char none[], res[]; string rh;
   ResetLastError();
   int code=WebRequest("GET",url,hdr,10000,none,res,rh);
   if(code!=200){ static bool w=false; if(!w){ PrintFormat("FOLLOWER: cannot read MASTER live.json (HTTP %d err %d)",code,GetLastError()); w=true; } return; }
   string js=CharArrayToString(res,0,WHOLE_ARRAY,CP_UTF8);
   int a=StringFind(js,"\"opened\":["); if(a<0) return;
   int b=StringFind(js,"]",a); if(b<0) return;
   string arr=StringSubstr(js,a+10,b-a-10);
   string obj[]; int n=StringSplit(arr,'}',obj);
   if(!TerminalInfoInteger(TERMINAL_TRADE_ALLOWED) || !MQLInfoInteger(MQL_TRADE_ALLOWED)){ static bool w2=false; if(!w2){ Print("FOLLOWER: Algo Trading is off, no copies"); w2=true; } return; }
   for(int i=0;i<n;i++)
   {
      string c=obj[i]; if(StringFind(c,"\"pair\"")<0) continue;
      string at=FFField(c,"at"), pair=FFField(c,"pair"), side=FFField(c,"side"), band=FFField(c,"band");
      double mPx=StringToDouble(FFField(c,"price")), mSl=StringToDouble(FFField(c,"sl")), mTp=StringToDouble(FFField(c,"tp"));
      datetime atU=IsoToUtc(at); if(atU<=0 || pair=="" || mSl<=0 || mTp<=0) continue;
      string key="FXCP_"+pair+"_"+IntegerToString((long)atU);
      if(GlobalVariableCheck(key)) continue;                                  // already copied / given up
      bool buy=(side=="BUY");
      if(TimeGMT()-atU > CopyMaxAgeMin*60){ GlobalVariableSet(key,-1); TradeNote(pair,"MASTER trade "+at+" too old to copy"); continue; }
      string sym=ResolveSymbol(pair); if(sym==""){ TradeNote(pair,"symbol not found"); continue; }
      int tot=0; if(OpenOurs(sym,tot)>0){ GlobalVariableSet(key,-1); TradeNote(pair,"in trade already"); continue; }
      if(tot>=MaxOpenTrades){ TradeNote(pair,"max open trades reached"); continue; }
      MqlTick tk; if(!SymbolInfoTick(sym,tk)) continue;
      double px=(buy ? tk.ask : tk.bid);
      int dg=(int)SymbolInfoInteger(sym,SYMBOL_DIGITS);
      double sl=NormalizeDouble(mSl,dg), tp=NormalizeDouble(mTp,dg);
      double R=MathAbs(mPx-mSl);
      if((buy && (tk.bid<=sl || tk.ask>=tp)) || (!buy && (tk.ask>=sl || tk.bid<=tp))){ TradeNote(pair,"price outside MASTER SL/TP, waiting"); continue; }
      if(R>0 && MathAbs(px-mPx)>CopyMaxSlipR*R){ TradeNote(pair,StringFormat("price %.2fR away from MASTER entry, waiting",MathAbs(px-mPx)/R)); continue; }
      bool full=(band=="FULL");
      double riskPct=(band=="FLIP" ? FlipRiskPct : (full ? RiskFullPct : RiskLowPct));   // 1.18
      double dist=MathAbs(px-sl);
      double lossLot=LossPerLot(sym,dist)+CommissionPerLot;
      if(lossLot<=0) continue;
      double step=SymbolInfoDouble(sym,SYMBOL_VOLUME_STEP), vmin=SymbolInfoDouble(sym,SYMBOL_VOLUME_MIN), vmax=SymbolInfoDouble(sym,SYMBOL_VOLUME_MAX);
      double lots=MathMin(MathFloor(AccountInfoDouble(ACCOUNT_BALANCE)*riskPct/100.0/lossLot/step)*step,vmax);
      if(lots<vmin){ GlobalVariableSet(key,-1); TradeNote(pair,StringFormat("risk %.2f%% too small for min lot",riskPct)); continue; }
      string hw="";
      if(HedgeBlocked(sym,buy,hw)){ TradeNote(pair,"copy BLOCKED (no hedge): "+hw); continue; }   // 1.24b
      if(CcyCapBlocked(sym,hw)){ TradeNote(pair,"copy BLOCKED (currency cap): "+hw); continue; }   // 1.40
      gTrade.SetExpertMagicNumber((ulong)TradeMagic);
      gTrade.SetDeviationInPoints(SlippagePoints);
      gTrade.SetTypeFillingBySymbol(sym);
      string cmt=StringFormat("FXBM copy %s %s",pair,band);
      bool ok=(buy ? gTrade.Buy(lots,sym,0,sl,tp,cmt) : gTrade.Sell(lots,sym,0,sl,tp,cmt));
      uint rc=gTrade.ResultRetcode();
      if(ok && (rc==TRADE_RETCODE_DONE || rc==TRADE_RETCODE_PLACED || rc==TRADE_RETCODE_DONE_PARTIAL))
      {
         GlobalVariableSet(key,1);
         double fill=gTrade.ResultPrice(); if(fill<=0) fill=px;
         string msg=StringFormat("%s COPIED %s %s %.2f lots @ %s (%s %.2f%%). SL %s, TP %s.",AccountLabel,side,pair,lots,DoubleToString(fill,dg),(full?"FULL":"LOW"),riskPct,DoubleToString(sl,dg),DoubleToString(tp,dg));
         TradeNote(pair,"OPENED (copy) "+(full?"FULL":"LOW"));
         string j=StringFormat("{\"at\":\"%s\",\"pair\":\"%s\",\"side\":\"%s\",\"lots\":%s,\"price\":%s,\"sl\":%s,\"tp\":%s,\"band\":\"%s\",\"risk\":%s}",
                    IsoUtc(TimeGMT()),pair,side,DoubleToString(lots,2),DoubleToString(fill,dg),DoubleToString(sl,dg),DoubleToString(tp,dg),(full?"FULL":"LOW"),D2S(riskPct,2));
         int m=ArraySize(gTradeLog); ArrayResize(gTradeLog,m+1); gTradeLog[m]=j;
         Queue(msg,true);
         gLastPublish=0;
      }
      else { PrintFormat("FOLLOWER %s: order failed retcode %u %s",pair,rc,gTrade.ResultRetcodeDescription()); TradeNote(pair,StringFormat("copy failed %u",rc)); }
   }
}

void FollowerPanel()
{
   int tot=0; OpenOurs("",tot);
   string s=StringFormat("FX Bias Monitor 1.40 | %s FOLLOWER | copy %s | FULL %.2f%% / LOW %.2f%% | open %d\n",AccountLabel,(AutoTradeOn?"ON":"OFF"),RiskFullPct,RiskLowPct,tot);
   for(int i=0;i<ArraySize(gTradeStat);i++) s+="  "+gTradeStat[i]+"\n";
   Comment(s);
}

void TradeAlert(const string pair,const string msg)
{
   string j=StringFormat("{\"at\":\"%s\",\"level\":\"ok\",\"pair\":\"%s\",\"text\":\"%s\"}",IsoUtc(TimeGMT()),pair,JsonEsc(msg));
   int n=ArraySize(gAlerts); ArrayResize(gAlerts,n+1); gAlerts[n]=j;
   if(n+1>30){ for(int a=0;a<n;a++) gAlerts[a]=gAlerts[a+1]; ArrayResize(gAlerts,30); }
   Queue(msg,true);
   gDirty=true; gLastPublish=0;
}

// 1.21 (Aamir 3-Dec): closed auto-trades of this EA (magic) over the last 35 days, for the dashboard's result history
string ClosedJson()
{
   datetime to=TimeCurrent()+3600, from=to-35*86400;
   if(!HistorySelect(from,to)) return "";
   int nd=HistoryDealsTotal();
   ulong inPos[]; double inPx[], inCm[]; datetime inT[];
   for(int i=0;i<nd;i++)
   {
      ulong d=HistoryDealGetTicket(i); if(d==0) continue;
      if(HistoryDealGetInteger(d,DEAL_MAGIC)!=TradeMagic || HistoryDealGetInteger(d,DEAL_ENTRY)!=DEAL_ENTRY_IN) continue;
      int k=ArraySize(inPos); ArrayResize(inPos,k+1); ArrayResize(inPx,k+1); ArrayResize(inCm,k+1); ArrayResize(inT,k+1);
      inPos[k]=(ulong)HistoryDealGetInteger(d,DEAL_POSITION_ID); inPx[k]=HistoryDealGetDouble(d,DEAL_PRICE);
      inCm[k]=HistoryDealGetDouble(d,DEAL_COMMISSION); inT[k]=(datetime)HistoryDealGetInteger(d,DEAL_TIME);
   }
   string j=""; int n=0;
   for(int i=nd-1;i>=0 && n<80;i--)
   {
      ulong d=HistoryDealGetTicket(i); if(d==0) continue;
      long en=HistoryDealGetInteger(d,DEAL_ENTRY); if(en!=DEAL_ENTRY_OUT && en!=DEAL_ENTRY_OUT_BY) continue;
      ulong pid=(ulong)HistoryDealGetInteger(d,DEAL_POSITION_ID); int k=-1;
      for(int q=0;q<ArraySize(inPos);q++) if(inPos[q]==pid){ k=q; break; }
      if(k<0) continue;                                                          // not one of this EA's positions
      string sym=HistoryDealGetString(d,DEAL_SYMBOL); int dg=(int)SymbolInfoInteger(sym,SYMBOL_DIGITS);
      long rs=HistoryDealGetInteger(d,DEAL_REASON);
      string why=(rs==DEAL_REASON_TP?"TP":(rs==DEAL_REASON_SL?"SL":(rs==DEAL_REASON_SO?"STOPOUT":(rs==DEAL_REASON_EXPERT?"EA":"MANUAL"))));
      double pl=HistoryDealGetDouble(d,DEAL_PROFIT)+HistoryDealGetDouble(d,DEAL_SWAP)+HistoryDealGetDouble(d,DEAL_COMMISSION)+inCm[k];
      j+=StringFormat("%s{\"sym\":\"%s\",\"side\":\"%s\",\"lots\":%s,\"open\":%s,\"close\":%s,\"pl\":%s,\"why\":\"%s\",\"opened\":\"%s\",\"at\":\"%s\",\"comment\":\"%s\"}",(n?",":""),sym,
                      (HistoryDealGetInteger(d,DEAL_TYPE)==DEAL_TYPE_SELL?"BUY":"SELL"),DoubleToString(HistoryDealGetDouble(d,DEAL_VOLUME),2),
                      DoubleToString(inPx[k],dg),DoubleToString(HistoryDealGetDouble(d,DEAL_PRICE),dg),DoubleToString(pl,2),why,
                      IsoUtc(inT[k]-ServerOffset()),IsoUtc((datetime)HistoryDealGetInteger(d,DEAL_TIME)-ServerOffset()),JsonEsc(HistoryDealGetString(d,DEAL_COMMENT)));
      n++;
   }
   return j;
}

string TradesJson()
{
   string j="{\"account\":\""+JsonEsc(AccountLabel)+"\",\"role\":\""+(IsFollower()?"FOLLOWER":(IsSolo()?"SOLO":"MASTER"))+"\",\"on\":"+(AutoTradeOn?"true":"false")+",\"full\":"+D2S(RiskFullPct,2)+",\"low\":"+D2S(RiskLowPct,2)+",\"magic\":"+IntegerToString(TradeMagic)+",\"opened\":[";
   for(int i=0;i<ArraySize(gTradeLog);i++) j+=(i?",":"")+gTradeLog[i];
   j+="],\"status\":[";
   for(int i=0;i<ArraySize(gTradeStat);i++) j+=(i?",":"")+"\""+JsonEsc(gTradeStat[i])+"\"";
   // open positions of this EA (magic) with floating P/L, for the dashboard Auto-trade card
   j+="],\"positions\":[";
   int n=0;
   for(int i=PositionsTotal()-1;i>=0;i--)
   {
      ulong tk=PositionGetTicket(i); if(tk==0 || PositionGetInteger(POSITION_MAGIC)!=TradeMagic) continue;
      string sym=PositionGetString(POSITION_SYMBOL); int dg=(int)SymbolInfoInteger(sym,SYMBOL_DIGITS);
      j+=StringFormat("%s{\"sym\":\"%s\",\"side\":\"%s\",\"lots\":%s,\"open\":%s,\"sl\":%s,\"tp\":%s,\"now\":%s,\"pl\":%s,\"since\":\"%s\",\"comment\":\"%s\"}",(n?",":""),sym,
                      (PositionGetInteger(POSITION_TYPE)==POSITION_TYPE_BUY?"BUY":"SELL"),DoubleToString(PositionGetDouble(POSITION_VOLUME),2),
                      DoubleToString(PositionGetDouble(POSITION_PRICE_OPEN),dg),DoubleToString(PositionGetDouble(POSITION_SL)>0 ? PositionGetDouble(POSITION_SL) : RollRealSL(tk),dg),DoubleToString(PositionGetDouble(POSITION_TP),dg),
                      DoubleToString(PositionGetDouble(POSITION_PRICE_CURRENT),dg),DoubleToString(PositionGetDouble(POSITION_PROFIT)+PositionGetDouble(POSITION_SWAP),2),
                      IsoUtc((datetime)PositionGetInteger(POSITION_TIME)-ServerOffset()),JsonEsc(PositionGetString(POSITION_COMMENT)));
      n++;
   }
   j+="],\"closed\":["+ClosedJson();
   j+="],\"balance\":"+DoubleToString(AccountInfoDouble(ACCOUNT_BALANCE),2)+",\"ccy\":\""+AccountInfoString(ACCOUNT_CURRENCY)+"\"";
   return j+"}";
}

bool CcyInShort(const string c)
{
   for(int i=0;i<ArraySize(gPairs);i++) if(IsShort(gPairs[i].tier) && (StringSubstr(gPairs[i].pair,0,3)==c || StringSubstr(gPairs[i].pair,3,3)==c)) return true;
   return false;
}

//+------------------------------------------------------------------+
//| Model: News -> strength -> pair score                            |
//+------------------------------------------------------------------+
void Recompute()
{
   double sum[8], wt[8]; ArrayInitialize(sum,0); ArrayInitialize(wt,0);
   for(int i=0;i<ArraySize(gNews);i++)
   {
      int c=CcyIdx(gNews[i].ccy); if(c<0) continue;
      sum[c]+=gNews[i].score; wt[c]+=gNews[i].w;
   }
   for(int c=0;c<8;c++)
   {
      cNews[c]=sum[c]/MathMax(wt[c],newsMinW);   // = News sheet: SUM / MAX(weight, Settings!B41)
      if(gNewsSized) cNews[c]=MathMax(-1.0,MathMin(1.0,cNews[c]));   // 1.25: sized rule caps the factor at +-1
      cStr[c]=100.0*(wFund*cFund[c]+wCot*cCot[c]+wSeas*cSeas[c]+wNews*cNews[c]+wMacro*cMacro[c])+cCarry[c];   // 1.30: + rate-day carry
   }
   for(int p=0;p<ArraySize(gPairs);p++)
   {
      int b=CcyIdx(StringSubstr(gPairs[p].pair,0,3)), q=CcyIdx(StringSubstr(gPairs[p].pair,3,3));
      if(b>=0 && q>=0) gPairs[p].score=cStr[b]-cStr[q];
   }
}

//+------------------------------------------------------------------+
//| Alerts                                                           |
//+------------------------------------------------------------------+
void AddAlert(const string level,const string pair,const string text)
{
   string j=StringFormat("{\"at\":\"%s\",\"level\":\"%s\",\"pair\":\"%s\",\"text\":\"%s\"}",IsoUtc(TimeGMT()),level,pair,JsonEsc(text));
   int n=ArraySize(gAlerts); ArrayResize(gAlerts,n+1); gAlerts[n]=j;
   if(n+1>30){ for(int i=0;i<n;i++) gAlerts[i]=gAlerts[i+1]; ArrayResize(gAlerts,30); }
   Queue(text,StringFind(text,"BIAS FLIPPED")>=0);
   gDirty=true; gLastPublish=0;   // publish now
}


// 1.08: alert de-dup survives restarts/recompiles (terminal global variables, per plan week)
string GvName(const string pair,const string k){ return "FXBM_"+gWeekId+"_"+pair+"_"+k; }
int    StCode(const string st){ return st=="OK"?1:st=="FLIP"?2:st=="BELOW"?3:st=="WEAK"?4:0; }
string StFromCode(const int c){ return c==1?"OK":c==2?"FLIP":c==3?"BELOW":c==4?"WEAK":""; }

void CheckAlerts()
{
   for(int i=0;i<ArraySize(gPairs);i++)
   {
      if(!IsShort(gPairs[i].tier)) continue;
      double ps=gPairs[i].planScore, s=gPairs[i].score;
      string planDir=gPairs[i].bias, nowDir=(s>=0 ? "BUY" : "SELL");
      string st="OK";
      if(nowDir!=planDir) st="FLIP";
      else if(MathAbs(ps)>=ConvictionLine && MathAbs(s)<ConvictionLine) st="BELOW";
      else if(MathAbs(s)-MathAbs(ps)<=-ScoreAlertDrop) st="WEAK";
      if(st==gPairs[i].lastState) continue;
      if(st=="FLIP")  AddAlert("dn",gPairs[i].pair,StringFormat("%s %s: BIAS FLIPPED to %s (score %+.1f -> %+.1f). Consider closing / not entering.",gPairs[i].tier,gPairs[i].pair,nowDir,ps,s));
      if(st=="BELOW") AddAlert("warn",gPairs[i].pair,StringFormat("%s %s %s: score fell below %.0f (%+.1f -> %+.1f).",gPairs[i].tier,gPairs[i].pair,planDir,ConvictionLine,ps,s));
      if(st=="WEAK")  AddAlert("warn",gPairs[i].pair,StringFormat("%s %s %s: score weakened %+.1f -> %+.1f.",gPairs[i].tier,gPairs[i].pair,planDir,ps,s));
      if(st=="OK" && gPairs[i].lastState!="") AddAlert("ok",gPairs[i].pair,StringFormat("%s %s %s: score back to normal (%+.1f).",gPairs[i].tier,gPairs[i].pair,planDir,s));
      gPairs[i].lastState=st;
      GlobalVariableSet(GvName(gPairs[i].pair,"st"),StCode(st));
   }
}

void CheckPrices()
{
   for(int i=0;i<ArraySize(gPairs);i++)
   {
      if(!IsShort(gPairs[i].tier) || gPairs[i].sym=="") continue;
      int dir=(gPairs[i].bias=="BUY" ? 1 : -1);
      string want=(dir>0 ? "UP" : "DOWN");
      string sym=gPairs[i].sym;
      int dg=(int)SymbolInfoInteger(sym,SYMBOL_DIGITS);
      double c1=iClose(sym,PERIOD_D1,1);
      double h1c=iClose(sym,PERIOD_H1,1);
      double bid=SymbolInfoDouble(sym,SYMBOL_BID);
      bool d1With=(gPairs[i].d1Trend==want), h1With=(gPairs[i].h1Trend==want);
      // D1 trend-fails level
      if(gPairs[i].d1Fail!=EMPTY_VALUE && gPairs[i].d1Fail>0 && c1>0)
      {
         bool beyondAgainst=((dir>0 && c1<gPairs[i].d1Fail) || (dir<0 && c1>gPairs[i].d1Fail));
         bool beyondFor=((dir>0 && c1>gPairs[i].d1Fail) || (dir<0 && c1<gPairs[i].d1Fail));
         if(d1With && beyondAgainst && !gPairs[i].invalidSent)
         {  // D1 trend in our favour has failed -> idea invalid
            gPairs[i].invalidSent=true;
            AddAlert("dn",gPairs[i].pair,StringFormat("%s %s %s: D1 closed %s beyond the D1 trend-fails level %s. Idea invalid, exit.",gPairs[i].tier,gPairs[i].pair,gPairs[i].bias,DoubleToString(c1,dg),DoubleToString(gPairs[i].d1Fail,dg)));
         }
         if(!d1With && gPairs[i].d1Trend!="" && beyondFor && !gPairs[i].turnSent)
         {  // opposing D1 trend has failed -> D1 turning our way (gate may now pass)
            gPairs[i].turnSent=true;
            AddAlert("ok",gPairs[i].pair,StringFormat("%s %s %s: D1 closed %s beyond the opposing D1 trend-fails level %s. D1 turning our way, re-check the gate.",gPairs[i].tier,gPairs[i].pair,gPairs[i].bias,DoubleToString(c1,dg),DoubleToString(gPairs[i].d1Fail,dg)));
         }
      }
      // H1 trend-fails level
      if(gPairs[i].h1Fail!=EMPTY_VALUE && gPairs[i].h1Fail>0)
      {
         if(h1With && gPairs[i].tier=="TRADE" && !gPairs[i].slSent && bid>0 && ((dir>0 && bid<gPairs[i].h1Fail) || (dir<0 && bid>gPairs[i].h1Fail)))
         {  // H1 with us: level = SL zone
            gPairs[i].slSent=true;
            AddAlert("warn",gPairs[i].pair,StringFormat("Planned %s %s: price %s crossed the H1 trend-fails / SL level %s.",gPairs[i].bias,gPairs[i].pair,DoubleToString(bid,dg),DoubleToString(gPairs[i].h1Fail,dg)));
         }
         if(!h1With && gPairs[i].h1Trend!="" && !gPairs[i].entrySent && h1c>0 && ((dir>0 && h1c>gPairs[i].h1Fail) || (dir<0 && h1c<gPairs[i].h1Fail)))
         {  // H1 against us: level = entry trigger (H1 close beyond it)
            gPairs[i].entrySent=true;
            AddAlert("ok",gPairs[i].pair,StringFormat("%s %s %s: H1 closed %s beyond %s, the entry trigger. Check the setup.",gPairs[i].tier,gPairs[i].pair,gPairs[i].bias,DoubleToString(h1c,dg),DoubleToString(gPairs[i].h1Fail,dg)));
         }
      }
   }
}

void Queue(const string msg,const bool key=false)
{
   Print(msg);
   bool trd=(StringFind(msg,"NO STOP LOSS")>=0 || StringFind(msg,"TRADE OPENED")>=0 || StringFind(msg,"TRADE CLOSED")>=0 || StringFind(msg,"closed at market")>=0);
   if(TradeAlertsOnly && !trd) return;      // 1.34: only trade open / close notifications
   if(IsSolo() && !trd) return;   // 1.16 SOLO: no signals / alerts, only its own trades
   if(PushKeyOnly && !key) return;          // log + app only
   if(PopupAlerts) Alert(msg);
   if(!PushAlerts) return;
   string m=msg; if(StringLen(m)>255) m=StringSubstr(m,0,252)+"...";
   int n=ArraySize(gPushQueue); ArrayResize(gPushQueue,n+1); gPushQueue[n]=m;
}
// 1.34 (Aamir 21-Dec): notify when one of this EA's trades closes (TP, SL or other)
void OnTradeTransaction(const MqlTradeTransaction &tr,const MqlTradeRequest &rq,const MqlTradeResult &rs)
{
   if(tr.type!=TRADE_TRANSACTION_DEAL_ADD || tr.deal==0) return;
   if(!HistoryDealSelect(tr.deal)) return;
   if(HistoryDealGetInteger(tr.deal,DEAL_MAGIC)!=TradeMagic) return;
   long en=HistoryDealGetInteger(tr.deal,DEAL_ENTRY);
   if(en!=DEAL_ENTRY_OUT && en!=DEAL_ENTRY_OUT_BY) return;
   string sym=HistoryDealGetString(tr.deal,DEAL_SYMBOL);
   int dg=(int)SymbolInfoInteger(sym,SYMBOL_DIGITS);
   long rsn=HistoryDealGetInteger(tr.deal,DEAL_REASON);
   string why=(rsn==DEAL_REASON_TP ? "TP hit" : (rsn==DEAL_REASON_SL ? "SL hit" : (rsn==DEAL_REASON_SO ? "stop out" : "closed")));
   string side=(HistoryDealGetInteger(tr.deal,DEAL_TYPE)==DEAL_TYPE_SELL ? "BUY" : "SELL");   // the closing deal is opposite to the trade
   double pl=HistoryDealGetDouble(tr.deal,DEAL_PROFIT)+HistoryDealGetDouble(tr.deal,DEAL_SWAP)+HistoryDealGetDouble(tr.deal,DEAL_COMMISSION);
   string msg=StringFormat("%s TRADE CLOSED %s %s %.2f lots: %s at %s, P/L %.2f %s",AccountLabel,side,sym,HistoryDealGetDouble(tr.deal,DEAL_VOLUME),why,
                           DoubleToString(HistoryDealGetDouble(tr.deal,DEAL_PRICE),dg),pl,AccountInfoString(ACCOUNT_CURRENCY));
   Queue(msg,true);
   gDirty=true; gLastPublish=0;
}
void FlushPush()
{
   if(ArraySize(gPushQueue)==0 || TimeLocal()-gLastPush<7) return;   // platform limit ~10/min
   if(!SendNotification(gPushQueue[0])) Print("SendNotification failed ",GetLastError()," (set MetaQuotes ID in Tools > Options > Notifications)");
   gLastPush=TimeLocal();
   int n=ArraySize(gPushQueue); for(int i=0;i<n-1;i++) gPushQueue[i]=gPushQueue[i+1]; ArrayResize(gPushQueue,n-1);
}

//+------------------------------------------------------------------+
//| live.json                                                        |
//+------------------------------------------------------------------+
string BuildJson()
{
   string j="{\"week\":\""+gWeekId+"\",\"at\":\""+IsoUtc(TimeGMT())+"\",\"source\":\"MT5 FX Bias Monitor 1.24\",\"autoTrade\":"+TradesJson()+",\"pulse\":"+PulseJson()+",\"mt5cal\":"+Mt5CalJson()+",\"setups\":"+SetupsJson()+","+(gCheckJson!="" ? "\"dowfibCheck\":"+gCheckJson+"," : "")+"\"currencies\":[";
   for(int c=0;c<8;c++)
      j+=StringFormat("%s{\"ccy\":\"%s\",\"fund\":%s,\"news\":%s,\"strength\":%s}",(c?",":""),CCY[c],D2S(cFund[c],4),D2S(cNews[c],4),D2S(cStr[c],3));
   j+="],\"pairs\":[";
   for(int p=0;p<ArraySize(gPairs);p++)
      j+=StringFormat("%s{\"pair\":\"%s\",\"score\":%s,\"bias\":\"%s\"}",(p?",":""),gPairs[p].pair,D2S(gPairs[p].score,3),(gPairs[p].score>=0?"BUY":"SELL"));
   j+="],\"news\":[";
   bool first=true;
   for(int i=0;i<ArraySize(gNews);i++)
   {
      if(!gNews[i].released) continue;
      j+=StringFormat("%s{\"date\":\"%s\",\"ccy\":\"%s\",\"event\":\"%s\",\"actual\":%s,\"forecast\":%s,\"src\":\"%s\",\"score\":%s}",(first?"":","),gNews[i].date,gNews[i].ccy,JsonEsc(gNews[i].name),D2S(gNews[i].actual,4),D2S(gNews[i].usedFc,4),JsonEsc(gNews[i].src),D2S(gNews[i].score,3));
      first=false;
   }
   j+="],\"prices\":{";
   first=true;
   for(int p=0;p<ArraySize(gPairs);p++)
   {
      if(gPairs[p].sym=="") continue;
      double bid=SymbolInfoDouble(gPairs[p].sym,SYMBOL_BID); if(bid<=0) continue;
      j+=StringFormat("%s\"%s\":%s",(first?"":","),gPairs[p].pair,DoubleToString(bid,(int)SymbolInfoInteger(gPairs[p].sym,SYMBOL_DIGITS)));
      first=false;
   }
   // 1.08: this week's running range per symbol: [last Friday close, week high, week low, bid] (W1 bar 0)
   j+="},\"weekRange\":{";
   first=true;
   string wl[]; int nw=ArraySize(gPairs); ArrayResize(wl,nw+2);
   for(int p=0;p<nw;p++) wl[p]=gPairs[p].pair;
   wl[nw]="XAUUSD"; wl[nw+1]="USTEC";
   for(int p=0;p<ArraySize(wl);p++)
   {
      string sy=(p<nw?gPairs[p].sym:D1Resolve(wl[p])); if(sy=="") continue;
      double pc=iClose(sy,PERIOD_W1,1), hi=iHigh(sy,PERIOD_W1,0), lo=iLow(sy,PERIOD_W1,0), bd=SymbolInfoDouble(sy,SYMBOL_BID);
      if(pc<=0 || hi<=0 || lo<=0 || bd<=0) continue;
      int dg=(int)SymbolInfoInteger(sy,SYMBOL_DIGITS);
      j+=StringFormat("%s\"%s\":[%s,%s,%s,%s]",(first?"":","),wl[p],DoubleToString(pc,dg),DoubleToString(hi,dg),DoubleToString(lo,dg),DoubleToString(bd,dg));
      first=false;
   }
   j+="},\"alerts\":[";
   for(int a=0;a<ArraySize(gAlerts);a++) j+=(a?",":"")+gAlerts[a];
   j+="]}";
   return j;
}

int OurOpenCount()
{
   int n=0;
   for(int i=PositionsTotal()-1;i>=0;i--)
   {
      ulong tk=PositionGetTicket(i); if(tk==0) continue;
      if(PositionGetInteger(POSITION_MAGIC)==TradeMagic) n++;
   }
   return n;
}

void WriteLive()
{
   int every=PublishMinutes*60;
   if(OpenTradePublishSec>0 && OurOpenCount()>0) every=MathMin(every,MathMax(30,OpenTradePublishSec));   // open trade: every minute
   bool due=(TimeGMT()-gLastPublish >= every);
   if(!due) return;
   string j=((IsFollower() || IsSolo()) ? "{\"week\":\"\",\"role\":\""+(IsSolo()?"SOLO":"FOLLOWER")+"\",\"account\":\""+JsonEsc(AccountLabel)+"\",\"at\":\""+IsoUtc(TimeGMT())+"\",\"autoTrade\":"+TradesJson()+"}" : BuildJson());
   int h=FileOpen("FXBias\\"+LiveFileName,FILE_WRITE|FILE_TXT|FILE_COMMON|FILE_ANSI);
   if(h!=INVALID_HANDLE){ FileWriteString(h,j); FileClose(h); }
   if(GitHubToken!="" && IsTradeWeek()) PublishGitHub(j);
   gLastPublish=TimeGMT(); gDirty=false;
}
bool IsTradeWeek()
{
   MqlDateTime m; TimeToStruct(TimeGMT(),m);
   return !(m.day_of_week==6 || (m.day_of_week==0 && m.hour<20));   // skip Saturday / early Sunday
}

string ShaFrom(const string resp)
{
   int p=StringFind(resp,"\"sha\":\""); if(p<0) return "";
   p+=7; int e=StringFind(resp,"\"",p); if(e<0) return "";
   return StringSubstr(resp,p,e-p);
}

void PublishGitHub(const string json)
{
   string api="https://api.github.com/repos/"+GitHubRepo+"/contents/data/"+LiveFileName;
   string hdr="Authorization: Bearer "+GitHubToken+"\r\nAccept: application/vnd.github+json\r\nUser-Agent: FXBiasMonitor\r\nContent-Type: application/json\r\n";
   char none[], res[]; string rh;
   if(gLiveSha=="")
   {
      int c=WebRequest("GET",api+"?ref="+GitHubBranch,hdr,8000,none,res,rh);
      if(c==200) gLiveSha=ShaFrom(CharArrayToString(res,0,WHOLE_ARRAY,CP_UTF8));
   }
   uchar src[], key[], b64[];
   StringToCharArray(json,src,0,WHOLE_ARRAY,CP_UTF8);
   int len=ArraySize(src); if(len>0 && src[len-1]==0) ArrayResize(src,len-1);
   if(CryptEncode(CRYPT_BASE64,src,key,b64)<=0){ Print("base64 failed"); return; }
   string content=CharArrayToString(b64,0,WHOLE_ARRAY,CP_ACP);
   string body="{\"message\":\"live "+IsoUtc(TimeGMT())+"\",\"branch\":\""+GitHubBranch+"\",\"content\":\""+content+"\""+(gLiveSha!="" ? ",\"sha\":\""+gLiveSha+"\"" : "")+"}";
   char data[]; StringToCharArray(body,data,0,WHOLE_ARRAY,CP_UTF8);
   int dl=ArraySize(data); if(dl>0 && data[dl-1]==0) ArrayResize(data,dl-1);
   ResetLastError();
   int code=WebRequest("PUT",api,hdr,10000,data,res,rh);
   string resp=CharArrayToString(res,0,WHOLE_ARRAY,CP_UTF8);
   if(code==409 || code==422)   // 1.35 (21-Dec): another EA committed to the branch at the same moment: re-read sha, retry once
   {
      Sleep(1500+MathRand()%1500);
      int g=WebRequest("GET",api+"?ref="+GitHubBranch,hdr,8000,none,res,rh);
      gLiveSha=(g==200 ? ShaFrom(CharArrayToString(res,0,WHOLE_ARRAY,CP_UTF8)) : "");
      body="{\"message\":\"live "+IsoUtc(TimeGMT())+"\",\"branch\":\""+GitHubBranch+"\",\"content\":\""+content+"\""+(gLiveSha!="" ? ",\"sha\":\""+gLiveSha+"\"" : "")+"}";
      StringToCharArray(body,data,0,WHOLE_ARRAY,CP_UTF8);
      dl=ArraySize(data); if(dl>0 && data[dl-1]==0) ArrayResize(data,dl-1);
      ResetLastError();
      code=WebRequest("PUT",api,hdr,10000,data,res,rh);
      resp=CharArrayToString(res,0,WHOLE_ARRAY,CP_UTF8);
   }
   if(code==200 || code==201) gLiveSha=ShaFrom(StringSubstr(resp,StringFind(resp,"\"content\"")));
   else
   {
      PrintFormat("GitHub upload failed: HTTP %d err %d %s",code,GetLastError(),StringSubstr(resp,0,200));
      gLiveSha="";   // re-read sha next time (409 conflict)
   }
}

//+------------------------------------------------------------------+
void Panel()
{
   string s="FX Bias Monitor 1.40 "+AccountLabel+" | AutoTrade "+(AutoTradeOn?StringFormat("ON %.2f%%/%.2f%%",RiskFullPct,RiskLowPct):"OFF")+" | "+gWeekLabel+" | news released: ";
   int rel=0, mat=0; for(int i=0;i<ArraySize(gNews);i++){ if(gNews[i].released) rel++; if(gNews[i].matched) mat++; }
   s+=IntegerToString(rel)+"/"+IntegerToString(ArraySize(gNews))+" (matched "+IntegerToString(mat)+")\n";
   s+="Strength: ";
   for(int c=0;c<8;c++) s+=StringFormat("%s %+.0f  ",CCY[c],cStr[c]);
   s+="\n";
   if(gHasF && UsePulse)
   {
      s+="Pulse (Cond +/-): ";
      for(int c=0;c<8;c++) s+=StringFormat("%s %d/%d %s  ",CCY[c],pPlus[c],pMinus[c],(pState[c]=="CONFIRM"?"C":(pState[c]=="OPPOSE"?"O":"-")));
      s+="\n";
   }
   if(ScanSetups && ArraySize(gSetups)>0)
   {
      s+="Setups: ";
      int shown=0;
      for(int i=0;i<ArraySize(gSetups);i++) if(gSetups[i].entry || gSetups[i].ready){ s+=StringFormat("%s %s %s  ",gSetups[i].pair,(gSetups[i].want=="UP"?"BUY":"SELL"),(gSetups[i].entry?(gSetups[i].conv?"ENTRY":"entry-lowconv"):"ready")); shown++; }
      if(shown==0) s+="none ready";
      s+="\n";
   }
   if(AutoTradeOn && ArraySize(gTradeStat)>0)
   {
      s+="AutoTrade:\n";
      for(int i=0;i<ArraySize(gTradeStat);i++) s+="  "+gTradeStat[i]+"\n";
   }
   for(int i=0;i<ArraySize(gPairs);i++)
   {
      if(!IsShort(gPairs[i].tier)) continue;
      s+=StringFormat("%-7s %-4s %-7s plan %+6.1f  now %+6.1f  %s%s\n",gPairs[i].tier,gPairs[i].bias,gPairs[i].pair,gPairs[i].planScore,gPairs[i].score,
                      (gPairs[i].lastState=="" ? "OK" : gPairs[i].lastState),(gPairs[i].sym=="" ? "  (symbol not found)" : ""));
   }
   Comment(s);
}
//+------------------------------------------------------------------+
