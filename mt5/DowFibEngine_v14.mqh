//+------------------------------------------------------------------+
//| DowFibEngine_v14.mqh  (engine = "Dow Fib MTF v3.9 - Mentor        |
//| Marking", Aamir 21-Dec-2026; v3.8 on 17-Dec, v3.3 on 15-Dec)      |
//| v3.9 vs v3.8 (mentor GBPUSD / AUDCAD sessions):                   |
//|  a. Daily: an inside candle (high and low within the previous     |
//|     candle) is never an HH / LL / HL / LH (g_DF_InsideD1).        |
//|  b. 1H: the 38.2% pullback must be reached by a candle CLOSE, a   |
//|     wick alone is not enough; the HL / LH price is still the wick |
//|     (g_DF_CloseRetH1).                                            |
//|  c. 1H: when its move against the Daily ends, the 1H marking is   |
//|     rebuilt from the Daily start candle, not from the top of the  |
//|     counter move (g_DF_RelinkD1).                                 |
//| v3.8 vs v3.3: after a sweep, marking restarts from the swept      |
//| point (smaller HL / LH after it are marked); a break candle only  |
//| a little beyond the pullback extreme does not move it; Fib stays  |
//| on the last HL / LH when the new pullback is in the same area;    |
//| min leg 3 ATR only on a trend's / sweep's first leg; Daily        |
//| pullback needs 1 candle (H1 still 3).                             |
//|                                                                   |
//| Same file name and same class / methods as before, so the EAs     |
//| only need this file pasted over the old one and a Compile.        |
//| The old engine (dow_fib_mtf14 port) is kept in the repo as        |
//| DowFibEngine_v14_pre33.mqh.                                       |
//|                                                                   |
//| Port of the ENGINE of the TradingView indicator (no drawings):    |
//|  1. 1H marking starts from the Daily top (downtrend) / bottom     |
//|     (uptrend). The H1 engine runs its own Daily engine bar by bar |
//|     exactly like the indicator on a 1H chart.                     |
//|  2. The low becomes an LL (high an HH) once price retraces the    |
//|     min % of last LH (or start) -> low, after >= 3 candles and    |
//|     with a leg >= 3 x ATR. Shallow pullbacks never move the Fib.  |
//|  3. LH / HL is marked only after that LL / HH breaks (wick) =     |
//|     extreme of the pullback.                                      |
//|  4. A pullback that swept the last HL / LH (or sits within        |
//|     0.3 x ATR of it) is not marked, but the next Fib starts       |
//|     from it.                                                      |
//|  5. 1H against the Daily trend ends after two of its levels break |
//|     and 5 closes stay beyond both.                                |
//|  6. Otherwise the trend changes only when the last TWO HL / LH    |
//|     are broken by a close and price sustains (holds, pulls back   |
//|     the min %, then closes beyond the extreme), or a 3rd level    |
//|     breaks (5 closes if no 3rd level), or (Daily) 10 closes.      |
//| New trend starts from the furthest point of the old trend.        |
//|                                                                   |
//| Usage (unchanged):                                                |
//|   CDowFibEngine d1(23.6, 3, 730, true, true, 2, 0.5, true, true); |
//|   CDowFibEngine h1(38.2, 5, 120, true, true, 2, 0.5, true, true); |
//|   d1.Build(sym, PERIOD_D1);  h1.Build(sym, PERIOD_H1);            |
//| Swing / impulse / close / breakBars / breakBuf / seq / sweep      |
//| arguments are accepted but no longer used (v3.3 has its own      |
//| rules, settings below = indicator defaults).                      |
//|   Trend()       1 / -1 / 0                                        |
//|   FailLevel()   Fib 100% anchor = last HL / LH, or the swept      |
//|                 pullback the Fib now starts from (mentor rule 4)  |
//|   LastLevel()   last MARKED HL / LH (or trend start), table value |
//|   SecondLevel() 2nd HL / LH (trend at risk beyond)                |
//|   Extreme()     latest HH / LL (Fib 0%)                           |
//|   HasPending() Pending() PendingPct()  HL? / LH? once the pullback |
//|                 reached the min %   PendingIsSweep() = beyond the |
//|                 last level (will not be marked)                   |
//|   FibBase(newest) FibLevel(pct, newest)  0% = HH / LL, 100% =     |
//|                 FailLevel() (newest = pending HL? / LH? instead)  |
//|   OriginPrice() OriginTime() Atr() BreakLevel() Describe()        |
//| SetBroken(n) (18-Dec-2026, EA 1.32): n = 2 (default, indicator)   |
//|   trend changes after the last TWO HL / LH break; n = 1: after    |
//|   the last ONE breaks (same sustain, or the 2nd breaks). Used by  |
//|   the EA for flip + counter-trend entries only.                   |
//| Rollover-wick filter (g_DF_RollFix, EA input IgnoreRollWicks)     |
//| still applies to H1 bars. v3.9c (23-Dec-2026): also to Daily bars |
//| (high / low rebuilt from H1 without the 00:00 bar wick,           |
//| g_DF_RollFixD1 = true).                                           |
//+------------------------------------------------------------------+
#property strict

