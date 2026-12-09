# Independent reproduction of Q1 from the raw text files (no SQL Server)
# Usage: run from the Datasets folder that contains the three unzipped MSHA folders.
# Rules: Mines.COAL_METAL_IND = M; mine-year active if operator hours > 0;
# operator employees only (CONTRACTOR_ID empty); all-injury = degree 01-06;
# days away = degree 03 or 04; one report (DOCUMENT_NO) = one injured person.
import collections
U=lambda v:v.strip().strip('"').strip()
M=set()
with open("Mines - 13/Mines.txt",encoding='latin-1') as fh:
    h=fh.readline().rstrip('\r\n').split('|');I=h.index
    for l in fh:
        p=l.rstrip('\r\n').split('|')
        if U(p[I('COAL_METAL_IND')])=='M': M.add(U(p[0]))
hy=collections.defaultdict(int)
with open("EmploymentProduction Data Set (Quarterly) - 10/MinesProdQuarterly.txt",encoding='latin-1') as fh:
    next(fh)
    for l in fh:
        p=l.rstrip('\r\n').split('|')
        if U(p[0]) in M and p[10]: hy[(U(p[0]),int(p[5]))]+=int(p[10])
active={k:v for k,v in hy.items() if v>0}
allc=collections.Counter();da=collections.Counter();missing_mine=0
with open("Accidents - 1/Accidents.txt",encoding='latin-1') as fh:
    h=fh.readline().rstrip('\r\n').split('|');I=h.index
    for l in fh:
        p=l.rstrip('\r\n').split('|');mid=U(p[0]);y=int(p[I('CAL_YR')])
        if U(p[I('CONTRACTOR_ID')]) or mid not in M or (mid,y) not in active: continue
        d=U(p[I('DEGREE_INJURY_CD')])
        if d in ('01','02','03','04','05','06'):
            allc[y]+=1
            if d in ('03','04'): da[y]+=1
print('year|active_mines|hours|all|days_away|all_rate|da_rate')
for y in range(2015,2026):
    hrs=sum(v for (m,yy),v in active.items() if yy==y); n=sum(1 for (m,yy) in active if yy==y)
    print(y,n,hrs,allc[y],da[y],round(allc[y]*200000/hrs,2),round(da[y]*200000/hrs,2),sep='|')
