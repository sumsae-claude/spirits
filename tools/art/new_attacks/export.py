"""공격 시안을 게임용 시트(몸 / 이펙트)로 뽑는다. 결과: $OUT/<정령>/<기술>.webp, <기술>_vfx.webp, duel_idle.webp, casts.json"""
import os,sys,json
os.environ['SHEET']='1'
import numpy as np,cv2
from PIL import Image
from multiprocessing import Pool
import av,av2,av3,av5
K=.57;STEP=1.5;AXG,AYG=166,121;Y0=G0=av.G-(176/K)   # 전투창 660×208, 서 있는 발 높이 176
MF=np.float32([[K,0,0],[0,K,-Y0*K]])
JOBS={'pebble/sprout_spin':('a2',0,31,84),'boulder/rock_slam':('a2',1,39,80),'earthgiant/earth_rumble':('a1',2,36,78),'breezebird/feather_whirl':('a2',2,40,74),
'thundereagle/thunder_dive':('a2',5,36,84),'stormhawk/gale_rend':('a3',4,61,116),'thundereagle/gale_rend':('a3',5,61,116),
'leafkid/leaf_cut':('a5',0,38,100),'leafwarrior/leaf_cut':('a5',(0,1),38,100),'leafwarrior/leaf_shield':('a5',1,46,82),'thornknight/leaf_shield':('a5',(1,2),46,82),
'whirlmouse/gust':('a5',3,42,82),'galemouse/gale_glide':('a5',4,44,92),'typhoonmouse/gale_glide':('a5',(4,5),44,92)}
IDLE5={'leafkid':0,'leafwarrior':1,'thornknight':2,'whirlmouse':3,'galemouse':4,'typhoonmouse':5}
IDLE={'pebble':0,'boulder':1,'earthgiant':2,'breezebird':3,'stormhawk':4,'thundereagle':5}
PRES={'gale_glide':{'field_flash':.3,'shake':9.0,'shake_time':.32},'leaf_shield':{'field_flash':.15,'shake':8.0,'shake_time':.3},'gale_rend':{'field_flash':1.0,'shake':12.0,'shake_time':.4},'thunder_dive':{'field_flash':.35,'shake':11.0,'shake_time':.45},'earth_rumble':{'field_flash':.25,'shake':9.0,'shake_time':.35}}
def one(a):
    kind,m,f=a;out=[]
    for v in(0.,1.):
        b=np.full((av.H,av.W,3),v,np.float32);av.LY.update(on=True,body=b.copy())
        for q in(av,av2,av3,av5):q.bg=b
        if kind=='a5':
            w=m if isinstance(m,tuple) else (m,m);av5.WHO.clear();av5.WHO[w[0]]=w[1];c=av5.frame(w[0],f)
        elif kind=='a3':av3.use(m);c=av3.fr3(f)
        else:c=(av if kind=='a1' else av2).frame(m,f)
        out.append([np.clip(c,0,1),np.clip(av.LY['body'],0,1)])
    r=[]
    for i in(0,1):  # 몸은 1, 이펙트는 0: 검은 바탕과 흰 바탕의 차이로 투명도를 구한다
        B,Wt=out[0][i],out[1][i];al=np.clip((1-(Wt-B)).max(2),0,1);r.append(np.dstack([B,al]).astype(np.float32))
    return [cv2.warpAffine(cv2.GaussianBlur(x,(0,0),.55),MF,(660,208),flags=cv2.INTER_LINEAR) for x in r]
def u8(q):
    a=q[...,3:];rgb=np.where(a>.004,q[...,:3]/np.maximum(a,.004),0);return (np.dstack([rgb,np.where(a<.012,0,a)]).clip(0,1)*255).round().astype(np.uint8)
def sheet(F,p):
    m=np.max([f[...,3] for f in F],0)>.02;ys,xs=np.nonzero(m.any(1))[0],np.nonzero(m.any(0))[0];x0,x1,y0,y1=max(xs[0]-1,0),min(xs[-1]+2,660),max(ys[0]-1,0),min(ys[-1]+2,208);w,h=int(x1-x0),int(y1-y0)
    o=np.zeros((-(-len(F)//5)*h,5*w,4),np.uint8)
    for i,f in enumerate(F):o[i//5*h:i//5*h+h,i%5*w:i%5*w+w]=u8(f[y0:y1,x0:x1])
    Image.fromarray(o).save(p,quality=90,method=5);return dict(frame_width=w,frame_height=h,frames=len(F),offset_x=int(x0)-AXG,offset_y=int(y0)-AYG),o.shape
if __name__=='__main__':
    OUT=sys.argv[1];sel=sys.argv[2:] or list(JOBS);cfg={}
    with Pool(4) as pool:
        for j in sel:
            sp,sk=j.split('/');kind,m,hit,end=JOBS[j];fs=[4+STEP*i for i in range(int((end-4)/STEP)+1)];os.makedirs(f'{OUT}/{sp}',exist_ok=True)
            R=pool.map(one,[(kind,m,f) for f in fs],chunksize=3);fx=[r[0] for r in R];body=[r[1] for r in R]
            on=[i for i,q in enumerate(fx) if q[...,3].max()>.03];s0,s1=on[0],on[-1];n=len(fs);hi=round((hit-4)/STEP)
            d,sh=sheet(body,f'{OUT}/{sp}/{sk}.webp');e,sh2=sheet(fx[s0:s1+1],f'{OUT}/{sp}/{sk}_vfx.webp')
            e.update(start_frame=s0,impact_frame=hi-s0);d.update(seconds=round(n*STEP/30,2),release=round(16/STEP/n,3),impact=round(hi/n+.001,4),sync_hit=True,effect=e)
            if sk in PRES:d['presentation']=PRES[sk]
            cfg.setdefault(sp,{'casts':{}})['casts'][sk]=d;print(j,n,sh,sh2,d['seconds'])
    for sp in {j.split('/')[0] for j in sel}:
        p=av5.P[IDLE5[sp]] if sp in IDLE5 else av.P[IDLE[sp]];im=p['idle'];z=p['z']
        if sp=='breezebird':im=av2.wing[0];z*=.80
        q=np.zeros((av.H,av.W,4),np.float32);x,ax,ay=av.PX,im.shape[1]/2,im.shape[0]
        if sp=='breezebird':ax,ay=168,318
        M=np.float32([[z*K,0,(av.PX-ax*z)*K],[0,z*K,(av.G-ay*z-Y0)*K]]);im2=cv2.GaussianBlur(im,(0,0),.55/z/1.0);r=cv2.warpAffine(im2,M,(660,208),flags=cv2.INTER_LINEAR)
        ys,xs=np.nonzero(r[...,3]>.02);x0,y0,x1,y1=xs.min(),ys.min(),xs.max()+1,ys.max()+1;Image.fromarray(u8(r[y0:y1,x0:x1])).save(f'{OUT}/{sp}/duel_idle.webp',quality=95,method=5);cfg[sp]['duel_idle']=dict(offset_x=int(x0)-AXG,offset_y=int(y0)-AYG);print(sp,'idle',x1-x0,y1-y0)
    old=json.load(open(f'{OUT}/casts.json')) if os.path.exists(f'{OUT}/casts.json') else {}
    for k,v in cfg.items():old.setdefault(k,{'casts':{}});old[k]['casts'].update(v['casts']);old[k]['duel_idle']=v['duel_idle']
    json.dump(old,open(f'{OUT}/casts.json','w'),indent=1)
