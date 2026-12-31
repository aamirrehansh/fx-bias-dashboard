//+------------------------------------------------------------------+
//| PairPulse_TradeCalls_V1_00_MT5.mq5 (file name kept, version 1.02)|
//| 1.02 (Aamir 31-Dec): currency cap - no entry when either currency|
//| is already in MaxPerCurrency (2) open trades on the account.     |
//| 1.01 (Aamir 27-Dec): uploads live_tc_*.json (calls, trades, H1   |
//| bars) to the private repo for the owner dashboard "Mentor calls".|
//| 1.00 (Aamir 27-Dec-2026): mentor trade calls. Each call waits     |
//| until price has reached its ARM level (the touched level), then  |
//| an H1 candle CLOSE beyond its ENTRY level = trade at the next H1 |
//| open. SL = beyond the SL level + SLBufferATR x H1 ATR(14)        |
//| (+ spread on sells), TP = 1R net of commission, LOW band risk.   |
//| A call is dropped if price reaches its CANCEL level before the   |
//| trigger, or after ExpiryUTC. One trade per call. Attach to ONE   |
//| chart (any symbol); it watches all calls.                        |
//| Call format: PAIR,SIDE,entry,sl,arm,cancel ; next call ...       |
//+------------------------------------------------------------------+
#property version   "1.02"
#property strict
#include <Trade\Trade.mqh>

input string Calls          = "AUDJPY,SELL,105.289,105.732,105.732,106.068;AUDJPY,SELL,105.732,106.068,106.068,106.364;AUDNZD,SELL,1.20853,1.21093,1.21093,1.21436";
input string StartUTC       = "2026.12.23 00:00";   // ARM / CANCEL levels are checked on H1 bars from this time
input string ActivateUTC    = "2026.12.28 00:00";   // only H1 closes from this time can trigger (older closes are ignored)
input string ExpiryUTC      = "2027.01.01 16:00";   // no new trades after this (Friday cut-off)
input double RiskPct        = 2.0;     // LOW band risk % of balance (5ers 0.5, OneRoyal 2.0)
input double SLBufferATR    = 0.10;    // SL beyond the SL level by this x H1 ATR(14), same as the FX Bias EA
input double TP_R           = 1.0;     // TP in R, net of commission
input double CommissionPerLot = 7.0;   // round-turn commission per lot (account currency)
input int    MaxAgeH1       = 6;       // trigger candle may be up to N closed H1 bars old (cooling waits)
input int    DayOpenCoolMin = 120;     // no entry in the first N minutes after the server day open
input double MaxSpreadPctSL = 15.0;    // wait while spread > this % of the SL distance
input string SymbolSuffix   = "";      // broker symbol suffix, if any
input long   Magic          = 20261228;
input int    MaxPerCurrency = 2;       // Ccy cap (Aamir 31-Dec): max open trades holding one currency, whole account (all EAs + manual, either direction). 0 = off
input int    SlippagePoints = 20;
input string AccountLabel   = "OneRoyal";
input string GitHubToken    = "";      // same token as the FX Bias Monitor (Contents read/write on fx-bias-private); blank = no upload
input string GitHubRepo     = "aamirrehansh/fx-bias-private";
input string GitHubBranch   = "live";
input string LiveFileName   = "live_tc_oneroyal.json";
input int    PublishMinutes = 6;       // upload every N minutes (every 60 s while a call trade is open)
input int    ChartBars      = 120;     // H1 bars per pair for the dashboard chart

struct TCall { string pair, sym; bool buy; double entry, sl, arm, cancel; string gv; };
TCall gC[];
CTrade trade;
string gState[], gNote[]; string gLiveSha=""; datetime gLastPublish=0;
datetime gAct=0, gStart=0, gExpiry=0, gLastBar=0;

int ServerOffset(){ return (int)(TimeTradeServer()-TimeGMT()); }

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

