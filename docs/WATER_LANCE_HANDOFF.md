# 물의 창 전투 애니메이션 검수 인수인계

## 목표

파도정령의 물의 창에 분리 전 힉스필드 원본의 동작·물창·물보라를 사용한다. 지상 횃불깨비와 공중 반딧불요정을 바꿔도 원본 물창의 높이·각도·진행 타이밍을 유지한다. 물보라는 원본 위치와 프레임에서 재생하고, 상대의 HP와 피격·회피는 실제 전투 판정에 따른다.

현재 브랜치는 `gemini/spirit-v4`의 원격 커밋 `4ba4006`을 기준으로 만든 검수용 빌드다. 테스트 인자 `--water-lance-review`를 지정한 경우에 이 연출이 활성화된다. 스마트폰용 패키지에서의 성능은 미측정이다.

## 현재 작업 기준

[분리 전 힉스필드 물의 창 원본](../tests/water_lance_handoff/source/family/water-lance-revised-with-minnow.mp4)에서 시전·비행·물보라 프레임을 직접 추출했다. 영상의 송사리와 배경을 부분 마스킹하고, 파도정령과 물창을 같은 프레임에 둔 채 원본 24fps 순서로 재생한다. 발사 방향은 그림에 들어 있고 게임은 두 상대에게 같은 앵커를 사용한다. 명중 반응은 같은 원본 타격 프레임에 맞췄다. 이 방식에서는 공중에 떠 있는 정령의 몸과 물창 끝이 화면에서 떨어져 보일 수 있다.

[분리 전 원본을 사용한 지상·공중 실전 시안](../tests/water_lance_handoff/reference/06-original-path-ground-air.mp4)

## 지금까지 만든 것

- 물 정령 도감은 8계열 24종 시안이다. 게임에 등록된 18종과 물 거북·펭귄 시안 6종을 포함한다. [24종 이미지](../tests/water_lance_handoff/reference/water-roster.png)
- 물방울 계열의 방울 폭포, 물의 창, 파도정령의 해일, 해일령의 해일, 대해일 5개 명중 시안을 생성했다. 첫 실게임 검수에서는 송사리가 포함된 원본 장면을 게임 전투 팝업에 재생했다. [물방울 계열 5기술 실게임 영상](../tests/water_lance_handoff/reference/01-water-family-gameplay.mp4)
- 횃불깨비로 대상을 바꾸는 첫 실험에서는 두 캐릭터가 들어간 영상에서 송사리를 지운 후 남은 물창·물보라를 재배치했다. 손 근처의 시전광이 네모로 끊겨 보였고, 물보라에 상대 실루엣을 제거한 자국이 남을 수 있었다. [교체 첫 시안](../tests/water_lance_handoff/reference/02-torchimp-first-composite.mp4)
- 다음 실험에서는 자른 레이어의 가장자리와 명중 전환을 완화했다. [가장자리 보정 시안](../tests/water_lance_handoff/reference/03-torchimp-edge-fade.mp4)
- 분리형 비교 실험은 공격자용 시전과 독립 물보라를 새로 생성해 상대 높이에 따라 물창 방향을 바꿨다. 그때 만든 소스와 영상을 비교 자료로 보관한다. [분리형 영상](../tests/water_lance_handoff/reference/04-ground-air-current.mp4) · [분리형 크기 보정 영상](../tests/water_lance_handoff/reference/05-ground-air-restored-scale.mp4)

전체 기술은 공격기로 구성한다. 같은 계열의 기술을 이어받으면 상위 진화형의 이펙트가 더 크게 보여야 한다. 아그링의 알껍질 박치기를 수류악어의 수류 격참으로 구분하는 안, 올챙이의 숨은 기술을 물살 박치기로 바꾸고 청개구리검사에 혀 채찍을 주는 안, 현무의 격류와 거북·펭귄 추가 공격기는 차기 기획안으로 다뤘다. 이번 검수의 코드 적용 범위는 물의 창이다.

## 원본과 재현 경로

| 파일 | 용도 |
|---|---|
| [source/cast.png](../tests/water_lance_handoff/source/cast.png) 및 [source/cast.mp4](../tests/water_lance_handoff/source/cast.mp4) | 분리형 실험에 사용한 상대 없는 시전 입력과 결과 |
| [source/splash.png](../tests/water_lance_handoff/source/splash.png) 및 [source/splash.mp4](../tests/water_lance_handoff/source/splash.mp4) | 분리형 실험에 사용한 작은 물방울 입력과 독립 물보라 결과 |
| [source/family](../tests/water_lance_handoff/source/family/) | 최초 물방울 계열 5기술 결과와 현재 검수에 쓰는 송사리 포함 물의 창 수정 원본 |
| [Higgsfield 생성 프롬프트](../tests/water_lance_handoff/source/higgsfield-prompts.md) | 입력 이미지와 생성 설정, 모델에 전달한 지시 |
| [pack_modular.py](../tests/water_lance_handoff/pack_modular.py) 및 [config.json](../tests/water_lance_handoff/config.json) | 분리 전 원본 MP4에서 투명 시전·비행 프레임과 명중 물보라를 추출하는 과정 |
| [frames](../tests/water_lance_handoff/frames/) | Godot이 읽는 프레임 아틀라스와 앵커 정보 |
| [playback.gd](../tests/water_lance_handoff/playback.gd) | 고정된 원본 궤적과 타이밍을 실제 전투 팝업의 피격·회피·HP 처리에 연결 |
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

- 06 실전 영상과 분리 전 원본 MP4를 비교한다. 시전·발사·복귀의 그림체와 크기, 원본 물창 높이 및 피격 프레임을 기준으로 삼는다.
- 상대가 바뀔 때도 물창은 같은 궤적으로 날아가게 한다. 화면상 높이 차이가 있으면 원본 비행 방향을 기준으로 피격 반응과 물보라의 연결을 프레임 단위로 비교한다.
- 원본에 포함된 송사리를 빼는 마스크 주위에서 잔상, 직선 경계, 중복 물보라가 보이는지 확인한다. 명중과 빗나감의 HP 표시는 기존 판정과 일치해야 한다.
- 연출이 달라지는 경우 실제 앱 전투 팝업에서 세로 영상으로 비교한다. 배속·탭 스킵·대기 정지에 영향을 주는 변경은 실제 실행으로 검증한다. 대상 교체 검증 범위는 파도정령의 물의 창, 지상과 비행 상대 한 마리씩이다.
- 비용이 드는 재생성은 변경이 필요한 이유와 비용을 먼저 검토한다. 현재 제작 기준은 분리 전 원본 영상이다.

[클로드에 보낼 작업 지시문](WATER_LANCE_CLAUDE_PROMPT.md)
