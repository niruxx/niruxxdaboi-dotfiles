class_name SourceMath
extends RefCounted
## Conversions between Source space and Godot space.
##
## Simulation runs in Source space: Z up, X forward, Y left, distances in
## Hammer units (1 unit = 1 inch). Godot space is Y up and in meters. The axis
## swizzle matches func_godot's id_to_opengl() so maps line up with visuals.

const UNIT_TO_METERS := 0.0254
const METERS_TO_UNITS := 1.0 / UNIT_TO_METERS


static func to_godot(v: Vector3) -> Vector3:
	return Vector3(v.y, v.z, v.x) * UNIT_TO_METERS


static func dir_to_godot(v: Vector3) -> Vector3:
	return Vector3(v.y, v.z, v.x)


static func from_godot(v: Vector3) -> Vector3:
	return Vector3(v.z, v.x, v.y) * METERS_TO_UNITS


## Source's AngleVectors() with roll = 0. Pitch is positive looking down.
static func forward_from_angles(pitch: float, yaw: float) -> Vector3:
	var p := deg_to_rad(pitch)
	var y := deg_to_rad(yaw)
	return Vector3(cos(p) * cos(y), cos(p) * sin(y), -sin(p))


static func right_from_angles(yaw: float) -> Vector3:
	var y := deg_to_rad(yaw)
	return Vector3(sin(y), -cos(y), 0.0)


## Camera basis for a Source view angle, expressed in Godot space.
static func view_basis(pitch: float, yaw: float) -> Basis:
	var fwd := dir_to_godot(forward_from_angles(pitch, yaw))
	return Basis.looking_at(fwd, Vector3.UP)
