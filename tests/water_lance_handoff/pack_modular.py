from pathlib import Path
from PIL import Image,ImageDraw
from scipy.ndimage import label,sobel
import argparse,json,subprocess,math
import numpy as np

root=Path(__file__).parent
source=root/'source'
dest=root/'frames'
W,H=500,282

def read(path):
    r=subprocess.run(['ffmpeg','-v','error','-threads','1','-i',str(path),
       '-vf',f'fps=24,scale={W}:{H}', '-filter_threads','1','-pix_fmt','rgb24','-threads:v','1',
       '-c:v','rawvideo','-f','rawvideo','pipe:1'],capture_output=True,check=True)
    return np.frombuffer(r.stdout,dtype=np.uint8).reshape(-1,H,W,3)

def smooth(a,b,v):
    w=np.clip((v-a)/(b-a),0,1)
    return w*w*(3-2*w)

def keyed(frame):
    a=frame.astype(np.float32)
    ends=np.concatenate((a[:18,:22].reshape(-1,3),a[:18,-22:].reshape(-1,3),
       a[-18:,:22].reshape(-1,3),a[-18:,-22:].reshape(-1,3)))
    bg=np.median(ends,axis=0)
    dist=np.linalg.norm(a-bg,axis=2)
    alpha=smooth(30,79,dist)
    rgb=np.clip((a-bg*(1-alpha[:,:,None]))/np.maximum(alpha[:,:,None],0.055),0,255)
    rgb[alpha<0.008]=0
    return Image.fromarray(np.dstack((rgb,alpha*255)).astype(np.uint8),'RGBA')

