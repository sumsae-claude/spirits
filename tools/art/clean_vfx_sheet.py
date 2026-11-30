"""AI 생성 VFX 시트 정리: 거의 투명한 배경 잡티(알파 1~MIN_A)를 지우고, 투명 픽셀 색을 검정으로 비워
필터링할 때 붉은 테두리가 번지지 않게 한다.  사용: python3 tools/art/clean_vfx_sheet.py 원본.png 결과.png"""
import sys
import numpy as np
from PIL import Image

MIN_A = 24

src, dst = sys.argv[1], sys.argv[2]
a = np.array(Image.open(src).convert("RGBA")).astype(np.int32)
alpha = a[..., 3]
alpha = np.where(alpha < MIN_A, 0, alpha)
# 남은 알파도 문턱만큼 낮춰 가장자리가 부드럽게 이어지게
alpha = np.clip((alpha - MIN_A) * 255 // (255 - MIN_A), 0, 255)
a[..., 3] = alpha
a[..., :3] = np.where((alpha == 0)[..., None], 0, a[..., :3])
Image.fromarray(a.astype(np.uint8)).save(dst, optimize=True)
print("saved", dst, "transparent", round(float((alpha == 0).mean()), 3))