bool g_DF_RollFix = false;   // set by the EA (input IgnoreRollWicks)
bool g_DF_RollFixD1 = true;  // v3.9c (23-Dec-2026): with g_DF_RollFix, Daily high / low are rebuilt from H1 with the
                             // first H1 bar after server midnight (incl. the week open) counted prev close -> close

// ---- v3.3 rule settings (indicator defaults) ----
double g_DF_MinLegATR = 3.0;    // Ignore legs smaller than (x ATR)
bool   g_DF_WickBreak = true;   // LL / HH break confirmed by Wick (false = Close)
double g_DF_SameTol   = 0.3;    // Same area: do not mark a level closer to the last one than (x ATR)
int    g_DF_MinBars   = 3;      // 1H, first pullback of a new trend: min candles after the LL / HH
int    g_DF_MinBarL   = 3;      // 1H, later pullbacks
int    g_DF_MinBarD   = 1;      // Daily pullback: min candles
int    g_DF_WarmN     = 40;     // Bars used to find the first top / bottom (Daily)
bool   g_DF_SusHold   = true;   // sustain = "Hold, then new high / low" (false = consecutive closes)
int    g_DF_SusBars   = 5;      // Closes beyond both levels
bool   g_DF_BackD     = true;   // 1H against the Daily trend: two broken levels are enough
int    g_DF_SusDay    = 10;     // Daily: closes beyond both broken levels that end the trend
bool   g_DF_Use3rd    = true;   // Also change trend when the 3rd HL / LH breaks
bool   g_DF_LinkD1    = true;   // Start 1H marking from the Daily top / bottom
double g_DF_D1Fib     = 23.6;   // Daily min retracement used for the 1H link
int    g_DF_D1Days    = 730;    // Daily lookback (days) used for the 1H link
int    g_DF_H1MinDays = 730;    // 1H lookback floor (indicator default 730)
bool   g_DF_Logged    = false;
bool   g_DF_InsideD1  = true;   // v3.9: Daily inside candles are not HH / LL / HL / LH
bool   g_DF_CloseRetH1 = true;  // v3.9: 1H min retracement must be reached by a candle close
bool   g_DF_RelinkD1  = true;   // v3.9: 1H back with the Daily trend -> mark again from the Daily start

