// The sun's depth map for the haze's shafts (post.gdshader): a full-screen quad before main.gd's orthographic sun camera
// writes each pixel's distance along the sun: z/far in R, z mod 4 m in G. The Mobile renderer draws 3D into 10 bits a channel
// (clamped 0..1, even with use_hdr_2d), so R alone would give 0.6 m steps; G refines it to millimetres.
shader_type spatial;
render_mode unshaded, fog_disabled, depth_test_disabled, depth_draw_never, cull_disabled, shadows_disabled;

uniform sampler2D dep : hint_depth_texture, filter_nearest;
uniform bool gl_depth = false;
uniform float zfar = 600.;

void vertex(){POSITION=vec4(VERTEX.xy,1.,1.);}

void fragment(){
  float d=texture(dep,SCREEN_UV).x;
  vec4 v=INV_PROJECTION_MATRIX*vec4(SCREEN_UV*2.-1.,gl_depth?d*2.-1.:d,1.);
  float z=-v.z/v.w;
  ALBEDO=vec3(z/zfar,fract(z/4.),0.);
  ALPHA=1.;
}
