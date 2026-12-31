//+------------------------------------------------------------------+
//| PairPulse Elliott Wave 3 EA  FTMO                    1.04 (31-Dec-2026) |
//|                                                                  |
//| Aamir 23-Dec-2026: trade only the wave 3 entry of his TradingView  |
//| "Elliott Wave Planner V4" indicator, only on the Sunday weekly    |
//| bias side when |pair score| > 25, TP 1.5R.                         |
//| FTMO copy (Aamir 31-Dec, new $100K 2-Step Swing challenge):      |
//| FTMO Swing = 5% max daily loss and 10% static max loss on equity, |
//| news and weekend holding allowed (no gap trades 2h before a 2h+   |
//| break: Friday cutoff 16:00 UTC covers the weekend). Defaults:      |
//| risk 0.5%, daily exposure cap 4%, max-loss guard 10% of 100,000.  |
//| 1.04 (Aamir 31-Dec): two entry filters from the 8y backtest      |
//| (results.md "Filters to raise the win rate"): no trigger candle in |
//| Asian hours (server 00-07) and the Daily close 20 days ago -> last |
//| close must have moved AGAINST the trade (wave 3 starting a fresh   |
//| move). Bias weeks 51 -> 28 trades, win 45% -> 61%. Plus account    |
//| max-loss guard (MaxTotalLossPct / InitialBalance, 0 = off).        |
//| 1.03 (Aamir 31-Dec): currency cap - no entry when either currency |
//| is already in MaxPerCurrency (2) open trades on the account (all  |
//| EAs + manual). NO STOP LOSS alert after the rollover (no change). |
//| 1.02 (Aamir 30-Dec): rollover SL lift copied from the FX Bias     |
//| Monitor 1.26 (this EA's own trades): SL off 2h before server       |
//| midnight Mon-Thu until the day-open cooling, real SL kept in GV    |
//| FXRS_<ticket>, then put back (closed at market if price is past).  |
//| Tight pairs EURUSD/USDJPY/GBPUSD keep their SL. Plus the 1.27      |
//| rollover-wick filter: the first H1 candle after server midnight    |
//| counts only prev close -> close for the wave swings.               |
//| 1.01 (Aamir 23-Dec card): live brake - the monitor's LIVE pair     |
//| score (public live.json) must also be > 25 on the Sunday bias side |
//| for a NEW entry; open trades are never touched. Stale feed (> 3h   |
//| or other week) = Sunday score used.                                |
//| Backtest (backtests/elliott-wave/results.md, MT5 H1, 8 plan weeks |
//| 19 Oct-14 Dec): 51 trades, 45% win, +0.13R/trade. Unfiltered 8y:   |
//| -0.06R/trade, so the edge (if any) comes from the weekly bias.     |
//|                                                                  |
//| Wave logic = 1:1 port of the Pine (defaults): swing 5 candles each |
//| side, wave 2 >= 50% of wave 1, wave 3 must be the longest, wave 1  |
//| start = most extreme swing of the last 100 candles, count dropped  |
//| after 400 candles. Entry: H1 CLOSE beyond the high (BUY) / low     |
//| (SELL) of the 5 candles after wave 2 -> market order at the next   |
//| H1 open. SL 5 pips beyond the start of wave 1. TP = TP_R x R net   |
//| of commission. Everything decided on closed H1 candles.            |
//|                                                                  |
//| Same house rules as the FX Bias Monitor: High news block +/-30 min |
//| (plan.csv news rows, either currency), no-hedge guard (any magic / |
//| manual position or pending order the other way on the symbol),   |
//| week-open 3h / day-open 2h cooling, Friday cutoff 16:00 UTC, spread |
//| <= 15% of SL, max 3 entries per pair per week, one open per pair. |
//| MaxDailyExposurePct (5ers 3%): today's closed loss + the risk to   |
//| SL of EVERY open position on the account (all EAs and manual) +    |
//| the new trade must stay within this % of the day's start balance.  |
//|                                                                  |
//| Dashboard: uploads live_ew_ftmo.json to the private repo 'live' branch     |
//| (trades, result history, wave points, H1 bars for the live chart). |
//|                                                                  |
//| Setup: attach to ONE chart (any symbol / timeframe). Allow        |
//| WebRequest for https://raw.githubusercontent.com and               |
//| https://api.github.com (Tools > Options > Expert Advisors).        |
//+------------------------------------------------------------------+
#property copyright "PairPulse"
#property version   "1.04"
#include <Trade\Trade.mqh>
#property strict

input group "=== Plan / bias ==="
input string PlanURL        = "https://raw.githubusercontent.com/aamirrehansh/fx-bias-dashboard/main/data/plan.csv";
input int    PlanRefreshMin = 60;      // re-download the plan every N minutes
input double ScoreMin       = 25.0;    // trade only pairs whose Sunday |score| is above this, on the bias side
input bool   SkipTierNO     = false;   // true = also skip pairs the plan marks tier NO (paused). Backtest used the score only
input bool   UseLiveBrake   = true;    // 1.01: new entry only while the LIVE pair score is also > ScoreMin on the Sunday bias side
input string LiveURL        = "https://raw.githubusercontent.com/aamirrehansh/fx-bias-dashboard/live/data/live.json";   // public monitor feed (live pair scores)
input int    LiveMaxAgeMin  = 180;     // older live feed = brake off (Sunday score used)
input string SymbolSuffix   = "";      // broker suffix, e.g. ".r" (blank = auto-detect)
input group "=== Elliott Wave Planner V4 (Pine defaults) ==="
input int    SwingLen       = 5;       // swing size (candles each side)
input double W2MinPct       = 50.0;    // wave 2 must pull back at least % of wave 1
input bool   W3Longest      = true;    // wave 3 must be the longest wave
input int    LookbackBars   = 100;     // wave 1 starts from the lowest low / highest high of the last N candles
input int    MaxAgeBars     = 400;     // drop a count after N candles
input double StopPips       = 5.0;     // SL pips beyond the start of wave 1
input int    WarmupBars     = 3000;    // H1 candles replayed at start to rebuild the counts
input group "=== Trading ==="
input bool   AutoTradeOn    = true;    // open trades automatically (also needs Algo Trading ON)
input double RiskPct        = 0.5;      // risk % of balance per trade
input double TP_R           = 1.5;     // TP in R, net of commission (Aamir 23-Dec: 1.5R)
input double MaxDailyExposurePct = 4.0; // 0 = off. Closed loss today + open risk of all positions + new trade <= this % of the day's start balance
input double CommissionPerLot = 7.0;   // round-turn commission per lot in account currency
input int    TriggerMaxAgeBars = 3;    // enter up to N H1 candles after the trigger close (covers news / cooling waits)
input int    MaxTradesPerPairWeek = 3; // entries per pair per plan week
input int    MaxOpenTrades  = 4;       // open trades by this EA at once
input bool   SkipAsianHours = true;    // 1.04: no entry when the trigger candle (or now) is in server hours AsianStartHour..AsianEndHour-1
input int    AsianStartHour = 0;       // 1.04: server hour (OneRoyal/5ers/FTMO servers GMT+2 winter / +3 summer)
input int    AsianEndHour   = 7;       // 1.04
input bool   UseD20Filter   = true;    // 1.04: take a trade only if the last Daily close vs the close D20Days days earlier moved AGAINST the trade
input int    D20Days        = 20;      // 1.04
input double MaxTotalLossPct= 10.0;     // 1.04: account max-loss guard, 0 = off. No new entry if balance - open risk to SL - new risk < InitialBalance x (1 - this %)
input double InitialBalance = 100000.0;     // 1.04: account starting balance for MaxTotalLossPct (0 = guard off)
input int    MaxPerCurrency = 2;       // Ccy cap (Aamir 31-Dec): max open trades holding one currency, whole account (all EAs + manual, either direction). 0 = off
input int    WeekOpenCoolMin= 180;     // no new entry in the first N minutes after week open
input int    DayOpenCoolMin = 120;     // no new entry in the first N minutes after each day open (server)
input int    NewsBlockMin   = 30;      // no entry within N minutes of High news for either currency (0 = off). No pre-news exit
input bool   RollSLOff      = true;    // 1.02: take the broker SL off this EA's trades around the daily close (spread spike), put it back after the day-open cooling
input int    RollSLBeforeMin= 120;     // 1.02: SL comes off this many minutes before server midnight, Mon-Thu; back on DayOpenCoolMin after the open (Mon-Fri)
input string RollSLSkipPairs= "EURUSD,USDJPY,GBPUSD";   // 1.02: tight-spread pairs that keep their SL through the rollover
input bool   IgnoreRollWicks= true;    // 1.02: first H1 candle after server midnight counts only prev close -> close for the swings (TradingView-like)
input double MaxSpreadPctSL = 15.0;    // skip while spread > this % of the SL distance (0 = off)
input int    FridayCutoffUTC= 16;      // no new entries on Friday from this UTC hour
input int    SlippagePoints = 20;
input long   TradeMagic     = 20261225;
input group "=== Dashboard / alerts ==="
input string AccountLabel   = "FTMO EW";
input string GitHubToken    = "";      // same token as the FX Bias Monitor (Contents read/write on fx-bias-private); blank = no upload
input string GitHubRepo     = "aamirrehansh/fx-bias-private";
input string GitHubBranch   = "live";
input string LiveFileName   = "live_ew_ftmo.json";
input int    PublishMinutes = 11;     // upload at most every N minutes (and on any trade event)
input int    OpenTradePublishSec = 60; // while one of this EA's trades is open, upload every N seconds (0 = off)
input int    ChartBars      = 240;     // H1 candles sent per chart
input bool   PushAlerts     = true;    // phone push: trade opened / closed only
input bool   PopupAlerts    = true;