def draw_contacts():
    for name in ('cast','splash'):
        path=source/f'{name}.mp4'
        if not path.exists():continue
        frames=read(path)
        out=Image.new('RGB',(4*250,4*164),'#1e2535')
        for i,k in enumerate(np.linspace(0,len(frames)-2,16).astype(int)):
            im=Image.fromarray(frames[k]); im.thumbnail((250,141))
            offset=(i%4*250,i//4*164)
            out.paste(im,offset)
            ImageDraw.Draw(out).text((offset[0]+5,offset[1]+143),f'#{k}  {k/24:.2f}s',fill='white')
        out.save(root/f'{name}-contact.jpg',quality=95)

def sheet(frames,filename):
    w,h=frames[0].size
    n=len(frames)
    out=Image.new('RGBA',(w*6,h*((n+5)//6)))
    for i,f in enumerate(frames):
        out.paste(f,(i%6*w,i//6*h))
    out.save(dest/(filename+'.png'),compress_level=2)

def soften(img,mask):
    a=np.asarray(img.getchannel('A'),dtype=float)
    img.putalpha(Image.fromarray(np.uint8(np.clip(mask*a,0,255))))
    return img

def solid_water_body(image):
    pixels=np.asarray(image,dtype=np.int16)
    mask=(pixels[:,:,3]>120)&(pixels[:,:,2]-pixels[:,:,0]>32)&(pixels[:,:,1]>105)&(pixels[:,:,2]>133)
    ys,xs=np.nonzero(mask)
    if not len(ys):
        raise ValueError('No painted water spirit in the size reference')
    return int(xs.min()),int(ys.min()),int(xs.max()+1),int(ys.max()+1)

def aligned_impact(impact,first,last,origin):
    width,height=376,248
    rect=(round(origin[0]-width/2),round(origin[1]-height/2),
          round(origin[0]+width/2),round(origin[1]+height/2))
    left,top,_,_=rect
    yy,xx=np.ogrid[:height,:width]
    edge=smooth(0,13,xx)*(1-smooth(width-15,width-1,xx))*smooth(0,14,yy)*(1-smooth(height-15,height-1,yy))
    chosen=np.interp(np.linspace(0,1,28),[0,.25,.44,1],[first,14,43,last]).astype(int)
    frames=[soften(keyed(impact[i]).crop(rect),edge) for i in chosen]
    return frames, [origin[0]-left,origin[1]-top]

def pack(c):
    dest.mkdir(exist_ok=True,parents=True)
    cast=read(source/'cast.mp4')
    impact=read(source/'splash.mp4')
    region=tuple(c['cast_region'])
    x0,y0,x1,y1=region
    cx=np.arange(x0,x1)[None,:]
    cy=np.arange(y0,y1)[:,None]
    edge=smooth(x0,x0+12,cx)*(1-smooth(x1-12,x1-1,cx))*smooth(y0,y0+13,cy)*(1-smooth(y1-14,y1-1,cy))
    chosen=np.interp(np.linspace(0,2.45,96),[0.0,.36,.70,.77,1.03,1.40,1.84,2.22,2.45],[0,26,51,55,65,76,88,95,95]).astype(int)
    frames=[]
    for src in chosen:
        im=keyed(cast[src]).crop(region)
        strength=smooth(c['split_start']-1,c['split_start']+3,src)
        wipe=1-smooth(c['hand_cut']-7,c['hand_cut']+11,cx)
        original=cast[src,y0:y1,x0:x1].astype(float)
        purple_floor=(1-smooth(6,27,original[:,:,1]-original[:,:,0]))*smooth(183,207,cy)
        frames.append(soften(im,edge*(1-strength*(1-wipe))*(1-purple_floor)))
    sheet(frames,'cast')
    alpha=frames[0].getchannel('A')
    rect=alpha.point(lambda v:255 if v>34 else 0).getbbox()
    assert rect
    rest=frames[0].crop(rect)
    rest.save(dest/'rest.png')
    # The paired approval shot and the solo shot use the same normalized raster.
    # Only the left caster is measured because the paired reference includes a fish.
    original=read(source/'family/water-lance-revised-with-minnow.mp4')[0]
    original_body=solid_water_body(keyed(original).crop((30,54,220,235)))
    body=solid_water_body(rest)
    reference_height=original_body[3]-original_body[1]
    body_height=body[3]-body[1]
    foot=[x0+rect[0]+(body[0]+body[2])*0.5,y0+rect[1]+body[3]]
    fly=[]
    wf,hf=152,64
    anchor=(140,32)
    iy,ix=np.ogrid[:hf,:wf]
    falloff=smooth(0,27,ix)*(1-smooth(wf-6,wf-1,ix))*smooth(0,7,iy)*(1-smooth(hf-8,hf-1,iy))
    for i,tip_x,tip_y in c['flight']:
        src=keyed(cast[i])
        theta=math.atan2(tip_y-c['launch_xy'][1],tip_x-c['launch_xy'][0])
        cc,ss=math.cos(theta),math.sin(theta)
        affine_x0=tip_x-cc*anchor[0]+ss*anchor[1]
        affine_y0=tip_y-ss*anchor[0]-cc*anchor[1]
        f=src.transform((wf,hf),Image.Transform.AFFINE,(cc,-ss,affine_x0,ss,cc,affine_y0),Image.Resampling.BICUBIC)
        fx=cc*ix-ss*iy+affine_x0
        fly.append(soften(f,falloff*smooth(c['hand_cut']+3,c['hand_cut']+25,fx)))
    assert len(fly)>=3
    sheet(fly,'flight')
    pops,origin=aligned_impact(impact,*c['impact_span'],c['impact_origin'])
    sheet(pops,'impact')
    info=dict(cast_size=frames[0].size,cast_count=len(frames),cast_origin=[x0,y0],
       rest_origin=[x0+rect[0],y0+rect[1]], flight_size=fly[0].size,flight_count=len(fly),
       flight_anchor=anchor,impact_size=pops[0].size,impact_count=len(pops),
       impact_anchor=origin,impact_scale=c.get('impact_scale',0.66),
       launch=c['launch_xy'],release=c['release'],cast_foot=foot,
       cast_body_height=body_height,reference_body_height=reference_height,
       reference_view_scale=c["reference_view_scale"])
    (dest/'meta.json').write_text(json.dumps(info))
    print(info)

if __name__=='__main__':
    p=argparse.ArgumentParser()
    p.add_argument('--contacts',action='store_true')
    p.add_argument('--config',type=Path,default=root/'config.json')
    args=p.parse_args()
    if args.contacts:draw_contacts()
    else:pack(json.loads(args.config.read_text()))
