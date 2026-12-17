//+------------------------------------------------------------------+
//| BabyPips_Reader_MT5.mq5                                          |
//| 17-Dec-2026 (Aamir): read the BabyPips daily recap on the VPS so  |
//| the macro pulse runs without Claude or the laptop.               |
//|                                                                  |
//| Every CheckMinutes it looks for the Financial & Forex Market     |
//| Recap of the last few weekdays. When one is out (~22:15-23:00    |
//| UTC), it uploads the article text (headline .. "Stay frosty")    |
//| to the private repo: data/babypips/recap_YYYY-MM-DD.html.        |
//| A GitHub Action then scores it with fixed rules                  |
//| (tools/babypips_auto.py) and updates weeks.js + plan.csv.        |
//|                                                                  |
//| Attach to ANY one chart on ONE terminal (it does not trade).     |
//| Tools > Options > Expert Advisors > Allow WebRequest for:        |
//|   https://www.babypips.com                                       |
//|   https://api.github.com   (already there for the Bias Monitor)  |
//| GitHubToken = the same token the FX Bias Monitor uses.           |
//+------------------------------------------------------------------+
#property copyright "PairPulse"
#property version   "1.00"
#property strict

input string GitHubToken   = "";                               // same token as FX Bias Monitor (Contents write on fx-bias-private)
input string GitHubRepo    = "aamirrehansh/fx-bias-private";
input string GitHubBranch  = "live";
input int    CheckMinutes  = 15;                               // how often to look for a new recap
input int    LookbackDays  = 4;                                // weekdays to catch up after VPS downtime
input bool   TestNowOnStart = true;                            // fetch the latest recap once at start and print the result

string UA = "User-Agent: FXBiasMonitor\r\nAccept: text/html\r\nCache-Control: no-cache\r\n";
datetime gLastCheck = 0;
string   gStatus = "starting";

string D(datetime t){ MqlDateTime m; TimeToStruct(t,m); return StringFormat("%04d-%02d-%02d",m.year,m.mon,m.day); }
string GvKey(string d){ return "BPR_"+d; }

int OnInit()
{
   EventSetTimer(60);
   if(TestNowOnStart) CheckRecaps(true);
   Show();
   return INIT_SUCCEEDED;
}
void OnDeinit(const int r){ EventKillTimer(); Comment(""); }
void OnTimer()
{
   if(TimeGMT()-gLastCheck < CheckMinutes*60) return;
   CheckRecaps(false);
   Show();
}
void OnTick(){}

void Show(){ Comment("BabyPips Reader 1.00 | "+gStatus); }

void CheckRecaps(bool test)
{
   gLastCheck = TimeGMT();
   datetime now = TimeGMT();
   int done = 0;
   for(int back=0; back<=LookbackDays+2; back++)
   {
      datetime day = now - back*86400;
      MqlDateTime m; TimeToStruct(day,m);
      if(m.day_of_week==0 || m.day_of_week==6) continue;          // recaps are Mon-Fri
      string d = D(day);
      if(GlobalVariableCheck(GvKey(d)) && !test) continue;        // already uploaded
      datetime due = day - (day % 86400) + 21*3600 + 30*60;        // recap appears ~22:15-23:00 UTC
      if(now < due) continue;
      if(back > LookbackDays) continue;
      int r = FetchAndUpload(d, test);
      if(r==1){ GlobalVariableSet(GvKey(d), (double)now); done++; }
      if(test) test=false;                                          // the start-up test covers the newest recap only
   }
   if(done==0 && StringFind(gStatus,"uploaded")<0 && StringFind(gStatus,"BLOCKED")<0) gStatus="waiting for next recap ("+TimeToString(now,TIME_DATE|TIME_MINUTES)+" UTC)";
}