int OnInit()
{
   gStart=StringToTime(StartUTC); gAct=StringToTime(ActivateUTC); gExpiry=StringToTime(ExpiryUTC);
   string parts[]; int n=StringSplit(Calls,';',parts);
   ArrayResize(gC,0);
   for(int i=0;i<n;i++)
   {
      string s=parts[i]; StringTrimLeft(s); StringTrimRight(s); if(s=="") continue;
      string f[]; if(StringSplit(s,',',f)<6){ PrintFormat("TradeCalls: bad call '%s'",s); continue; }
      TCall c; c.pair=f[0]; StringTrimLeft(c.pair); StringTrimRight(c.pair); StringToUpper(c.pair);
      string sd=f[1]; StringToUpper(sd); c.buy=(StringFind(sd,"BUY")>=0);
      c.entry=StringToDouble(f[2]); c.sl=StringToDouble(f[3]); c.arm=StringToDouble(f[4]); c.cancel=StringToDouble(f[5]);
      c.sym=c.pair+SymbolSuffix;
      if(!SymbolSelect(c.sym,true)){ PrintFormat("TradeCalls: symbol %s not found",c.sym); continue; }
      c.gv=StringFormat("FXTC_%I64d_%s_%s_%s",Magic,c.pair,(c.buy?"B":"S"),DoubleToString(c.entry,5));
      int k=ArraySize(gC); ArrayResize(gC,k+1); gC[k]=c;
      PrintFormat("TradeCalls: %s %s entry %s (H1 close beyond) after arm %s, SL level %s, cancel %s, %s",
                  c.pair,(c.buy?"BUY":"SELL"),DoubleToString(c.entry,5),DoubleToString(c.arm,5),DoubleToString(c.sl,5),DoubleToString(c.cancel,5),
                  (GlobalVariableCheck(c.gv) ? "already done" : "waiting"));
   }
   ArrayResize(gState,ArraySize(gC)); ArrayResize(gNote,ArraySize(gC));
   trade.SetExpertMagicNumber(Magic); trade.SetDeviationInPoints(SlippagePoints);
   EventSetTimer(60);
   return(INIT_SUCCEEDED);
}
void OnDeinit(const int r){ EventKillTimer(); Comment(""); }
void OnTimer(){ Run(); }
void OnTick(){}

double Atr14(const string sym)
{
   MqlRates r[]; ArraySetAsSeries(r,true);
   if(CopyRates(sym,PERIOD_H1,1,15,r)<15) return 0;
   double s=0; for(int i=0;i<14;i++) s+=MathMax(r[i].high,r[i+1].close)-MathMin(r[i].low,r[i+1].close);
   return s/14.0;
}

// 0 = waiting, >0 = trigger bar shift (1 = last closed bar), -1 = cancelled
int Check(const TCall &c,string &note)
{
   datetime from=gStart+ServerOffset();
   MqlRates r[]; ArraySetAsSeries(r,false);
   int got=CopyRates(c.sym,PERIOD_H1,from,TimeCurrent(),r);
   if(got<2){ note="no H1 bars"; return 0; }
   got--;                                   // drop the forming bar
   bool armed=false; datetime act=gAct+ServerOffset();
   for(int i=0;i<got;i++)
   {
      double hi=r[i].high, lo=r[i].low, cl=r[i].close;
      if(c.cancel>0 && (c.buy ? lo<=c.cancel : hi>=c.cancel)){ note="cancel level reached (late)"; return -1; }
      if(!armed && (c.buy ? lo<=c.arm : hi>=c.arm)) armed=true;
      if(armed && r[i].time>=act && (c.buy ? cl>c.entry : cl<c.entry)) return got-i;
   }
   note=(armed ? "armed, waiting for H1 close beyond entry" : "waiting for price to reach "+DoubleToString(c.arm,5));
   return 0;
}

bool Cooling()
{
   MqlDateTime m; TimeToStruct(TimeTradeServer(),m);
   return (m.hour*60+m.min < DayOpenCoolMin);
}

