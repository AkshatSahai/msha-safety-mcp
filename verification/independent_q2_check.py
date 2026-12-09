# Independent reproduction of the Question 2 Part A headline from the raw MSHA files (no SQL Server).
# Same rules as Question 1, plus commodity group from Mines.PRIMARY_SIC_CD (104100 Gold, 104400 Silver).
# Period 2021-2025, by peer group and operating area (subunit). Run from the Datasets folder.
import collections
U=lambda v:v.strip().strip('"').strip()
M={}
with open("Mines - 13/Mines.txt",encoding='latin-1') as fh:
    h=fh.readline().rstrip('\r\n').split('|');I=h.index
    for l in fh:
        p=l.rstrip('\r\n').split('|')
        if U(p[I('COAL_METAL_IND')])=='M':
            M[U(p[0])]='Gold and silver' if U(p[I('PRIMARY_SIC_CD')]) in ('104100','104400') else 'Other metal/nonmetal'
hy=collections.defaultdict(int); hs=collections.defaultdict(int)
with open("EmploymentProduction Data Set (Quarterly) - 10/MinesProdQuarterly.txt",encoding='latin-1') as fh:
    next(fh)
    for l in fh:
        p=l.rstrip('\r\n').split('|');m=U(p[0]);y=int(p[5])
        if m in M and p[10]:
            hy[(m,y)]+=int(p[10]); hs[(m,y,U(p[3]))]+=int(p[10])
act={k for k,v in hy.items() if v>0}
H=collections.Counter();A=collections.Counter();D=collections.Counter()
for (m,y,s),v in hs.items():
    if (m,y) in act and 2021<=y<=2025: H[(M[m],s)]+=v
with open("Accidents - 1/Accidents.txt",encoding='latin-1') as fh:
    h=fh.readline().rstrip('\r\n').split('|');I=h.index
    for l in fh:
        p=l.rstrip('\r\n').split('|');m=U(p[0]);y=int(p[I('CAL_YR')])
        if m not in M or (m,y) not in act or not 2021<=y<=2025 or U(p[I('CONTRACTOR_ID')]): continue
        d=U(p[I('DEGREE_INJURY_CD')])
        if d not in ('01','02','03','04','05','06'): continue
        k=(M[m],U(p[I('SUBUNIT_CD')]));A[k]+=1;D[k]+=d in ('03','04')
for s in ('01','02','03','30'):
    for g in ('Gold and silver','Other metal/nonmetal'):
        k=(g,s);print(s,g,H[k],A[k],D[k],f"{A[k]*200000/H[k]:.2f}",f"{D[k]*200000/H[k]:.2f}",sep='|')

# Part B: gold and silver days-away cases 2021-2025, by accident type and body part
AT=collections.Counter();BP=collections.Counter();DL=collections.Counter();n=0
with open("Accidents - 1/Accidents.txt",encoding='latin-1') as fh:
    h=fh.readline().rstrip('\r\n').split('|');I=h.index
    for l in fh:
        p=l.rstrip('\r\n').split('|');m=U(p[0]);y=int(p[I('CAL_YR')])
        if m not in M or M[m]!='Gold and silver' or (m,y) not in act or not 2021<=y<=2025 or U(p[I('CONTRACTOR_ID')]): continue
        if U(p[I('DEGREE_INJURY_CD')]) not in ('03','04'): continue
        n+=1;a=U(p[I('ACCIDENT_TYPE')]);AT[a]+=1;BP[U(p[I('INJ_BODY_PART')])]+=1
        dl=U(p[I('DAYS_LOST')]);DL[a]+=int(dl) if dl else 0
print('\nGold and silver days-away cases 2021-2025:',n)
for a,c in AT.most_common(6): print('type',a,c,f"{c/n:.1%}",'days lost',DL[a],sep='|')
for b,c in BP.most_common(6): print('body',b,c,f"{c/n:.1%}",sep='|')
