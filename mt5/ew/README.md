# PairPulse Elliott Wave 3 EA (1.04, 31 Dec 2026)

Wave 3 trade of Aamir's "Elliott Wave Planner V4" TradingView indicator, ported 1:1 (Pine defaults), traded only on the Sunday
weekly bias side when |pair score| > 25 (plan.csv). 1.01 live brake: a new entry also needs the monitor's live pair score > 25 on that side (public live.json; stale feed = Sunday score). Entry on an H1 close beyond the high (BUY) / low (SELL) of the 5 candles 1.02: rollover SL lift (SL off 2h before server midnight Mon-Thu, back after day-open cooling; EURUSD/USDJPY/GBPUSD keep SL) and rollover-wick filter, same as the FX Bias Monitor.
after wave 2, SL 5 pips beyond wave 0, TP 1.5R net of commission.

| File | Account | Risk | Daily exposure cap | Magic | Dashboard file |
|---|---|---|---|---|---|
| PairPulse_EW_Wave3_V1_00_OneRoyal_MT5.mq5 | OneRoyal | 2% | off | 20261223 | live_ew_oneroyal.json |
| PairPulse_EW_Wave3_V1_00_5ers_MT5.mq5 | 5ers | 0.25% | 3% | 20261224 | live_ew_5ers.json |
| PairPulse_EW_Wave3_V1_00_FTMO_MT5.mq5 | FTMO 100K Swing | 0.5% | 4% (+10% max-loss guard) | 20261225 | live_ew_ftmo.json |

Same house rules as the FX Bias Monitor: High news +/-30 min, no-hedge guard (any magic or manual), week/day open cooling,
Friday cutoff 16:00 UTC, spread <= 15% of SL, max 3 entries per pair per week, one open per pair, max 4 open.
5ers daily exposure: today's closed loss + risk to SL of every open position on the account + the new trade <= 3% of the
day's start balance (server day). Self-contained: no include file needed.

Attach to one chart (any symbol). Inputs to set: GitHubToken (same token as the monitor). WebRequest URLs:
https://raw.githubusercontent.com and https://api.github.com.

Backtest: backtests/elliott-wave/results.md in the project files (8 plan weeks: 51 trades, 45% win, +0.13R/trade;
unfiltered 8 years -0.06R/trade).


1.04 (31 Dec 2026): SkipAsianHours (server 00-07) + UseD20Filter (last D1 close vs 20 days earlier must be against the trade), MaxTotalLossPct/InitialBalance max-loss guard (5ers 6% of 100k, FTMO 10% of 100k, OneRoyal off). Backtest: backtests/elliott-wave/results.md.