// 1 = uploaded, 0 = not out yet / try later, -1 = error
int FetchAndUpload(string d, bool verbose)
{
   string url = "https://www.babypips.com/news/daily-financial-forex-market-recap-"+d;
   char none[], res[]; string rh;
   ResetLastError();
   int code = WebRequest("GET", url, UA, 15000, none, res, rh);
   if(code==-1)
   {
      int e = GetLastError();
      gStatus = StringFormat("WebRequest error %d (add https://www.babypips.com to allowed URLs)", e);
      Print(gStatus);
      return -1;
   }
   string page = CharArrayToString(res, 0, WHOLE_ARRAY, CP_UTF8);
   if(code==404){ if(verbose) Print("BabyPips ",d,": not published (404)"); return 0; }
   if(code!=200 || StringFind(page,"Just a moment")>=0)
   {
      gStatus = StringFormat("BLOCKED: BabyPips answered HTTP %d for %s (Cloudflare check?)", code, d);
      Print(gStatus);
      return -1;
   }
   int a = StringFind(page, "<article");
   int b = StringFind(page, "Stay frosty", a);
   if(a<0 || StringFind(page,"<table",a)<0)
   {
      PrintFormat("BabyPips %s: HTTP 200 but no article/scoreboard found (%d bytes)", d, StringLen(page));
      return 0;
   }
   if(b<0) b = MathMin(StringLen(page), a+120000);
   string body = StringSubstr(page, a, b+20-a);
   if(verbose) PrintFormat("BabyPips %s: HTTP 200, article %d chars, scoreboard found", d, StringLen(body));
   if(GitHubToken==""){ gStatus="read OK "+d+" (no GitHubToken, not uploaded)"; Print(gStatus); return 0; }
   if(Upload("data/babypips/recap_"+d+".html", body, "BabyPips recap "+d))
   {
      gStatus = "uploaded recap "+d+" at "+TimeToString(TimeGMT(),TIME_DATE|TIME_MINUTES)+" UTC";
      Print(gStatus);
      return 1;
   }
   return -1;
}

string ShaFrom(const string resp)
{
   int p=StringFind(resp,"\"sha\":\""); if(p<0) return "";
   p+=7; int e=StringFind(resp,"\"",p); if(e<0) return "";
   return StringSubstr(resp,p,e-p);
}

bool Upload(string path, string text, string msg)
{
   string api = "https://api.github.com/repos/"+GitHubRepo+"/contents/"+path;
   string hdr = "Authorization: Bearer "+GitHubToken+"\r\nAccept: application/vnd.github+json\r\nUser-Agent: FXBiasMonitor\r\nContent-Type: application/json\r\n";
   uchar src[], key[], b64[];
   StringToCharArray(text, src, 0, WHOLE_ARRAY, CP_UTF8);
   int len = ArraySize(src); if(len>0 && src[len-1]==0) ArrayResize(src, len-1);
   if(CryptEncode(CRYPT_BASE64, src, key, b64)<=0){ Print("base64 failed"); return false; }
   string content = CharArrayToString(b64, 0, WHOLE_ARRAY, CP_ACP);
   for(int attempt=0; attempt<3; attempt++)                        // the Bias Monitors share this branch: retry on 409
   {
      char none[], res[]; string rh, sha="";
      int g = WebRequest("GET", api+"?ref="+GitHubBranch, hdr, 10000, none, res, rh);
      if(g==200) sha = ShaFrom(CharArrayToString(res,0,WHOLE_ARRAY,CP_UTF8));
      string body = "{\"message\":\""+msg+"\",\"branch\":\""+GitHubBranch+"\",\"content\":\""+content+"\""+(sha!="" ? ",\"sha\":\""+sha+"\"" : "")+"}";
      char data[]; StringToCharArray(body, data, 0, WHOLE_ARRAY, CP_UTF8);
      int dl = ArraySize(data); if(dl>0 && data[dl-1]==0) ArrayResize(data, dl-1);
      int code = WebRequest("PUT", api, hdr, 15000, data, res, rh);
      if(code==200 || code==201) return true;
      PrintFormat("GitHub upload %s failed: HTTP %d %s", path, code, StringSubstr(CharArrayToString(res,0,WHOLE_ARRAY,CP_UTF8),0,160));
      Sleep(20000);
   }
   return false;
}
