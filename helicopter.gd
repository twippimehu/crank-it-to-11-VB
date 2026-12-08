# polymolly_parts.gd — Poly Molly pack: the model's moving parts (doors, lids, drawers, hatches, wheels …).
# Each one is its own node in the .glb with its origin at the hinge or axle, at rest (closed) as the file shows it.
# receipt.json "moving_parts" lists them (axis in the model's space, range in radians or metres from the rest pose).
# This script sits on the root of the pack's .tscn; on an instance of it (model below):
#   model.set_open("door", 1.0)        # 0 = rest (closed), 1 = open; a hinge turns, a slide moves
#   model.set_amount("door", -0.8)     # the same in radians / metres from rest, kept inside the part's range
#   model.spin("wheel_1", delta * 6.0) # turns a wheel (or a rotor) about its axle, radians, adds up
# A part may hang under another (receipt "parent": a front wheel under its steering pivot, which has no mesh of its own):
# its node is a child of that node, so set_open("steer_0", 1.0) carries the wheel along and spin("wheel_0", …) turns the
# wheel in its own, steered frame.
extends Node3D

## [{ node, part, kind ("rotate" | "slide" | "spin"), axis: Vector3, min, max, open, radius, param }]
@export var parts: Array = []

var _nodes := {}
var _rest := {}
var _info := {}

func _ready() -> void:
	for p in parts:
		var n := _find(p)
		if n == null:
			push_warning("Poly Molly: moving part %s not found" % p.node)
			continue
		_nodes[p.node] = n
		_rest[p.node] = n.transform
		_info[p.node] = p
		_info[p.part] = p

## a part's node: under its parent's node when it hangs under one (a wheel under its steering pivot)
func _find(p: Dictionary) -> Node3D:
	var up_name: String = p.get("parent", "")
	if up_name != "":
		var up := find_child(up_name, true, false)
		var n: Node3D = up.find_child(p.node, true, false) as Node3D if up != null else null
		if n != null:
			return n
		push_warning("Poly Molly: moving part %s is not under %s (a flattened file?): it turns on its own" % [p.node, up_name])
	return find_child(p.node, true, false) as Node3D

## the node of a moving part (by its node name or the recipe part's name), or null
func part_node(name: String) -> Node3D:
	var p = _info.get(name)
	return _nodes.get(p.node) if p != null else null

## 0 = rest (closed, as in the file), 1 = fully open
func set_open(name: String, t: float) -> void:
	var p = _info.get(name)
	if p == null:
		push_warning("Poly Molly: no moving part %s" % name)
		return
	set_amount(name, clampf(t, 0.0, 1.0) * float(p.open))

## radians (a hinge) or metres (a slide) from the rest pose, clamped to the part's range
func set_amount(name: String, amount: float) -> void:
	var p = _info.get(name)
	if p == null:
		return
	var n: Node3D = _nodes[p.node]
	var rest: Transform3D = _rest[p.node]
	if float(p.max) > float(p.min):
		amount = clampf(amount, float(p.min), float(p.max))
	if p.kind == "slide":
		n.transform = Transform3D(rest.basis, rest.origin + rest.basis * (p.axis * amount))
	else:
		n.transform = Transform3D(rest.basis * Basis(p.axis, amount), rest.origin)

## turns a wheel / rotor about its axle by radians (adds up)
func spin(name: String, radians: float) -> void:
	var p = _info.get(name)
	if p == null:
		return
	_nodes[p.node].rotate_object_local(p.axis, radians)
