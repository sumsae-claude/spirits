import numpy as np,cv2,json
from walk3 import read,key
S=__import__('os').environ['WALK_TMP']+'/walkin/'
V=read(S+'grass_hedgehog.mp4');K=np.empty(V.shape[:3]+(4,),np.uint8);T,B=545,579
for i,f in enumerate(V):
    k=key(f);g=f.astype(np.float32);r,gg,b=g[...,0],g[...,1],g[...,2];lum=g.mean(-1)
    warm=((r-b)>5)&((gg-np.minimum(r,b))>-10)&(lum>34)
    m=warm.astype(np.uint8);m[:T-3]=(k[:T-3,:,3]>90);m[B:]=0
    m[T-8:T-3]&=~((np.minimum(r,b)-gg)>25)[T-8:T-3]
    m[T-3:B]=cv2.morphologyEx(m,cv2.MORPH_OPEN,np.ones((4,3)))[T-3:B]
    m=cv2.morphologyEx(m,cv2.MORPH_CLOSE,cv2.getStructuringElement(cv2.MORPH_ELLIPSE,(7,7)))
    n,l,s,_=cv2.connectedComponentsWithStats(m);ok=np.isin(l,[j for j in range(1,n) if s[j,4]>4000]).astype(np.uint8)
    a=cv2.GaussianBlur(ok.astype(np.float32),(3,3),0)*255
    k[T-3:,:,3]=a[T-3:];ex=np.maximum(0,np.minimum(r,b)-gg);q=g.copy();q[...,0]-=ex;q[...,2]-=ex;k[T-3:,:,:3]=q[T-3:]
    K[i]=k
np.save(S+'grass_hedgehog.npy',K);prof=(K[...,3]>128).any(1).sum(0);cuts=[0]+[c-60+int(np.argmin(prof[c-60:c+60])) for c in(427,853)]+[1280];print(cuts,[int(prof[c]) for c in cuts[1:3]]);json.dump(cuts,open(S+'grass_hedgehog.cuts.json','w'))