bool DFRollBar(const string sym, const ENUM_TIMEFRAMES tf, const int s)
{
   if(!g_DF_RollFix || tf != PERIOD_H1) return false;
   datetime t = iTime(sym, tf, s); if(t <= 0) return false;
   MqlDateTime m; TimeToStruct(t, m);
   return (m.hour == 0 && m.min == 0);
}
double DFHigh(const string sym, const ENUM_TIMEFRAMES tf, const int s)
{
   double h = iHigh(sym, tf, s);
   if(DFRollBar(sym, tf, s)) { double pc = iClose(sym, tf, s + 1), c = iClose(sym, tf, s); if(pc > 0 && c > 0) h = MathMax(pc, c); }
   return h;
}
double DFLow(const string sym, const ENUM_TIMEFRAMES tf, const int s)
{
   double l = iLow(sym, tf, s);
   if(DFRollBar(sym, tf, s)) { double pc = iClose(sym, tf, s + 1), c = iClose(sym, tf, s); if(pc > 0 && c > 0) l = MathMin(pc, c); }
   return l;
}
int DFHighest(const string sym, const ENUM_TIMEFRAMES tf, const int count, const int start)
{
   int best = -1; double bv = -DBL_MAX;
   for(int s = start; s < start + count; s++) { double v = DFHigh(sym, tf, s); if(v > 0 && v > bv) { bv = v; best = s; } }
   return best;
}
int DFLowest(const string sym, const ENUM_TIMEFRAMES tf, const int count, const int start)
{
   int best = -1; double bv = DBL_MAX;
   for(int s = start; s < start + count; s++) { double v = DFLow(sym, tf, s); if(v > 0 && v < bv) { bv = v; best = s; } }
   return best;
}
// v3.9c: Daily bars (oldest first) rebuilt from H1 so the rollover / week-open spread wick of the 00:00 H1 bar
// does not set the Daily high / low (OneRoyal vs 5ers GBPNZD 18-22 Dec 2026). Open / close are unchanged.
void DFFixDaily(const string sym, MqlRates &r[])
{
   if(!g_DF_RollFix || !g_DF_RollFixD1) return;
   int n = ArraySize(r); if(n == 0) return;
   MqlRates h[]; ArraySetAsSeries(h, false);
   if(CopyRates(sym, PERIOD_H1, r[0].time - 7200, r[n-1].time + 86400, h) <= 0) return;
   int nh = ArraySize(h), j = 0;
   for(int i = 0; i < n; i++)
   {
      datetime d0 = r[i].time, d1 = d0 + 86400;
      while(j < nh && h[j].time < d0) j++;
      double hi = -DBL_MAX, lo = DBL_MAX; int cnt = 0; bool roll = false;
      for(int k = j; k < nh && h[k].time < d1; k++)
      {
         double bh = h[k].high, bl = h[k].low;
         MqlDateTime m; TimeToStruct(h[k].time, m);
         if(k > 0 && m.hour == 0 && m.min == 0 && h[k-1].close > 0 && h[k].close > 0)
         { bh = MathMax(h[k-1].close, h[k].close); bl = MathMin(h[k-1].close, h[k].close); roll = true; }
         if(bh > 0) { hi = MathMax(hi, bh); lo = MathMin(lo, bl); cnt++; }
      }
      if(roll && cnt >= 12) { r[i].high = hi; r[i].low = lo; }   // full day of H1 only
   }
}
// same filter on a CopyRates array (oldest first)
void DFFixRates(MqlRates &r[], const ENUM_TIMEFRAMES tf)
{
   if(!g_DF_RollFix || tf != PERIOD_H1) return;
   for(int i = 1; i < ArraySize(r); i++)
   {
      MqlDateTime m; TimeToStruct(r[i].time, m);
      if(m.hour != 0 || m.min != 0) continue;
      r[i].high = MathMax(r[i-1].close, r[i].close); r[i].low = MathMin(r[i-1].close, r[i].close);
   }
}

//+------------------------------------------------------------------+
//| CDFEng: one structure engine (Pine type Eng without drawings).   |
//| Working values are price x trend sign, so up and down trends use |
//| the same rules (Pine bH / bL / bC).                               |
//+------------------------------------------------------------------+
class CDFEng
{
public:
   // settings
   double   fibMin;
   int      maxN;        // Daily only: closes beyond both levels that end the trend (0 = off)
   bool     linked;      // 1H linked to the Daily (no warm start of its own)
   int      dt;          // Daily trend (linked engines)
   // structure-bar history
   double   hs[], ls[], cs[], ats[];
   datetime hts[], lts[];
   int      n;
   double   atr;
   // trend state
   int      trend;
   bool     fromWindow;
   int      oIdx;
   double   oPx;
   double   ks[];        // trend start, then every marked HL / LH (working values)
   datetime kT[];        // their times (for the Daily -> 1H link fallback)
   double   anc;  int ancIdx;     // Fib start
   double   ext;  int extIdx;     // Fib end (HH / LL)
   bool     hasPb; double pb; int pbIdx;   // deepest point of the pullback
   bool     def;                  // HH / LL defined (retracement reached)
   double   top;  int topIdx;     // furthest point of the trend
   bool     su, suDef; int suN;
   double   suP;  bool hasSuR; double suR;
   bool     evTurn;               // a trend started / changed during the last call
   int      redo;                 // v3.8: after a sweep, mark again from this bar
   bool     fresh;                // v3.8: first leg after a sweep
   int      minF, minB;           // v3.8: min candles, first / later pullbacks
   int      nBrk;                 // 1.32: HL / LH that must break for a trend change (2 = indicator, 1 = one level earlier)
   bool     ins[];                // v3.9: inside candle (skipped by Core)
   bool     insOK;                // v3.9: this engine skips inside candles (Daily)
   bool     closeRet;             // v3.9: min retracement reached by a close (1H)
   bool     hasPbC; double pbC;   // v3.9: deepest close of the current pullback
   int      linkAt;               // v3.9: 1H bar of the Daily start candle (-1 = none)
   // EA 1.34: history of every HL / LH ever marked (kept across trend changes, for the golden trade)
   double   gP[]; int gS[]; datetime gT[], gC[];
   datetime curT;                 // bar being fed (confirmation time of a new level)

   CDFEng() { Init(23.6, 0, false); }