//------------------------------------------------------------------ types
struct Piv { int dir; int bar; double px; datetime t; };
struct Cnt
{
   int d, stage, status, ending, rule;
   double trig, stop;
   double px[6]; int bx[6]; datetime tx[6];
};
struct Sig { bool on; int d; double stop, trig, close; double px[3]; datetime tx[3]; datetime barT; };
struct NewsRow { datetime tUtc; string ccy, impact, name; };

string PAIRS[28]={"AUDCAD","AUDCHF","AUDJPY","AUDNZD","AUDUSD","CADCHF","CADJPY","CHFJPY","EURAUD","EURCAD","EURCHF","EURGBP","EURJPY","EURNZD","EURUSD",
                  "GBPAUD","GBPCAD","GBPCHF","GBPJPY","GBPNZD","GBPUSD","NZDCAD","NZDCHF","NZDJPY","NZDUSD","USDCAD","USDCHF","USDJPY"};

void CntReset(Cnt &k)
{
   k.d=0; k.stage=0; k.status=0; k.ending=0; k.rule=0; k.trig=EMPTY_VALUE; k.stop=EMPTY_VALUE;
   for(int i=0;i<6;i++){ k.px[i]=EMPTY_VALUE; k.bx[i]=0; k.tx[i]=0; }
}

//------------------------------------------------------------------ wave engine (one per symbol)
class CEW
{
public:
   string   pair, sym;
   double   pip;
   int      nb;                 // candles processed
   datetime lastT;              // last processed (closed) H1 candle open time
   double   lastC;              // 1.02: close of that candle (rollover-wick filter)
   bool     ready;
   double   bh[], bl[];         // rolling high / low of the last 2*SwingLen+1 candles
   datetime bt[];               // and their open times
   Piv      sw[];
   Cnt      c[2];               // 0 = buy count, 1 = sell count
   Sig      sg[2];              // last entry trigger per side

   void Init(const string p,const string s)
   {
      pair=p; sym=s; nb=0; lastT=0; lastC=0; ready=false; ArrayResize(bh,0); ArrayResize(bl,0); ArrayResize(bt,0); ArrayResize(sw,0);
      CntReset(c[0]); CntReset(c[1]); sg[0].on=false; sg[1].on=false;
      int dg=(int)SymbolInfoInteger(s,SYMBOL_DIGITS);
      pip=SymbolInfoDouble(s,SYMBOL_POINT)*((dg==3 || dg==5) ? 10.0 : 1.0);
   }
   void SetWave(Cnt &k,const int i,const Piv &p){ k.px[i]=p.px; k.bx[i]=p.bar; k.tx[i]=p.t; k.stage=i; if(i==2) k.px[3]=EMPTY_VALUE; }
   void Plan(Cnt &k,const double hiA,const double loA,const double a){ k.trig=(k.d==1 ? hiA : loA); k.stop=k.px[0]-k.d*a; }
   bool Still(const Cnt &k){ return MathAbs(k.px[3]-k.px[2])<MathAbs(k.px[1]-k.px[0]); }
   bool Deep(const Cnt &k,const int i,const double v){ return k.d*k.px[i]-v >= MathAbs(k.px[1]-k.px[2])/3.0; }

   int Advance(Cnt &k,const Piv &p,const double hiA,const double loA,const double a)
   {
      int broke=0, d=k.d; double v=d*p.px;
      if(p.dir==d)
      {
         if((k.stage==2 && v>d*k.px[1] && (k.px[3]==EMPTY_VALUE || v>d*k.px[3])) || (k.stage==3 && v>d*k.px[3]))
         {
            SetWave(k,3,p);
            if(k.status==0) k.status=3;
         }
         else if((k.stage==4 && v>d*k.px[3]) || (k.stage==5 && v>d*k.px[5]))
         {
            SetWave(k,5,p);
            double l1=MathAbs(k.px[1]-k.px[0]), l3=MathAbs(k.px[3]-k.px[2]), l5=MathAbs(k.px[5]-k.px[4]);
            if(W3Longest ? (l3<l1 || l5>l3) : (l3<l1 && l3<l5)) broke=2;
         }
      }
      else
      {
         if(k.stage==2 && v<d*k.px[2] && v>d*k.px[0])
         {
            SetWave(k,2,p);
            if(k.status==0) Plan(k,hiA,loA,a);
         }
         else if((k.stage==3 && Deep(k,3,v)) || (k.stage==4 && v<d*k.px[4]))
         {
            if(W3Longest && k.stage==3 && Still(k)) k.stage=2;
            else if(v<=d*k.px[1])
            {
               if(Still(k)) k.stage=2;
               else broke=3;
            }
            else SetWave(k,4,p);
         }
         else if(k.stage==5 && Deep(k,5,v)) k.ending=1;
      }
      return broke;
   }

   void FindNew(Cnt &old,const int d,const double hiA,const double loA,const double a)
   {
      int n=ArraySize(sw);
      if(n<3) return;
      Piv p2=sw[n-1];
      if(p2.dir!=-d) return;
      int i0=-1;
      for(int i=n-2;i>=0;i--)
      {
         if(sw[i].bar<p2.bar-LookbackBars) break;
         if(sw[i].dir==-d && (i0<0 || d*sw[i].px<d*sw[i0].px)) i0=i;
      }
      int i1=-1;
      if(i0>=0 && i0<n-2)
         for(int i=i0+1;i<=n-2;i++)
            if(sw[i].dir==d && (i1<0 || d*sw[i].px>d*sw[i1].px)) i1=i;
      if(!(i1>i0 && i0>=0)) return;
      Piv p0=sw[i0], p1=sw[i1];
      double w1=d*(p1.px-p0.px);
      bool ok=(w1>0 && d*p2.px>d*p0.px && d*(p1.px-p2.px)/w1>=W2MinPct/100.0);
      if(ok && i1<n-2)
         for(int i=i1+1;i<=n-2;i++)
            if(sw[i].dir==-d && d*sw[i].px<=d*p2.px) ok=false;
      if(ok && old.stage>=2) ok=(old.stage==2 && old.status!=1 && p0.bar>=old.bx[1]);
      if(!ok) return;
      CntReset(old); old.d=d;
      SetWave(old,0,p0); SetWave(old,1,p1); SetWave(old,2,p2);
      Plan(old,hiA,loA,a);
   }

