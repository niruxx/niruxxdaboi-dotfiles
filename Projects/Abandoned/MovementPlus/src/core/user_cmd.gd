class_name UserCmd
extends RefCounted
## One tick of player input, the same idea as Source's CUserCmd.

const IN_JUMP := 1 << 1
const IN_DUCK := 1 << 2
const IN_RELOAD := 1 << 13
const IN_SPEED := 1 << 17

const MAX_MOVE := 450.0

var seq := 0
var forwardmove := 0.0
var sidemove := 0.0
var buttons := 0
var pitch := 0.0
var yaw := 0.0


func to_array() -> Array:
	return [seq, forwardmove, sidemove, buttons, pitch, yaw]


## Builds a command from network data, clamping anything a client could abuse.
static func from_array(data: Array) -> UserCmd:
	var cmd := UserCmd.new()
	if data.size() != 6:
		return null
	cmd.seq = int(data[0])
	cmd.forwardmove = clampf(float(data[1]), -MAX_MOVE, MAX_MOVE)
	cmd.sidemove = clampf(float(data[2]), -MAX_MOVE, MAX_MOVE)
	cmd.buttons = int(data[3]) & (IN_JUMP | IN_DUCK | IN_RELOAD | IN_SPEED)
	cmd.pitch = clampf(float(data[4]), -89.0, 89.0)
	cmd.yaw = fposmod(float(data[5]), 360.0)
	return cmd
