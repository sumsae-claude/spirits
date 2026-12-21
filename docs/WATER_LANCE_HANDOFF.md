# 물의 창 전투 애니메이션 검수 인수인계

## 목표

파도정령의 물의 창을 같은 기술로 비교한다. 지상에 선 횃불깨비와 공중에 뜬 반딧불요정 모두에게 손끝에서 나온 창이 실제 화면 위치까지 날아가고, 명중하면 닿는 위치에서 물보라와 피격 반응이 이어져야 한다. 빗나가면 회피한 자리로 창이 지나간다.

현재 브랜치는 `gemini/spirit-v4`의 원격 커밋 `4ba4006`을 기준으로 만든 검수용 빌드다. 테스트 인자 `--water-lance-review`를 지정한 경우에 이 연출이 활성화된다. 스마트폰용 패키지에서의 성능은 미측정이다.

## 원본 크기 기준

분리형 04 시안에서 파도정령이 작아져서, 송사리가 함께 나온 [기존 힉스필드 물의 창 원본](../tests/water_lance_handoff/source/family/water-lance-revised-with-minnow.mp4)의 첫 자세를 기준으로 크기를 복원했다. 같은 해상도로 맞춰 잰 파도정령의 본체 높이는 기존 원본에서 130픽셀, 분리형 시전 원본에서 72픽셀이다. 본체 높이 비율에 기존 전투 화면의 표시 크기 보정값 0.95를 곱한다. 이 비율을 대기와 시전에 똑같이 적용하고, 발 위치를 그 자리에 두면서 손끝도 같은 변환으로 계산한다. 이후 수정에서도 이 발 위치와 몸체 크기를 기준으로 삼고, 투사체와 물보라의 크기는 원본과 나란히 비교한다.

[크기 복원 실전 영상](../tests/water_lance_handoff/reference/05-ground-air-restored-scale.mp4) · [이전 크기와 비교 이미지](../tests/water_lance_handoff/reference/scale-comparison.png)

## 지금까지 만든 것

- 물 정령 도감은 8계열 24종 시안이다. 게임에 등록된 18종과 물 거북·펭귄 시안 6종을 포함한다. [24종 이미지](../tests/water_lance_handoff/reference/water-roster.png)
- 물방울 계열의 방울 폭포, 물의 창, 파도정령의 해일, 해일령의 해일, 대해일 5개 명중 시안을 생성했다. 첫 실게임 검수에서는 송사리가 포함된 원본 장면을 게임 전투 팝업에 재생했다. [물방울 계열 5기술 실게임 영상](../tests/water_lance_handoff/reference/01-water-family-gameplay.mp4)
- 횃불깨비로 대상을 바꾸는 첫 실험에서는 두 캐릭터가 들어간 영상에서 송사리를 지운 후 남은 물창·물보라를 재배치했다. 손 근처의 시전광이 네모로 끊겨 보였고, 물보라에 상대 실루엣을 제거한 자국이 남을 수 있었다. [교체 첫 시안](../tests/water_lance_handoff/reference/02-torchimp-first-composite.mp4)
- 다음 실험에서는 자른 레이어의 가장자리와 명중 전환을 완화했다. [가장자리 보정 시안](../tests/water_lance_handoff/reference/03-torchimp-edge-fade.mp4)
- 최신 시안은 공격자만 있는 시전 영상과 정령이 들어 있지 않은 물보라 영상을 새로 생성했다. 게임은 상대 텍스처의 보이는 영역으로 조준점을 계산한다. 동일한 물창이 횃불깨비의 몸 높이와 반딧불요정의 비행 높이로 각각 날아간다. [크기 복원 전 분리형 영상](../tests/water_lance_handoff/reference/04-ground-air-current.mp4)

전체 기술은 공격기로 구성한다. 같은 계열의 기술을 이어받으면 상위 진화형의 이펙트가 더 크게 보여야 한다. 아그링의 알껍질 박치기를 수류악어의 수류 격참으로 구분하는 안, 올챙이의 숨은 기술을 물살 박치기로 바꾸고 청개구리검사에 혀 채찍을 주는 안, 현무의 격류와 거북·펭귄 추가 공격기는 차기 기획안으로 다뤘다. 이번 검수의 코드 적용 범위는 물의 창이다.

## 원본과 재현 경로

