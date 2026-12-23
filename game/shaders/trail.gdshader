// Light trails in the photo (photo_camera.gd): for each car lamp a stroke from where it was to where it is, in the colour the picture has
// there, laid on a little a frame. A lamp behind a house or on the far side of its car has no bright spot in the picture and leaves nothing.
shader_type canvas_item;
const int NL=24;
uniform vec4 seg[NL];       // from, to, in the picture (0..1)
uniform vec2 lamp[NL];      // the lamp's radius, of the picture's height, and how much this frame burns in
uniform int count = 0;
uniform float dist_k = 0.;  // the lens's distortion, as grain.gdshader
void fragment(){
  vec2 px=TEXTURE_PIXEL_SIZE,d=UV-.5,asp=vec2(px.y/px.x,1.);
  float r2=dot(d*asp,d*asp)/dot(.5*asp,.5*asp);
  vec2 p=(.5+d*(1.+dist_k*r2)/(1.+dist_k))*asp;
  vec3 c=vec3(0.);float keep=1.;
  for(int i=0;i<count;i++){
    vec2 a=seg[i].xy*asp,b=seg[i].zw*asp,ab=b-a;
    float t=dot(p-a,ab)/max(dot(ab,ab),1e-9);
    if(length(ab)>2.*lamp[i].x&&(t<=0.||t>1.))continue;  // a fast lamp's strokes meet end to end: round ends would overlap as beads
    float l=length(p-a-ab*clamp(t,0.,1.))/lamp[i].x;  // in lamp radii
    float w=lamp[i].y*(smoothstep(1.4,.6,l)+.12*exp(-l*.45));
    if(l>9.||w<.002)continue;
    vec3 s=vec3(0.);float m=0.;  // its colour: the brightest pixel round where it is, or was, a frame ago in the texture
    for(int j=0;j<18;j++){vec2 o=vec2(float(j%3)-1.,float(j/3%3)-1.)*max(px,vec2(lamp[i].x/asp.x,lamp[i].x)*.7);
      vec3 q=texture(TEXTURE,(j<9?seg[i].zw:seg[i].xy)+o).rgb;float n=max(q.r,max(q.g,q.b));if(n>m){m=n;s=q;}}
    w=min(w*smoothstep(.35,.55,m),1.);
    c=mix(c,s/max(m,.01),w);keep*=1.-w;}
  COLOR=vec4(keep<1.?c/(1.-keep):vec3(0.),1.-keep);
}
