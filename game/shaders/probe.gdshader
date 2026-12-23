// Discoveries.look(): is a subject really in sight? Drawn by a tiny camera aimed at it, over the world as it is drawn, leaves and all.
// Green where the subject's box would show with nothing in the way, red where what the camera sees there lies inside the box.
shader_type spatial;
render_mode unshaded, fog_disabled, depth_test_disabled, depth_draw_never, cull_disabled, shadows_disabled;

uniform sampler2D dep : hint_depth_texture, filter_nearest;
uniform mat4 to_box;  // from the world to the box, which reaches -1..1 on each axis
uniform bool gl_depth = false;

void vertex(){POSITION=vec4(VERTEX.xy,1.,1.);}

void fragment(){
  float d=max(texture(dep,SCREEN_UV).r,1e-7);
  vec4 v=INV_PROJECTION_MATRIX*vec4(SCREEN_UV*2.-1.,gl_depth?d*2.-1.:d,1.);
  vec3 p=(to_box*INV_VIEW_MATRIX*vec4(v.xyz/v.w,1.)).xyz;
  vec3 o=(to_box*vec4(CAMERA_POSITION_WORLD,1.)).xyz;
  vec3 r=p-o;
  vec3 a=(-1.-o)/r,b=(1.-o)/r;
  vec3 lo=min(a,b),hi=max(a,b);
  float hit=step(max(max(lo.x,lo.y),lo.z),min(min(hi.x,hi.y),hi.z));
  ALBEDO=vec3(hit*step(max(max(abs(p.x),abs(p.y)),abs(p.z)),1.),hit,0.);
}
