import cv2,numpy as np,sys
from PIL import Image
R='/home/user/spirits/art/spirit_sheets/';S=__import__('os').environ['WALK_TMP']+'/cut/'
# 시트별 행 경계(2000px 기준)
ROW={'grass_bean':(255,521,792,1075),'grass_deer':(262,515,789,1075),'grass_dandelion':(262,526,799,1078),'grass_oak':(255,512,788,1080),'grass_bellflower':(242,505,787,1078),'grass_hedgehog':(262,515,790,1065),'wind_glider':(248,513,790,1078),'wind_hawk':(235,495,787,1078),'wind_bat':(245,514,795,1062),'wind_griffin':(240,505,780,1078),'wind_cat':(250,510,795,1072),'wind_cloudsheep':(250,515,790,1075),'wind_bunny':(248,515,795,1072)}
def cut(name,r,x0=740,x1=1330):
    k=1.288;im=cv2.imread(R+name+'.jpg');y=ROW[name]
    c=im[int(y[r]*k)+6:int(y[r+1]*k)-6,int(x0*k):int(x1*k)]
    lab=cv2.cvtColor(c,cv2.COLOR_BGR2LAB).astype(np.float32)
    # 종이 바탕: 가장자리 색으로 추정한 완만한 면
    h,w=c.shape[:2];L=lab[...,0]
    bg=np.stack([cv2.GaussianBlur(cv2.medianBlur(cv2.resize(cv2.dilate(lab[...,i].astype(np.uint8),np.ones((3,3))) if i==0 else lab[...,i].astype(np.uint8),(w//4,h//4)),5),(0,0),40) for i in range(3)],-1)
    ed=np.concatenate([lab[:12].reshape(-1,3),lab[-12:].reshape(-1,3),lab[:,:12].reshape(-1,3),lab[:,-12:].reshape(-1,3)]);b=np.median(ed,0)
    d=lab-b
    # 종이·그림자: 색조가 종이와 비슷하고 진하지 않은 곳
    chroma=np.hypot(d[...,1],d[...,2]);ink=(L<b[0]-float(TH))|(chroma>TC)
    if (name,r) in FORCE:
        fm=np.zeros(ink.shape,np.uint8);cv2.fillPoly(fm,[np.int32(FORCE[(name,r)])-np.int32([int(x0*k),int(y[r]*k)+6])],1);ink=ink|(fm>0)
    # 발밑 그림자: 아래쪽에서는 더 진해야 외곽선으로 본다
    def solve(ink):
        ink=cv2.morphologyEx(ink.astype(np.uint8),cv2.MORPH_CLOSE,np.ones((3,3),np.uint8))
        pad=np.pad(1-ink,1,constant_values=1).astype(np.uint8);n,lb=cv2.connectedComponents(pad,connectivity=4)
        fg=(lb!=lb[0,0])[1:-1,1:-1].astype(np.uint8);fg=cv2.morphologyEx(fg,cv2.MORPH_OPEN,cv2.getStructuringElement(cv2.MORPH_ELLIPSE,(5,5)))
        n,lb,st,_=cv2.connectedComponentsWithStats(fg);i=1+np.argmax(st[1:,4]);return (lb==i).astype(np.uint8),st[i]
    if name=='grass_dandelion':
        q=np.full((h,w),cv2.GC_BGD,np.uint8);(cx,cy),(rx,ry)=DAND[r]
        cv2.ellipse(q,(cx,cy),(rx,ry),0,0,360,cv2.GC_PR_FGD,-1);cv2.ellipse(q,(cx,cy),(int(rx*.82),int(ry*.82)),0,0,360,cv2.GC_FGD,-1)
        k0=q>0
        gc=q.copy();cv2.grabCut(c,gc,None,np.zeros((1,65)),np.zeros((1,65)),4,cv2.GC_INIT_WITH_MASK)
        fur=((gc==1)|(gc==3))&k0;ink=ink|fur
    m,box=solve(ink);bot=box[1]+box[3];yy_=np.arange(h)[:,None]
    low=yy_>bot-box[3]*SH.get((name,r),.2)
    ink=ink&(~low|(L<b[0]-LOWL)|(d[...,1]>9)|(d[...,1]<-7)|(chroma>34))
    m,_=solve(ink)
    ink=m;#ologyEx(ink,cv2.MORPH_CLOSE,np.ones((3,3),np.uint8))
    pad=np.pad(1-ink,1,constant_values=1).astype(np.uint8)
    n,lb=cv2.connectedComponents(pad,connectivity=4);fg=(lb!=lb[0,0])[1:-1,1:-1].astype(np.uint8)
    fg=cv2.morphologyEx(fg,cv2.MORPH_OPEN,cv2.getStructuringElement(cv2.MORPH_ELLIPSE,(5,5)))
    n,lb,st,_=cv2.connectedComponentsWithStats(fg);i=1+np.argmax(st[1:,4]);m=(lb==i).astype(np.uint8)
    near=((np.abs(d[...,0])<11)&(np.abs(d[...,1])<5)&(np.abs(d[...,2])<9)&(m>0)).astype(np.uint8)
    near=cv2.morphologyEx(near,cv2.MORPH_OPEN,np.ones((3,3),np.uint8));k1,l1,s1,ct=cv2.connectedComponentsWithStats(near,connectivity=4)
    CAND[(name,r)]=[(j,tuple(ct[j])) for j in range(1,k1) if s1[j,4]>45]
    for j in PICK.get((name,r),[]):m[cv2.dilate((l1==j).astype(np.uint8),np.ones((3,3),np.uint8))>0]=0
    if PICK.get((name,r)):
        k1,l1,s1,_=cv2.connectedComponentsWithStats(m);m=(l1==1+np.argmax(s1[1:,4])).astype(np.uint8)
    a=cv2.GaussianBlur(m.astype(np.float32),(0,0),.9);a=np.clip((a-.35)/.55,0,1)
    if name=='grass_dandelion':
        yy2,xx2=np.mgrid[:h,:w];dist=np.sqrt((d**2).sum(-1))
        for cx,cy,rr in GLOW[r]:
            disc=np.clip((rr-np.hypot(xx2-cx,yy2-cy))/(rr*.4),0,1);a=np.maximum(a,disc*.9)
    ys,xs=np.nonzero(a>.1);x,yy=xs.min(),ys.min();ww,hh=xs.max()-x+1,ys.max()-yy+1;OFF[(name,r)]=(max(x-3,0),max(yy-3,0));o=np.dstack([c[...,::-1],(a*255)]).astype(np.uint8)[max(yy-3,0):yy+hh+3,max(x-3,0):x+ww+3]
    return Image.fromarray(o)
FORCE={}  # 원본 좌표 다각형: 반드시 몸으로 볼 곳
DAND={0:((325,190),(82,80)),1:((325,105),(86,72)),2:((335,130),(40,40))}
GLOW={0:[(395,82,88)],1:[(495,118,56)],2:[(335,92,108),(493,73,34)]}
HOLE={('grass_deer',2),('grass_deer',1),('grass_deer',0),('grass_bean',2),('grass_bellflower',1),('grass_bellflower',2),('grass_oak',1),('grass_oak',2),('grass_hedgehog',1),('grass_hedgehog',2),('wind_glider',2),('wind_glider',0),('wind_glider',1),('wind_cloudsheep',2),('wind_griffin',2),('wind_griffin',1),('wind_bunny',1),('wind_bunny',0),('wind_hawk',1),('wind_hawk',2)}
SH={('grass_deer',0):.3,('grass_deer',1):.3,('grass_deer',2):.3}
PICK={('grass_bean',2):[1,3],('grass_deer',1):[1],('grass_deer',2):[1],('grass_dandelion',0):[1],('grass_oak',2):[1,2,5],('grass_bellflower',1):[1],('grass_hedgehog',1):[3],('wind_glider',0):[13],('wind_glider',2):[26],('wind_hawk',1):[11],('wind_hawk',2):[11],('wind_cat',2):[2],('wind_cloudsheep',2):[40,41,45,47,48],('wind_bunny',1):[1]};CAND={};OFF={};MANUAL={};LOWL=88
TH=float(sys.argv[1]) if len(sys.argv)>1 else 45;TC=float(sys.argv[2]) if len(sys.argv)>2 else 22
if __name__=='__main__':
    o=Image.new('RGB',(13*190,3*200),(150,90,160))
    for i,n in enumerate(ROW):
        for r in range(3):
            c=cut(n,r);c.save(f'{S}{n}_{r}.png');t=c.copy();t.thumbnail((186,196));o.paste(t,(i*190,r*200),t)
    o.save(S+'all.png')
