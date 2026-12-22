// Final upscale with film grain at screen resolution, on top of the palette (as 04's blit pass).
// In photo mode also the lens: barrel distortion, lateral chromatic aberration, highlight glow (old lenses wide open), vignetting.
// The same material copy draws the photo itself (main.gd shoot()), with alpha averaging the frames of a slow shutter.
shader_type canvas_item;
uniform float grain = .3;
uniform float ca = 0.;      // colour fringe at the corners, in low-res pixels
uniform float vig = 0.;     // corner darkening
uniform float dist_k = 0.;  // > 0 barrel, < 0 pincushion
uniform float glow = 0.;    // soft halo round bright parts
uniform float soft = 0.;    // corners out of focus (field curvature)
uniform float fringe = 0.;  // purple fringe where bright meets dark
uniform float alpha = 1.;
const float GRAIN_ROWS=1000.;
float h(vec2 p){return fract(sin(dot(p,vec2(12.9898,78.233)))*43758.5453);}
void fragment(){
  vec2 px=TEXTURE_PIXEL_SIZE,d=UV-.5,asp=vec2(px.y/px.x,1.);
  float r2=dot(d*asp,d*asp)/dot(.5*asp,.5*asp);  // 0 at the centre, 1 in the corners
  vec2 uv=.5+d*(1.+dist_k*r2)/(1.+dist_k);
  vec2 o=d*2.*ca*px;
  vec3 c=vec3(texture(TEXTURE,clamp(uv+o,0.,1.)).r,texture(TEXTURE,clamp(uv,0.,1.)).g,texture(TEXTURE,clamp(uv-o,0.,1.)).b);
  if(soft>0.){vec3 b=vec3(0.);float sr=soft*r2*2.5;  // corners: a small blur that grows outward
    for(int i=0;i<6;i++){float a=float(i)*1.047;b+=texture(TEXTURE,clamp(uv+vec2(cos(a),sin(a))*px*sr,0.,1.)).rgb;}
    c=mix(c,b/6.,clamp(sr,0.,1.)*.8);}
  if(glow>0.||fringe>0.){vec3 g=vec3(0.);float mx=0.;  // glow: a soft halo spilling from bright parts over two rings; fringe: purple on the dark side of a bright edge
    for(int i=0;i<12;i++){float a=float(i)*.524+.26,rad=i<6?2.5:5.;vec3 t=texture(TEXTURE,clamp(uv+vec2(cos(a),sin(a))*px*rad,0.,1.)).rgb;
      g+=max(t-.5,0.)*(i<6?1.:.6);mx=max(mx,dot(t,vec3(.3,.59,.11)));}
    c+=g/9.6*glow*2.;
    float l0=dot(c,vec3(.3,.59,.11));c+=vec3(.55,.12,.75)*fringe*smoothstep(.55,.85,mx)*smoothstep(.45,.15,l0)*.5;}
  c*=1.-vig*smoothstep(.15,1.,r2);
  float l=dot(c,vec3(.3,.59,.11));
  vec2 cell=floor(FRAGCOORD.xy*SCREEN_PIXEL_SIZE.y*GRAIN_ROWS);  // grains of one size on every screen: a pixel each drowned on a tablet's dense one
  c+=(h(cell+floor(fract(TIME*7.)*64.)*vec2(91.,37.))-.5)*grain*(.35+2.6*l*(1.-l));
  COLOR=vec4(c,alpha);
}
