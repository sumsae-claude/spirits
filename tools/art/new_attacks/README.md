# 풀·바람 정령 공격 시안

시트의 공격 그림에서 자세와 이펙트를 오려 움직인 시안 도구다. 게임에는 아직 연결하지 않았다.

`WALK_TMP` 폴더에 `atk/`, `cut/`, `out/`을 두고 실행한다. `av.py`는 걷기 자세 그림 `cut/clean/`도 쓴다.

1. `atk.py`: 자세(`_body`)와 이펙트(`_fx`)를 오린다. 결과는 `art/spirit_sheets/attack/`에 있다. `cut.py`를 불러 쓴다.
2. `av.py 0`(새싹콩 계열), `av.py 1`(삐약호크 계열): 시안 영상 출력.
3. `av2.py`: 사용자 의견을 반영한 2차 시안. `av.py`를 불러 쓰고, 걷기 도구가 만든 `walkout/breezebird_big.png`도 필요하다.
4. `av3.py`: 질풍 가르기 3차 시안. `av2.py`를 불러 쓴다.

## 사용자가 정한 방향

- 새싹 발사: 새싹 대신 콩을 쏜다.
- 덩굴채찍: 뛰어들지 않고 제자리에서 덩굴을 뽑아 후려친다.
- 바람 날갯짓: 날갯짓에서 바람이 나온다. 1단계라 바람은 약하게.
- 질풍 가르기: 사용자가 보낸 원작 영상의 흐름을 참고해 `av3.py`로 다시 만들었다. 떠올라 날갯짓 → 숙이며 부리에 빛 → 충격파를 두르고 돌진해 꿰뚫음 → 화면 섬광 → 하늘에서 내려와 착지. 그림과 색(푸른 바람)은 우리 것만 쓴다. `av2.py`의 가안·나안은 쓰지 않는다.
- 폭풍 강습: 1차 시안의 느낌을 유지하고 회오리 이펙트를 강하게.

## 게임 적용 (export.py)

`WALK_TMP=<작업 폴더>/ python3 export.py <출력 폴더> [정령/기술 ...]` — 시안의 몸과 이펙트를 투명 시트로 나눠 뽑고 `casts.json`에 규격을 적는다.
결과를 `assets/spirit_previews/<정령>/`에 넣고 `data/spirit_previews.json`의 `casts`·`duel_idle`에 합친다. 시안 1초 = 게임 1초, 초당 20칸.
기술별 섬광·흔들림은 `casts.<기술>.presentation`에 적으면 전투창이 읽는다.

적용(2026-12-25): 새싹 발사, 덩굴채찍(덩굴콩), 세계수의 힘, 바람 날갯짓, 질풍 가르기(질풍매·폭풍수호매), 폭풍 강습.
아직 옛 공통 연출: 기본 공격 전부, 꽃잎폭풍, 바람칼날, 참나령의 덩굴채찍.

## 꽃사슴·꼬마날다람 계열 시안 (av4.py, 게임 미적용)

꽃잎 날리기, 덩굴 찌르기, 신록의 파동 / 회오리 슝슝, 칼바람 활공, 천공의 대폭풍. 크레딧 미사용. 사용자 확인 후 export.py로 적용한다.

## 불 12종 기술 23개 (시안, 게임 미적용)

`art/spirit_sheets/fire_motion`의 기술 시트는 효과가 몸 바로 앞에서 끝나고, `reach` 설정을 읽는 코드가 지금 게임에 없다. `fire_casts.py`가 원본 동작을 자르거나 옮기지 않고 그대로 두고, 상대 쪽 타격 효과만 `_vfx`로 따로 넣어 현재 규격(`casts`)으로 바꾼다. 효과를 몸에서 잘라 상대까지 날리던 방식은 부자연스러워 사용자가 뺐다.

```
python3 tools/art/new_attacks/fire_casts.py art/spirit_sheets/fire_motion <출력 폴더>
```

결과 `casts.json`을 `data/spirit_previews.json`에 병합하고 시트와 `duel_idle.webp`, 초상화·걷기(`walk_v2.webp`를 `walk.webp`로)·피격 그림을 `assets/spirit_previews/<id>/`에 넣으면 적용된다. 용암 꼬리치기만 원본에서 몸이 서 있어 전체 그림을 앞뒤로 조금 움직이고, 염천 섬광은 가는 빛 화살 칸을 뺐다. 기본 공격은 전용 동작이 없다.

원본에서 바꾼 기술 셋(사용자 요청):
- 태양 불꽃: 긴 빛 창을 빼고, 손에 햇빛을 모으는 다른 원본(`art/walk_sources/sunbean_flare.mp4`)에 이글거리는 태양(붉은 타격 효과를 금빛으로 물들여 만듦)이 떠올라 터지는 효과를 얹는다. `python3 tools/art/new_attacks/sun_flare.py art/walk_sources/sunbean_flare.mp4 art/spirit_sheets/fire_motion`이 `sunbean/solar_flare_v2.webp`를 만들고 `fire_casts.py`가 이것을 먼저 쓴다.
- 화산룡 용암 숨결: 용암뇽보다 커 보이도록 입에서 멀어질수록 1.5배까지 키운다.
- 업화대마법사 불꽃 고리: 고리 세 개가 좁은 간격으로 차례로 나오고 세 번째가 두 정령의 중간쯤에 선다.