   void Init(double fib, int mx, bool lnk)
   {
      fibMin = fib; maxN = mx; linked = lnk; dt = 0;
      n = 0; atr = 0;
      ArrayResize(hs, 0); ArrayResize(ls, 0); ArrayResize(cs, 0); ArrayResize(ats, 0);
      ArrayResize(hts, 0); ArrayResize(lts, 0);
      ArrayResize(ks, 0); ArrayResize(kT, 0); ArrayResize(ins, 0);
      ArrayResize(gP, 0); ArrayResize(gS, 0); ArrayResize(gT, 0); ArrayResize(gC, 0); curT = 0;
      trend = 0; fromWindow = false; oIdx = 0; oPx = 0;
      anc = 0; ancIdx = 0; ext = 0; extIdx = 0;
      hasPb = false; pb = 0; pbIdx = -1; def = false;
      top = 0; topIdx = 0;
      su = false; suDef = false; suN = 0; suP = 0; hasSuR = false; suR = 0;
      evTurn = false;
      redo = -1; fresh = false; nBrk = 2;
      bool daily = (mx > 0);
      insOK = daily && g_DF_InsideD1;
      closeRet = !daily && g_DF_CloseRetH1;
      hasPbC = false; pbC = 0; linkAt = -1;
      minF = daily ? g_DF_MinBarD : g_DF_MinBars;
      minB = daily ? g_DF_MinBarD : g_DF_MinBarL;
   }

   double BH(int i) const { return trend == 1 ? hs[i] : -ls[i]; }
   double BL(int i) const { return trend == 1 ? ls[i] : -hs[i]; }
   double BC(int i) const { return trend * cs[i]; }
   double LastK()   const { int m = ArraySize(ks); return m > 0 ? ks[m - 1] : 0.0; }
   // n-th latest HL / LH of the current trend (0 = last); the trend start is the oldest one
   double LvlBack(int k) const { int m = ArraySize(ks); if(m == 0) return 0.0; return ks[MathMax(m - 1 - k, 0)]; }

   void PushK(double v, datetime t)
   {
      int m = ArraySize(ks);
      ArrayResize(ks, m + 1, 64); ArrayResize(kT, m + 1, 64);
      ks[m] = v; kT[m] = t;
      // EA 1.34: history (real price, side = trend when marked), no duplicates
      double px = trend * v;
      int g = ArraySize(gP);
      for(int k = 0; k < g; k++) if(gT[k] == t && gS[k] == trend && MathAbs(gP[k] - px) < 1e-9) return;
      ArrayResize(gP, g + 1, 64); ArrayResize(gS, g + 1, 64); ArrayResize(gT, g + 1, 64); ArrayResize(gC, g + 1, 64);
      gP[g] = px; gS[g] = trend; gT[g] = t; gC[g] = curT;
   }

   // v3.9: inside candles are skipped (mentor: use the mother candle)
   void Core(int i)
   {
      if(i < ArraySize(ins) && ins[i]) return;
      CoreBar(i);
   }

   // Pine: method coreBar - one structure bar of the active trend (no trend-change check)
   void CoreBar(int i)
   {
      double h = BH(i), l = BL(i), c = BC(i);
      if(h > top) { top = h; topIdx = i; }
      if(def)
      {
         // a candle that breaks the HH and is only slightly below the pullback low does not move that low
         bool brk = (g_DF_WickBreak ? h : c) > ext;
         if(hasPb && l < pb && !(brk && pb - l < g_DF_SameTol * ats[i])) { pb = l; pbIdx = i; }
         if(brk && hasPb)
         {
            // HH broken -> the pullback low is the HL, unless it swept the last HL
            double lk = LastK();
            bool swept = (pb <= lk);
            if(pb > lk + g_DF_SameTol * ats[i])
            {
               PushK(pb, trend == 1 ? lts[pbIdx] : hts[pbIdx]);
               fresh = false;
            }
            // the next Fib starts from this low, marked or swept; same area as the last HL and not swept: Fib stays on the last HL
            double lk2 = LastK();
            bool same = (anc == lk2 && pb >= lk2 && pb <= lk2 + g_DF_SameTol * ats[i]);
            if(!same) { anc = pb; ancIdx = pbIdx; }
            // new leg: highest point since that low, then the pullback after it
            int p0 = pbIdx;
            ext = BH(p0); extIdx = p0;
            for(int k = p0; k <= i; k++) if(BH(k) > ext) { ext = BH(k); extIdx = k; }
            hasPb = false; pbIdx = -1;
            if(extIdx < i)
               for(int k = extIdx + 1; k <= i; k++)
                  if(!hasPb || BL(k) < pb) { pb = BL(k); pbIdx = k; hasPb = true; }
            hasPbC = false;
            for(int k = extIdx + 1; k <= i - 1; k++)
               if(!hasPbC || BC(k) < pbC) { pbC = BC(k); hasPbC = true; }
            def = false;
            if(swept && !same)
            {
               // mark again from the swept point, so the structure that formed after it is not lost
               fresh = true;
               ext = BH(p0); extIdx = p0;
               hasPb = false; pbIdx = -1; hasPbC = false;
               redo = p0;
            }
         }
      }
      else if(h > ext)
      {
         ext = h; extIdx = i; hasPb = false; pbIdx = -1; hasPbC = false;
      }
      else if(!hasPb || l < pb)
      {
         pb = l; pbIdx = i; hasPb = true;
      }
      // v3.9: deepest close of the pullback
      if(!def && redo < 0 && i > extIdx)
      {
         if(!hasPbC || c < pbC) pbC = c;
         hasPbC = true;
      }
      // HH / LL is defined once the pullback reaches the min retracement of last HL / LH -> HH / LL
      // (v3.9 1H: measured on the deepest CLOSE, so a wick alone is not enough)
      if(!def && hasPb && redo < 0 && (!closeRet || hasPbC))
      {
         double leg = ext - anc;
         bool   first = (ArraySize(ks) == 1);
         double dep = closeRet ? pbC : pb;
         if(leg > 0 && leg >= ((first || fresh) ? g_DF_MinLegATR : 0.0) * ats[i] && pbIdx - extIdx >= (first ? minF : minB) && (ext - dep) / leg * 100.0 >= fibMin)
            def = true;
      }
   }

