import cv2,numpy as np,sys,json
from PIL import Image
S=__import__('os').environ['WALK_TMP']+'/';M=json.load(open(S+'mapping.json'))
def read(p):
    v=cv2.VideoCapture(p);o=[]
    while 1:
        ok,f=v.read()
        if not ok:return np.array(o)
        o.append(f[...,::-1])
def key(f):
    f=f.astype(np.float32);e=np.concatenate([f[:20].reshape(-1,3),f[:, :6].reshape(-1,3),f[:,-6:].reshape(-1,3)]);bg=np.median(e,0)
    d=np.linalg.norm(f-bg,axis=-1);a=np.clip((d-45)/95,0,1)
    c=(f-(1-a[...,None])*bg)/np.maximum(a[...,None],.05)
    # 배경색 번짐 제거
    if bg[0]>150 and bg[2]>150:   # 자홍
        ex=np.maximum(0,np.minimum(c[...,0],c[...,2])-c[...,1]);c[...,0]-=ex;c[...,2]-=ex*.8
    elif bg[1]>150 and bg[2]>150: # 하늘색
        ex=np.maximum(0,np.minimum(c[...,1],c[...,2])-np.maximum(c[...,0],90));edge=cv2.dilate((a<.95).astype(np.uint8),np.ones((9,9)))>0;c[...,1]-=np.where(edge,ex*.5,0);c[...,2]-=np.where(edge,ex*.8,0)
    elif bg[1]>150 and bg[2]<150: # 초록
        ex=np.maximum(0,c[...,1]-np.maximum(c[...,0],c[...,2]));edge=cv2.dilate((a<.9).astype(np.uint8),np.ones((7,7)))>0;c[...,1]-=np.where(edge,ex,0)
    return np.dstack([c.clip(0,255),a*255])
def loops(X,lo=14,hi=40):
    T=X.reshape(len(X),-1);n=len(X);R=[]
    G=T@T.T;q=np.diag(G);D=np.sqrt(np.maximum(q[:,None]+q[None]-2*G,0))
    for p in range(lo,hi):
        for s in range(4,n-p):
            k=[s+round(p*i/8) for i in range(9)];st=[D[k[i],k[i+1]] for i in range(8)]
            seam=D[s,s+p];amp=max(D[s,s+j] for j in range(p));R.append((seam/amp,s,p,amp,np.std(st)/np.mean(st)))
    A=np.percentile([r[3] for r in R],50);R=[r for r in R if r[3]>.8*A];R.sort();return R
if __name__=='__main__':
    for nm in sys.argv[1:]:
        V=read(f'{S}walkin/{nm}.mp4');K=np.empty(V.shape[:3]+(4,),np.uint8)
        for i,f in enumerate(V):K[i]=key(f)
        np.save(S+f'walkin/{nm}.npy',K)
        W=[]
        prof=(K[...,3]>128).any(1).sum(0);cuts=[0]+[c-60+int(np.argmin(prof[c-60:c+60])) for c in(427,853)]+[1280];json.dump(cuts,open(S+f'walkin/{nm}.cuts.json','w'),default=int);print(nm,cuts,[int(prof[c]) for c in cuts[1:3]])
        for r in range(3):
            X=np.array([cv2.resize(k[:,cuts[r]:cuts[r+1]].astype(np.float32),None,fx=.25,fy=.25,interpolation=cv2.INTER_AREA) for k in K]);X[...,:3]*=X[...,3:]/255
            for q in loops(X)[:5]:print(nm,r,[round(float(z),3) for z in q])
