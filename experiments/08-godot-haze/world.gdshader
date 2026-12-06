// One shader for every surface. Flat base colour + per-material pixel detail, seasons and snow (as in 04's lighting pass),
// lit by Godot's own lights through a custom light(): sun with engine shadows, lamps as engine spot lights.
// The material class goes to ROUGHNESS, so the post pass can read it from the normal-roughness buffer.
shader_type spatial;
render_mode cull_disabled, specular_disabled;

uniform int cls = 4;
uniform bool instanced = false;  // colour from per-instance custom data instead of vertex colour
uniform bool is_line = false;

global uniform vec3 g_amb;
global uniform vec3 g_gnd;
global uniform vec3 g_sun;
global uniform float g_lamp;
global uniform vec3 g_grass;
global uniform vec3 g_leaf_a;
global uniform vec3 g_leaf_b;
global uniform float g_gm;
global uniform float g_lm;
global uniform float g_bare;
global uniform float g_snow;
global uniform float g_pxk;
global uniform float g_win;
global uniform float g_tail_on;

varying vec3 wp;
varying vec4 col;

float h1(vec2 p){return fract(sin(dot(p,vec2(127.1,311.7)))*43758.5453);}
float vn(vec2 x){vec2 i=floor(x),f=fract(x);f=f*f*(3.-2.*f);return mix(mix(h1(i),h1(i+vec2(1,0)),f.x),mix(h1(i+vec2(0,1)),h1(i+1.),f.x),f.y);}
float h3(vec3 p){return fract(sin(dot(p,vec3(127.1,311.7,74.7)))*43758.5453);}
float vn3(vec3 x){vec3 i=floor(x),f=fract(x);f=f*f*(3.-2.*f);
  return mix(mix(mix(h3(i),h3(i+vec3(1,0,0)),f.x),mix(h3(i+vec3(0,1,0)),h3(i+vec3(1,1,0)),f.x),f.y),
             mix(mix(h3(i+vec3(0,0,1)),h3(i+vec3(1,0,1)),f.x),mix(h3(i+vec3(0,1,1)),h3(i+1.),f.x),f.y),f.z);}
// each pattern fades out once its period is under ~1.5 pixels
float fd(float per,float px){return smoothstep(per*.75,per*.35,px);}
vec3 detail(vec3 a,int m,vec3 P,vec3 N,float px){
  bool wallS=abs(N.y)<.35;vec2 tg=normalize(vec2(-N.z,N.x)+1e-4);float s=dot(P.xz,tg);
  if(m==6){  // vertical board cladding, a darker plinth
    float bd=floor(s/.2);a*=1.+(h1(vec2(bd,1.))-.5)*.12*fd(.2,px);
    a*=1.-step(fract(s/.2),.18)*.22*fd(.2,px);
    if(P.y<.45&&wallS)a=mix(a,vec3(.36),.75);}
  else if(m==7){  // brick courses
    float row=floor(P.y/.16),u=s/.5+mod(row,2.)*.5,k=fd(.16,px);
    a*=1.+(h1(vec2(floor(u),row))-.5)*.22*k;
    a=mix(a,vec3(.62,.6,.56),max(step(fract(u),.08),step(fract(P.y/.16),.16))*.55*k);}
  else if(m==8){a*=1.+(vn3(P*.7)-.5)*.18+(vn3(P*3.)-.5)*.1*fd(.35,px);if(P.y<.4&&wallS)a*=.7;}
  else if(m==9){  // roof rows; flat roofs get speckle
    if(N.y>.9)a*=1.+(h1(floor(P.xz*4.))-.5)*.2*fd(.25,px);
    else{a*=1.-step(fract(P.y/.2),.3)*.25*fd(.2,px);a*=1.+(h1(vec2(floor(s/.3),floor(P.y/.2)))-.5)*.1*fd(.3,px);}}
  else if(m==10){  // grass in tufts and clumps, a few flowers
    float g=vn(P.xz*.35)*.45+vn(P.xz*1.7)*.35*fd(.6,px)+h1(floor(P.xz*7.))*.2*fd(.14,px);
    a*=g<.36?.74:g>.62?1.2:1.;
    float fl=h1(floor(P.xz*5.)+.3);if(fl>.994&&fd(.2,px)>.5)a=fl>.997?vec3(.95,.92,.8):vec3(.9,.78,.3);}
  else if(m==2){  // asphalt: patches, sparse hairline cracks, grit
    a*=1.+step(.62,vn(P.xz*.22))*.12-step(vn(P.xz*.5+7.),.3)*.1;
    a*=1.-step(abs(vn(P.xz*2.1+vec2(0.,vn(P.xz*.4)*3.))-.5),.008)*step(.55,vn(P.xz*.3+3.))*.18*fd(.25,px);
    a*=1.+(h1(floor(P.xz*7.))-.5)*.12*fd(.14,px);}
  else if(m==11)a*=1.+(h1(floor(P.xz*8.))-.5)*.3*fd(.12,px);
  else if(m==5||m==12){  // foliage in clumps: lit tops, dark pockets
    float l=vn3(P*1.1)*.6+vn3(P*3.)*.4*fd(.35,px);
    a*=l>.6?1.32:l<.4?.68:1.;a*=.85+.3*clamp(N.y*.5+.5,0.,1.);}
  return a;}

