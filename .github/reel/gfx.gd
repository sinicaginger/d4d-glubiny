extends Node
var reel_k := 1.0
func view_again() -> void: get_tree().root.scaling_3d_scale = clampf(0.5 * reel_k, 0.25, 1.0)
