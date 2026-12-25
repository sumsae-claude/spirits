import numpy as np,cv2,json,sys
from PIL import Image
S=__import__('os').environ['WALK_TMP']+'/';M=json.load(open(S+'mapping.json'))
L={'grass_bean':[(27,24),(55,24),(26,24)],'wind_hawk':[(24,35),(10,19),(45,19)],
'grass_oak':[(46,34),(15,25),(15,25)],'grass_bellflower':[(11,24),(46,27),(48,30)],'grass_dandelion':[(35,24),(39,24),(30,24)],'grass_deer':[(44,24),(44,27),(59,28)],
'wind_glider':[(43,24),(69,24),(27,25)],'wind_bunny':[(37,16),(36,16),(13,16)],'wind_cloudsheep':[(67,23),(68,24),(18,22)],'wind_bat':[(67,21),(67,21),(67,22)],
'wind_cat':[(64,23),(20,24),(49,25)],'wind_griffin':[(65,13),(9,13),(65,13)],'grass_hedgehog':[(34,16),(59,16),(22,16)]}
# 느린 동작으로 다시 만든 영상: (영상, 칸, 시작, 길이)
REDO={('grass_hedgehog',0):('redo_pair',0,32,39),('grass_deer',0):('redo_pair',1,34,42),('wind_griffin',0):('redo_griffin',0,5,28),('wind_griffin',1):('redo_griffin',1,5,28),('wind_griffin',2):('redo_griffin',2,5,28)}
CUT={k:json.load(open(S+f'walkin/{k}.cuts.json')) for k in [*L,'redo_pair','redo_griffin']};CUT['wind_hawk']=[0,434,824,1280]
def largest(a,solo=False):
    n,l,s,_=cv2.connectedComponentsWithStats((a>(150 if solo else 40)).astype(np.uint8))
    keep=np.isin(l,[i for i in range(1,n) if s[i,4]>(.9 if solo else .02)*s[1:,4].max()])
    return np.where(cv2.dilate(keep.astype(np.uint8),np.ones((5,5) if solo else (3,3)))>0,a,0)
def build(nm,r,start,p,cell=112):
    solo=nm in('wind_griffin','grass_bellflower','grass_hedgehog','wind_glider')
    src,q0,start,p=REDO.get((nm,r),(nm,r,start,p))
    K=np.load(S+f'walkin/{src}.npy',mmap_mode='r');c=CUT[src];fr=[np.array(K[53 if (src,q0,i)==('redo_griffin',2,0) else start+round(p*i/8)][:,c[q0]:c[q0+1]]).astype(np.float32) for i in range(8)]
    for f in fr:f[...,3]=largest(f[...,3],solo)
    if r==2 and nm=='wind_hawk':
        # 화면 끝에서 잘린 날개를 깃털 모양으로 마무리한다
        for f in fr:
            H,W=f.shape[:2];ys=np.nonzero(f[:,-3:,3].max(1)>60)[0]
            if len(ys)<8:continue
            t0,t1=ys[0],ys[-1];n=max(2,round((t1-t0)/24));yy=np.arange(H)[:,None].astype(np.float32);u=np.clip((yy-t0)/(t1-t0),0,1)
            slope=1-np.sqrt(np.clip(1-(2*u-1)**2,0,1));lob=1-np.abs(np.sin(u*np.pi*n))**.6
            lim=W-2-slope*40-lob*2;xx=np.arange(W)[None];near=(yy>=t0-6)&(yy<=t1+6)
            al=np.clip(lim-xx,0,1);line=np.clip(1-np.abs(xx-lim+2.2)/2.2,0,1)*near*(f[...,3]>60)
            f[...,:3]=f[...,:3]*(1-line[...,None]*.8)+np.float32([38,48,84])*line[...,None]*.8
            f[...,3]*=np.where(near,al,1)
    m=np.array([f[...,3]>60 for f in fr]).any(0);ys=np.nonzero(m.any(1))[0];xs=np.nonzero(m.any(0))[0]
    x0,x1,y0,y1=xs[0],xs[-1],ys[0],ys[-1];edge=[int((f[:,-3:,3]>60).any(1).sum()) for f in fr] if r==2 else 0
    if nm in('grass_oak','grass_deer','wind_glider','wind_griffin','grass_hedgehog'):  # 빠른 다리에 비친 분홍만 약하게
        for f in fr:
            q=f[y0+int(.6*(y1-y0)):y1+1];g=q[...,1];w=np.clip((q[...,0]-g-22)/25,0,1)*np.clip((q[...,2]-g*.88)/(g*.08+1),0,1)
            q[...,1]=g*(1-w)+np.maximum(g,q[...,0]*.7)*w;q[...,2]=q[...,2]*(1-w)+q[...,0]*.52*w
    if nm=='wind_hawk':  # 다리에 비친 분홍 배경색을 주황으로 되돌린다
        for f in fr:
            q=f[y0+int(.72*(y1-y0)):y1+1];g=q[...,1];w=np.clip((q[...,0]-g-25)/25,0,1)*np.clip((q[...,2]-g*.55)/(g*.15+1),0,1)
            q[...,1]=g*(1-w)+np.maximum(g,q[...,0]*.6)*w;q[...,2]=q[...,2]*(1-w)+q[...,0]*.25*w
    if nm=='wind_griffin':  # 뒷발에 붙은 먼지
        for f in fr:
            h=y1-int(.11*(y1-y0));m2=(f[...,3]>150).astype(np.uint8);e=m2.copy();e[h:]=cv2.erode(m2,np.ones((5,9)))[h:]
            n,l,q,_=cv2.connectedComponentsWithStats(e);b=(l==1+np.argmax(q[1:,4])).astype(np.uint8);b=cv2.dilate(b,np.ones((7,11)))
            f[h:,:,3]=np.where(b[h:]>0,f[h:,:,3],0)
    body=np.nonzero(np.array([f[...,3]>128 for f in fr]).any(2))
    z=min((cell*106/112)/(x1-x0),(cell*100/112)/(y1-y0));out=np.zeros((cell,cell*8,4),np.uint8);cx=(x0+x1)/2
    for i,f in enumerate(fr):
        g=f.copy();g[...,:3]*=g[...,3:]/255
        q=cv2.warpAffine(g,np.float32([[z*4,0,cell*2-cx*z*4],[0,z*4,cell*4*106/112-y1*z*4]]),(cell*4,cell*4),flags=cv2.INTER_AREA);q=cv2.resize(q,(cell,cell),interpolation=cv2.INTER_AREA).clip(0,255)
        a=q[...,3:];rgb=np.where(a>1,q[...,:3]*255/np.maximum(a,1),0);out[:,i*cell:(i+1)*cell]=np.dstack([rgb,np.where(a<6,0,a)]).clip(0,255).round()
    print(nm,r,'배율',round(float(z),3),'잘린 높이px',edge);return Image.fromarray(out)
if __name__=='__main__':
    for nm in sys.argv[1:]:
        o=Image.new('RGB',(8*224,3*224),(74,122,97))
        for r in range(3):
            build(nm,r,*L[nm][r]).save(S+f'walkout/{M[nm][r]}.png');b=build(nm,r,*L[nm][r],cell=336);b.save(S+f'walkout/{M[nm][r]}_big.png')
            t=b.resize((8*224,224),3);o.paste(t,(0,r*224),t)
        o.save(S+f'out/w_{nm}.png')