void Run()
{
   string panel="PairPulse TradeCalls 1.00 | risk "+DoubleToString(RiskPct,2)+"% TP "+DoubleToString(TP_R,1)+"R\n";
   bool expired=(TimeGMT()>=gExpiry);
   for(int i=0;i<ArraySize(gC);i++)
   {
      TCall c=gC[i]; string head=StringFormat("%s %s @%s: ",c.pair,(c.buy?"BUY":"SELL"),DoubleToString(c.entry,5));
      if(GlobalVariableCheck(c.gv)){ bool tr=(GlobalVariableGet(c.gv)>0); gState[i]=(tr ? "traded" : "cancelled"); if(tr) gNote[i]="trade opened"; panel+=head+gState[i]+"\n"; continue; }
      if(expired){ gState[i]="expired"; gNote[i]="no trigger before the expiry"; panel+=head+"expired\n"; continue; }
      string note=""; int sh=Check(c,note);
      gState[i]=(StringFind(note,"armed")==0 ? "armed" : "waiting"); gNote[i]=note;
      if(sh<0){ GlobalVariableSet(c.gv,-1); gState[i]="cancelled"; gNote[i]=note; PrintFormat("TradeCalls: %s%s",head,note); panel+=head+note+"\n"; continue; }
      if(sh==0){ panel+=head+note+"\n"; continue; }
      gState[i]="trigger"; gNote[i]="H1 close beyond entry, opening";
      if(sh>MaxAgeH1){ GlobalVariableSet(c.gv,-1); gState[i]="cancelled"; gNote[i]="trigger too old"; PrintFormat("TradeCalls: %strigger too old (%d bars), dropped",head,sh); panel+=head+"trigger too old\n"; continue; }
      if(Cooling()){ panel+=head+"TRIGGER, waiting: day-open cooling\n"; continue; }
      MqlTick tk; if(!SymbolInfoTick(c.sym,tk)){ panel+=head+"no tick\n"; continue; }
      int dg=(int)SymbolInfoInteger(c.sym,SYMBOL_DIGITS);
      double atr=Atr14(c.sym), spr=tk.ask-tk.bid;
      double px=(c.buy ? tk.ask : tk.bid);
      double sl=NormalizeDouble(c.buy ? c.sl-SLBufferATR*atr : c.sl+SLBufferATR*atr+spr,dg);
      double dist=MathAbs(px-sl);
      if(dist<=0 || (c.buy ? sl>=tk.bid : sl<=tk.ask)){ GlobalVariableSet(c.gv,-1); PrintFormat("TradeCalls: %sprice already beyond SL, dropped",head); continue; }
      if(MaxSpreadPctSL>0 && spr>dist*MaxSpreadPctSL/100.0){ panel+=head+"TRIGGER, waiting: spread\n"; continue; }
      double ts=SymbolInfoDouble(c.sym,SYMBOL_TRADE_TICK_SIZE), tvl=SymbolInfoDouble(c.sym,SYMBOL_TRADE_TICK_VALUE_LOSS), tvp=SymbolInfoDouble(c.sym,SYMBOL_TRADE_TICK_VALUE_PROFIT);
      if(tvl<=0) tvl=SymbolInfoDouble(c.sym,SYMBOL_TRADE_TICK_VALUE); if(tvp<=0) tvp=tvl;
      if(ts<=0 || tvl<=0){ panel+=head+"no tick value\n"; continue; }
      double lossLot=dist/ts*tvl+CommissionPerLot;
      double riskMoney=AccountInfoDouble(ACCOUNT_BALANCE)*RiskPct/100.0;
      double step=SymbolInfoDouble(c.sym,SYMBOL_VOLUME_STEP), vmin=SymbolInfoDouble(c.sym,SYMBOL_VOLUME_MIN), vmax=SymbolInfoDouble(c.sym,SYMBOL_VOLUME_MAX);
      double lots=MathMin(MathFloor(riskMoney/lossLot/step)*step,vmax);
      if(lots<vmin){ panel+=head+"risk too small for min lot\n"; continue; }
      double tpDist=(TP_R*lossLot+CommissionPerLot)/(tvp/ts);
      double tp=NormalizeDouble(c.buy ? px+tpDist : px-tpDist,dg);
      string cw=""; if(CcyCapBlocked(c.sym,cw)){ gNote[i]="TRIGGER, blocked: currency cap: "+cw; panel+=head+"TRIGGER, BLOCKED (currency cap): "+cw+"\n"; continue; }   // 1.02
      string cmt=StringFormat("FXTC %s LOW MC",c.pair);
      bool ok=(c.buy ? trade.Buy(lots,c.sym,0,sl,tp,cmt) : trade.Sell(lots,c.sym,0,sl,tp,cmt));
      if(ok && (trade.ResultRetcode()==TRADE_RETCODE_DONE || trade.ResultRetcode()==TRADE_RETCODE_PLACED))
      {
         GlobalVariableSet(c.gv,1); GlobalVariableSet(c.gv+"_tk",(double)trade.ResultOrder()); gState[i]="traded"; gLastPublish=0;
         string msg=StringFormat("TRADE OPENED %s %s %.2f lots @%s SL %s TP %s (mentor call, %.2f%%)",(c.buy?"BUY":"SELL"),c.pair,lots,DoubleToString(trade.ResultPrice(),dg),DoubleToString(sl,dg),DoubleToString(tp,dg),RiskPct);
         Print("TradeCalls: "+msg); SendNotification(msg);
         panel+=head+"traded\n";
      }
      else { PrintFormat("TradeCalls: %sorder failed %u %s",head,trade.ResultRetcode(),trade.ResultRetcodeDescription()); panel+=head+"order failed, retrying\n"; }
   }
   Comment(panel);
   Publish();
}