   // one closed H1 candle
   void Bar(const datetime t,const double h,const double l,const double cl)
   {
      int b=nb; nb++;
      int m=ArraySize(bh); int W=2*SwingLen+1;
      if(m<W){ ArrayResize(bh,m+1); ArrayResize(bl,m+1); ArrayResize(bt,m+1); bh[m]=h; bl[m]=l; bt[m]=t; }
      else { for(int i=0;i<W-1;i++){ bh[i]=bh[i+1]; bl[i]=bl[i+1]; bt[i]=bt[i+1]; } bh[W-1]=h; bl[W-1]=l; bt[W-1]=t; }
      double buf=StopPips*pip;
      // live checks (Pine live())
      for(int s=0;s<2;s++)
      {
         if(c[s].stage<2) continue;
         int d=c[s].d;
         double ag=(d==1 ? l : h), al=(d==1 ? h : l);
         if(c[s].stage==2 && d*ag<d*c[s].px[0]){ c[s].ending=2; c[s].rule=1; }
         else if((c[s].stage==3 || c[s].stage==4) && d*ag<=d*c[s].px[1])
         {
            if(Still(c[s])) c[s].stage=2;
            else { c[s].ending=2; c[s].rule=3; }
         }
         else if(W3Longest && c[s].stage>=4 && d*(al-c[s].px[4])>MathAbs(c[s].px[3]-c[s].px[2])){ c[s].ending=2; c[s].rule=2; }
         else if(c[s].stage==2 && c[s].status==0 && d*cl>d*c[s].trig)
         {
            c[s].status=1;
            sg[s].on=true; sg[s].d=d; sg[s].stop=c[s].stop; sg[s].trig=c[s].trig; sg[s].close=cl; sg[s].barT=t;
            for(int q=0;q<3;q++){ sg[s].px[q]=c[s].px[q]; sg[s].tx[q]=c[s].tx[q]; }
         }
         if(c[s].ending==0 && b-c[s].bx[0]>MaxAgeBars) c[s].ending=3;
      }
      // swing points confirmed SwingLen candles later (Pine pivothigh / pivotlow)
      if(ArraySize(bh)==W)
      {
         int cI=SwingLen; double hiA=bh[W-1], loA=bl[W-1];
         for(int i=W-SwingLen;i<W;i++){ hiA=MathMax(hiA,bh[i]); loA=MathMin(loA,bl[i]); }
         bool isH=true, isL=true;
         for(int i=0;i<cI;i++){ if(!(bh[cI]>bh[i])) isH=false; if(!(bl[cI]<bl[i])) isL=false; }
         for(int i=cI+1;i<W;i++){ if(!(bh[cI]>=bh[i])) isH=false; if(!(bl[cI]<=bl[i])) isL=false; }
         for(int step=0;step<2;step++)
         {
            bool on=(step==0 ? isH : isL); if(!on) continue;
            Piv p; p.dir=(step==0 ? 1 : -1); p.bar=b-SwingLen; p.px=(step==0 ? bh[cI] : bl[cI]); p.t=bt[cI];
            int n=ArraySize(sw);
            if(n>=400){ for(int i=0;i<n-1;i++) sw[i]=sw[i+1]; n--; ArrayResize(sw,n); }
            ArrayResize(sw,n+1); sw[n]=p;
            for(int s=0;s<2;s++)
            {
               int d=(s==0 ? 1 : -1);
               if(c[s].stage>=2 && c[s].ending==0)
               {
                  int br=Advance(c[s],p,hiA,loA,buf);
                  if(br>0){ c[s].ending=2; c[s].rule=br; }
               }
               if(c[s].ending==0) FindNew(c[s],d,hiA,loA,buf);
            }
         }
      }
      for(int s=0;s<2;s++) if(c[s].ending>0) CntReset(c[s]);
      lastT=t;
   }

   // feed every closed H1 candle not processed yet
   bool Update()
   {
      datetime cur=iTime(sym,PERIOD_H1,0); if(cur<=0) return false;
      MqlRates rt[]; ArraySetAsSeries(rt,false);
      int got=0;
      if(!ready) got=CopyRates(sym,PERIOD_H1,1,WarmupBars,rt);
      else { if(iTime(sym,PERIOD_H1,1)<=lastT) return true; got=CopyRates(sym,PERIOD_H1,lastT+1,cur-1,rt); }
      if(got<=0) return false;
      if(!ready && got<MathMin(WarmupBars,500)) return false;   // history still loading
      for(int i=0;i<got;i++)
      {
         if(rt[i].time<=lastT || rt[i].time>=cur) continue;
         double h=rt[i].high, l=rt[i].low;
         if(IgnoreRollWicks && lastC>0){ MqlDateTime m; TimeToStruct(rt[i].time,m); if(m.hour==0){ h=MathMax(lastC,rt[i].close); l=MathMin(lastC,rt[i].close); } }
         Bar(rt[i].time,h,l,rt[i].close); lastC=rt[i].close;
      }
      if(!ready){ ready=true; PrintFormat("EW %s: %d H1 candles replayed, buy count stage %d, sell count stage %d",pair,nb,c[0].stage,c[1].stage); }
      return true;
   }
};

//------------------------------------------------------------------ globals
CEW      gEW[28];
CTrade   gTrade;
string   gWeekId="", gWeekEnd="", gWeekLabel="", gPlanText="";
string   gBias[28]; double gScore[28]; string gTier[28];
NewsRow  gNews[];
string   gTradeLog[], gTradeStat[], gEwTrades[], gPush[];
datetime gLastPlan=0, gLastPublish=0, gLastPush=0, gLastBar=0, gRetryAt=0;
string   gLiveSha="";
double   gDayRisk=0, gDayLimit=0;
double   gLive[28]; string gLiveWeek=""; datetime gLiveAt=0, gLastLiveGet=0;

int    ServerOffset(){ return (int)(TimeTradeServer()-TimeGMT()); }
string IsoUtc(const datetime t){ MqlDateTime m; TimeToStruct(t,m); return StringFormat("%04d-%02d-%02dT%02d:%02d:%02dZ",m.year,m.mon,m.day,m.hour,m.min,m.sec); }
string JsonEsc(const string s){ string r=s; StringReplace(r,"\\","\\\\"); StringReplace(r,"\"","\\\""); return r; }
string D2S(const double v,const int d){ if(v==EMPTY_VALUE) return "null"; return DoubleToString(v,d); }
double Num(const string s){ string t=s; StringTrimLeft(t); StringTrimRight(t); if(t=="") return EMPTY_VALUE; return StringToDouble(t); }
int    Digs(const string sym){ return (int)SymbolInfoInteger(sym,SYMBOL_DIGITS); }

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

