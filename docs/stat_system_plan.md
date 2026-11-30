# 능력치 체계 변경 계획: 공격·방어·속도 → 힘·민첩·방어·지능 (원작식)

> 이 문서는 다른 에이전트가 이어서 작업하라고 남긴 설계서다. 사용자가 확정한 방향만 적었다.
> 작업 브랜치에서 하고, 끝나면 `tests/smoke_test.tscn` 전체를 돌려 1·2장이 깨지는지 확인한 뒤 합친다.
> Godot 실행·스크린샷 방법은 `docs/HANDOFF.md`의 "새 세션 시작 방법"을 따른다.

## 1. 확정된 규칙 (사용자 결정: "원작 따라가줘")

| 능력치 | 키 | 영향 |
|---|---|---|
| 힘 STR | `str` | 공격 피해 (기본 공격·스킬 모두) |
| 민첩 AGI | `agi` | 명중률(공격할 때), 방어로 대응할 때 회피율, 행동 순서(지금 `spd` 자리) |
| 방어 DEF | `def` | 최대 HP 보너스, 받는 피해 감소 |
| 지능 INT | `int` | 최대 MP 보너스, 라운드마다 MP 회복 보너스 |
| 이동거리 | `mov` | 능력치와 별개의 값 (지금과 같음, 장비 `mov`로 +) |
| 코스트 | spirits.json `summon_mp`·`cost` | 능력치와 별개 (지금과 같음) |

- 원작 수치 범위: **HP·MP 최대 99**(지금 `Spirit.VITAL_CAP`), 능력치는 999까지.
- 원작 참고 메모: "힘 10마다 스킬 위력 +1", 민첩은 명중·방어 시 회피, 방어는 최대 HP·방어 시 피해 감소, 지능은 MP·턴당 MP 회복(원작은 주인공 위주). 출처: `docs/reference/original_systems.md` 7장, 팬 정리 요약.
- 화면 표시: 능력치 칸 4개 = **힘 · 민첩 · 방어 · 지능**. 장비로 달라지면 "321(221)"처럼 괄호 = 장비 뺀 값 (`Spirit.base_stat` 이미 있음).

## 2. 공식 (제안 — 지금 밸런스를 크게 흔들지 않게 기존 식을 이름만 옮기는 것부터)

`scripts/battle/battle_logic.gd`

```
# 피해 (지금 식의 atk → str)
dmg = STR × atk_mult × (power / 40) × 20 / (20 + DEF × def_mult) × 속성 × 지형 × 난수(0.9~1.1)
```

`scripts/battle/battle.gd` `_hit_chance()`

```
base = 기술 명중(기본 공격 90) + 레벨×0.5 + 장비 hit
     + (공격자 AGI − 대상 AGI) × 0.15        ← 새로 추가 (±15 상한)
     ± 상성 20 ± 지형
방어로 대응하면: base −= min(30, 대상 AGI × 0.6)   ← 지금 spd 자리를 agi로
clamp 5~99
```

`scripts/core/spirit.gd`

```
max_hp = min(99, 종족 hp(base+growth) + floor(DEF / 4))
max_mp = min(99, 종족 mp(base+growth) + floor(INT / 4))
```

MP 회복

```
정령사: Summoner.mp_regen() = summoner.json mp_regen + floor(INT / 10)
정령: 지금처럼 라운드 회복(BattleLogic.MP_REGEN_PER_ROUND) + floor(INT / 15)
```

행동 순서 `_compare_speed()`: `spd` → `agi`.

## 3. 바꿀 곳 (grep으로 찾은 목록)

데이터
- `data/spirits.json` 각 종족 `base`/`growth`: `atk`→`str`, `spd`→`agi`, `int` 새로 추가. 새 키는 **`tools/data/gen_spirits.py`의 `stats()`에서 만들고 생성기를 다시 돌리는 방식**이 안전. 단, 생성기를 다시 돌리면 기존 종족(EXISTING)은 능력치를 유지하므로 키 변환 코드를 생성기 끝에 따로 넣는다.
  - `int` 초기값 안: 속성 성향(원작) — 물 높음(mp×0.9), 바람 중상(mp×0.7), 땅·풀 중(mp×0.5), 불 낮음(mp×0.4). 성장도 같은 비율.
  - 원작 성장 성향: 불 STR·DEF / 바람 AGI·INT / 땅 DEF·STR / 물 INT·AGI가 크게 오름.
- `data/summoner.json` `base`/`growth`/`profiles.*.stat`: 같은 키 변환 + `int` 추가 (물 정령사 INT 높게, 불 낮게 — 지금 `mp` 배율과 같은 방향).
- `data/items.json` 장비 `bonus`: `atk`→`str`, `spd`→`agi`, 지팡이·반지 일부에 `int` 추가. 생성기 `tools/data/gen_items.py`에서 바꾸고 다시 생성.
- `data/summoner_skills.json` 버프·디버프의 `stat` 값(`atk`/`def`/`spd`/`mov`) 변환.
- 저장 데이터: 정령은 종족 id·레벨·장비만 저장하고 능력치는 계산하므로 변환 필요 없음. 버프(`BattleUnit.buffs`)는 전투 중에만 있음.

코드
- `scripts/core/spirit.gd`: `STAT_KEYS`, `STAT_NAMES`(힘·민첩·방어·지능), `max_hp`/`max_mp` 식.
- `scripts/core/summoner.gd`: `_scaled`·`profile` 키, `mp_regen()`.
- `scripts/battle/battle_logic.gd` `calc_damage`: `stat("atk")` → `stat("str")`.
- `scripts/battle/battle.gd`: `_hit_chance`(민첩), `_compare_speed`(spd→agi), `stat_mult("atk")` 호출들, AI 점수(`stat("atk")` 쓰는 곳), 유닛정보 `_status_card`의 능력치 칸(3칸 → 4칸: 힘·민첩·방어·지능), 요약 줄(4955행·5150행 근처), `_attack_info`의 피해 미리보기.
- `scripts/battle/battle_unit.gd`: `stat_mult`/`stat_add` 키.
- `scripts/autoload/game_data.gd`: 장비 점수 가중치(161행 `weights`), `item_short`의 이름표(`공`→`힘`, `속`→`민` 등, 지능 `지` 추가).
- `scripts/ui/hub.gd`: 상세 능력치 칸(3칸 → 4칸), 진화 비교(`_evolve_compare`·`_evo_card`의 키 목록), 목록 카드 줄.
- `scripts/ui/unit_card.gd`: `attack_info`의 피해(`stat("atk")`→`str`).
- `scripts/ui/equip_editor.gd`: `_snapshot`·`_diff_text`·`_base_dmg` 호출.
- `scripts/ui/dex.gd`: 기본 능력치 줄.
- 튜토리얼·도움말 글에 "공격·속도"가 나오면 "힘·민첩"으로 (`data/chapter1.json`, `battle.gd` 도움말).

## 4. 순서

1. 데이터 키 변환(생성기) + `Spirit`·`Summoner` 키 변경 → 게임이 열리는지 파싱 확인.
2. 공식 교체(피해·명중·회피·순서·HP/MP·MP 회복).
3. 화면 표시(능력치 4칸, 장비 요약 글자, 도감, 진화 비교).
4. `tests/smoke_test.tscn` 전체 실행 — 1장·2장 승리, 튜토리얼 통과 확인. 너무 쉬우면/어려우면 `int`·`agi` 계수(0.15, /4, /10)만 조정.
5. `docs/HANDOFF.md` 8차 목록의 "다음: 능력치 체계" 항목을 완료로 바꾸고 커밋 → 작업 브랜치 푸시 → main 합치기.
