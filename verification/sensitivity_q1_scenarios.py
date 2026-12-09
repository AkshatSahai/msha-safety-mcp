# Sensitivity analysis: how each alternative business rule changes the Question 1 results.
# Reads the raw MSHA text files directly (no SQL Server). Run from the Datasets folder.
import collections
U=lambda v:v.strip().strip('"').strip()
TERR={'PR','VI','GU','MP','AS'}
M={}
with open("Mines - 13/Mines.txt",encoding='latin-1') as fh:
    h=fh.readline().rstrip('\r\n').split('|');I=h.index
    for l in fh:
        p=l.rstrip('\r\n').split('|')
        if U(p[I('COAL_METAL_IND')])=='M': M[U(p[0])]=U(p[I('STATE')])
hy=collections.defaultdict(int); rep=set()
with open("EmploymentProduction Data Set (Quarterly) - 10/MinesProdQuarterly.txt",encoding='latin-1') as fh:
    next(fh)
    for l in fh:
        p=l.rstrip('\r\n').split('|');k=(U(p[0]),int(p[5]))
        if k[0] in M:
            rep.add(k)
            if p[10]: hy[k]+=int(p[10])
acc=[]
with open("Accidents - 1/Accidents.txt",encoding='latin-1') as fh:
    h=fh.readline().rstrip('\r\n').split('|');I=h.index
    for l in fh:
        p=l.rstrip('\r\n').split('|');mid=U(p[0]);y=int(p[I('CAL_YR')])
        if mid in M and 2015<=y<=2025:
            acc.append((mid,y,U(p[I('CONTRACTOR_ID')])!='',U(p[I('DEGREE_INJURY_CD')]),int(U(p[I('NO_INJURIES')]) or 0)))
def run(all_codes={'01','02','03','04','05','06'},da_codes={'03','04'},states_only=False,active='hours',contractors=False,sum_noinj=False):
    def ok_mine(m): return not(states_only and M[m] in TERR)
    act={k for k in (hy if active=='hours' else rep) if (active!='hours' or hy[k]>0) and ok_mine(k[0])}
    out={}
    for y in range(2015,2026):
        hrs=sum(hy[k] for k in act if k[1]==y)
        a=d=0
        for mid,yy,con,code,ni in acc:
            if yy!=y or (mid,yy) not in act or (con and not contractors): continue
            w=ni if sum_noinj else 1
            if code in all_codes: a+=w
            if code in da_codes: d+=w
        out[y]=(hrs,a,d,a*200000/hrs,d*200000/hrs)
    return out
S={
 'A Baseline (01-06; 03-04; all jurisdiction; hours>0)':run(),
 'Q1-B All-injury incl. occupational illness (01-07)':run(all_codes={'01','02','03','04','05','06','07'}),
 'Q1-C All-injury incl. first aid/other (01-06,10)':run(all_codes={'01','02','03','04','05','06','10'}),
 'Q2-B Days away incl. permanent disability (02-04)':run(da_codes={'02','03','04'}),
 'Q3-B 50 states + DC only':run(states_only=True),
 'Q4-B Active = any quarterly report row':run(active='any'),
 'X1 Wrong: include contractor injuries':run(contractors=True),
 'X2 Wrong: sum NO_INJURIES instead of counting reports':run(sum_noinj=True),
}
print('scenario|2015 all|2025 all|change all|2015 DA|2025 DA|change DA|11-yr all injuries|11-yr DA injuries')
for n,o in S.items():
    a15,a25=o[2015][3],o[2025][3];d15,d25=o[2015][4],o[2025][4]
    print(f"{n}|{a15:.2f}|{a25:.2f}|{(a25/a15-1)*100:+.1f}%|{d15:.2f}|{d25:.2f}|{(d25/d15-1)*100:+.1f}%|{sum(v[1] for v in o.values())}|{sum(v[2] for v in o.values())}")
print()
for n,o in S.items():
    print(n,' '.join(f"{y}:{o[y][3]:.2f}/{o[y][4]:.2f}" for y in o))