   // Pine: method begin - start a trend at bar i (its bottom for an uptrend, its top for a downtrend)
   void Begin(int dir, int i)
   {
      trend = dir;
      bool up = (dir == 1);
      oIdx = i;
      oPx  = up ? ls[i] : hs[i];
      anc = BL(i); ancIdx = i;
      ext = BH(i); extIdx = i;
      hasPb = false; pbIdx = -1; def = false; hasPbC = false;
      top = ext; topIdx = i;
      su = false; suDef = false; suN = 0;
      redo = -1; fresh = false;
      ArrayResize(ks, 0); ArrayResize(kT, 0);
      PushK(anc, up ? lts[i] : hts[i]);
   }

   // Pine: method ended - two HL / LH broken by a close and price sustains beyond them
   bool Ended(int i)
   {
      bool   r = false;
      double h = BH(i), l = BL(i), c = BC(i);
      int    sh  = (nBrk == 1 ? 1 : 0);            // 1.32: 1 broken = every level one step earlier
      double two = LvlBack(1 - sh);
      if(!(c < two))
      {
         su = false; suDef = false; suN = 0;
      }
      else
      {
         suN++;
         if(!su)
         {
            su = true; suDef = false;
            suP = hasPb ? MathMin(pb, l) : l;
            hasSuR = false;
         }
         else if(suDef)
            r = (g_DF_SusHold && c < suP);
         else if(l < suP)
         {
            suP = l; hasSuR = false;
         }
         else
         {
            suR = hasSuR ? MathMax(suR, h) : h; hasSuR = true;
            double den = top - suP;
            if(den > 0 && (suR - suP) / den * 100.0 >= fibMin) suDef = true;
         }
         if(!g_DF_SusHold && suN >= g_DF_SusBars) r = true;
         if(maxN > 0 && suN >= maxN) r = true;
         if(g_DF_BackD && dt != 0 && trend != dt && suN >= g_DF_SusBars) r = true;
         double three = LvlBack(2 - sh);
         if(g_DF_Use3rd && (ArraySize(ks) > 2 - sh ? c < three : suN >= g_DF_SusBars)) r = true;
      }
      return r;
   }

   // Pine: method walk - structure bars a to b; goes back to the swept point when Core asks for it
   void Walk(int a, int b)
   {
      int k = a, guard = 0;
      while(k <= b && guard < 1000000)
      {
         Core(k); guard++;
         if(redo >= 0) { k = redo + 1; redo = -1; }
         else k++;
      }
   }

