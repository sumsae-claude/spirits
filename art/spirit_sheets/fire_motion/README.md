# Claude 인수인계 — 불 정령 12종 기존 모션

이전 불 정령 검토본에서 복구한 자료다. 게임에는 아직 연결하지 않았다. 원본 패치와 이미지 64개의 Git 객체 ID를 대조했다. 여우·깨비 6종은 기존 적용분을 유지한다.

| 정령 | 폴더 및 게임 ID | 기술명과 파일명 (확장자 .webp) |
|---|---|---|
| 불씨콩 | `emberbean` | 콩알 폭죽 (`bean_firework`) |
| 화염콩 | `blazebean` | 화염폭발 (`flame_burst`), 업화 (`inferno`) |
| 태양콩 | `sunbean` | 업화 (`inferno`), 태양 불꽃 (`solar_flare`) |
| 숯도롱이 | `cindernewt` | 불씨뱉기 (`ember_spit`), 용암 꼬리치기 (`magma_tail`) |
| 용암뇽 | `lavanewt` | 불씨뱉기 (`ember_spit`), 용암 숨결 (`lava_breath`) |
| 화산룡 | `volcadrake` | 용암 숨결 (`lava_breath`), 화산 포효 (`volcano_roar`) |
| 반딧불요정 | `glowfairy` | 반딧불 가루 (`glow_dust`), 나비 불춤 (`moth_dance`) |
| 불꽃나비 | `flamemoth` | 반딧불 가루 (`glow_dust`), 불꽃 날갯짓 (`wing_flare`) |
| 염천나비 | `skyfiremoth` | 불꽃 날갯짓 (`wing_flare`), 염천 섬광 (`sky_flare`) |
| 성냥꼬마 | `matchkid` | 성냥 튕기기 (`match_flick`), 불꽃 마술 (`magic_trick`) |
| 화염마술사 | `flamemage` | 성냥 튕기기 (`match_flick`), 불꽃 고리 (`fire_ring`) |
| 업화대마법사 | `infernomage` | 불꽃 고리 (`fire_ring`), 업화의 마법 (`hellfire`) |

## 적용 전 확인

- 걷기는 `walk.webp`(좌우로 밀리고 화산룡 꼬리가 잘림) 대신 다시 뽑은 `walk_v2.webp`를 쓴다.

- 각 폴더의 `portrait.webp`는 초상화, `walk.webp`는 가로 8칸(112×112)의 필드 이동·제자리 걷기, `hit.webp`는 피격 자세다. 전용 기본 공격과 별도의 전투 대기 시트는 없다. 기존 기본 공격 경로와 정지 대기 동작을 유지한다.
- 기술 시트 23개는 각각 40프레임이다. [motion.json](motion.json)의 정령 ID와 기술 ID로 찾고, 원본 프레임 크기·오프셋·발사와 충돌 시점·`reach` 설정을 참고한다. 시트 열 수는 이미지 너비를 프레임 너비로 나눠 구한다.
- `impacts/`에 기존 타격 효과 5개를 보관했다. `reach.impact_style`에 해당하는 `<스타일>_impact.png`를 확인하고 현재 효과와 중복 재생하지 않는다. 구형 `beam`과 `authored` 처리가 현재 재생기와 호환되는지 확인한다.
- 게임 적용은 별도 작업이다. 이 경로는 Godot 임포트 제외 영역이다. 적용 시 현재 설정에 해당 ID만 병합하고 다른 정령의 설정을 보존한다. 옛 패치 전체를 적용하지 않는다.
- 검증 시 필드 8→1 반복, 좌우 반전, 명중·미스, 투사체 끝 잘림, 배속·스킵을 확인한다. 이번 보관 단계에서는 게임 실행 검증을 하지 않았다.
