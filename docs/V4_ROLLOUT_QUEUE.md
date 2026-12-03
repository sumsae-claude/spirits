# V4 전체 정령 확장 작업 큐

기준: gemini/spirit-v4 fa23784 (T1~T6 완료), main 0d09440.
이 문서는 대표 6종 이후의 별도 확장 계획이다. 기존 V4_TASK_QUEUE.md의 T1~T6을 반복하지 않는다. 사용자 응답에 따라 계획을 등록하지만 영상 품질·모바일 검증 및 실제 확장 착수 승인은 별도 게이트로 남긴다. main 병합은 명시 승인 전 금지한다. design/world-encounters 및 다른 브랜치 수정 금지.

## 선행 게이트
- [x] E0. 대표 6종 영상 사용자 검토, 모바일 실제 플레이 확인 및 확장 착수 승인. 스마트폰에서 테스트할 수 있도록 현재 브랜치 ZIP 또는 Godot 실행 절차를 제공한다. 모바일 FPS 미측정이면 미측정으로 기록하고 사용자 판단을 받는다. main 병합 여부는 별도 결정한다.
  - [x] 대표 영상과 사용자 의견 확인. 움직임은 괜찮다는 의견을 받았으며, 홍련여우 업화 미스의 폭발은 기존 V3에서 지정된 착탄 연출이다.
  - [x] 원격 소스 ZIP의 임포트·실행, 전투 회귀 및 비교 영상 재생 검증. [Android 실행 절차](HANDOFF.md#gemini-v4-확장--e0-모바일-검토-준비)
  - [x] 사용자가 모바일 실제 플레이에 문제가 없음을 확인했다. 모바일 실기 FPS는 미측정이다.
  - [x] 사용자가 E1 착수를 명시적으로 승인했다.

## 배치 큐
- [x] E1. 공통 프리셋 우선 10종: `ashfox`, `cindernewt`, `glowfairy`, `emberbear`, `firesnake`, `goldlion`, `abysswhale`, `tadpole`, `froggeneral`, `gatoregg`
- [x] E2. 공통 프리셋 우선 10종: `swampgator`, `minnow`, `pearlclam`, `frostwolf`, `flowerfairy`, `mudball`, `leafkid`, `thornknight`, `stonegate`, `whirlmouse`
- [x] E3. 공통 프리셋 우선 9종: `galemouse`, `thundereagle`, `fluffball`, `cloudfluff`, `skyfluff`, `batling`, `nightbat`, `shadowbat`, `kingdragonfly`
- [x] E4. 개별 보정 13종: `emberbean`, `blazebean`, `sunbean`, `wispimp`, `dewdrop`, `tidesprite`, `jellykid`, `pebble`, `budling`, `mudlump`, `toadstool`, `thundercloud`, `flamemoth`
- [x] E5. 개별 보정 13종: `skyfiremoth`, `icefairy`, `dragonfly`, `stormdragonfly`, `lavanewt`, `boulder`, `mossturtle`, `oaktortoise`, `rockling`, `rockshell`, `torchimp`, `soulking`, `matchkid`
- [x] E6. 개별 보정 12종: `infernomage`, `gardenqueen`, `ginsengsage`, `stormdjinn`, `windflower`, `frogknight`, `leafwarrior`, `mantisblade`, `mistwhale`, `streamserpent`, `cloudegg`, `typhoonmouse`
- [x] E7. 복합 조정 10종: `guardian_fire`, `guardian_water`, `guardian_grass`, `guardian_wind`, `companion_grass`, `companion_wind`, `heavenfox`, `volcadrake`, `oceanwhale`, `worldtortoise`
- [x] E8. 복합 조정 11종: `rockfort`, `lanternfairy`, `tsunamisprite`, `venomjelly`, `mudgiant`, `babygator`, `lightdragon`, `breezebird`, `whitecrane`, `cloudpegasus`, `galeblade`
- [ ] E9. 전체 94종 통합 회귀, 최종 영상·문서, 사용자 검토 및 병합 승인 대기.

## 배치 실행 규칙

[에이전트 공통 작업 규칙](../AGENTS.md)을 적용한다. 단순 별도 개선은 ChatGPT 담당 후보로 남기되, 현재 배치의 필수 구현·실행 검증과 실패 수정은 담당 에이전트가 완료한다.
1. E0 승인 전 E1 이후 구현 금지. 승인 근거를 기록한다. 최신 원격 브랜치, HANDOFF.md, V4_TASK_QUEUE.md, SPIRIT_MOTION_CLASSIFICATION.md 및 이 문서를 읽는다. 한 세션에 최초 미완료 배치 하나만 실행한다. 다른 에이전트와 동시 작업 금지.
2. 실제 원화·스킬·분류표에 맞춰 V4_RIGS와 기존 8개 프리셋을 사용한다. 등록 한 줄부터 시작하고 필요할 때만 보정한다. 공통 설정 변경은 기존 등록 전부 회귀한다. 새로운 엔진, 원화 변경, 밸런스 수정 금지. 무기·얼굴·갑옷·실루엣 보호, 방향·부유·접지, 기존 V3 효과와 미스 회피 유지. 복합 자세 전환이나 독립 관절 등 기존 UV 방식 한계는 기록하고 별도 승인 없이 대규모 구현하지 않는다.
3. 로스터 테스트의 기존 6종 고정 등록 개수 가정을 배치 확장에 대응하게 수정하되 기존 검증을 약화하지 않는다. 등록 ID와 분류표·데이터 간 일치, 중복·누락 및 미등록 fallback을 확인한다. 신규 각 종 기본 공격·대표 기술 좌우 명중/미스, 1/2/3배속, 히트스톱·스킵·퇴장, HP/MP·판정, 알파·보호 영역, 투사체 및 HUD 동기화 검증. Godot 4.3+ GL Compatibility와 헤드리스에서 실행하고 기존 6종 및 앞선 배치 회귀를 수행한다. 가능한 경우 두 검증 버전 유지. 실제 모바일 FPS와 가상 고정 FPS 구분.
4. 배치별 모든 신규 정령의 명중/회피를 식별할 수 있는 MP4를 docs/media에 저장한다(모바일 재생 가능 H.264). 실제 시각 검토를 수행하고 결함을 수정하거나 미완료로 남긴다. 검증을 생략하지 않는다.
5. 테스트 명령·결과·영상 링크·예외·변경 파일을 HANDOFF와 이 문서에 기록한다. 완료 조건 충족 시에만 체크 후 커밋·푸시. 다음 배치로 자동 진입하지 않는다. 사용자 또는 검수자가 영상 확인 후 다음 세션 진행. 강제 푸시·main 병합 금지.
6. E9는 94종 모두 등록·검증, 진화 계열과 수호·동반자 확인, 정령사 공격/회복 및 혼합 전투, 기존 필드 이동·원화·전투 데이터 보존, 모든 스킬의 가능한 자동 검증, 실제 모바일 검증 기록과 전체 변경 diff 검토를 포함한다. 고유 스킬 새 이펙트 제작은 별도 범위.

## 진행 기록
- 2026-12-02: ChatGPT가 T6 분류표의 88종을 중복 없이 8개 배치로 분할. 구현·테스트 및 병합은 아직 하지 않음.
- 2026-12-02: E0 검토 자료를 준비했다. 원격 `563edd2`의 ZIP에서 데스크톱 Godot 4.3·4.7.2 검증을 수행했다. 모바일 실기 결과와 E1 착수 승인을 기다린다. [테스트 및 실행 절차](HANDOFF.md#gemini-v4-확장--e0-모바일-검토-준비) · [6종 비교 MP4](media/spirit-v4-roster-comparison.mp4)

- 2026-12-02: 사용자 모바일 플레이 확인 및 E1 착수 승인으로 E0를 완료했다. 모바일 실기 FPS는 미측정이다.
- 2026-12-02: E1 10종을 공통 프리셋에 등록했다. 원화 방향을 적용하고, 얼굴·창 보호가 필요한 8종에 변형 영역을 지정했다. Godot 4.3·4.7.2 각각 헤드리스 516건, GL Compatibility 128건과 보호·알파 검사를 통과했다. 실제 1-3 전투 신규 40건의 판정과 HP·MP·상태가 기준 커밋과 일치했다. 모바일 실기 FPS는 미측정이다. 다음은 E2다. [재현 명령·변경 파일·검증 상세](HANDOFF.md#gemini-v4-확장--e1-공통-프리셋-10종) · [10종 명중·회피 비교 MP4](media/spirit-v4-e1-comparison.mp4)
- 2026-12-02: E2 10종을 기존 공통 프리셋 7개에 등록했다. 얼굴·갑옷·무기 보호가 필요한 8종의 변형 영역을 지정했다. Godot 4.3·4.7.2에서 각각 헤드리스 828건, GL Compatibility 208건, 보호 영역과 알파 검사를 통과했다. 실제 1-3 전투의 E2 신규 40건은 기준 커밋과 같은 판정과 HP·MP·상태 결과를 보였다. 모바일 실기 FPS는 미측정이다. 다음은 E3다. [변경 파일·테스트 재현](HANDOFF.md#gemini-v4-확장--e2-공통-프리셋-10종) · [10종 명중·회피 비교 MP4](media/spirit-v4-e2-comparison.mp4)
- 2026-12-02: E3 9종을 기존 공통 프리셋 3개에 등록했다. 얼굴·장식·날개 뿌리를 보호하면서, 56px 초상화에서 전체 이동을 제거한 상태로 부위 움직임을 검증했다. Godot 4.3·4.7.2에서 각각 헤드리스 1,128건과 GL Compatibility 280건을 통과했다. 실제 1-3 전투 신규 36건의 판정·HP·MP·상태가 기준과 일치했다. 모바일 실기 FPS는 미측정이다. 다음은 E4다. [변경 파일·테스트 재현](HANDOFF.md#gemini-v4-확장--e3-공통-프리셋-9종) · [9종 명중·회피 비교 MP4](media/spirit-v4-e3-comparison.mp4)
- 2026-12-02: 사용자 의견을 반영해 E3 뇌우독수리·그림자박쥐·아기박쥐의 대기와 공격 날갯짓을 보정했다. Godot 4.3·4.7.2에서 각각 헤드리스 1,128건, 세 정령 GL 24건, 모바일 크기 날개 움직임과 보호 영역을 검증했다. [재현·테스트 결과](HANDOFF.md#gemini-v4-확장--e3-날갯짓-보정) · [전후 비교 MP4](media/spirit-v4-wing-comparison.mp4)
- 2026-12-02: 공격하는 유닛의 대기 주기만 잠시 멈추고 전투 맵·정보창의 제자리 모션을 유지하도록 반영했다. 정령사 4명의 맵 걷기에 128px 프레임과 축소 필터를 적용했다. 다음 배치는 E4다. [동작 및 재현 절차](HANDOFF.md#공격-중-대기-모션과-전투-맵-화질)
- 2026-12-03. E4 13종에 기존 프리셋과 부위별 보정을 적용했다. Godot 4.3·4.7.2에서 각각 시전 1,500건, GL 시전 92건, 실제 전투 186건, 팝업 정지 및 0.5초 대치·스킵을 검증했다. 모바일 실기 FPS는 미측정이다. 사용자 영상 검토 뒤 다음 배치는 E5다. [검증 및 재현](HANDOFF.md#gemini-v4-확장--e4-개별-모션-13종) · [13종 명중·회피 비교 MP4](media/spirit-v4-e4-comparison.mp4)
- 2026-12-03. E5 13종에 부위별 보정을 적용했다. Godot 4.3·4.7.2에서 각각 전체 시전 1,908건, GL 시전 104건, 실제 전투 238건을 통과했다. 4.7.2 GL에서 양쪽 대기 정지와 0.5초 대치, 배속, 탭 스킵을 검증했다. 모바일 실기 FPS는 미측정이다. 사용자 영상 검토 뒤 다음 배치는 E6다. [검증 및 재현](HANDOFF.md#gemini-v4-확장--e5-개별-모션-13종) · [13종 명중·회피 비교 MP4](media/spirit-v4-e5-comparison.mp4)
- 2026-12-03. E6 12종에 부위별 보정을 적용했다. Godot 4.3·4.7.2에서 각각 전체 시전 2,316건, GL 시전 96건, 실제 전투 286건을 통과했다. 4.7.2 GL에서 양쪽 대기 정지와 0.5초 대치, 배속, 탭 스킵을 확인했다. 모바일 실기 FPS는 미측정이다. 사용자 영상 검토 뒤 다음 배치는 E7이다. [검증 및 재현](HANDOFF.md#gemini-v4-확장--e6-개별-모션-12종) · [12종 명중·회피 비교 MP4](media/spirit-v4-e6-comparison.mp4)
- 2026-12-03. E7 10종의 모션을 보정했다. 수호 정령 4종의 준비와 발사 궤도, 반동과 히트스톱을 구분했다. Godot 4.3·4.7.2에서 각각 시전 2,676건, GL 시전 80건, 실제 1-3 전투 326건과 1-6 수호·동반자 전투를 통과했다. 4.7.2 GL에서 0.5초 대치, 팝업 정지, 배속과 스킵을 확인했다. 모바일 실기 FPS는 미측정이다. 다음 배치는 영상 검토 후 E8이다. [검증·재현 및 개선 후보](HANDOFF.md#gemini-v4-확장--e7-개별-모션-10종) · [10종 명중·회피 비교 MP4](media/spirit-v4-e7-comparison.mp4)
- 2026-12-03. E8 11종에 부위별 보정을 적용했다. Godot 4.3·4.7.2에서 각각 전체 시전 3,048건, GL 시전 84건, 실제 전투 368건과 수호·동반자 흐름을 통과했다. 4.7.2 GL에서 0.5초 대치, 배속, 팝업 정지와 탭 스킵을 확인했다. 모바일 실기 FPS는 미측정이다. 다음은 사용자 영상 검토 후 E9다. [검증·재현 및 구현 한계](HANDOFF.md#gemini-v4-확장--e8-복합-체형-11종) · [11종 명중·회피 비교 MP4](media/spirit-v4-e8-comparison.mp4)