   // Pine: method process
   void Process(int i)
   {
      Walk(i, i);
      if(Ended(i))
      {
         // the new trend starts from the furthest point of the old one; mark it again from there
         int old = trend, i0 = topIdx;
         // v3.9: back with the Daily trend -> mark again from the Daily start candle
         bool rel = (g_DF_RelinkD1 && dt != 0 && -old == dt && linkAt >= 0 && linkAt < i);
         if(rel) i0 = linkAt;
         fromWindow = false;
         Begin(-old, i0);
         evTurn = true;
         // v3.9d (27-Dec): re-mark from i0 bar by bar on EVERY turn (v3.9b did this only for the Daily-start relink),
         // so a trend change inside the re-marked stretch is not missed (AUDCHF Apr 2025-Apr 2026 case).
         // After a nested turn, re-mark again from its own start point.
         int k = i0 + 1, guard = 0, gmax = 20 * (i - i0) + 100;
         while(k <= i && guard < gmax)
         {
            guard++;
            Walk(k, k);
            if(Ended(k))
            {
               int o2 = trend, j0 = topIdx;
               fromWindow = false;
               Begin(-o2, j0);
               evTurn = true;
               k = j0 + 1;
               continue;
            }
            k++;
         }
      }
   }

   // Pine: method startFrom - begin at bar i and mark everything after it
   void StartFrom(int dir, int i, bool win)
   {
      fromWindow = win;
      Begin(dir, i);
      for(int k = i + 1; k <= n - 1; k++) Process(k);
   }

   datetime OriginT() const { return n > 0 ? (trend == 1 ? lts[oIdx] : hts[oIdx]) : 0; }

   // Pine: method linkTo - 1H marking starts from the Daily top / bottom
   void LinkTo(const CDFEng &d)
   {
      if(n <= 0 || d.trend == 0) return;
      bool up = (d.trend == 1);
      datetime t0 = d.OriginT();
      long day = 86400;
      int at = -1;
      if((long)lts[0] <= (long)t0 + day)
      {
         // the Daily start is inside the loaded history: use the true bottom / top since then
         at = n - 1;
         for(int k = n - 1; k >= 0; k--)
         {
            if((up ? lts[k] : hts[k]) < t0) break;
            if(up ? ls[k] <= ls[at] : hs[k] >= hs[at]) at = k;
         }
      }
      else if(ArraySize(d.kT) > 0)
      {
         // the Daily start is older than the loaded history: start from the oldest Daily HL / LH inside it
         long tl = -1;
         for(int k = 0; k < ArraySize(d.kT); k++)
            if((long)d.kT[k] >= (long)lts[0] && (tl < 0 || (long)d.kT[k] < tl)) tl = (long)d.kT[k];
         if(tl >= 0)
            for(int k = 0; k < n; k++)
            {
               long tk = (long)(up ? lts[k] : hts[k]);
               if(tk >= tl + day) break;
               if(tk >= tl && (at == -1 || (up ? ls[k] < ls[at] : hs[k] > hs[at]))) at = k;
            }
      }
      if(at >= 0)
      {
         dt = d.trend;
         linkAt = at;
         StartFrom(d.trend, at, false);
      }
   }

   // Pine: method feed - one completed structure bar
   void Feed(double h, double l, double c, datetime hT, datetime lT, datetime startT)
   {
      if(hT < startT) return;
      curT = hT;
      int    m  = n;
      double pc = m > 0 ? cs[m - 1] : c;
      double tr = MathMax(h - l, MathMax(MathAbs(h - pc), MathAbs(l - pc)));
      atr = m > 0 ? (atr * 13.0 + tr) / 14.0 : tr;
      ArrayResize(hs, m + 1, 4096); ArrayResize(ls, m + 1, 4096); ArrayResize(cs, m + 1, 4096); ArrayResize(ats, m + 1, 4096);
      ArrayResize(hts, m + 1, 4096); ArrayResize(lts, m + 1, 4096); ArrayResize(ins, m + 1, 4096);
      ins[m] = (insOK && m > 0 && h <= hs[m - 1] && l >= ls[m - 1]);   // v3.9: inside the previous candle
      hs[m] = h; ls[m] = l; cs[m] = c; hts[m] = hT; lts[m] = lT; ats[m] = atr;
      n = m + 1;
      if(trend != 0)
         Process(m);
      else if(!linked && m + 1 >= g_DF_WarmN)
      {
         // first trend: from the earlier of the highest high / lowest low of the first bars
         int iH = 0, iL = 0;
         for(int k = 1; k <= m; k++)
         {
            if(hs[k] > hs[iH]) iH = k;
            if(ls[k] < ls[iL]) iL = k;
         }
         StartFrom(iL < iH ? 1 : -1, MathMin(iH, iL), true);
         evTurn = true;
      }
   }
};

//+------------------------------------------------------------------+
//| CDowFibEngine: same public methods as before.                    |
//+------------------------------------------------------------------+
class CDowFibEngine
{
private:
   double   m_fibMin;
   int      m_days;
   int      m_brk;
   CDFEng   m_e;

