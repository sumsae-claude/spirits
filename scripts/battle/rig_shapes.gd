extends RefCounted
## 정령 리그 데이터: 원본 일러스트(오른쪽을 본 그림 기준) 위의 부위 영역과 체형별 움직임 세기.
## 부위 = 정규 좌표 타원 [cx, cy, rx, ry] (0~1, 일러스트 전체 기준). 영역은 부드럽게 겹치는 가중치라 이음새가 생기지 않는다.
##  head(머리) ears(귀) chest(가슴·목) body(몸통) tail(꼬리, 회전 중심 tail_root) legs_f(앞다리) legs_b(뒷다리)
##  wings(날개, 중심 wing_root) fins(지느러미) — 체형에 없는 부위는 빼면 된다
##  ground = 발바닥 높이 (몸을 낮출 때 여기는 고정), build = 체형 (BODY의 키)
## 체형(BODY)마다 동작별 세기를 정한다 → 새 정령은 RIGS에 부위만 적고 build만 고르면 된다.

const BODY := {
	## 네발: 호흡·귀 쫑긋·꼬리 살랑, 웅크릴 때 앞으로 숙이고, 쏠 때 머리·가슴을 내밀고 꼬리가 뒤따른다
	"quadruped": {"breath": 1.0, "ear": 1.0, "tail_sway": 1.0, "crouch": 1.0, "lunge": 1.0, "recoil": 1.0, "hit": 1.0, "wing": 0.0, "fin": 0.0},
	## 사람형: 호흡이 크고 앞으로 숙임은 작게, 꼬리 대신 머리카락·옷자락(tail 영역)을 살랑
	"humanoid": {"breath": 1.3, "ear": 0.3, "tail_sway": 0.6, "crouch": 0.6, "lunge": 0.7, "recoil": 0.8, "hit": 1.0, "wing": 0.0, "fin": 0.0},
	## 비행형: 날개 퍼덕임, 몸은 위아래로 떠 있음
	"flyer": {"breath": 0.6, "ear": 0.4, "tail_sway": 0.8, "crouch": 0.5, "lunge": 1.1, "recoil": 1.0, "hit": 1.0, "wing": 1.0, "fin": 0.0},
	## 수중형: 몸 전체가 물결처럼, 지느러미 흔들기
	"swimmer": {"breath": 0.8, "ear": 0.0, "tail_sway": 1.4, "crouch": 0.5, "lunge": 0.9, "recoil": 0.9, "hit": 1.0, "wing": 0.0, "fin": 1.0},
}

const RIGS := {
	## 홍련여우 (assets/portraits/crimsonfox.png 512×512, 오른쪽을 봄): 머리 왼쪽 위, 아홉 꼬리 오른쪽 위로 부채꼴
	"crimsonfox": {
		"build": "quadruped", "ground": 0.93,
		"head": [0.27, 0.3, 0.21, 0.18], "ears": [0.15, 0.22, 0.1, 0.09], "ear_base": [0.21, 0.28],
		"chest": [0.22, 0.52, 0.16, 0.12], "body": [0.38, 0.66, 0.17, 0.11],
		"tail": [0.68, 0.38, 0.33, 0.36], "tail_root": [0.47, 0.6],
		"legs_f": [0.19, 0.82, 0.1, 0.13], "legs_b": [0.46, 0.84, 0.13, 0.11],
	},
}


static func for_species(species_id: String) -> Dictionary:
	return RIGS.get(species_id, {})