| 파일 | 용도 |
|---|---|
| [source/cast.png](../tests/water_lance_handoff/source/cast.png) 및 [source/cast.mp4](../tests/water_lance_handoff/source/cast.mp4) | 상대가 없는 파도정령 시전 입력과 Higgsfield 결과 |
| [source/splash.png](../tests/water_lance_handoff/source/splash.png) 및 [source/splash.mp4](../tests/water_lance_handoff/source/splash.mp4) | 작은 물방울 입력과 캐릭터가 들어 있지 않은 Higgsfield 물보라 결과 |
| [source/family](../tests/water_lance_handoff/source/family/) | 최초 물방울 계열 5기술 결과와 송사리가 포함된 물의 창 수정 원본 |
| [Higgsfield 생성 프롬프트](../tests/water_lance_handoff/source/higgsfield-prompts.md) | 입력 이미지와 생성 설정, 모델에 전달한 지시 |
| [pack_modular.py](../tests/water_lance_handoff/pack_modular.py) 및 [config.json](../tests/water_lance_handoff/config.json) | 원본 MP4에서 시전·비행·충돌 프레임 추출, 키 배경 처리, 투사체 수평 정렬, 손끝 좌표 설정 |
| [frames](../tests/water_lance_handoff/frames/) | Godot이 읽는 프레임 아틀라스와 앵커 정보 |
| [playback.gd](../tests/water_lance_handoff/playback.gd) | 손끝에서 상대 앵커까지 비행, 명중 위치에 물보라 표시, 원래 전투 팝업의 피격·회피·HP 흐름과 연결 |
| [review.tscn](../tests/water_lance_handoff/review.tscn) | 1-3 실제 전투 화면에서 정해진 시드로 대상별 명중·회피를 재현 |

아틀라스를 다시 만들려면 Python의 Pillow, NumPy, SciPy와 FFmpeg가 필요하다. Godot 재생 검수는 커밋된 아틀라스를 바로 사용한다.

```sh
python tests/water_lance_handoff/pack_modular.py
```

## 실행 방법

Godot 4.7.2 GL Compatibility로 검수했다. 아래 명령은 별도 테스트 사용자 데이터를 사용해 기존 저장 파일과 분리한다. `godot4`만 설치되어 있으면 명령의 실행 파일 이름을 바꾼다.

```sh
mkdir -p .godot/water-lance-review-data
export XDG_DATA_HOME="$PWD/.godot/water-lance-review-data"
godot --headless --path . --import
godot --headless --fixed-fps 60 --quit-after 2000 --path . \
  res://tests/water_lance_handoff/review.tscn -- --water-lance-review
```

그래픽 세션에서 아래 명령으로 앱 캡처를 생성한다. Linux에서 화면 서버가 없는 경우에는 기존의 Xorg 더미 디스플레이나 Xvfb를 같은 실행 환경에서 사용할 수 있다.

```sh
godot --path . --rendering-method gl_compatibility --fixed-fps 24 \
  --write-movie "$PWD/.godot/water-lance-review.avi" \
  res://tests/water_lance_handoff/review.tscn -- --water-lance-review
ffmpeg -i .godot/water-lance-review.avi -vf scale=540:960 \
  -c:v libx264 -pix_fmt yuv420p -c:a aac -movflags +faststart \
  .godot/water-lance-review.mp4
```

검수는 횃불깨비 및 반딧불요정에 각각 명중 1회와 빗나감 1회를 재현한다. 기대 로그는 `WATER_LANCE_REVIEW_PASS 4`다. 명중에서는 HP 99 → 89, 빗나감에서는 HP 99 유지, 네 케이스 모두 시전자 MP 84 → 78을 확인했다. 횃불깨비의 실제 `hit.webp`가 설정되고 반딧불요정은 게임의 기본 피격 반응을 사용한다. 기술·전투 수치 변경 없이 기존 전투 처리를 호출한다.

## 클로드가 검수할 부분

- 시전 영상의 가장 밝은 물방울이 손끝에서 떼어지는 프레임, 실제 투사체가 처음 보이는 프레임, 투사체 꼬리가 손에서 떨어지는 프레임을 나란히 확인한다. 손 좌표는 수동으로 재는 값이고, 포즈가 달라지면 처음 몇 프레임에 공간이 생길 수 있다.
- 창끝과 물보라의 첫 중심을 같은 접촉점에 붙여 본다. 지금은 상대 텍스처의 알파 바운딩 박스를 기준으로 정한 비율을 사용하므로, 뿔·날개·꼬리가 긴 상대에게는 실제 몸보다 바깥쪽을 가리킬 수 있다.
- 물보라의 색과 투명도를 시전·비행 그림에 맞춰 비교한다. 원본 두 클립을 다른 프롬프트로 따로 생성했으므로 채도와 선명도 차이가 남을 수 있다. 현재 명중·회피 루프에서는 주변 불꽃과 물방울이 겹쳐도 피격 이미지가 읽히는지 확인한다.
- 연출이 좋아지는 변경은 직접 영상으로 비교하고, 근접 전투 판정·배속·탭 스킵·대기 정지가 영향을 받는다면 실행으로 검증한다. 이번 아틀라스 시안은 지상 1종과 비행 1종의 고정 시드 검증을 완료했다.
- 비용이 드는 재생성이 필요한 경우 기존 소스 보정과 비교한 이유와 비용을 먼저 설명한다. 기본 비교 목표는 물의 창 1개다.

[클로드에 보낼 작업 지시문](WATER_LANCE_CLAUDE_PROMPT.md)