   static bool LoadRates(const string sym, const ENUM_TIMEFRAMES tf, const datetime from, const datetime to, MqlRates &r[])
   {
      ArraySetAsSeries(r, false);
      ResetLastError();
      int got = CopyRates(sym, tf, from, to, r);
      return (got > 0);
   }

   static datetime DayOf(const datetime t) { long v = (long)t; return (datetime)(v - v % 86400); }

public:
   CDowFibEngine(double fibMin, int swingBars, int lookbackDays, bool lastImpulse, bool breakByClose,
                 int breakBars = 2, double breakBufAtr = 0.5, bool seqMode = true, bool sweepRule = true)
   {
      m_fibMin = fibMin; m_days = lookbackDays; m_brk = 2;
      m_e.Init(fibMin, 0, false);
   }

   void Reset() { m_e.Init(m_fibMin, 0, false); }
   void SetBroken(int nLevels) { m_brk = (nLevels == 1 ? 1 : 2); }   // 1.32: call before Build

   // Rebuild from closed bars of symbol/tf inside the lookback window. false = not enough history.
   // asOf (server time, 0 = now): use only bars fully closed by then.
   // D1 (and above): Daily engine on its own. H1 (and below): the 1H engine runs together with a Daily
   // engine, bar by bar, as the indicator does on a 1H chart (1H marking starts from the Daily top / bottom).
   bool Build(string symbol, ENUM_TIMEFRAMES tf, datetime asOf = 0)
   {
      if(!g_DF_Logged) { g_DF_Logged = true; Print("DowFibEngine: Dow Fib MTF v3.9d mentor marking (27-Dec-2026, roll-wick + turn re-check)"); }
      // Pine: start = last_bar_time - days. Aamir reads the table on a 1H chart, so last_bar_time = current H1 bar.
      datetime lastT = iTime(symbol, PERIOD_H1, 0);
      if(asOf > 0) { int sh = iBarShift(symbol, PERIOD_H1, asOf, false); lastT = (sh >= 0 ? iTime(symbol, PERIOD_H1, sh) : asOf); }
      if(lastT <= 0) lastT = iTime(symbol, tf, 0);
      if(lastT <= 0) return false;
      int per = PeriodSeconds(tf);
      datetime endT = (asOf > 0 ? asOf : lastT + per);

      if(tf >= PERIOD_D1 || !g_DF_LinkD1)
      {
         m_e.Init(m_fibMin, tf >= PERIOD_D1 ? g_DF_SusDay : 0, false);
         m_e.nBrk = m_brk;
         datetime startT = lastT - (datetime)((long)m_days * 86400);
         MqlRates r[];
         if(!LoadRates(symbol, tf, startT - per, endT, r)) return false;
         DFFixRates(r, tf);
         if(tf == PERIOD_D1) DFFixDaily(symbol, r);                    // v3.9c
         datetime cur = iTime(symbol, tf, 0);
         for(int k = 0; k < ArraySize(r); k++)
         {
            datetime t = r[k].time;
            if(t <= 0 || r[k].high <= 0) continue;
            if(asOf > 0) { if(t + per > asOf) break; }       // bar not closed yet at asOf
            else if(t >= cur) break;                         // forming bar
            m_e.Feed(r[k].high, r[k].low, r[k].close, t, t, startT);
         }
         return (m_e.trend != 0);
      }

      // ---- 1H linked to the Daily ----
      int days = MathMax(m_days, g_DF_H1MinDays);
      datetime hStart = lastT - (datetime)((long)days * 86400);
      datetime dStart = lastT - (datetime)((long)g_DF_D1Days * 86400);
      MqlRates hr[], dr[];
      if(!LoadRates(symbol, tf, hStart - per, lastT, hr)) return false;     // chart bars up to the current one
      if(!LoadRates(symbol, PERIOD_D1, dStart - 86400, lastT, dr)) return false;
      DFFixRates(hr, tf);
      DFFixDaily(symbol, dr);                                        // v3.9c
      CDFEng d;
      d.Init(g_DF_D1Fib, g_DF_SusDay, false);
      m_e.Init(m_fibMin, 0, true);
      d.nBrk = m_brk; m_e.nBrk = m_brk;
      int nh = ArraySize(hr), nd = ArraySize(dr), dp = 0;
      // Daily bars older than the first 1H bar
      datetime firstDay = (nh > 0 ? DayOf(hr[0].time) : lastT);
      bool turned = false;
      while(dp < nd && dr[dp].time < firstDay)
      {
         d.evTurn = false;
         if(dr[dp].high > 0) d.Feed(dr[dp].high, dr[dp].low, dr[dp].close, dr[dp].time, dr[dp].time, dStart);
         turned = turned || d.evTurn;
         dp++;
      }
      for(int j = 0; j < nh; j++)
      {
         if(hr[j].time > lastT) break;
         if(j > 0)
         {
            datetime prevDay = DayOf(hr[j-1].time);
            datetime thisDay = DayOf(hr[j].time);
            if(thisDay != prevDay)
               while(dp < nd && dr[dp].time <= prevDay)
               {
                  d.evTurn = false;
                  if(dr[dp].high > 0) d.Feed(dr[dp].high, dr[dp].low, dr[dp].close, dr[dp].time, dr[dp].time, dStart);
                  turned = turned || d.evTurn;
                  dp++;
               }
         }
         m_e.dt = d.trend;
         if(j > 0 && hr[j-1].high > 0)
            m_e.Feed(hr[j-1].high, hr[j-1].low, hr[j-1].close, hr[j-1].time, hr[j-1].time, hStart);
         if(turned || m_e.trend == 0)
            m_e.LinkTo(d);
         turned = false;
      }
      return (m_e.trend != 0);
   }

