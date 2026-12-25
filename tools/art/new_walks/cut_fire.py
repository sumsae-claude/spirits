"""불 시트 [걷기] 칸에서 정령만 오린다(떠 있는 불꽃·도깨비불은 남기고 그림자·종이는 뺀다)"""
import cv2,numpy as np,sys
from PIL import Image
from scipy import ndimage as nd
R='/home/user/spirits/art/spirit_sheets/';S=__import__('os').environ['WALK_TMP']+'/cut/fire/';k=1.288
STD=(262,519,783,1072)
C={'fire_bean':(STD,(760,1250)),'fire_fox':((310,547,798,1052),(820,1230)),'fire_newt':(STD,(700,1240)),'fire_dokkaebi':(STD,(800,1240)),'fire_butterfly':(STD,(760,1240)),'fire_mage':((244,511,786,1082),(840,1180))}
def cut(n,r):
    im=cv2.imread(R+n+'.jpg');y,x=C[n];c=im[int(y[r]*k)+7:int(y[r+1]*k)-7,int(x[0]*k):int(x[1]*k)];h,w=c.shape[:2]
    lab=cv2.cvtColor(c.astype(np.float32)/255,cv2.COLOR_BGR2LAB);ed=np.concatenate([lab[:10].reshape(-1,3),lab[-10:].reshape(-1,3),lab[:,:10].reshape(-1,3),lab[:,-10:].reshape(-1,3)]);d=lab-np.median(ed,0)
    dist=np.sqrt((d**2).sum(-1));warm=(d[...,1]*.55+d[...,2]*.85);ink=(d[...,0]<-38)|(warm>13)|((d[...,1]<-7)&(d[...,2]<2))|(d[...,2]<-16)&(d[...,1]<-3)
    ink=cv2.morphologyEx(ink.astype(np.uint8),cv2.MORPH_CLOSE,np.ones((3,3),np.uint8));fg=nd.binary_fill_holes(ink).astype(np.uint8);fg=cv2.morphologyEx(fg,cv2.MORPH_OPEN,cv2.getStructuringElement(2,(3,3)))
    N,lb,st,_=cv2.connectedComponentsWithStats(fg);i=1+np.argmax(st[1:,4]);m=lb==i
    for j in range(1,N):
        if j!=i and st[j,4]>70 and warm[lb==j].mean()>14 or st[j,4]>70 and (d[...,2][lb==j].mean()<-14 or d[...,1][lb==j].mean()<-5):m|=lb==j
    # 갇힌 종이: 종이색과 거의 같은 큰 구멍
    near=((dist<5.5)&m).astype(np.uint8);near=cv2.morphologyEx(near,cv2.MORPH_OPEN,np.ones((3,3),np.uint8));q,l2,s2,ct=cv2.connectedComponentsWithStats(near,connectivity=4);H=[(j,int(s2[j,4]),int(ct[j][0]),int(ct[j][1])) for j in range(1,q) if s2[j,4]>50]
    for j in HOLE.get((n,r),[]):m[cv2.dilate((l2==j).astype(np.uint8),np.ones((5,5),np.uint8))>0]=0
    oy,ox=np.nonzero(m);oy,ox=max(oy.min()-3,0),max(ox.min()-3,0);z=np.zeros(m.shape,np.uint8)
    for p in TRAIL.get((n,r),[]):cv2.fillPoly(z,[np.int32(p)+np.int32([ox,oy])],1)
    m&=z==0;q,l3,s3,_=cv2.connectedComponentsWithStats(m.astype(np.uint8))
    for j in range(1,q):
        if s3[j,4]<60:m[l3==j]=0
    a=cv2.GaussianBlur(m.astype(np.float32),(0,0),.9);a=np.clip((a-.35)/.55,0,1);ys,xs=np.nonzero(a>.1);y0,y1,x0,x1=max(ys.min()-3,0),ys.max()+4,max(xs.min()-3,0),xs.max()+4
    return Image.fromarray(np.dstack([c[...,::-1],(a*255).astype(np.uint8)])[y0:y1,x0:x1]),H,(x0,y0),(xs.min()<2,xs.max()>w-3,ys.min()<2,ys.max()>h-3)
TRAIL={  # 걸을 때 뒤에 남는 바람·불똥(오린 그림 좌표): 정령 그림에서는 뺀다
('fire_bean',2):[[(0,60),(106,60),(106,112),(60,118),(72,165),(98,211),(126,226),(144,226),(145,240),(158,252),(178,253),(182,270),(182,300),(0,300)]],
('fire_butterfly',2):[[(0,120),(40,120),(80,180),(140,190),(150,200),(144,215),(145,235),(152,248),(140,262),(122,276),(110,290),(0,290)],[(156,266),(190,260),(212,254),(236,262),(236,295),(150,295)]],
('fire_butterfly',1):[[(0,180),(62,180),(75,200),(88,207),(80,212),(70,218),(68,228),(78,232),(95,222),(115,222),(115,250),(0,250)]],
('fire_butterfly',0):[[(0,150),(88,150),(88,245),(0,245)]],('fire_fox',0):[[(0,150),(45,150),(45,238),(0,238)]],('fire_fox',1):[[(0,185),(122,185),(122,260),(0,260)]]}
HOLE={('fire_mage',2):[1],('fire_newt',2):[1]}
if __name__=='__main__':
    import os;os.makedirs(S,exist_ok=True);o=Image.new('RGB',(6*330,3*330),(70,110,170))
    for a,n in enumerate(C):
        for r in range(3):
            c,H,off,cl=cut(n,r);c.save(S+f'{n}_{r}.png');print(n,r,c.size,off,'잘림' if any(cl) else '',H);t=c.copy();t.thumbnail((324,324));o.paste(t,(a*330,r*330),t)
    o.save(S+'all.png')
