class_name MoveConfig
extends RefCounted
## Server-controlled movement cvars. Names and defaults mirror CS:GO's.
##
## The server sends its config to every client on join so client-side
## prediction runs the exact same simulation.

const PRESETS := {
	"csgo": {},
	"surf": {
		"sv_airaccelerate": 150.0,
		"sv_staminajumpcost": 0.0,
		"sv_staminalandcost": 0.0,
		"sv_enablebunnyhopping": true,
	},
	"bhop": {
		"sv_airaccelerate": 1000.0,
		"sv_staminajumpcost": 0.0,
		"sv_staminalandcost": 0.0,
		"sv_enablebunnyhopping": true,
		"sv_autobunnyhopping": true,
	},
}

var tickrate := 128
var sv_gravity := 800.0
var sv_friction := 5.2
var sv_stopspeed := 80.0
var sv_accelerate := 5.5
var sv_airaccelerate := 12.0
var sv_air_max_wishspeed := 30.0
var sv_maxspeed := 320.0
var sv_maxvelocity := 3500.0
var sv_jump_impulse := 301.993377
var sv_stepsize := 18.0
var sv_bounce := 0.0
var sv_enablebunnyhopping := false
var sv_autobunnyhopping := false
var sv_staminamax := 80.0
var sv_staminajumpcost := 0.08
var sv_staminalandcost := 0.05
var sv_staminarecoveryrate := 60.0
## Knife / no-weapon run speed.
var player_maxspeed := 250.0


static func from_preset(mode: String) -> MoveConfig:
	var config := MoveConfig.new()
	config.apply(PRESETS.get(mode, {}))
	return config


func apply(values: Dictionary) -> void:
	for key in values:
		if key in self:
			set(key, values[key])
		else:
			push_warning("Unknown movement cvar: %s" % key)


func to_dict() -> Dictionary:
	var out := {}
	for prop in get_property_list():
		if prop.usage & PROPERTY_USAGE_SCRIPT_VARIABLE:
			out[prop.name] = get(prop.name)
	return out
