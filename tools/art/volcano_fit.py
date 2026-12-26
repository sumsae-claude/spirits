"""화산룡 화산 포효: 용과 화산을 칸마다 나누고 화산만 줄여 다시 합친다. 용을 1.7배로 키워도 버섯구름이 전투창 위에서 잘리지 않는다.
실행: python3 tools/art/volcano_fit.py <고치기 전 시트> <출력 webp>
고치기 전 시트: git show 04f7d7a:assets/spirit_previews/volcadrake/volcano_roar.webp"""
import sys
import numpy as np
from PIL import Image
from scipy import ndimage as nd
W,H,OX,OY,N,FOOT,K,PX=208,164,-57,-107,38,49,.62,52
m=Image.open(sys.argv[1]).convert('RGBA');o=Image.new('RGBA',m.size)
yy,xx=np.mgrid[:H,:W]
for n in range(N):
    at=(n%5*W,n//5*H);a=np.asarray(m.crop((*at,at[0]+W,at[1]+H))).copy()
    lab,c=nd.label(a[...,3]>70);body=np.zeros((H,W),bool)
    for l in range(1,c+1):
        q=lab==l
        if xx[q].min()<-OX+20:body|=q                      # 용과 이어진 덩어리
    if xx[body].max()>-OX+75:body&=np.where(yy<122,xx<127,xx<116) if n<13 else np.where(yy<76,False,np.where(yy<96,xx<116,np.where(yy<122,xx<122,xx<116)))   # 화산과 붙은 칸은 얼굴과 앞발 윤곽을 따라 나눈다
    d=nd.distance_transform_edt(~body);body=(d<3)&((d==0)|(nd.distance_transform_edt((lab==0)|body)>d))
    b,f=a.copy(),a.copy();b[~body]=0;f[body]=0
    F=Image.fromarray(f).convert('RGBa').transform((W,H),Image.AFFINE,(1/K,0,(PX-OX)*(1-1/K),0,1/K,(FOOT-OY)*(1-1/K)),Image.BICUBIC).convert('RGBA')
    o.paste(Image.alpha_composite(F,Image.fromarray(b)),at)
o.save(sys.argv[2],'WEBP',quality=92,method=6)
