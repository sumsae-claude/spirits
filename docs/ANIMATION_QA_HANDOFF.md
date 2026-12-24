# 애니메이션 실사 인계

기준 c25130f, 통합 review/animation-quality-pass. [문제 대장](ANIMATION_QA_REPORT.md)과 [영상 색인](qa/index.md)을 먼저 읽는다. 기존 검수 근거는 3706187에 고정했다. 현재 원격 HEAD와 비교 후 역할별 브랜치에서 작업한다.

1. Antigravity는 QA-02, 03, 05~08의 전체 원본 영상 위치와 프레임을 확인한다. 현재 저장소의 전용 시트, 연결된 Drive 파일명 검색, Higgsfield 프로젝트 및 좋아요 목록에서는 해당 원본을 확인하지 못했다. 새로 그리지 않고, 복구 불가능하면 승인 대기한다.
2. Claude는 확인된 원본으로 분리 가능한 레이어와 재생 연결만 담당한다. QA-01에 쓰인 피벗과 기존 회피 규칙, 상대 위치를 유지한다. 판정 수치 변경 금지.
3. Gemini는 [전후](qa/03-compare.mp4)와 P1 근거 시각, 걷기 전환을 독립 확인한다. 미접속 상태를 승인으로 처리하지 않는다. Codex가 새 버전의 프레임 검사와 실제 전투를 재실행한다. 수정 전 기준은 덮어쓰지 않는다.
4. 갤럭시 실기 성능, 다양한 화면 비율, 모든 행동의 최종 미술 승인이 남았다. P1 6건은 수정 완료, 2026-12-24 사용자 승인으로 main 병합. 유료 생성은 사용자 승인 후에만 한다.

## 재현

Godot 4.7.2에서 프로젝트 루트를 사용했다. 테스트는 별도 사용자 저장 경로에서 실행한다. 캡처는 실제 디스플레이 또는 가상 X11과 OpenGL이 필요하다.

```sh
godot --headless --import
python tools/animation_inventory.py
python tools/animation_audit.py --baseline docs/animation_audit.json > /tmp/summary.json
godot --headless --fixed-fps 8 res://tests/animation_qa.tscn -- --matrix
godot --headless --fixed-fps 15 res://tests/animation_qa.tscn -- --field
godot --headless --fixed-fps 20 res://tests/water_spirit_animation/review.tscn -- --check-miss --check-popups
godot --audio-driver Dummy --fixed-fps 15 res://tests/duel_idle_trace.tscn
godot --audio-driver Dummy --fixed-fps 20 --write-movie /tmp/walk.avi res://tests/animation_qa.tscn -- --walk
godot --audio-driver Dummy --fixed-fps 12 --write-movie /tmp/grid.avi res://tests/animation_qa.tscn -- --grid
godot --audio-driver Dummy --fixed-fps 20 --write-movie /tmp/focus.avi res://tests/animation_qa.tscn -- --focus
godot --audio-driver Dummy --fixed-fps 24 --write-movie /tmp/play.avi res://tests/animation_qa.tscn -- --play
```

QA-01의 수정 전 재현은 6e48e51, 수정 후는 8c1a004 이후에서 --focus를 사용한다. 오류 로그와 종료 표식을 모두 확인한다. --matrix는 미스의 위치 일치를 강제하지 않는다. --grid는 동시 재생용이며 화면에서 확인하기 어려운 구간은 개별 재검수한다.
