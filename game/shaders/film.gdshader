// The photo's film (photo_camera.gd expose()): averages the exposure's blocks of frames and, for the finished picture, lays the light
// that car lamps have burnt in over it (trail.gdshader).
shader_type canvas_item;
uniform float alpha = 1.;
uniform float burnt = 0.;  // 1: with the light trails
uniform sampler2D trail : filter_nearest;
void fragment(){
  vec3 c=texture(TEXTURE,UV).rgb;
  if(burnt>0.)c=max(c,texture(trail,UV).rgb);
  COLOR=vec4(c,alpha);
}
