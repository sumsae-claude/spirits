import sys;sys.argv=sys.argv[:1]
import cv2,numpy as np
from PIL import Image
import cut
R='/home/user/spirits/art/spirit_sheets/';O=__import__('os').environ['WALK_TMP']+'/atk/'
# (시트, 단계): 이펙트 다각형(원본 좌표), 몸 영역 x, 글자 상자
E={('grass_bean',0):[(2120,395),(2350,395),(2350,572),(2120,572),(2122,530),(2126,495)],
('grass_bean',2):[(2088,1050),(2430,1050),(2430,1300),(2090,1300),(2072,1290),(2078,1250),(2100,1216),(2098,1195),(2074,1190)],
('wind_hawk',0):[(2125,305),(2420,305),(2420,575),(2110,575),(2085,505),(2129,482),(2129,400)],
('wind_hawk',1):[(2150,680),(2420,680),(2420,945),(2100,945),(2100,908),(2085,893),(2085,880),(2165,850),(2215,835),(2240,765),(2240,735),(2150,725)],
('wind_hawk',2):[(2258,1050),(2480,1050),(2480,1360),(2130,1360),(2118,1262),(2086,1240),(2084,1215),(2130,1200),(2195,1180),(2215,1130),(2258,1095)]}
X={('grass_bean',0):(1840,2140),('grass_bean',1):(1765,2400),('grass_bean',2):(1705,2150),('wind_hawk',0):(1850,2140),('wind_hawk',1):(1800,2260),('wind_hawk',2):(1720,2270)}
T={('grass_bean',0):(2140,575),('grass_bean',1):(2140,928),('grass_bean',2):(2125,1302),('wind_hawk',0):(1990,570),('wind_hawk',1):(1990,958),('wind_hawk',2):(2010,1345)}
real=cv2.imread
def paper(im):
    s=cv2.resize(im,None,fx=.125,fy=.125,interpolation=cv2.INTER_AREA);s=cv2.dilate(s,np.ones((25,25)));s=cv2.GaussianBlur(s,(0,0),12);return cv2.resize(s,(im.shape[1],im.shape[0]))
PK={('grass_bean',2):[1,2,3]}
def main():
    W={}
    for (n,r),x in X.items():
        im=real(R+n+'.jpg');P=W.setdefault(n,paper(im)-np.uint8([3,3,3]));m=np.zeros(im.shape[:2],np.uint8)
        if (n,r) in E:cv2.fillPoly(m,[np.int32(E[(n,r)])],1)
        b=im.copy();b[m>0]=P[m>0];tx,ty=T[(n,r)];b[ty:ty+70,tx:tx+260]=P[ty:ty+70,tx:tx+260]
        cut.cv2.imread=lambda p,b=b:b
        cut.PICK=PK;o=cut.cut(n,r,x[0]/1.288,x[1]/1.288);cut.cv2.imread=real
        print(cut.CAND[(n,r)]);off=cut.OFF[(n,r)];o.save(f'{O}{n}_{r}_body.png');by=int(cut.ROW[n][r]*1.288)+6+off[1];bx=int(x[0]/1.288*1.288)+off[0]
        ex=None
        if (n,r) in E:
            f=im.astype(np.float32);p=P.astype(np.float32);d=np.linalg.norm(f-p,axis=2);a=np.clip((d-17)/58,0,1)
            close=cv2.morphologyEx(a,cv2.MORPH_CLOSE,cv2.getStructuringElement(cv2.MORPH_ELLIPSE,(13,13)));dens=cv2.GaussianBlur((a>.25).astype(np.float32),(0,0),9);close=close*np.clip((dens-.3)/.25,0,1);close=cv2.GaussianBlur(close,(0,0),1.5)
            a2=np.maximum(a,close*.86);col=(f-(1-a[...,None])*p)/np.maximum(a[...,None],.3);pale=np.float32([255,250,228] if n=='wind_hawk' else [225,255,232])
            k=np.clip(a/np.maximum(a2,.01),0,1)[...,None];col=np.where(a[...,None]>.55,col,col*k+pale*(1-k)).clip(0,255)
            mm=cv2.GaussianBlur(cv2.erode(m,np.ones((3,3))).astype(np.float32),(0,0),2.5);a2=a2*mm;a2[ty:ty+70,tx:tx+260]=0
            ys,xs=np.nonzero(a2>.12);x0,x1,y0,y1=xs.min(),xs.max()+1,ys.min(),ys.max()+1
            q=np.dstack([col[...,::-1],a2*255])[y0:y1,x0:x1].astype(np.uint8);Image.fromarray(q).save(f'{O}{n}_{r}_fx.png');ex=(int(x0-bx),int(y0-by))
        print(n,r,'body',o.size,'fx offset',ex)
main()
o=Image.new('RGB',(1500,1000),(60,92,70))
for i,(n,r) in enumerate(X):
    import os
    y=(i%3)*330;x=(i//3)*750
    b=Image.open(f'{O}{n}_{r}_body.png');o.paste(b,(x,y),b)
    if (n,r) in E:q=Image.open(f'{O}{n}_{r}_fx.png');o.paste(q,(x+745-q.width,y),q)
o.save(O+'all.png')
