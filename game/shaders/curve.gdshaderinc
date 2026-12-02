// Curved world (docs/MASTER_GAME_PLAN.md §9.1): the track bends down toward the horizon and sways sideways.
// Driven by global uniforms set by run.gd every frame; uses no camera matrices so shadow passes match.
global uniform float curve_down;
global uniform float curve_side;
global uniform vec3 curve_origin;

vec3 bend(vec3 w) {
	float dz = max(0.0, curve_origin.z - w.z);
	float k = dz * dz;
	w.y -= curve_down * k;
	w.x += curve_side * k;
	return w;
}