//------------------------------------------------------------------ plan.csv (same file as the FX Bias Monitor)
bool HttpGet(const string url,string &body)
{
   char data[], res[]; string rh;
   ResetLastError();
   int code=WebRequest("GET",url,"User-Agent: PairPulseEW\r\nCache-Control: no-cache\r\n",8000,data,res,rh);
   if(code!=200){ if(code==-1) PrintFormat("WebRequest error %d for %s (add the URL in Tools > Options > Expert Advisors)",GetLastError(),url); return false; }
   body=CharArrayToString(res,0,WHOLE_ARRAY,CP_UTF8);
   return true;
}
void LoadPlan()
{
   gLastPlan=TimeGMT();
   string txt="";
   if(HttpGet(PlanURL+"?t="+IntegerToString((long)TimeGMT()),txt))
   {
      int h=FileOpen("FXBias\\plan_ew.csv",FILE_WRITE|FILE_TXT|FILE_COMMON|FILE_ANSI);
      if(h!=INVALID_HANDLE){ FileWriteString(h,txt); FileClose(h); }
   }
   else
   {
      int h=FileOpen("FXBias\\plan_ew.csv",FILE_READ|FILE_TXT|FILE_COMMON|FILE_ANSI);
      if(h==INVALID_HANDLE) return;
      while(!FileIsEnding(h)) txt+=FileReadString(h)+"\n";
      FileClose(h);
   }
   if(txt=="" || txt==gPlanText) return;
   gPlanText=txt;
   string lines[]; int n=StringSplit(txt,'\n',lines);
   for(int i=0;i<28;i++){ gBias[i]=""; gScore[i]=0; gTier[i]=""; }
   ArrayResize(gNews,0);
   for(int i=0;i<n;i++)
   {
      string ln=lines[i]; StringReplace(ln,"\r",""); if(ln=="") continue;
      string f[]; int k=StringSplit(ln,',',f); if(k<2) continue;
      if(f[0]=="WEEK" && k>=4){ gWeekId=f[1]; gWeekEnd=f[2]; gWeekLabel=f[3]; }
      else if(f[0]=="P" && k>=5)
      {
         for(int j=0;j<28;j++) if(PAIRS[j]==f[1]){ gBias[j]=f[2]; gTier[j]=f[3]; gScore[j]=Num(f[4]); if(gScore[j]==EMPTY_VALUE) gScore[j]=0; }
      }
      else if(f[0]=="N" && k>=11)
      {
         NewsRow r; r.ccy=f[3]; r.impact=f[4]; r.name=f[10]; for(int j=11;j<k;j++) r.name+=" "+f[j];
         string dd=f[1]; StringReplace(dd,"-",".");
         r.tUtc=StringToTime(dd+" "+(f[2]=="" ? "00:00" : f[2]))-5*3600;   // plan times are PKT (UTC+5)
         int m=ArraySize(gNews); ArrayResize(gNews,m+1); gNews[m]=r;
      }
   }
   int q=0; for(int j=0;j<28;j++) if(Qualifies(j)) q++;
   PrintFormat("EW: plan %s loaded, %d pairs with |score| > %.0f, %d news rows",gWeekLabel,q,ScoreMin,ArraySize(gNews));
}
bool Qualifies(const int j)
{
   if(gBias[j]=="" || MathAbs(gScore[j])<=ScoreMin) return false;
   if(SkipTierNO && gTier[j]=="NO") return false;
   return true;
}
int BiasDir(const int j){ return gBias[j]=="BUY" ? 1 : (gBias[j]=="SELL" ? -1 : 0); }
// 1.01 live brake: the FX Bias Monitor's live pair scores (public live.json "pairs")
datetime IsoToUtc(const string iso){ string t=iso; StringReplace(t,"T"," "); StringReplace(t,"Z",""); StringReplace(t,"-","."); return StringToTime(t); }
string JStr(const string s,const string key){ int a=StringFind(s,"\""+key+"\":\""); if(a<0) return ""; a+=StringLen(key)+4; int e=StringFind(s,"\"",a); return e<0 ? "" : StringSubstr(s,a,e-a); }
void LoadLive()
{
   if(!UseLiveBrake || TimeGMT()-gLastLiveGet<300) return;
   gLastLiveGet=TimeGMT();
   string txt="";
   if(!HttpGet(LiveURL+"?t="+IntegerToString((long)TimeGMT()),txt)) return;
   StringReplace(txt," ","");
   string wk=JStr(txt,"week"), at=JStr(txt,"at");
   int ps=StringFind(txt,"\"pairs\":["); if(ps<0 || wk=="" || at=="") return;
   int pe=StringFind(txt,"]",ps); if(pe<0) return;
   string blk=StringSubstr(txt,ps,pe-ps);
   for(int j=0;j<28;j++)
   {
      gLive[j]=EMPTY_VALUE;
      int a=StringFind(blk,"\"pair\":\""+PAIRS[j]+"\""); if(a<0) continue;
      int b=StringFind(blk,"\"score\":",a); if(b<0) continue;
      int e=b+8, m=StringLen(blk), q=e;
      while(q<m){ ushort ch=StringGetCharacter(blk,q); if(ch==',' || ch=='}') break; q++; }
      string v=StringSubstr(blk,e,q-e); if(v!="" && v!="null") gLive[j]=StringToDouble(v);
   }
   gLiveWeek=wk; gLiveAt=IsoToUtc(at);
}
bool LiveFresh(){ return UseLiveBrake && gLiveWeek!="" && gLiveWeek==gWeekId && TimeGMT()-gLiveAt<=LiveMaxAgeMin*60; }

