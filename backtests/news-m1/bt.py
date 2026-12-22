# News-surprise M1 entry backtest. Usage: python3 bt.py <dir with PAIR_M1.csv>
import sys,glob,os,numpy as np,pandas as pd
D=sys.argv[1]
HERE=os.path.dirname(os.path.abspath(__file__))
f=pd.read_csv(os.path.join(HERE,'ff_releases_scored.csv'),parse_dates=['t'])
h=f[f.imp.isin(['h','m'])].copy()
h['sc']=h.z.clip(-3,3)*np.where(h.t1,2,1)
ev=h.groupby(['t','ccy']).agg(sc=('sc','sum'),t1=('t1','max'),hi=('imp',lambda x:(x=='h').any()),names=('name',lambda x:'; '.join(x))).reset_index()
def off(u):
    ny=u.tz_localize('UTC').tz_convert('America/New_York'); return 3 if ny.dst().total_seconds()>0 else 2
ev['ts']=[u+pd.Timedelta(hours=off(u)) for u in ev.t]
# H1 ATR (pips) for SL sizing
ATR=pd.read_csv(os.path.join(HERE,'atr_h1.csv'),parse_dates=['t']).set_index(['pair','t']).atr.to_dict()
DEL=[2,5]; HOLD=[15,30,60,180]
rows=[]
for fn in sorted(glob.glob(f'{D}/*_M1.csv')):
    pair=os.path.basename(fn)[:6]; pip=0.01 if 'JPY' in pair else 0.0001; pt=0.001 if 'JPY' in pair else 0.00001
    m=pd.read_csv(fn); tc=m.columns[0]
    m.index=pd.to_datetime(m[tc].astype(str).str.replace('.','-',regex=False)); m=m[~m.index.duplicated()].sort_index()
    for e in ev[(ev.ccy==pair[:3])|(ev.ccy==pair[3:])].itertuples():
        if abs(e.sc)<0.5: continue
        side=int(np.sign(e.sc))*(1 if pair[:3]==e.ccy else -1)
        pre=m[e.ts-pd.Timedelta(minutes=1):e.ts-pd.Timedelta(minutes=1)]
        if pre.empty: continue
        p0=pre.close.iloc[0]
        a=ATR.get((pair,e.t))
        r=dict(pair=pair,t=e.t,ccy=e.ccy,sc=e.sc,t1=e.t1,hi=e.hi,side=side,names=e.names)
        # first 2 / 5 min move (pips, in side direction)
        for d in DEL:
            b=m[e.ts+pd.Timedelta(minutes=d):].iloc[:1]
            if b.empty or (b.index[0]-e.ts)>pd.Timedelta(minutes=d+3): continue
            sp=b.spread.iloc[0]*pt
            ent=b.open.iloc[0]+(sp if side==1 else 0)       # bars are bid; buy at ask
            r[f'pre{d}']=round((b.open.iloc[0]-p0)*side/pip,1); r[f'sp{d}']=round(sp/pip,1)
            for H in HOLD:
                x=m[:e.ts+pd.Timedelta(minutes=H)].iloc[-1:]
                if x.empty: continue
                xs=x.spread.iloc[0]*pt
                ex=x.close.iloc[0]+(xs if side==-1 else 0)   # sell closes at ask
                r[f'd{d}h{H}']=round((ex-ent)*side/pip,1)
            # SL/TP: SL = 0.5 H1 ATR, TP 1R / 2R, max 180 min
            if a:
                w=m[e.ts+pd.Timedelta(minutes=d):e.ts+pd.Timedelta(minutes=180)]
                for k in (1,2):
                    sl=ent-side*0.5*a; tp=ent+side*k*0.5*a; out=None
                    for bt in w.itertuples():
                        s_=bt.spread*pt
                        hi_ask=bt.high+s_; lo_ask=bt.low+s_
                        if side==1:
                            if bt.low<=sl: out=-1;break
                            if bt.high>=tp: out=k;break
                        else:
                            if hi_ask>=sl: out=-1;break
                            if lo_ask<=tp: out=k;break
                    if out is None: out=((w.close.iloc[-1]+(w.spread.iloc[-1]*pt if side==-1 else 0))-ent)*side/(0.5*a)
                    r[f'd{d}R{k}']=round(out,3)
        rows.append(r)
R=pd.DataFrame(rows); R.to_csv(os.path.join(D,'news_trades.csv'),index=False)
print('pair-events',len(R),'events',R.groupby(['t','ccy']).ngroups)
def rep(X,lab):
    s=f'{lab:28s} n={len(X):4d}'
    for d in DEL:
        if f'sp{d}' in X: s+=f' | +{d}m sprd {X[f"sp{d}"].median():.1f}p pre {X[f"pre{d}"].median():+.1f}'
        for H in HOLD:
            c=f'd{d}h{H}'
            if c in X: s+=f' h{H}:{(X[c]>0).mean()*100:.0f}% {X[c].mean():+.1f}p'
        for k in (1,2):
            c=f'd{d}R{k}'
            if c in X and X[c].notna().any(): s+=f' {k}R:{X[c].mean():+.3f}'
    print(s)
rep(R,'ALL')
rep(R[R.hi],'High'); rep(R[~R.hi],'Medium only')
rep(R[R.t1],'tier-1')
rep(R[R.hi&~R.t1],'other High')
for lo,hi in ((0.5,2),(2,4),(4,99)): rep(R[(R.sc.abs()>=lo)&(R.sc.abs()<hi)],f'|score| {lo}-{hi}')
rep(R[R.ccy=='USD'],'USD'); rep(R[R.ccy!='USD'],'non-USD')
for y in sorted(R.t.dt.year.unique()): rep(R[R.t.dt.year==y],f'year {y}')
