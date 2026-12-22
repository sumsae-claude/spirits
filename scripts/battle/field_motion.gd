extends RefCounted
## Shared pose and timing for the battle map and its developer preview.

const STEP_SEC := 0.13
const FRAMES_PER_TILE := 2.0


## Single-image spirits use the same eight beats as the walking sheets.
## X = vertical offset, Y = rotation, Z = compression at footfall.
static func sprite_pose(frame: int, moving: bool) -> Vector3:
	var angle := TAU * posmod(frame, GameData.WALK_FRAMES) / GameData.WALK_FRAMES
	if not moving:
		return Vector3(1.5 * sin(angle), 0.0, 0.012 * cos(angle))
	# The summoner plants a foot on frames 1 and 5 and rises on 3 and 7.
	var stride := sin(2.0 * angle)
	return Vector3(3.0 * (stride - 1.0), -0.06 * cos(angle), 0.06 * maxf(0.0, stride))