//------------------------------------------------------------------ house rules
bool InCooling(const string sym)
{
   datetime now=TimeTradeServer();
   datetime d0=iTime(sym,PERIOD_D1,0); if(d0<=0) return true;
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
double LossPerLot(const string sym,const double dist)
{
   double ts=SymbolInfoDouble(sym,SYMBOL_TRADE_TICK_SIZE), tv=SymbolInfoDouble(sym,SYMBOL_TRADE_TICK_VALUE_LOSS);
   if(tv<=0) tv=SymbolInfoDouble(sym,SYMBOL_TRADE_TICK_VALUE);
   if(ts<=0 || tv<=0) return 0;
   return dist/ts*tv;
}
// 5ers daily exposure: today's closed loss (all deals) + risk to SL of every open position (all magics / manual).
// A position with no SL counts its current floating loss (the FX Bias Monitor's rollover SL lift keeps the real SL in GV FXRS_<ticket>).
double DayExposure(double &dayStart,int &noSL)
{
   noSL=0;
   datetime now=TimeTradeServer(), d0=(datetime)((long)now-(long)now%86400);
   double closed=0;
   if(HistorySelect(d0,TimeCurrent()+60))
      for(int i=0;i<HistoryDealsTotal();i++)
      {
         ulong d=HistoryDealGetTicket(i); if(d==0) continue;
         long ty=HistoryDealGetInteger(d,DEAL_TYPE); if(ty!=DEAL_TYPE_BUY && ty!=DEAL_TYPE_SELL) continue;   // skip balance / credit rows
         closed+=HistoryDealGetDouble(d,DEAL_PROFIT)+HistoryDealGetDouble(d,DEAL_SWAP)+HistoryDealGetDouble(d,DEAL_COMMISSION);
      }
   dayStart=AccountInfoDouble(ACCOUNT_BALANCE)-closed;
   double risk=MathMax(0.0,-closed);
   for(int i=PositionsTotal()-1;i>=0;i--)
   {
      ulong tk=PositionGetTicket(i); if(tk==0) continue;
      string sym=PositionGetString(POSITION_SYMBOL);
      bool buy=(PositionGetInteger(POSITION_TYPE)==POSITION_TYPE_BUY);
      double op=PositionGetDouble(POSITION_PRICE_OPEN), sl=PositionGetDouble(POSITION_SL), vol=PositionGetDouble(POSITION_VOLUME);
      if(sl<=0){ string k="FXRS_"+IntegerToString((long)tk); if(GlobalVariableCheck(k)) sl=GlobalVariableGet(k); }
      if(sl<=0){ noSL++; risk+=MathMax(0.0,-(PositionGetDouble(POSITION_PROFIT)+PositionGetDouble(POSITION_SWAP))); continue; }
      double adverse=(buy ? op-sl : sl-op);           // > 0 = SL still below (BUY) / above (SELL) the entry
      if(adverse>0) risk+=LossPerLot(sym,adverse)*vol;
      risk+=MathMax(0.0,-PositionGetDouble(POSITION_SWAP));
   }
   return risk;
}
string WeekGv(const string pair){ return "EWN_"+IntegerToString(TradeMagic)+"_"+gWeekId+"_"+pair; }
void Note(const string pair,const string st)
{
   int n=ArraySize(gTradeStat);
   for(int i=0;i<n;i++) if(StringFind(gTradeStat[i],pair+" ")==0){ gTradeStat[i]=pair+" "+st; return; }
   ArrayResize(gTradeStat,n+1); gTradeStat[n]=pair+" "+st;
}
void Queue(const string msg)
{
   Print(msg);
   if(PopupAlerts) Alert(msg);
   if(!PushAlerts) return;
   string m=msg; if(StringLen(m)>255) m=StringSubstr(m,0,252)+"...";
   int n=ArraySize(gPush); ArrayResize(gPush,n+1); gPush[n]=m;
}
void FlushPush()
{
   if(ArraySize(gPush)==0 || TimeLocal()-gLastPush<7) return;
   if(!SendNotification(gPush[0])) Print("SendNotification failed ",GetLastError()," (set MetaQuotes ID in Tools > Options > Notifications)");
   gLastPush=TimeLocal();
   int n=ArraySize(gPush); for(int i=0;i<n-1;i++) gPush[i]=gPush[i+1]; ArrayResize(gPush,n-1);
}

//------------------------------------------------------------------ wave record of each trade (file, survives restarts)
string EwFile(){ return "FXBias\\ew_trades_"+IntegerToString(TradeMagic)+".txt"; }
void LoadEwTrades()
{
   ArrayResize(gEwTrades,0);
   int h=FileOpen(EwFile(),FILE_READ|FILE_TXT|FILE_COMMON|FILE_ANSI); if(h==INVALID_HANDLE) return;
   while(!FileIsEnding(h)){ string s=FileReadString(h); if(StringLen(s)>5){ int n=ArraySize(gEwTrades); ArrayResize(gEwTrades,n+1); gEwTrades[n]=s; } }
   FileClose(h);
}
void SaveEwTrade(const string j)
{
   int n=ArraySize(gEwTrades); ArrayResize(gEwTrades,n+1); gEwTrades[n]=j;
   int h=FileOpen(EwFile(),FILE_READ|FILE_WRITE|FILE_TXT|FILE_COMMON|FILE_ANSI);
   if(h==INVALID_HANDLE) return;
   FileSeek(h,0,SEEK_END); FileWriteString(h,j+"\n"); FileClose(h);
}
string SrvIso(const datetime srv){ return IsoUtc(srv-ServerOffset()); }

//------------------------------------------------------------------ entries
// 1.04 filters
bool InAsian(const datetime srv){ MqlDateTime m; TimeToStruct(srv,m); return AsianStartHour<AsianEndHour ? (m.hour>=AsianStartHour && m.hour<AsianEndHour) : (m.hour>=AsianStartHour || m.hour<AsianEndHour); }
// +1 = last D1 close above the close D20Days earlier, -1 = below, 0 = no data
int D20Dir(const string sym)
{
   double c1=iClose(sym,PERIOD_D1,1), cN=iClose(sym,PERIOD_D1,D20Days);
   if(c1<=0 || cN<=0) return 0;
   return c1>cN ? 1 : (c1<cN ? -1 : 0);
}
double OpenRisk()
{
   double risk=0;
   for(int i=PositionsTotal()-1;i>=0;i--)
   {
      ulong tk=PositionGetTicket(i); if(tk==0) continue;
      string sym=PositionGetString(POSITION_SYMBOL);
      bool buy=(PositionGetInteger(POSITION_TYPE)==POSITION_TYPE_BUY);
      double op=PositionGetDouble(POSITION_PRICE_OPEN), sl=PositionGetDouble(POSITION_SL), vol=PositionGetDouble(POSITION_VOLUME);
      if(sl<=0){ string k="FXRS_"+IntegerToString((long)tk); if(GlobalVariableCheck(k)) sl=GlobalVariableGet(k); }
      if(sl<=0){ risk+=MathMax(0.0,-(PositionGetDouble(POSITION_PROFIT)+PositionGetDouble(POSITION_SWAP))); continue; }
      double adverse=(buy ? op-sl : sl-op);
      if(adverse>0) risk+=LossPerLot(sym,adverse)*vol;
   }
   return risk;
}
void AutoTrade()
{
   ArrayResize(gTradeStat,0);
   MqlDateTime g; TimeToStruct(TimeGMT(),g);
   bool weekOk=(gWeekId!="");
   if(weekOk)
   {
      string ws=gWeekId, we=gWeekEnd; StringReplace(ws,"-","."); StringReplace(we,"-",".");
      datetime wS=StringToTime(ws+" 00:00")-5*3600-12*3600, wE=StringToTime(we+" 23:59")-5*3600;
      weekOk=(TimeGMT()>=wS && TimeGMT()<=wE);
   }
   bool algo=(TerminalInfoInteger(TERMINAL_TRADE_ALLOWED) && MQLInfoInteger(MQL_TRADE_ALLOWED));
   bool retry=false;
   for(int j=0;j<28;j++)
   {
      CEW *e=GetPointer(gEW[j]);
      if(e.sym==""){ continue; }
      if(!Qualifies(j)){ continue; }
      int bd=BiasDir(j); int s=(bd==1 ? 0 : 1);
      string side=(bd==1 ? "BUY" : "SELL");
      Cnt k=e.c[s];
      string cs=(k.stage<2 ? "no count" : StringFormat("wave %d found, %s",k.stage,(k.status==0 ? StringFormat("entry on close beyond %s",DoubleToString(k.trig,Digs(e.sym))) : (k.status==1 ? "triggered" : "skipped"))));
      int tot=0;
      if(OpenOurs(e.sym,tot)>0){ Note(e.pair,side+" in trade"); continue; }
      string lvTx="";
      if(UseLiveBrake)
      {
         if(LiveFresh() && gLive[j]!=EMPTY_VALUE)
         {
            lvTx=StringFormat(", live %+.1f",gLive[j]);
            if(bd*gLive[j]<=ScoreMin){ Note(e.pair,StringFormat("%s Sunday %+.1f%s · live brake (needs > %.0f on the bias side), no new entry · %s",side,gScore[j],lvTx,ScoreMin,cs)); continue; }
         }
         else lvTx=", live score stale (Sunday used)";
      }
      Note(e.pair,StringFormat("%s Sunday %+.1f%s · %s",side,gScore[j],lvTx,cs));
      if(!e.sg[s].on) continue;
      Sig sg=e.sg[s];
      datetime cur=iTime(e.sym,PERIOD_H1,0);
      if(cur-sg.barT > (TriggerMaxAgeBars)*3600) continue;                  // trigger too old
      string key="EWT_"+IntegerToString(TradeMagic)+"_"+e.pair+"_"+IntegerToString((long)sg.tx[0])+"_"+IntegerToString((long)sg.tx[2]);
      if(StringLen(key)>63) key=StringSubstr(key,0,63);
      if(GlobalVariableCheck(key)) continue;                                // this count already traded
      string pre=StringFormat("%s TRIGGER (close %s beyond %s), ",side,DoubleToString(sg.close,Digs(e.sym)),DoubleToString(sg.trig,Digs(e.sym)));
      if(SkipAsianHours && (InAsian(sg.barT) || InAsian(TimeTradeServer()))){ Note(e.pair,pre+StringFormat("skipped: Asian hours (server %02d-%02d)",AsianStartHour,AsianEndHour)); continue; }   // 1.04
      if(UseD20Filter)   // 1.04
      {
         int dd=D20Dir(e.sym);
         if(dd==bd){ Note(e.pair,pre+StringFormat("skipped: %d-day Daily move already in the trade direction (filter wants a fresh move)",D20Days)); GlobalVariableSet(key,1); continue; }
      }
      if(!AutoTradeOn){ Note(e.pair,pre+"AutoTradeOn = false"); continue; }
      if(!weekOk){ Note(e.pair,pre+"outside the plan week"); continue; }
      if(g.day_of_week==5 && g.hour>=FridayCutoffUTC){ Note(e.pair,pre+"Friday cutoff"); continue; }
      if(!algo){ Note(e.pair,pre+"Algo Trading is off"); continue; }
      int done=(GlobalVariableCheck(WeekGv(e.pair)) ? (int)GlobalVariableGet(WeekGv(e.pair)) : 0);
      if(done>=MaxTradesPerPairWeek){ Note(e.pair,pre+StringFormat("%d trade(s) taken this week",done)); continue; }
      if(tot>=MaxOpenTrades){ Note(e.pair,pre+"max open trades reached"); retry=true; continue; }
      string why="";
      if(InCooling(e.sym)){ Note(e.pair,pre+"waiting: week / day open cooling"); retry=true; continue; }
      if(NewsNear(e.pair,why)){ Note(e.pair,pre+"waiting: High news "+why); retry=true; continue; }
      MqlTick tk; if(!SymbolInfoTick(e.sym,tk)){ retry=true; continue; }
      bool buy=(bd==1); int dg=Digs(e.sym);
      double px=(buy ? tk.ask : tk.bid), sl=NormalizeDouble(buy ? sg.stop : sg.stop+(tk.ask-tk.bid),dg);
      double dist=MathAbs(px-sl);
      if(dist<=0 || (buy && sl>=tk.bid) || (!buy && sl<=tk.ask)){ Note(e.pair,pre+"price already beyond the SL, skipped"); GlobalVariableSet(key,1); continue; }
      double spr=tk.ask-tk.bid;
      if(MaxSpreadPctSL>0 && spr>dist*MaxSpreadPctSL/100.0){ Note(e.pair,pre+StringFormat("waiting: spread %.1f%% of SL",spr/dist*100)); retry=true; continue; }
      double lossLot=LossPerLot(e.sym,dist)+CommissionPerLot;
      if(lossLot<=0){ Note(e.pair,pre+"no tick value"); continue; }
      double bal=AccountInfoDouble(ACCOUNT_BALANCE), riskMoney=bal*RiskPct/100.0;
      double step=SymbolInfoDouble(e.sym,SYMBOL_VOLUME_STEP), vmin=SymbolInfoDouble(e.sym,SYMBOL_VOLUME_MIN), vmax=SymbolInfoDouble(e.sym,SYMBOL_VOLUME_MAX);
      double lots=MathMin(MathFloor(riskMoney/lossLot/step)*step,vmax);
      if(lots<vmin){ Note(e.pair,pre+StringFormat("risk %.2f%% too small for min lot",RiskPct)); continue; }
      if(MaxDailyExposurePct>0)
      {
         double ds=0; int ns=0; double ex=DayExposure(ds,ns), newR=lots*lossLot, lim=ds*MaxDailyExposurePct/100.0;
         gDayRisk=ex; gDayLimit=lim;
         if(ex+newR>lim){ Note(e.pair,pre+StringFormat("waiting: daily exposure %.2f + new %.2f > %.1f%% limit %.2f%s",ex,newR,MaxDailyExposurePct,lim,(ns>0 ? StringFormat(" (%d position(s) without SL counted at floating loss)",ns) : ""))); retry=true; continue; }
      }
      if(MaxTotalLossPct>0 && InitialBalance>0)   // 1.04 account max-loss guard
      {
         double floor=InitialBalance*(1.0-MaxTotalLossPct/100.0), worst=bal-OpenRisk()-lots*lossLot;
         if(worst<floor){ Note(e.pair,pre+StringFormat("BLOCKED (max loss guard): balance %.2f - open risk - new risk = %.2f < floor %.2f",bal,worst,floor)); continue; }
      }
      if(HedgeBlocked(e.sym,buy,why)){ Note(e.pair,pre+"BLOCKED (no hedge): "+why); retry=true; continue; }
      if(CcyCapBlocked(e.sym,why)){ Note(e.pair,pre+"BLOCKED (currency cap "+IntegerToString(MaxPerCurrency)+"): "+why); retry=true; continue; }   // 1.03
      double ts=SymbolInfoDouble(e.sym,SYMBOL_TRADE_TICK_SIZE), tvp=SymbolInfoDouble(e.sym,SYMBOL_TRADE_TICK_VALUE_PROFIT);
      if(tvp<=0) tvp=SymbolInfoDouble(e.sym,SYMBOL_TRADE_TICK_VALUE);
      double tpDist=(TP_R*lossLot+CommissionPerLot)/(tvp/ts);
      double tp=NormalizeDouble(buy ? px+tpDist : px-tpDist,dg);
      string cmt=StringFormat("PPEW %s W3 %s",e.pair,StringSubstr(gWeekId,5));
      gTrade.SetExpertMagicNumber((ulong)TradeMagic);
      gTrade.SetDeviationInPoints(SlippagePoints);
      gTrade.SetTypeFillingBySymbol(e.sym);
      bool ok=(buy ? gTrade.Buy(lots,e.sym,0,sl,tp,cmt) : gTrade.Sell(lots,e.sym,0,sl,tp,cmt));
      uint rc=gTrade.ResultRetcode();
      if(ok && (rc==TRADE_RETCODE_DONE || rc==TRADE_RETCODE_PLACED || rc==TRADE_RETCODE_DONE_PARTIAL))
      {
         GlobalVariableSet(key,1);
         GlobalVariableSet(WeekGv(e.pair),done+1);
         double fill=gTrade.ResultPrice(); if(fill<=0) fill=px;
         string msg=StringFormat("%s EW TRADE OPENED %s %s %.2f lots @ %s (wave 3 entry, risk %.2f%%). SL %s, TP %s (%.1fR).",AccountLabel,side,e.pair,lots,DoubleToString(fill,dg),RiskPct,DoubleToString(sl,dg),DoubleToString(tp,dg),TP_R);
         Note(e.pair,"OPENED "+side+" wave 3");
         string w=StringFormat("{\"at\":\"%s\",\"pair\":\"%s\",\"sym\":\"%s\",\"side\":\"%s\",\"price\":%s,\"sl\":%s,\"tp\":%s,\"risk\":%s,\"trig\":%s,\"sigBar\":\"%s\",\"w\":[[\"%s\",%s],[\"%s\",%s],[\"%s\",%s]]}",
                    IsoUtc(TimeGMT()),e.pair,e.sym,side,DoubleToString(fill,dg),DoubleToString(sl,dg),DoubleToString(tp,dg),D2S(RiskPct,2),DoubleToString(sg.trig,dg),SrvIso(sg.barT),
                    SrvIso(sg.tx[0]),DoubleToString(sg.px[0],dg),SrvIso(sg.tx[1]),DoubleToString(sg.px[1],dg),SrvIso(sg.tx[2]),DoubleToString(sg.px[2],dg));
         SaveEwTrade(w);
         string lg=StringFormat("{\"at\":\"%s\",\"pair\":\"%s\",\"side\":\"%s\",\"lots\":%s,\"price\":%s,\"sl\":%s,\"tp\":%s,\"band\":\"EW\",\"risk\":%s,\"d1Ret\":null,\"trigAt\":null,\"trig\":\"EW3\",\"live\":\"\"}",
                    IsoUtc(TimeGMT()),e.pair,side,DoubleToString(lots,2),DoubleToString(fill,dg),DoubleToString(sl,dg),DoubleToString(tp,dg),D2S(RiskPct,2));
         int n=ArraySize(gTradeLog); ArrayResize(gTradeLog,n+1); gTradeLog[n]=lg;
         Queue(msg);
         gLastPublish=0;
      }
      else
      {
         PrintFormat("EW %s: order failed retcode %u %s",e.pair,rc,gTrade.ResultRetcodeDescription());
         Note(e.pair,pre+StringFormat("order failed %u",rc)); retry=true;
      }
   }
   gRetryAt=(retry ? TimeGMT()+300 : 0);
}

//------------------------------------------------------------------ dashboard feed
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
      if(k<0) continue;
      string sym=HistoryDealGetString(d,DEAL_SYMBOL); int dg=Digs(sym);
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

//+------------------------------------------------------------------+
//| 1.02 rollover SL lift (same rule as FX Bias Monitor 1.26)         |
//+------------------------------------------------------------------+

// 1.03 (31-Dec): a trade of this EA with NO SL outside the rollover window and no saved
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
   Queue(msg); gLastPublish=0;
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
      int dg=Digs(sym);
      if(!SymbolInfoInteger(sym,SYMBOL_TRADE_MODE)) continue;
      gTrade.SetExpertMagicNumber((ulong)TradeMagic);
      gTrade.SetDeviationInPoints(SlippagePoints);
      if(win)
      {
         if(sl<=0 || GlobalVariableCheck(key) || RollSkip(sym)) continue;
         if(gTrade.PositionModify(tk,0,tp))
         {
            GlobalVariableSet(key,sl);
            PrintFormat("%s %s: SL %s removed for the daily rollover, goes back after the day-open cooling",AccountLabel,pair,DoubleToString(sl,dg));
            gLastPublish=0;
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
               Queue(StringFormat("%s %s closed at market after the rollover: price %s already past the SL %s",AccountLabel,pair,DoubleToString(buy?t.bid:t.ask,dg),DoubleToString(real,dg)));
               gLastPublish=0;
            }
            else PrintFormat("RollSL %s: close failed %u %s",pair,gTrade.ResultRetcode(),gTrade.ResultRetcodeDescription());
         }
         else if(gTrade.PositionModify(tk,real,tp))
         {
            GlobalVariableDel(key);
            PrintFormat("%s %s: SL %s back on after the rollover",AccountLabel,pair,DoubleToString(real,dg));
            gLastPublish=0;
         }
         else PrintFormat("RollSL %s: SL restore failed %u %s, retrying",pair,gTrade.ResultRetcode(),gTrade.ResultRetcodeDescription());
      }
      else if(sl<=0) NoSLWarn(tk,pair,dg);   // 1.40: no SL, no rollover key -> alert only
   }
   if(TimeGMT()-lastClean>3600)   // drop keys of this EA's trades that have closed
   {
      lastClean=TimeGMT();
      for(int g=GlobalVariablesTotal()-1;g>=0;g--)
      {
         string nm=GlobalVariableName(g); if(StringFind(nm,"FXRS_")!=0) continue;
         ulong tk=(ulong)StringToInteger(StringSubstr(nm,5));
         if(PositionSelectByTicket(tk)) continue;
         if(HistorySelectByPosition(tk) && HistoryDealsTotal()>0)
         {
            ulong d=HistoryDealGetTicket(0);
            if(d>0 && HistoryDealGetInteger(d,DEAL_MAGIC)==TradeMagic) GlobalVariableDel(nm);
         }
      }
   }
}
string TradesJson()
{
   string j="{\"account\":\""+JsonEsc(AccountLabel)+"\",\"role\":\"EW\",\"on\":"+(AutoTradeOn?"true":"false")+",\"full\":"+D2S(RiskPct,2)+",\"low\":"+D2S(RiskPct,2)+",\"magic\":"+IntegerToString(TradeMagic)+",\"opened\":[";
   for(int i=0;i<ArraySize(gTradeLog);i++) j+=(i?",":"")+gTradeLog[i];
   j+="],\"status\":[";
   for(int i=0;i<ArraySize(gTradeStat);i++) j+=(i?",":"")+"\""+JsonEsc(gTradeStat[i])+"\"";
   j+="],\"positions\":[";
   int n=0;
   for(int i=PositionsTotal()-1;i>=0;i--)
   {
      ulong tk=PositionGetTicket(i); if(tk==0 || PositionGetInteger(POSITION_MAGIC)!=TradeMagic) continue;
      string sym=PositionGetString(POSITION_SYMBOL); int dg=Digs(sym);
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
string BarsJson(const string sym,const int n,const int dg)
{
   MqlRates rt[]; ArraySetAsSeries(rt,false);
   int got=CopyRates(sym,PERIOD_H1,0,n,rt); if(got<=0) return "[]";
   string j="[";
   for(int k=0;k<got;k++) j+=StringFormat("%s[%I64d,%s,%s,%s,%s]",(k?",":""),(long)rt[k].time,DoubleToString(rt[k].open,dg),DoubleToString(rt[k].high,dg),DoubleToString(rt[k].low,dg),DoubleToString(rt[k].close,dg));
   return j+"]";
}
// charts: pairs with an open EW trade, an EW trade in the last 5 days, or a live wave count on the bias side
string ChartsJson()
{
   string j=""; int n=0;
   datetime recent=TimeGMT()-5*86400;
   for(int p=0;p<28;p++)
   {
      CEW *e=GetPointer(gEW[p]); if(e.sym=="") continue;
      int tot=0; bool want=(OpenOurs(e.sym,tot)>0);
      for(int i=ArraySize(gEwTrades)-1;i>=0 && !want;i--) if(StringFind(gEwTrades[i],"\"pair\":\""+e.pair+"\"")>=0)
      {
         int a=StringFind(gEwTrades[i],"\"at\":\""); string iso=StringSubstr(gEwTrades[i],a+6,19); StringReplace(iso,"T"," "); StringReplace(iso,"-",".");
         if(StringToTime(iso)>=recent) want=true;
      }
      int s=-1; if(Qualifies(p)) s=(BiasDir(p)==1 ? 0 : 1);
      bool cnt=(s>=0 && e.c[s].stage>=2);
      if(!want && !cnt) continue;
      int dg=Digs(e.sym);
      string cj="null";
      if(cnt)
      {
         Cnt k=e.c[s];
         cj=StringFormat("{\"d\":%d,\"stage\":%d,\"status\":%d,\"trig\":%s,\"stop\":%s,\"w\":[",k.d,k.stage,k.status,D2S(k.trig,dg),D2S(k.stop,dg));
         for(int q=0;q<=k.stage && q<6;q++) cj+=StringFormat("%s[\"%s\",%s]",(q?",":""),SrvIso(k.tx[q]),D2S(k.px[q],dg));
         cj+="]}";
      }
      j+=StringFormat("%s{\"pair\":\"%s\",\"sym\":\"%s\",\"srvOff\":%d,\"bias\":\"%s\",\"score\":%s,\"live\":%s,\"count\":%s,\"bars\":%s}",(n?",":""),e.pair,e.sym,ServerOffset(),gBias[p],D2S(gScore[p],1),D2S(gLive[p],1),cj,BarsJson(e.sym,ChartBars,dg));
      n++;
   }
   return j;
}
string BuildJson()
{
   string tr=""; int a=MathMax(0,ArraySize(gEwTrades)-60);
   for(int i=a;i<ArraySize(gEwTrades);i++) tr+=(i>a?",":"")+gEwTrades[i];
   return "{\"week\":\""+gWeekId+"\",\"role\":\"EW\",\"account\":\""+JsonEsc(AccountLabel)+"\",\"at\":\""+IsoUtc(TimeGMT())+"\",\"source\":\"PairPulse EW Wave3 1.04\",\"autoTrade\":"+TradesJson()+
          ",\"ew\":{\"risk\":"+D2S(RiskPct,2)+",\"tpR\":"+D2S(TP_R,2)+",\"scoreMin\":"+D2S(ScoreMin,1)+",\"liveBrake\":"+(LiveFresh()?"true":"false")+",\"maxDayPct\":"+D2S(MaxDailyExposurePct,2)+",\"dayRisk\":"+D2S(gDayRisk,2)+",\"dayLimit\":"+D2S(gDayLimit,2)+
          ",\"trades\":["+tr+"],\"charts\":["+ChartsJson()+"]}}";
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
   string hdr="Authorization: Bearer "+GitHubToken+"\r\nAccept: application/vnd.github+json\r\nUser-Agent: PairPulseEW\r\nContent-Type: application/json\r\n";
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
   for(int attempt=0;attempt<2;attempt++)
   {
      string body="{\"message\":\"ew "+IsoUtc(TimeGMT())+"\",\"branch\":\""+GitHubBranch+"\",\"content\":\""+content+"\""+(gLiveSha!="" ? ",\"sha\":\""+gLiveSha+"\"" : "")+"}";
      char data[]; StringToCharArray(body,data,0,WHOLE_ARRAY,CP_UTF8);
      int dl=ArraySize(data); if(dl>0 && data[dl-1]==0) ArrayResize(data,dl-1);
      ResetLastError();
      int code=WebRequest("PUT",api,hdr,10000,data,res,rh);
      string resp=CharArrayToString(res,0,WHOLE_ARRAY,CP_UTF8);
      if(code==200 || code==201){ gLiveSha=ShaFrom(StringSubstr(resp,StringFind(resp,"\"content\""))); return; }
      if((code==409 || code==422) && attempt==0)   // another EA committed at the same moment: re-read sha, retry once
      {
         Sleep(1500+MathRand()%1500);
         int gc=WebRequest("GET",api+"?ref="+GitHubBranch,hdr,8000,none,res,rh);
         gLiveSha=(gc==200 ? ShaFrom(CharArrayToString(res,0,WHOLE_ARRAY,CP_UTF8)) : "");
         continue;
      }
      PrintFormat("GitHub upload failed: HTTP %d err %d %s",code,GetLastError(),StringSubstr(resp,0,200));
      gLiveSha=""; return;
   }
}
void WriteLive()
{
   int every=PublishMinutes*60, tot=0;
   OpenOurs("",tot);
   if(OpenTradePublishSec>0 && tot>0) every=MathMin(every,MathMax(30,OpenTradePublishSec));
   if(TimeGMT()-gLastPublish < every) return;
   string j=BuildJson();
   int h=FileOpen("FXBias\\"+LiveFileName,FILE_WRITE|FILE_TXT|FILE_COMMON|FILE_ANSI);
   if(h!=INVALID_HANDLE){ FileWriteString(h,j); FileClose(h); }
   MqlDateTime m; TimeToStruct(TimeGMT(),m);
   bool wk=!(m.day_of_week==6 || (m.day_of_week==0 && m.hour<20));
   if(GitHubToken!="" && wk) PublishGitHub(j);
   gLastPublish=TimeGMT();
}

//------------------------------------------------------------------ events
int OnInit()
{
   for(int j=0;j<28;j++){ gLive[j]=EMPTY_VALUE; string s=ResolveSymbol(PAIRS[j]); gEW[j].Init(PAIRS[j],s); if(s=="") PrintFormat("EW: symbol %s not found",PAIRS[j]); }
   LoadEwTrades();
   LoadPlan();
   PrintFormat("PairPulse EW Wave3 1.04 %s: risk %.2f%%, TP %.1fR, |score| > %.0f, daily exposure cap %s, magic %I64d",AccountLabel,RiskPct,TP_R,ScoreMin,(MaxDailyExposurePct>0 ? DoubleToString(MaxDailyExposurePct,1)+"%" : "off"),TradeMagic);
   EventSetTimer(30);
   OnTimer();
   return(INIT_SUCCEEDED);
}
void OnDeinit(const int reason){ EventKillTimer(); Comment(""); }
void OnTick(){}
void OnTimer()
{
   if(TimeGMT()-gLastPlan >= PlanRefreshMin*60) LoadPlan();
   LoadLive();
   RollSLGuard();   // 1.02
   bool newBar=false;
   for(int j=0;j<28;j++)
   {
      if(gEW[j].sym=="") continue;
      datetime before=gEW[j].lastT;
      gEW[j].Update();
      if(gEW[j].lastT!=before) newBar=true;
   }
   if(newBar || (gRetryAt>0 && TimeGMT()>=gRetryAt) || ArraySize(gTradeStat)==0) AutoTrade();
   if(MaxDailyExposurePct>0){ double ds=0; int ns=0; gDayRisk=DayExposure(ds,ns); gDayLimit=ds*MaxDailyExposurePct/100.0; }
   WriteLive();
   string s=StringFormat("PairPulse EW Wave3 1.04 %s | risk %.2f%% TP %.1fR | %s",AccountLabel,RiskPct,TP_R,gWeekLabel);
   if(MaxDailyExposurePct>0) s+=StringFormat(" | day exposure %.2f / %.2f",gDayRisk,gDayLimit);
   for(int i=0;i<ArraySize(gTradeStat);i++) s+="\n"+gTradeStat[i];
   Comment(s);
   FlushPush();
}
void OnTradeTransaction(const MqlTradeTransaction &tr,const MqlTradeRequest &rq,const MqlTradeResult &rs)
{
   if(tr.type!=TRADE_TRANSACTION_DEAL_ADD || tr.deal==0) return;
   if(!HistoryDealSelect(tr.deal)) return;
   if(HistoryDealGetInteger(tr.deal,DEAL_MAGIC)!=TradeMagic) return;
   long en=HistoryDealGetInteger(tr.deal,DEAL_ENTRY);
   if(en!=DEAL_ENTRY_OUT && en!=DEAL_ENTRY_OUT_BY) return;
   string sym=HistoryDealGetString(tr.deal,DEAL_SYMBOL);
   long rsn=HistoryDealGetInteger(tr.deal,DEAL_REASON);
   string why=(rsn==DEAL_REASON_TP ? "TP hit" : (rsn==DEAL_REASON_SL ? "SL hit" : (rsn==DEAL_REASON_SO ? "stop out" : "closed")));
   string side=(HistoryDealGetInteger(tr.deal,DEAL_TYPE)==DEAL_TYPE_SELL ? "BUY" : "SELL");
   double pl=HistoryDealGetDouble(tr.deal,DEAL_PROFIT)+HistoryDealGetDouble(tr.deal,DEAL_SWAP)+HistoryDealGetDouble(tr.deal,DEAL_COMMISSION);
   Queue(StringFormat("%s EW TRADE CLOSED %s %s %.2f lots: %s at %s, P/L %.2f %s",AccountLabel,side,sym,HistoryDealGetDouble(tr.deal,DEAL_VOLUME),why,
                      DoubleToString(HistoryDealGetDouble(tr.deal,DEAL_PRICE),Digs(sym)),pl,AccountInfoString(ACCOUNT_CURRENCY)));
   gLastPublish=0;
}
//+------------------------------------------------------------------+
