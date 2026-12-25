"""불 12종 걷기 2단계: 이음매와 칸 간격이 고른 한 주기를 골라 8칸 시트로 만든다. WALK_TMP=<작업 폴더> python3 fire_walk_build.py"""
import numpy as np,cv2,os
from PIL import Image
from multiprocessing import Pool
from fire_walk_key import V,al
S=os.environ['WALK_TMP']+'/fw/';C=112
def run(i):
    z=np.load(S+i+'.npz');P=z['K'].astype(np.float32);P[...,:3]*=P[...,3:]/255;D=z['D']
    A=np.array([al(P,D,k) for k in range(len(P))]);m=A[...,3].max(0)>60;ys,xs=np.nonzero(m);Y0,X0=ys.min(),xs.min();A=A[:,Y0:ys.max()+1,X0:xs.max()+1]
    a=np.array([cv2.resize(x,None,fx=.35,fy=.35,interpolation=cv2.INTER_AREA) for x in A]);n=len(a);h=a.shape[1];w=np.ones(h);w[int(.68*h):]=2
    T=(a*w[None,:,None,None]).reshape(n,-1);G=T@T.T;q=np.diag(G);M=np.sqrt(np.maximum(q[:,None]+q[None]-2*G,0));best=None
    for p in range(18,31):
        for s in range(2,n-p):
            if i=='flamemoth' and any(66<=s+round(p*j/8)<=80 for j in range(8)):continue   # 눈 감는 칸
            k=[s+round(p*j/8) for j in range(9)];st=np.array([M[k[j],k[j+1]] for j in range(7)]+[M[k[7],s]]);half=np.mean([M[k[j],k[j+4]] for j in range(4)])
            # 이음매가 다른 칸 사이보다 크지 않고, 칸 간격이 고르고, 두 걸음이 서로 다른 구간
            e=st.std()/st.mean()+.6*max(0,st[7]/np.median(st)-1)+.5*M[s,s+p]/half
            if best is None or e<best[0]:best=(e,s,p,k[:8],st)
    e,s,p,k,st=best;F=A[k];m=F[...,3].max(0)>60;ys,xs=np.nonzero(m);x0,x1,y0,y1=xs.min(),xs.max(),ys.min(),ys.max()
    g=min(106/(x1-x0+1),101/(y1-y0+1));cx=(x0+x1)/2
    def sheet(c):
        o=[];r=c/C
        for f in F:
            t=cv2.warpAffine(f,np.float32([[g*r*3,0,(c/2-cx*g*r)*3],[0,g*r*3,(105.5*r-y1*g*r)*3]]),(c*3,c*3),flags=cv2.INTER_CUBIC);t=cv2.resize(t,(c,c),interpolation=cv2.INTER_AREA).clip(0,255);al_=t[...,3:]
            o.append(np.dstack([np.where(al_>1,t[...,:3]*255/np.maximum(al_,1),0).clip(0,255),np.where(al_<6,0,al_)]))
        return Image.fromarray(np.hstack(o).round().astype(np.uint8))
    sheet(C).save(S+f'out/{i}.webp',lossless=True,method=6);sheet(224).save(S+f'out/{i}_big.png');return i,s,p,st
if __name__=='__main__':
    with Pool(4) as pool:
        for i,s,p,st in pool.imap(run,V):print(f'{i:12}',s,p,'최대/중앙 %.2f'%(st.max()/np.median(st)),'이음매/중앙 %.2f'%(st[7]/np.median(st)),flush=True)
    ids=list(V)
    for n in range(3):
        o=Image.new('RGB',(1792,896),(74,128,66))
        for y,i in enumerate(ids[n*4:n*4+4]):
            w=Image.open(S+f'out/{i}_big.png');o.paste(w,(0,y*224),w)
        o.save(S+f'nw{n}.png')