   int      Trend()       const { return m_e.trend; }
   // Fib 100% anchor: last HL / LH, or the swept pullback the next Fib starts from
   double   FailLevel()   const { return m_e.trend * m_e.anc; }
   double   LastLevel()   const { return m_e.trend * m_e.LvlBack(0); }
   double   SecondLevel() const { return m_e.trend * m_e.LvlBack(1); }
   bool     HasPending()  const { return m_e.trend != 0 && m_e.def && m_e.hasPb; }
   bool     PendingIsSweep() const { return HasPending() && m_e.pb <= m_e.LastK(); }
   double   Extreme()     const { return m_e.trend * m_e.ext; }   // Latest HH / LL
   double   Pending()     const { return HasPending() ? m_e.trend * m_e.pb : 0.0; }
   double   PendingPct()  const
   {
      if(!HasPending()) return 0.0;
      double leg = m_e.ext - m_e.anc;
      return leg > 0 ? (m_e.ext - m_e.pb) / leg * 100.0 : 0.0;
   }
   double   OriginPrice() const { return m_e.oPx; }
   // EA 1.34: every HL / LH (and trend start) marked during the build, oldest first.
   // side +1 = HL / uptrend low, -1 = LH / downtrend high; conf = bar on which it was marked.
   int      HistCount()          const { return ArraySize(m_e.gP); }
   double   HistPrice(int i)     const { return m_e.gP[i]; }
   int      HistSide(int i)      const { return m_e.gS[i]; }
   datetime HistTime(int i)      const { return m_e.gT[i]; }
   datetime HistConf(int i)      const { return m_e.gC[i]; }
   datetime OriginTime()  const { return m_e.OriginT(); }
   double   Atr()         const { return m_e.atr; }               // ATR(14) of the structure TF
   double   BreakLevel()  const { return SecondLevel(); }         // trend at risk beyond the 2nd HL / LH
   double   FibBase(bool newest = true) const { return (newest && HasPending() && !PendingIsSweep()) ? Pending() : FailLevel(); }
   // price at pct% of the Fib (0% = latest HH / LL, 100% = anchor), same formula as the indicator
   double   FibLevel(double pct, bool newest = true) const
   {
      double ex = Extreme(), base = FibBase(newest);
      return (m_e.trend == 1) ? ex - (ex - base) * pct / 100.0 : ex + (base - ex) * pct / 100.0;
   }
   string   Describe(int digits) const
   {
      if(m_e.trend == 0) return "no structure";
      return StringFormat("%s since %s @ %s%s | last %s %s | 2nd %s | fib from %s | latest %s %s | pending %s",
                          m_e.trend == 1 ? "UPTREND" : "DOWNTREND", TimeToString(OriginTime(), TIME_DATE),
                          DoubleToString(m_e.oPx, digits), m_e.fromWindow ? " (lookback)" : "",
                          m_e.trend == 1 ? "HL" : "LH", DoubleToString(LastLevel(), digits),
                          DoubleToString(SecondLevel(), digits), DoubleToString(FailLevel(), digits),
                          m_e.trend == 1 ? "HH" : "LL", DoubleToString(Extreme(), digits),
                          HasPending() ? DoubleToString(Pending(), digits) + StringFormat(" %.1f%%", PendingPct()) + (PendingIsSweep() ? " (sweep)" : "")
                                       : StringFormat("none (<%.1f%%)", m_fibMin));
   }
};
//+------------------------------------------------------------------+