string IsoUtc(const datetime t){ MqlDateTime m; TimeToStruct(t,m); return StringFormat("%04d-%02d-%02dT%02d:%02d:%02dZ",m.year,m.mon,m.day,m.hour,m.min,m.sec); }
string JsonEsc(const string s){ string r=s; StringReplace(r,"\\","\\\\"); StringReplace(r,"\"","\\\""); return r; }
string Px(const double v,const int dg){ return DoubleToString(v,dg); }

// the call's trade (open position or closed history) as JSON, "null" if none; sets open=true while it runs
string TradeJson(const TCall &c,const int dg,bool &open)
{
   open=false;
   if(!GlobalVariableCheck(c.gv+"_tk")) return "null";
   ulong tk=(ulong)GlobalVariableGet(c.gv+"_tk"); int off=ServerOffset();
   if(PositionSelectByTicket(tk))
   {
      open=true;
      return StringFormat("{\"open\":true,\"price\":%s,\"sl\":%s,\"tp\":%s,\"lots\":%.2f,\"t0\":\"%s\",\"now\":%s,\"profit\":%.2f}",
         Px(PositionGetDouble(POSITION_PRICE_OPEN),dg),Px(PositionGetDouble(POSITION_SL),dg),Px(PositionGetDouble(POSITION_TP),dg),PositionGetDouble(POSITION_VOLUME),
         IsoUtc((datetime)PositionGetInteger(POSITION_TIME)-off),Px(PositionGetDouble(POSITION_PRICE_CURRENT),dg),PositionGetDouble(POSITION_PROFIT)+PositionGetDouble(POSITION_SWAP));
   }
   if(!HistorySelectByPosition(tk)) return "null";
   double inP=0, outP=0, pr=0, lots=0, sl=0, tp=0; datetime t0=0, t1=0;
   for(int k=0;k<HistoryDealsTotal();k++)
   {
      ulong d=HistoryDealGetTicket(k); long en=HistoryDealGetInteger(d,DEAL_ENTRY);
      pr+=HistoryDealGetDouble(d,DEAL_PROFIT)+HistoryDealGetDouble(d,DEAL_SWAP)+HistoryDealGetDouble(d,DEAL_COMMISSION);
      if(en==DEAL_ENTRY_IN){ inP=HistoryDealGetDouble(d,DEAL_PRICE); t0=(datetime)HistoryDealGetInteger(d,DEAL_TIME); lots=HistoryDealGetDouble(d,DEAL_VOLUME); }
      else { outP=HistoryDealGetDouble(d,DEAL_PRICE); t1=(datetime)HistoryDealGetInteger(d,DEAL_TIME); sl=HistoryDealGetDouble(d,DEAL_SL); tp=HistoryDealGetDouble(d,DEAL_TP); }
   }
   if(t0==0) return "null";
   return StringFormat("{\"open\":%s,\"price\":%s,\"sl\":%s,\"tp\":%s,\"lots\":%.2f,\"t0\":\"%s\",\"t1\":%s,\"exit\":%s,\"profit\":%.2f}",
      (t1>0?"false":"true"),Px(inP,dg),Px(sl,dg),Px(tp,dg),lots,IsoUtc(t0-off),(t1>0 ? "\""+IsoUtc(t1-off)+"\"" : "null"),(t1>0 ? Px(outP,dg) : "null"),pr);
}
string BarsJson(const string sym,const int dg)
{
   MqlRates rt[]; ArraySetAsSeries(rt,false);
   int got=CopyRates(sym,PERIOD_H1,0,ChartBars,rt); if(got<=0) return "[]";
   int off=ServerOffset(); string j="[";
   for(int k=0;k<got;k++) j+=StringFormat("%s[%I64d,%s,%s,%s,%s]",(k?",":""),(long)rt[k].time-off,Px(rt[k].open,dg),Px(rt[k].high,dg),Px(rt[k].low,dg),Px(rt[k].close,dg));
   return j+"]";
}
string BuildJson(bool &anyOpen)
{
   anyOpen=false; string cj="", bj="", done="|";
   for(int i=0;i<ArraySize(gC);i++)
   {
      TCall c=gC[i]; int dg=(int)SymbolInfoInteger(c.sym,SYMBOL_DIGITS); bool op=false;
      string tj=TradeJson(c,dg,op); if(op) anyOpen=true;
      cj+=StringFormat("%s{\"pair\":\"%s\",\"side\":\"%s\",\"entry\":%s,\"sl\":%s,\"arm\":%s,\"cancel\":%s,\"state\":\"%s\",\"note\":\"%s\",\"trade\":%s}",
         (i?",":""),c.pair,(c.buy?"BUY":"SELL"),Px(c.entry,dg),Px(c.sl,dg),Px(c.arm,dg),Px(c.cancel,dg),gState[i],JsonEsc(gNote[i]),tj);
      if(StringFind(done,"|"+c.pair+"|")<0){ done+=c.pair+"|"; bj+=(bj!="" ? "," : "")+StringFormat("{\"pair\":\"%s\",\"bars\":%s}",c.pair,BarsJson(c.sym,dg)); }
   }
   return "{\"account\":\""+JsonEsc(AccountLabel)+"\",\"at\":\""+IsoUtc(TimeGMT())+"\",\"source\":\"PairPulse TradeCalls 1.02\",\"risk\":"+DoubleToString(RiskPct,2)+",\"tpR\":"+DoubleToString(TP_R,2)+
          ",\"expiry\":\""+IsoUtc(gExpiry)+"\",\"calls\":["+cj+"],\"charts\":["+bj+"]}";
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
   string hdr="Authorization: Bearer "+GitHubToken+"\r\nAccept: application/vnd.github+json\r\nUser-Agent: PairPulseTC\r\nContent-Type: application/json\r\n";
   char none[], res[]; string rh;
   if(gLiveSha=="")
   {
      int c=WebRequest("GET",api+"?ref="+GitHubBranch,hdr,8000,none,res,rh);
      if(c==200) gLiveSha=ShaFrom(CharArrayToString(res,0,WHOLE_ARRAY,CP_UTF8));
   }
   uchar src[], key[], b64[];
   StringToCharArray(json,src,0,WHOLE_ARRAY,CP_UTF8);
   int len=ArraySize(src); if(len>0 && src[len-1]==0) ArrayResize(src,len-1);
   if(CryptEncode(CRYPT_BASE64,src,key,b64)<=0){ Print("TradeCalls: base64 failed"); return; }
   string content=CharArrayToString(b64,0,WHOLE_ARRAY,CP_ACP);
   for(int attempt=0;attempt<2;attempt++)
   {
      string body="{\"message\":\"tc "+IsoUtc(TimeGMT())+"\",\"branch\":\""+GitHubBranch+"\",\"content\":\""+content+"\""+(gLiveSha!="" ? ",\"sha\":\""+gLiveSha+"\"" : "")+"}";
      char data[]; StringToCharArray(body,data,0,WHOLE_ARRAY,CP_UTF8);
      int dl=ArraySize(data); if(dl>0 && data[dl-1]==0) ArrayResize(data,dl-1);
      ResetLastError();
      int code=WebRequest("PUT",api,hdr,10000,data,res,rh);
      string resp=CharArrayToString(res,0,WHOLE_ARRAY,CP_UTF8);
      if(code==200 || code==201){ gLiveSha=ShaFrom(StringSubstr(resp,StringFind(resp,"\"content\""))); return; }
      if((code==409 || code==422) && attempt==0)
      {
         Sleep(1500+MathRand()%1500);
         int gc=WebRequest("GET",api+"?ref="+GitHubBranch,hdr,8000,none,res,rh);
         gLiveSha=(gc==200 ? ShaFrom(CharArrayToString(res,0,WHOLE_ARRAY,CP_UTF8)) : "");
         continue;
      }
      PrintFormat("TradeCalls: GitHub upload failed: HTTP %d err %d %s",code,GetLastError(),StringSubstr(resp,0,200));
      gLiveSha=""; return;
   }
}
void Publish()
{
   if(GitHubToken=="") return;
   static bool lastOpen=false;
   int every=(lastOpen ? 60 : PublishMinutes*60);
   if(gLastPublish>0 && TimeGMT()-gLastPublish<every) return;
   bool op=false; string j=BuildJson(op); lastOpen=op;
   PublishGitHub(j); gLastPublish=TimeGMT();
}
