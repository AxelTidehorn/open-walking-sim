// Final upscale with film grain at screen resolution, on top of the palette (as 04's blit pass).
shader_type canvas_item;
uniform float grain = .1;
float h(vec2 p){return fract(sin(dot(p,vec2(12.9898,78.233)))*43758.5453);}
void fragment(){
  vec3 c=texture(TEXTURE,UV).rgb;float l=dot(c,vec3(.3,.59,.11));
  c+=(h(FRAGCOORD.xy+fract(TIME*7.)*vec2(91.,37.))-.5)*grain*(.35+2.6*l*(1.-l));
  COLOR=vec4(c,1.);
}
