shader_type spatial;
render_mode unshaded, blend_add, shadows_disabled, depth_draw_never;
void fragment(){
	float near_eye = 1.0 - smoothstep(1.3,3.6,length(VERTEX));
	float rim = pow(1.0-max(0.0,dot(NORMAL,VIEW)),2.6);
	ALBEDO = vec3(.86,.67,.39);
	ALPHA = near_eye*(.022+.16*rim)*(.78+.22*sin(TIME*2.4));
}
