// Final upscale with film grain at screen resolution, on top of the palette (as 04's blit pass).
// In photo mode also the lens: barrel distortion, lateral chromatic aberration, highlight glow (old lenses wide open), vignetting.
// The same material copy draws the photo itself (main.gd shoot()), with alpha averaging the frames of a slow shutter.
shader_type canvas_item;
uniform float grain = .1;
uniform float ca = 0.;      // colour fringe at the corners, in low-res pixels
uniform float vig = 0.;     // corner darkening
uniform float dist_k = 0.;  // > 0 barrel, < 0 pincushion
uniform float glow = 0.;    // soft halo round bright parts
uniform float alpha = 1.;
float h(vec2 p){return fract(sin(dot(p,vec2(12.9898,78.233)))*43758.5453);}
void fragment(){
  vec2 px=TEXTURE_PIXEL_SIZE,d=UV-.5,asp=vec2(px.y/px.x,1.);
  float r2=dot(d*asp,d*asp)/dot(.5*asp,.5*asp);  // 0 at the centre, 1 in the corners
  vec2 uv=.5+d*(1.+dist_k*r2)/(1.+dist_k);
  vec2 o=d*2.*ca*px;
  vec3 c=vec3(texture(TEXTURE,clamp(uv+o,0.,1.)).r,texture(TEXTURE,clamp(uv,0.,1.)).g,texture(TEXTURE,clamp(uv-o,0.,1.)).b);
  if(glow>0.){vec3 g=vec3(0.);
    for(int i=0;i<8;i++){float a=float(i)*.785+.39;g+=max(texture(TEXTURE,clamp(uv+vec2(cos(a),sin(a))*px*2.5,0.,1.)).rgb-.55,0.);}
    c+=g/8.*glow*1.5;}
  c*=1.-vig*smoothstep(.15,1.,r2);
  float l=dot(c,vec3(.3,.59,.11));
  c+=(h(FRAGCOORD.xy+fract(TIME*7.)*vec2(91.,37.))-.5)*grain*(.35+2.6*l*(1.-l));
  COLOR=vec4(c,alpha);
}
