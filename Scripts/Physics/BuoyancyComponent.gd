class_name BuoyancyComponent
extends RefCounted
## Multi-point hull buoyancy solver sampling 6 hull points on the WaveField.
## Produces smooth vertical heave force, pitch/roll restoring torque, and submerged ratio.

var hull_points: Array[Vector3] = []
var buoyancy_strength: float = 34.0
var vertical_damping: float = 6.2
var angular_damping: float = 5.4
var max_submersion_depth: float = 1.15

# Cached outputs (zero per-frame allocations)
var submerged_ratio: float = 0.0
var submerged_count: int = 0
var avg_water_height: float = 0.0
var avg_normal: Vector3 = Vector3.UP
var total_force: Vector3 = Vector3.ZERO
var total_torque: Vector3 = Vector3.ZERO

func configure_hull(length: float, beam: float) -> void:
	var hl: float = length * 0.44
	var hb: float = beam * 0.42
	hull_points.clear()
	# 6-point hull array: Bow, Stern, Port-Fore, Port-Aft, Starboard-Fore, Starboard-Aft
	hull_points.append(Vector3(0.0, -0.18, -hl))
	hull_points.append(Vector3(0.0, -0.18, hl))
	hull_points.append(Vector3(-hb, -0.12, -hl * 0.45))
	hull_points.append(Vector3(-hb, -0.12, hl * 0.45))
	hull_points.append(Vector3(hb, -0.12, -hl * 0.45))
	hull_points.append(Vector3(hb, -0.12, hl * 0.45))

func solve(
	body_origin: Vector3,
	body_basis: Basis,
	linear_vel: Vector3,
	angular_vel: Vector3,
	wave_field: WaveField,
	mass: float
) -> void:
	var count: int = hull_points.size()
	if count == 0:
		submerged_ratio = 0.0
		submerged_count = 0
		total_force = Vector3.ZERO
		total_torque = Vector3.ZERO
		return

	var acc_force: Vector3 = Vector3.ZERO
	var acc_torque: Vector3 = Vector3.ZERO
	var water_y_sum: float = 0.0
	var normal_sum: Vector3 = Vector3.ZERO
	var sub_sum: float = 0.0
	var sub_hits: int = 0
	var per_point_weight: float = (buoyancy_strength * mass) / float(count)

	for i: int in range(count):
		var local_pt: Vector3 = hull_points[i]
		var r: Vector3 = body_basis * local_pt
		var world_pt: Vector3 = body_origin + r
		var wy: float = wave_field.sample_height(world_pt.x, world_pt.z)
		water_y_sum += wy
		var depth: float = wy - world_pt.y
		if depth > 0.0:
			sub_hits += 1
			var sub_fac: float = clampf(depth / max_submersion_depth, 0.0, 1.35)
			sub_sum += clampf(sub_fac, 0.0, 1.0)
			var pt_vel: Vector3 = linear_vel + angular_vel.cross(r)
			var lift_y: float = per_point_weight * sub_fac - pt_vel.y * (vertical_damping * mass / float(count)) * sub_fac
			var f: Vector3 = Vector3(0.0, maxf(lift_y, -mass * 12.0), 0.0)
			acc_force += f
			acc_torque += r.cross(f)
			normal_sum += wave_field.sample_normal(world_pt.x, world_pt.z, 0.5)

	submerged_count = sub_hits
	submerged_ratio = sub_sum / float(count)
	avg_water_height = water_y_sum / float(count)
	if sub_hits > 0:
		avg_normal = normal_sum.normalized()
		# Stabilizing angular water drag to prevent erratic flipping
		acc_torque -= angular_vel * (angular_damping * mass * submerged_ratio)
	else:
		avg_normal = Vector3.UP

	total_force = acc_force
	total_torque = acc_torque
