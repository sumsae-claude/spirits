extends RefCounted
## Shared pose and timing for the battle map and its developer preview.

const STEP_SEC := 0.13
const SUMMONER_FRAMES_PER_TILE := 2.0
const SPIRIT_FRAMES_PER_TILE := GameData.SPIRIT_WALK_FPS * STEP_SEC


## X = vertical offset, Y = rotation, Z = compression at footfall.
static func step_pose(walk: float) -> Vector3:
	var step := fposmod(walk, 1.0)
	var lift := sin(step * PI)
	var lean := 0.09 if int(walk) % 2 == 0 else -0.09
	var land := 1.0 - smoothstep(0.0, 0.25, step) * smoothstep(1.0, 0.75, step)
	return Vector3(-absf(lift) * 8.0, lean * lift, 0.08 * land)
