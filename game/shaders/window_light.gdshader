// Warm light thrown on the ground by lit windows (generator.gd _glow): added on top of the ground, evening and night only.
shader_type spatial;
render_mode blend_add, unshaded, depth_draw_never, cull_disabled, shadows_disabled, fog_disabled;

uniform int cls = 14;  // set by main.gd like the world materials; unused
uniform bool instanced = false;
uniform bool is_line = false;

global uniform float g_win;
global uniform float g_lamp_i;
global uniform float g_fx;

void fragment(){
  if(COLOR.a>=g_win)discard;  // the same test as the glass in world.gdshader: only lit windows throw light
  float a=COLOR.r*COLOR.r;
  ALBEDO=vec3(.949,.831,.580)*a*g_lamp_i*g_fx*.22;
}
