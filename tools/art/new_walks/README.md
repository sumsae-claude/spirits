# 새 풀·바람 정령 걷기 추출

`WALK_TMP` 폴더에 `walkin/`(art/walk_sources의 grass_*·wind_* 영상), `walkout/`, `out/`, `mapping.json`(art/spirit_sheets)을 두고 실행한다.

1. `walk3.py <계열>`: 배경 제거와 3종 경계 찾기. 고슴도치는 러닝머신이 함께 그려져 `hog.py`를 쓴다.
2. `pick.py <계열>`: 반복 구간 후보. 고른 값은 `mkwalk.py`의 `L`에 있다.
3. `mkwalk.py <계열>`: 896×112(8칸) 시트 출력.
