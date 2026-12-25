"""불 12종 걷기 1단계: art/walk_sources 영상의 배경을 지우고 몸통 위치를 맞춘다. WALK_TMP=<작업 폴더> python3 fire_walk_key.py key"""
import cv2,sys,json,glob,os,numpy as np
from multiprocessing import Pool
S=os.environ['WALK_TMP']+'/';os.makedirs(S+'fw/out',exist_ok=True)
SRC=os.path.join(os.path.dirname(os.path.abspath(__file__)),'../../../art/walk_sources/')
V={'emberbean':'5a1268c0','blazebean':'0db29a2b','sunbean':'8ee9fd01','cindernewt':'fd91eebd','lavanewt':'a22fef24','volcadrake':'2c554d87','glowfairy':'b7fa45fe','flamemoth':'c167b67b','skyfiremoth':'77e2f8ee','matchkid':'6961ad81','flamemage':'4f76e0a3','infernomage':'7f6e6044'}
def read(i):
    p=SRC+i+'.mp4';v=cv2.VideoCapture(p);o=[]
    while 1:
        ok,f=v.read()
        if not ok:return np.array(o)[...,::-1]
        o.append(f)
def key(f):
    f=f.astype(np.float32);H,W=f.shape[:2]
    yy,xx=np.mgrid[0:H,0:W];e=np.zeros((H,W),bool);e[:16]=e[-16:]=1;e[:,:16]=e[:,-16:]=1
    A=np.stack([np.ones(e.sum()),xx[e]/W,yy[e]/H],1);C=np.linalg.lstsq(A,f[e],rcond=None)[0];bg=C[0]+(xx/W)[...,None]*C[1]+(yy/H)[...,None]*C[2]
    d=np.linalg.norm(f-bg,axis=-1)
    r=f/np.maximum(bg,1);k=r.mean(-1);col=np.abs(r-k[...,None]).max(-1)          # 배경색이 어두워지기만 한 곳은 그림자
    sh=(k<1.03)&(col<.16)&(k>.25);a=np.clip((d-28)/50,0,1);a[sh]=0
    solid=(a>.5).astype(np.uint8);n,l,s,_=cv2.connectedComponentsWithStats(solid);m=1+np.argmax(s[1:,4]);keep=np.isin(l,[q for q in range(1,n) if s[q,4]>.006*s[m,4]]).astype(np.uint8)
    keep=cv2.morphologyEx(keep,cv2.MORPH_CLOSE,np.ones((5,5)))
    # 몸 안쪽에 갇힌 작은 구멍은 채운다
    n,l,s,_=cv2.connectedComponentsWithStats(1-keep,connectivity=4)
    for q in range(1,n):
        if s[q,4]<260 and d[l==q].mean()>30 and not sh[l==q].mean()>.5:keep[l==q]=1
    a=np.where(cv2.erode(keep,np.ones((3,3)))>0,1,a*(cv2.dilate(keep,np.ones((3,3)))>0))
    a[(d<26)]=0;a=a.astype(np.float32);c=np.clip((f-(1-a[...,None])*bg)/np.maximum(a[...,None],.1),0,255)
    # 가장자리에 비친 파란 배경색을 뺀다 (불 정령에는 파란색이 없다)
    ed=cv2.dilate((a<.98).astype(np.uint8),np.ones((5,5)))>0;c[...,2]=np.where(ed,np.minimum(c[...,2],c[...,1]*.9),c[...,2]);return np.dstack([c,a*255])
def stab(i):
    K=np.array([key(f) for f in read(i)],np.float32);P=K.copy();P[...,:3]*=P[...,3:]/255
    ref=P[20];ys,xs=np.nonzero(ref[...,3]>128);y0,y1,x0,x1=ys.min(),ys.max(),xs.min(),xs.max();h=y1-y0
    # 다리를 뺀 몸통만 맞춘다
    t0,t1=y0+int(.12*h),y0+int((.72 if i not in('cindernewt','lavanewt') else .8)*h);b0,b1=x0,x1
    if i in('cindernewt','volcadrake','lavanewt'):b0=x0+int(.45*(x1-x0))
    if i in('matchkid','flamemage','infernomage'):b1=x0+int(.7*(x1-x0))
    g=lambda p:cv2.GaussianBlur(p[...,:3].mean(-1)+p[...,3]*.5,(0,0),1.5)
    T=g(ref)[t0:t1,b0:b1];D=[]
    for p in P:
        q=cv2.copyMakeBorder(g(p),60,60,60,60,cv2.BORDER_CONSTANT);r=cv2.matchTemplate(q[t0:t1+120,b0:b1+120],T,cv2.TM_CCOEFF_NORMED);_,_,_,(mx,my)=cv2.minMaxLoc(r)
        def sub(c):
            return 0 if len(c)<3 else np.clip((c[0]-c[2])/(2*(c[0]-2*c[1]+c[2])+1e-9),-1,1)
        D.append((mx-60+sub(r[my,max(0,mx-1):mx+2]),my-60+sub(r[max(0,my-1):my+2,mx])))
    D=np.array(D);np.savez_compressed(S+f'fw/{i}.npz',K=K.astype(np.uint8),D=D);return D
def al(P,D,k,dy=True):
    return cv2.warpAffine(P[k],np.float32([[1,0,-D[k,0]],[0,1,0]]),(P.shape[2],P.shape[1]))
def scan(i):
    D=stab(i)
    if len(sys.argv)>1:return i,D,[],0
    z=np.load(S+f'fw/{i}.npz');P=z['K'].astype(np.float32);P[...,:3]*=P[...,3:]/255
    A=np.array([al(P,D,k) for k in range(len(P))]);m=A[...,3].max(0)>60;ys,xs=np.nonzero(m);A=A[:,ys.min():ys.max()+1,xs.min():xs.max()+1]
    a=np.array([cv2.resize(x,None,fx=.3,fy=.3,interpolation=cv2.INTER_AREA) for x in A]);n=len(a);h=a.shape[1];w=np.ones(h);w[int(.7*h):]=2.5;w[:int(.35*h)]=.3
    T=(a*w[None,:,None,None]).reshape(n,-1);G=T@T.T;q=np.diag(G);M=np.sqrt(np.maximum(q[:,None]+q[None]-2*G,0))
    step=[M[k,k+1] for k in range(n-1)];R=[]
    for p in range(14,60):
        for s in range(2,n-p):
            k=[s+round(p*j/8) for j in range(9)];st=np.array([M[k[j],k[j+1]] for j in range(8)]);amp=max(M[s,s+j] for j in range(p))
            # 이음매, 칸 간격 고름, 뒤쪽 절반 자세 차이
            R.append((M[s,s+p]/amp+.35*st.std()/st.mean(),s,p,M[s,s+p]/amp,st.std()/st.mean(),amp))
    am=np.percentile([r[5] for r in R],50);R=sorted(r for r in R if r[5]>.75*am);out=[];
    for r in R:
        if all(abs(r[2]-o[2])>2 for o in out):out.append(r)
        if len(out)==4:break
    return i,D,out,(np.array(step)<.12*np.median(step)).mean()
if __name__=='__main__':
    with Pool(4) as p:
        for i,D,o,f in p.imap(scan,V):print(i,'가로이동 %.1f~%.1f 세로 %.1f~%.1f'%(D[:,0].min(),D[:,0].max(),D[:,1].min(),D[:,1].max()),'정지칸 %.2f'%f,[(r[1],r[2],round(float(r[3]),2),round(float(r[4]),2)) for r in o],flush=True)