void vertex(){
  wp=(MODEL_MATRIX*vec4(VERTEX,1.)).xyz;
  col=instanced?INSTANCE_CUSTOM:COLOR;
}

void fragment(){
  int m=cls;
  vec3 N=normalize(cross(dFdx(wp),dFdy(wp)));  // flat facets, like 04's depth normals
  if(dot(N,CAMERA_POSITION_WORLD-wp)<0.)N=-N;
  if(is_line)N=vec3(0.,1.,0.);
  vec3 P=wp;float dist=length(P-CAMERA_POSITION_WORLD);
  vec3 a=col.rgb;
  if(m==1)a=col.a<g_win?vec3(.949,.831,.580):vec3(.118,.141,.173);       // window glass, lit share per preset
  if(m==13)a=col.a>.5&&g_tail_on>.5?vec3(1.,.416,.314):vec3(.541,.149,.149);  // tail lamps
  a=detail(a,m,P,N,dist*g_pxk);
  if(m==12){float lu=dot(a,vec3(.3,.59,.11));a=mix(a,mix(g_leaf_a,g_leaf_b,h3(floor(P*.9)))*(lu/.3),g_lm);
    a=mix(a,vec3(.26,.23,.2)*(.65+.7*step(.5,vn3(P*5.))),g_bare);}
  if(m==10)a=mix(a,g_grass*(dot(a,vec3(.3,.59,.11))/.32),g_gm);
  if(g_snow>0.&&m!=1&&m!=13){float n=vn(P.xz*.3)*.55+vn(P.xz*1.3)*.3+h1(floor(P.xz*6.))*.15,th=1.-g_snow;
    float cov=smoothstep(th-.05,th+.05,n)*(m==4||(m>5&&m<9)?smoothstep(.75,.92,N.y):smoothstep(.3,.7,N.y));
    if(m==5||m==12)cov*=step(.42,vn3(P*2.2));
    if(m==2)cov*=.55+.25*step(.5,vn(P.xz*vec2(2.,.25)));
    if(m==3)cov=step(.6,g_snow)*.8;
    a=mix(a,vec3(.92,.94,.98)*(.95+.05*h1(floor(P.xz*9.))),cov);}
  bool emis=(m==1||m==13)&&dot(a,vec3(.3,.59,.11))>.45;
  ALBEDO=emis?vec3(0.):a;
  EMISSION=emis?a:a*(g_amb*(.62+.38*N.y)+g_gnd*(.5-.5*N.y));  // sky/ground ambient, as in 04
  NORMAL=normalize((VIEW_MATRIX*vec4(N,0.)).xyz);
  ROUGHNESS=(float(m)+.5)/16.;  // material class for the post pass
}

void light(){
  float nl=max(dot(NORMAL,LIGHT),0.);
  if(LIGHT_IS_DIRECTIONAL)DIFFUSE_LIGHT+=g_sun*nl*ATTENUATION;  // sun colour x intensity comes from the preset; ATTENUATION carries the engine shadow
  else{vec3 l=LIGHT_COLOR*ATTENUATION*(nl*1.7+.12)*g_lamp;  // lamps and tail lamps: engine spot/omni lights, 04's falloff shape
    if(LIGHT_COLOR.g>.4*LIGHT_COLOR.r){  // sodium street lamp: near-monochrome, so surface colour mostly turns to brightness (red tail lamps keep colour)
      vec3 a=max(ALBEDO,vec3(1e-3));l*=mix(vec3(1.),vec3(dot(a,vec3(.3,.59,.11)))/a,.75);}
    DIFFUSE_LIGHT+=l;}
}
