// One shader for every surface. Flat base colour + per-material pixel detail, seasons and snow (as in 04's lighting pass),
// lit by Godot's own lights through a custom light(): sun with engine shadows; lamps as engine spot lights in Forward+.
// Mobile allows only 8 spot lights per object, so there (g_shader_lamps) the 24 nearest lamps are lit here instead, as in 04.
// Glass sky-mirror and wet-road/water reflections are also done here, where the material is known.
shader_type spatial;
render_mode cull_disabled, specular_disabled;

global uniform float g_cover;
global uniform vec2 g_cloud_off;  // metres the deck has drifted with the wind
global uniform vec3 g_sun_dir;
global uniform vec3 g_o;  // what is drawn lies this far from its place in the world (main.gd _near_zero): added wherever the place itself counts, as in a pattern
uniform int cls = 4;
uniform bool instanced = false;  // colour from per-instance custom data instead of vertex colour
uniform bool is_line = false;

global uniform vec3 g_amb;
global uniform vec3 g_gnd;
global uniform vec3 g_bounce;  // sunlight bounced off the ground (atmosphere.gd)
global uniform vec3 g_sun;
global uniform float g_pigment;  // --pigment (Experiment, #229): how far the sun and the blue sky change a surface's pigment instead of only tinting it; 0 off
global uniform float g_lamp;
global uniform vec3 g_grass;
global uniform vec3 g_leaf_a;
global uniform vec3 g_leaf_b;
global uniform float g_gm;
global uniform float g_lm;
global uniform float g_bare;
global uniform float g_snow;
global uniform float g_pxk;
global uniform float g_fjall;  // 1 above the tree line
global uniform float g_win;
global uniform float g_tail_on;
global uniform vec3 g_sky_hor;
global uniform vec3 g_sky_top;
global uniform vec3 g_lamp_col;
global uniform float g_lamp_i;
global uniform float g_shops_lit;  // shop interiors only (Atmosphere.shops_lit)
global uniform float g_wet;
global uniform float g_fx;
global uniform float g_shader_lamps;
global uniform float g_parch;  // grass gone to straw in a long heat, in patches (atmosphere.gd)
global uniform float g_rime;  // hoarfrost on twigs, leaves and grass in hard cold (atmosphere.gd)
global uniform float g_frost;  // frost on parked cars' glass (atmosphere.gd): cold seasons, nights and mornings
global uniform vec4 g_ibl_r;  // the sky as light, first order per colour channel: mean, then direction (atmosphere.gd _ibl)
global uniform vec4 g_ibl_g;
global uniform vec4 g_ibl_b;
global uniform vec2 g_wind;  // the wind now, m/s on x, z (atmosphere.gd): crowns and bushes sway with it
global uniform vec4 g_drift;  // metres the wind has carried things over x, z; the crowns' swing; the gust now (atmosphere.gd blow)
global uniform float g_dew;  // dew on the grass, 0..1 (atmosphere.gd): clear, mild mornings
global uniform float g_stakes;  // 1 while the snow stakes are out (atmosphere.gd)
global uniform vec2 g_yule;  // Christmas lights (yule.gd): the share of the houses that have theirs up, and of those the share lit now (atmosphere.gd)
global uniform float g_dirt;  // how dirty the season leaves the cars (atmosphere.gd SEASONS dirt): dust in summer, mud and road salt in the cold months
global uniform float g_puddle;  // the ground's wetness after rain (atmosphere.gd moist): puddles on roads and gravel
global uniform float g_rain;
global uniform float g_ditch;  // how much water stands in the ditches (atmosphere.gd ditches): 0 none, 1 a wet spring
global uniform sampler2D g_flow : filter_linear, repeat_disable;  // the rivers' flow / 1.5 m/s around .5 (world_view.gd _flow_image)
global uniform vec4 g_flow_rect;  // its corner x, z and 1/width, 1/depth in metres; zero: no flowing water
global uniform sampler2D g_shore : filter_linear, repeat_disable;  // the ground's distance from the water / 5 m (world_view.gd _shore_image)
global uniform sampler2D g_level : filter_nearest, repeat_disable;  // the height of the water nearest to it, on the same grid
global uniform vec4 g_shore_rect;  // the water grid's corner x, z and 1/width, 1/depth; zero: no water
uniform vec3 L[24];  // nearest lamp heads, set per frame (global uniforms cannot be arrays)
uniform vec3 TL[4];  // lit tail lamps
uniform vec3 HP[4];  // headlights of moving cars (traffic.gd): where they are, which way they point
uniform vec3 HD[4];  // twice as long: the car one drives
uniform sampler2D ao_map : filter_linear_mipmap, repeat_disable;  // this tile's sky-light map (world_view.gd _ao_image): R what stands there over the ground /25.5 m; G a house's base mod 51.2 m (1: a crown)
uniform vec4 ao_rect;  // its corner x, z and 1/width, 1/depth in metres; zero: none
uniform sampler2D foot_map : filter_nearest, repeat_disable;  // the fjäll's stones, elsewhere trees, posts and what else stands on the ground (world_view.gd _foot_image): in each cell of 4 m the three biggest that reach it, middle and radius, one map under the other
uniform vec4 foot_rect;  // the map's corner x, z, its width and depth in cells; zero: none
uniform int SN=0;  // lit signs and filling stations near the camera (signs.gd): place and height over the ground; colour and reach
uniform vec4 SG[12];
uniform vec4 SH[12];
uniform vec4 WN[32];  // nearest lit ground-floor windows: centre, outward angle (main.gd); an angle of 10 or 11 is a string of Christmas lights, warm or cold, that shines all round
uniform sampler2D field_map : filter_linear, repeat_disable;  // this tile's arable land (generator.gd _fields): 1 on the land cover's arable points
uniform vec4 field_rect;  // its corner x, z and 1/width, 1/depth in metres; zero: no fields
uniform vec4 FP[128];  // the parcels' seeds: x, z, crop (Crops.NAMES), row angle; a point belongs to the nearest
uniform int FPN = 0;
global uniform sampler2D g_crops : filter_nearest;  // each crop's state on the day (crops.gd image)
const int BAYER[16]=int[](0,8,2,10,12,4,14,6,3,11,1,9,15,7,13,5);
const vec3 win_col=vec3(.949,.831,.580);
const vec3 tail_col=vec3(1.,.2,.14);
const float TANA=.62;
uniform float sward_far=36.;  // further ahead at the wheel (sward.gd)
const float SWARD_R=36.;  // the standing crop is drawn as blades this far (sward.gd R)
const float AO_K=.8;  // how dark the sky light gets where the houses and crowns hide all of the sky
const float LAMP_H=5.95,TAIL_H=.72;  // lamp and tail-lamp height above their ground (generator.gd); the ground under one is y minus this

varying vec3 wp;
varying vec4 col;
varying vec3 lp;  // a trunk: the place on it in metres from the tree's foot (bark). Car glass (cls 15): the vertex and the camera in car space, for the cabin seen through the pane
varying vec3 lc;
varying float car_h;  // a car's or tree's own number from where it stands (glass frost, bark)
varying vec3 ls;  // the sun's direction in the same (stretched) car space

float h1(vec2 p){return fract(sin(dot(p,vec2(127.1,311.7)))*43758.5453);}
float vn(vec2 x){vec2 i=floor(x),f=fract(x);f=f*f*(3.-2.*f);return mix(mix(h1(i),h1(i+vec2(1,0)),f.x),mix(h1(i+vec2(0,1)),h1(i+1.),f.x),f.y);}
// how hard it blows at q now, 0 a lull .. 1 the middle of a gust: patches some 20 m across that travel with the wind (g_drift), swelling with the
// gust one hears. shortcut: the patches jump once when g_drift wraps, after hours of one wind; make the noise periodic if that is ever seen
float gusts(vec2 q){q-=g_drift.xy;return smoothstep(.35,.75,vn(q*.055)*.65+vn(q*.16+7.3)*.35)*mix(.55,1.,g_drift.w);}
float wind_k(){return clamp(length(g_wind)/6.,.15,1.6);}  // the weather's wind as a strength: 1 at 6 m/s
vec2 wind_dir(){float sp=length(g_wind);return sp>.1?g_wind/sp:vec2(1.,0.);}
// the cloud deck, shared by the sky (post.gdshader) and cloud shadows (world.gdshader): two layers drifting at different speeds, so shapes change
const float DECK=1500.;
float cloud(vec2 w,float soft){vec2 q=(w-g_cloud_off)/DECK,q2=(w-g_cloud_off*1.7-vec2(g_cloud_off.y,-g_cloud_off.x)*.35)/DECK;
  float n=vn(q*vec2(.9,4.5))*.6+vn(q2*vec2(2.2,11.))*.4,th=mix(.84,.3,g_cover);return smoothstep(th-soft,th+.2+soft,n);}  // soft: a wider edge (shadows on the ground are blurred by the sun's size)
float h3(vec3 p){return fract(sin(dot(p,vec3(127.1,311.7,74.7)))*43758.5453);}
float drops(vec2 q,float t){  // raindrops ringing out on still water: in each 0.5 m cell now and then a ring widens and fades
  vec2 c=floor(q*2.);float h=h1(c),ph=fract(t*1.1+h);vec2 o=(c+.2+.6*vec2(h1(c+3.1),h1(c+7.7)))*.5;
  return (1.-smoothstep(0.,.02,abs(length(q-o)-ph*.22)))*(1.-ph)*step(h1(c+1.3),.7);}
vec2 flow(vec2 q){  // m/s the river runs at q (world_view.gd _flow_image), still where frozen in deep winter; post.gdshader has the same
  vec2 u=(q-g_flow_rect.xy)*g_flow_rect.zw;
  return g_flow_rect.z>0.&&u.x>0.&&u.x<1.&&u.y>0.&&u.y<1.?(textureLod(g_flow,u,0.).rg-.5)*3.*(1.-step(.6,g_snow)):vec2(0.);}
float shore(vec2 q){  // metres from the water's edge, up to 5
  vec2 u=(q-g_shore_rect.xy)*g_shore_rect.zw;
  return g_shore_rect.z>0.&&u.x>0.&&u.x<1.&&u.y>0.&&u.y<1.?textureLod(g_shore,u,0.).r*5.:5.;}
vec2 wsurf(vec2 q,float t){  // the water's drifting patches and its ripple lines (0/1) at q
  return vec2(vn(q*.35+vec2(t,t*.6))*.6+vn(q*vec2(1.4,2.1)-vec2(t*1.6,t*.3))*.4,smoothstep(.55,.6,vn(vec2(q.x*.8+q.y*.3,q.y*3.)+vec2(0.,t*2.))));}
float vn3(vec3 x){vec3 i=floor(x),f=fract(x);f=f*f*(3.-2.*f);
  return mix(mix(mix(h3(i),h3(i+vec3(1,0,0)),f.x),mix(h3(i+vec3(0,1,0)),h3(i+vec3(1,1,0)),f.x),f.y),
             mix(mix(h3(i+vec3(0,0,1)),h3(i+vec3(1,0,1)),f.x),mix(h3(i+vec3(0,1,1)),h3(i+1.),f.x),f.y),f.z);}
// each pattern fades out once its period is under ~1.5 pixels
vec3 pigment(vec3 a,vec3 hue,float k){  // the same lightness in a colour turned toward hue (sRGB numbers, as everywhere here)
  const vec3 W=vec3(.3,.59,.11);float l=dot(a,W);vec3 c=a-l,h=hue*l/max(dot(hue,W),1e-3)-l;
  k*=1.-.8*smoothstep(.12,.4,length(c)/max(l,.05))*max(-dot(normalize(c+1e-4),normalize(h+1e-4)),0.);  // a strong colour stands against its opposite: an ochre wall in blue shade stays ochre
  vec3 d=mix(c,h,k);
  return max(l+d*clamp(length(c)/max(length(d),1e-4),1.,1.5),0.);}  // turned, not greyed: grass and brick keep most of their strength
float fd(float per,float px){return smoothstep(per*.75,per*.35,px);}
// Old utility cuts, anchored in world metres. Keep the seams out of the paint and pavement.
// One candidate per 10 m cell. Jitter leaves room for the longest cut within its own cell.
float repair(vec2 p,float px){
  vec2 cell=floor(p*.1);
  float pick=h1(cell+vec2(57.,19.));
  if(pick>.30)return 1.;
  vec2 q=p-(cell*10.+vec2(3.0,3.0)+4.*vec2(h1(cell+11.),h1(cell+29.)));
  if(pick<.15)q=q.yx;
  q.y+=q.x*(fract(pick*47.)-.5)*.44;
  vec2 edge=abs(q)-vec2(.90+fract(pick*13.)*.90,.31+fract(pick*23.)*.40);
  float d=max(edge.x,edge.y);
  if(d>.15)return 1.;
  d+=(vn(p*6.)-.5)*.065;
  float aa=max(.009,px);
  float fill=1.-smoothstep(-aa,aa,d);
  float tar=(1.-smoothstep(.012,.024+aa,abs(d)))*fd(.052,px);
  return 1.-(.16+.09*fract(pick*37.))*fill-.18*tar;
}

// Asphalt of a carriageway, from what generator.gd _wear() packed in its vertices: c.r the age, c.g the direction, c.b how patched, c.a the place across.
// New: near black, even, with the seam between the two lanes. Old: bleached and speckled, dark wheel tracks, crumbling edges, cracks and patches
float grain(vec2 p,float px){  // stones in the surface, about 0: mottles of 40 and 12 cm, then single stones of 2-3 cm close up; each layer turned its own way, so no grid shows
  vec2 a=mat2(vec2(.80,.60),vec2(-.60,.80))*p,b=mat2(vec2(.39,.92),vec2(-.92,.39))*p,c=mat2(vec2(.96,-.28),vec2(.28,.96))*p;
  float g=(vn(a*2.4)-.5)*.5;
  if(px<.09)g+=(vn(b*8.3+vn(a*5.)*1.5)-.5)*.6*fd(.12,px);
  if(px<.019)g+=(smoothstep(.62,.85,vn(c*41.))-smoothstep(.62,.85,vn(b*37.+9.)))*.9*fd(.025,px);
  return g;}

// grass, 0..1: clumps of 3 and .6 m, tufts of 15 cm, and short blades lying every way within them
float turf(vec2 p,float px){
  vec2 a=mat2(vec2(.80,.60),vec2(-.60,.80))*p,b=mat2(vec2(.39,.92),vec2(-.92,.39))*p;float g=vn(a*.35)*.45;
  if(px<.45)g+=vn(b*1.7)*.35*fd(.6,px);
  if(px<.105){float bl=0.;  // finer than a pixel further off
    if(px<.0375){float an=vn(a*1.3+4.)*6.3;bl=(vn(vec2(dot(p,vec2(cos(an),sin(an)))*7.,dot(p,vec2(-sin(an),cos(an)))*30.))-.5)*1.7*fd(.05,px);}
    g+=(.5+(vn(a*6.5+vn(b*3.)*1.5)-.5)*1.5+bl)*.2*fd(.14,px);}
  return g;}
float clumps(float g){return mix(.74,1.,smoothstep(.33,.39,g))*mix(1.,1.2,smoothstep(.59,.65,g));}

// gravel: loose stones of 3-7 cm, each its own shade, with dark gaps between
float stones(vec2 p,float px){
  float k=fd(.06,px);if(k<=0.)return 1.;
  vec2 q=p*19.+vn(p*3.)*2.,c=floor(q);float d1=9.,d2=9.,shade=0.;
  for(int j=-1;j<2;j++)for(int i=-1;i<2;i++){vec2 o=c+vec2(float(i),float(j));vec2 v=o+.15+.7*vec2(h1(o),h1(o+31.))-q;float d=dot(v,v);
    if(d<d1){d2=d1;d1=d;shade=h1(o+73.);}else d2=min(d2,d);}
  return 1.+k*((shade-.5)*.26-.17*(1.-smoothstep(.05,.22,sqrt(d2)-sqrt(d1))));}

// a stream's stones, round and loose: shingle, fist-sized ones over it, here and there one as big as a head. much: 1 lies thick, towards 0 one here
// and there. Brightness, how much of the ground they hide, and the way the surface leans (x, z)
vec4 cobbles(vec2 p,float much,float px,out vec3 tone){
  tone=vec3(1.);
  vec4 b=vec4(.72+.3*(vn(p*23.)-.5)*fd(.05,px),smoothstep(.45,.95,much),0.,0.);
  for(int k=0;k<3;k++){float s=k==0?7.:k==1?3.2:1.3,on=fd(.8/s,px);if(on<=0.)continue;
    vec2 q=p*s+float(k)*17.,c=floor(q);
    for(int j=-1;j<2;j++)for(int i=-1;i<2;i++){vec2 o=c+vec2(float(i),float(j));float h=h1(o+3.);if(h>(k==2?.4:.8)*much)continue;
      float an=h*40.;vec2 v=q-o-.2-.6*vec2(h1(o),h1(o+31.)),e=vec2(v.x*cos(an)+v.y*sin(an),(v.y*cos(an)-v.x*sin(an))*1.35);
      float d=length(e)/(.3+.25*h1(o+57.));
      if(d<1.){float r=h1(o+91.);tone=mix(tone,r<.3?vec3(.6,.62,.62):r<.7?vec3(1.):r<.87?vec3(1.,.92,.84):vec3(1.25,1.2,1.12),on);b=mix(b,vec4((.75+.45*h1(o+73.))*(1.-.2*d*d*d),1.,normalize(v+1e-4)*d*d*.9),on);}else b.x*=1.-.25*on*smoothstep(1.3,1.,d);}}
  return b;}

// The fjäll's loose stones (fjall_generator.gd _rock_at). One growth of lichen in some of the cells of a grid, whole inside its cell so no neighbour is asked:
// 0 in its middle, 1 at its rim
const mat3 TURN=mat3(vec3(.36,.48,-.8),vec3(-.8,.6,0.),vec3(.48,.64,.6));  // noise laid askew, or its cells show on level faces
float lichen(vec3 p,float size,float share,float px){
  vec3 q=TURN*p/size,c=floor(q);if(h3(c+7.)>share)return 9.;
  return length(q-c-.38-.24*vec3(h3(c),h3(c+3.),h3(c+5.)))/(.12+.24*h3(c+11.))+(vn3(p*70.)-.5)*.55*fd(.02,px)+(vn3(p*27.)-.5)*.7+(vn3(p*9.)-.5)*.5;}
vec3 bed(float id){return normalize(vec3(sin(id*40.)*.5,1.,cos(id*57.)*.5));}  // across the rock's bedding
float layers(vec3 p,float id){return dot(p,bed(id))+(vn3(TURN*p*1.3+id*9.)-.5)*.3;}
float sheets(vec3 p,float id){float s=layers(p,id);return s*9.+vn(vec2(s*5.,id*30.))*3.;}  // some thick, some thin
float crack(vec3 p,float id){  // joints: straight, in two sets across each other, here and there one
  vec3 b=bed(id),u=normalize(cross(b,vec3(cos(id*91.),.3,sin(id*91.)))),w=normalize(cross(b,u)+b*.35);float r=0.,n=(vn3(p*2.3)-.5)*.16+(vn3(p*9.)-.5)*.03;
  for(int i=0;i<2;i++){float x=dot(p,i==0?u:w)*(i==0?1.1:.8)+n+id*7.,f=floor(x+.5);float on=step(.45,h1(vec2(f,id+float(i))))*smoothstep(.35,.5,vn3(p*.9+f*3.));
    r=max(r,on*(1.-smoothstep(.0,.028,abs(x-f-(h1(vec2(f,id+4.))-.5)*.5))));}
  return r;}
float relief(vec3 p,int kind,float id){  // the surface's height, in metres or so
  vec3 q=TURN*p;float h=(vn3(q*2.1)*.16+vn3(q*5.3)*.07+vn3(p*13.)*.028)*(kind==1?.6:1.)-.05*crack(p,id);
  if(kind==2){float s=sheets(p,id);h+=.05*(h1(vec2(floor(s),id))+smoothstep(.0,.3,fract(s))*smoothstep(.3,.6,vn3(q*1.9+floor(s)*3.)));}  // broken edges of the sheets
  return h;}
vec3 rock(inout vec3 N,vec3 P,vec3 c,int kind,float id,float px){  // c: from the stone's middle, metres
  vec3 q=TURN*P;float k=fd(.09,px),s=layers(P,id),g=vn3(q*1.7+id*5.)*.65+vn3(q*5.1)*.35,fine=(vn3(q*95.)*.6+vn3(q.zxy*41.)*.6-.6)*1.5*fd(.025,px),h=relief(P,kind,id);vec3 a;
  if(kind==0)a=mix(vec3(.335,.35,.35),vec3(.43,.385,.33),smoothstep(.5,.72,g)*.8)*(1.+.5*fine);  // dolerite, amphibolite: near black, brown where it weathers
  else if(kind==1)a=mix(vec3(.5,.495,.48),vec3(.34,.345,.35),smoothstep(.42,.62,vn(vec2(s*13.,id*50.))*.7+vn(vec2(s*37.,id*20.))*.3)*(.35+.5*g))*(1.+.45*fine);  // gneiss: light and dark bands that come and go
  else if(kind==2)a=mix(vec3(.45,.455,.44),vec3(.41,.345,.275),smoothstep(.5,.72,vn(vec2(s*6.,id*50.))*.45+g*.55))*(1.+.6*fine);  // mica schist: silver, rust between the sheets
  else a=mix(vec3(.6,.585,.55),vec3(.54,.475,.415),smoothstep(.5,.72,g))*(1.+.25*fine);  // quartzite: pale, rust where water has run
  a*=.55+.75*smoothstep(.05,.24,h/(kind==1?.6:1.));  // dark in the hollows, worn pale on what stands out
  a*=1.-.6*crack(P,id)*fd(.05,px);
  float up=N.y,old=fract(id*13.7),dry=smoothstep(.4,1.6,shore(P.xz)),foot=1.-smoothstep(-.1,.25,c.y+(vn3(q*4.)-.5)*.3);
  if(k>0.){float e=.012;vec3 d=vec3(relief(P+vec3(e,0.,0.),kind,id),relief(P+vec3(0.,e,0.),kind,id),relief(P+vec3(0.,0.,e),kind,id))-h;
    d/=e;N=normalize(N-(d-N*dot(N,d))*k*min(1.3,1.5/max(length(d),1e-3)));}
  float air=dry*smoothstep(-.35,.35,up)*k,thick=smoothstep(.3,.68,vn3(q*1.1+id*17.))*(.35+.9*old);  // what grows on it: not under it, not where the stream washes it; in crowds, more on some stones
  if(air>0.){float t=min(lichen(P,.62,.55*thick,px),lichen(P+3.,.3,.75*thick,px));a=mix(a,vec3(.56,.58,.54)*(.8+.3*smoothstep(.3,1.,t)),air*(1.-smoothstep(.85,1.,t))*.75);  // grey crusts, palest at the rim
  t=lichen(P+5.,.26,(kind==0?.8:.5)*(1.1-thick)*old,px);a=mix(a,vec3(.095,.09,.082),air*(1.-smoothstep(.8,1.,t))*.85);  // black rock tripe
  t=min(min(lichen(P+9.,.4,.7*thick,px),lichen(P+13.,.2,.85*thick,px)),lichen(P+15.,.1,.6*thick,px));
  a=mix(a,mix(vec3(.5,.53,.21)*(.75+.5*vn3(P*33.)),vec3(.13,.13,.08),max(.75*smoothstep(.86,1.,t),.8*smoothstep(.62,.72,vn3(P*80.))*fd(.02,px))),air*(1.-smoothstep(.95,1.05,t)));  // map lichen: yellow-green, black at the rim and in dots
  if(fract(id*29.3)>.8){t=lichen(P+17.,.2,.8*thick,px);a=mix(a,vec3(.66,.35,.1),air*smoothstep(.2,.7,up)*(1.-smoothstep(.8,1.,t)));}}  // orange, where birds sit
  float m=vn3(q*1.6+id*3.)*.6+vn3(q*3.9)*.3+vn3(P*12.)*.16-h*.9+.3*up+.32*foot-.12*N.z+.22*fract(id*7.9);  // moss: in hollows on top, at the foot and on the north side
  m=smoothstep(.8,.9,m)*dry*smoothstep(-.3,.1,up);
  a=mix(a,mix(vec3(.27,.31,.13),vec3(.46,.48,.29),vn3(q*5.+id))*(.7+.55*mix(.5,vn3(P*38.),fd(.03,px))),m);
  N=normalize(mix(N,normalize(N+vec3(vn3(P*17.)-.5,.5,vn3(P.zxy*17.)-.5)),m*k));
  return a*(1.-.45*foot*(1.-m))*mix(.62,1.,dry);}  // earthy at the foot, dark where it is wet

// A gravel road (generator.gd _wear_gravel; s the place across it, -1..1): two tracks packed smooth and pale by the wheels, coarse loose stones between them and
// along the edges, where the grass comes in
vec3 gravel_road(vec3 gd,vec2 p,float s,float px){  // gd: the ground beside it (generator.gd _verge_colours)
  vec3 a=vec3(.639,.549,.42);
  float u=abs(s)+(vn(p*.35)-.5)*.07,loose=smoothstep(.12,.25,abs(u-.34)+(vn(p*2.3)-.5)*.1);
  a*=mix(vec3(1.1,1.08,1.05),vec3(.92,.88,.82),loose)*(1.+grain(p,px)*mix(.16,.42,loose))*(.93+.14*vn(p*.7));
  a*=mix(mix(1.,stones(p*1.5,px*1.5),.25),stones(p*1.15,px*1.15),loose);
  float d=u-.8+((vn(p*.55)-.5)*.24+(vn(p*2.3)-.5)*.3+(vn(p*11.)-.5)*.14)*(1.-smoothstep(.88,1.,u));  // the last bit is all grass, so the drawn edge cannot be seen
  gd=mix(gd,g_grass*(dot(gd,vec3(.3,.59,.11))/.32),g_gm)*clumps(turf(p,px));return mix(a,gd,smoothstep(-.03,.09,d));}

float mend(vec2 q,vec2 size,float chance,float px){  // one patch in some cells of `size` metres along and across: darker and smoother, with a tar edge
  vec2 cell=floor(q/size);if(h1(cell+19.)>chance)return 1.;
  vec2 h=size*(.16+.26*vec2(h1(cell+3.),h1(cell+7.))),o=(fract(q/size)-.5)*size-(size*.5-h)*(2.*vec2(h1(cell+11.),h1(cell+13.))-1.)*.8;
  float d=max(abs(o.x)-h.x,abs(o.y)-h.y)+(vn(q*5.)-.5)*.05,aa=max(.01,px);
  return 1.-(.2+.16*h1(cell+17.))*(1.-smoothstep(-aa,aa,d))-.2*(1.-smoothstep(.015,.03+aa,abs(d)))*fd(.06,px);}

// One stone of a laid way at q (metres across, along): x how high its top stands here (0 the joint, 1 the crown), yz which stone.
// Cobbles: rounded, 12-18 cm, each its own width, in courses that wander (w). Setts (z their size): sawn, an even running bond
vec3 stone(vec2 q,vec2 z,float w){
  if(z.x>0.){float y=q.y/z.y,r=floor(y),x=q.x/z.x+mod(r,2.)*.5,c=floor(x);
    float e=min((.5-abs(x-c-.5))*z.x,(.5-abs(y-r-.5))*z.y);  // metres to the middle of the nearest joint
    return vec3(smoothstep(.002,.012,e)*(.88+.12*h1(vec2(c+5.,r))),c,r);}
  float y=q.y/.13+w,r=floor(y),x=q.x/(.12+.06*h1(vec2(r,3.)))+h1(vec2(r,9.))*7.,c=floor(x),f=x-c,e0=(h1(vec2(c,r))-.5)*.36,e1=1.+(h1(vec2(c+1.,r))-.5)*.36;
  if(f<e0){c-=1.;f+=1.;e1=1.+e0;e0=(h1(vec2(c,r))-.5)*.36;}
  else if(f>e1){c+=1.;f-=1.;e0=e1-1.;e1=1.+(h1(vec2(c+1.,r))-.5)*.36;}
  vec2 u=abs(vec2(((f-e0)/(e1-e0)-.5)*2.,(y-r-.5)*2.));float d=(u.x*u.x*u.x+u.y*u.y*u.y);
  return vec3(pow(max(0.,1.-d*1.03),.4)*(.8+.2*h1(vec2(c+5.,r))),c,r);}

// A way or square laid with stones (generator.gd _loose; c.r the direction, c.g the kind). Close by they have depth: the eye's ray is followed down
// between them, so a stone hides the joint behind it, each is lit by its own slope (N), and its edge throws a shadow into the joint
vec3 laid(vec4 c,vec3 P,vec3 V,float px,inout vec3 N){
  bool sett=c.g>.25;vec2 size=!sett?vec2(0.):c.g>.75?vec2(.21,.14):vec2(.1);vec2 p=P.xz,t=vec2(cos(c.r*PI),sin(c.r*PI)),n=vec2(-t.y,t.x);float k=fd(sett?size.y*2.1:.3,px),big=.88+.24*vn(p*.45);
  vec3 mean=(sett?vec3(.465,.46,.45):vec3(.4,.392,.376))*big;if(k<=0.)return mean;
  vec2 q=vec2(dot(p,n),dot(p,t));float w=sett?0.:(vn(p*.8)-.5)*.9,deep=sett?.012:.028,near=smoothstep(.03,.012,px)*(1.-smoothstep(.2,.7,g_snow));
  vec3 o=stone(q,size,w);
  if(near>0.){vec2 v=-vec2(dot(V.xz,n),dot(V.xz,t))/max(V.y,.22)*deep*near;float z=1.,was=0.;
    for(int i=0;i<10&&o.x<z;i++){was=z-o.x;z-=.1;o=stone(q+v*(1.-z),size,w);}
    if(o.x>z)z+=.1*(o.x-z)/max(o.x-z+was,1e-3);
    o=stone(q+v*(1.-z),size,w);  // where the ray met the stone, between the last two steps
    q+=v*(1.-z);}
  float slope=fd(sett?size.y*1.4:.2,px)*(1.-smoothstep(.2,.7,g_snow)),e=max(.006,px*.7);
  if(slope>0.){vec2 g=(vec2(stone(q+vec2(e,0.),size,w).x,stone(q+vec2(0.,e),size,w).x)-o.x)/e*deep;
    g*=min(1.,1.1/max(length(g),1e-3))*.75*slope;N=normalize(N-vec3(n.x*g.x+t.x*g.y,0.,n.y*g.x+t.y*g.y));}
  float sh=0.;if(near>0.&&g_sun_dir.y>.02){vec2 s=vec2(dot(g_sun_dir.xz,n),dot(g_sun_dir.xz,t))/max(g_sun_dir.y,.25)*deep;
    for(int i=1;i<4;i++){float f=float(i)*.3*(1.-o.x);sh=max(sh,smoothstep(.02,.25,stone(q+s*f,size,w).x-o.x-f));}}
  float h=h1(o.yz+vec2(17.,0.)),u=h1(o.yz+vec2(0.,29.)),moss=vn(p*.3+5.)*.7+vn(p*2.1)*.3;
  vec3 a=(sett?mix(vec3(.44,.437,.43),vec3(.53,.523,.51),h):mix(vec3(.385,.38,.37),vec3(.52,.51,.49),h))*big*(1.+grain(q,px)*(sett?.12:.18));  // each its own granite, a few red, a few dark
  a=u>.89?a*vec3(1.03,.94,.89):u<.09?a*.84:a;
  vec3 jo=sett?mix(vec3(.33,.32,.3),vec3(.25,.29,.17),smoothstep(.62,.75,moss)):mix(vec3(.31,.29,.255),vec3(.24,.3,.14),smoothstep(.5,.68,moss));
  a=mix(jo,a,smoothstep(.04,sett?.5:.3,o.x))*mix(sett?.8:.72,1.05,smoothstep(0.,.75,o.x))*(1.-.45*sh*near);
  return mix(mean,a,k);}

vec3 road_surface(vec4 c,vec2 p,float px){
  float age=c.r,an=c.g*PI;vec2 t=vec2(cos(an),sin(an)),q=vec2(dot(p,t),dot(p,vec2(-t.y,t.x)));
  bool wide=c.a>.475;float u=abs(c.a-(wide?.725:.225))/.2,old=smoothstep(.25,.8,age);
  vec3 a=mix(vec3(.204,.212,.227),vec3(.533,.522,.478),clamp(age+(vn(p*.22)-.5)*.22*old,0.,1.));
  float w=(vn(q*vec2(.15,1.3))-.5)*.06,d=wide?min(abs(u+w-.3),abs(u+w-.7)):abs(u+w-.36);  // wheel tracks, wandering a little
  a*=1.-(.05+.19*old)*(1.-smoothstep(.05,wide?.13:.19,d));
  a*=1.+.12*old*smoothstep(.86,.97,u+(vn(p*1.7)-.5)*.12);  // grit along the edge
  if(wide)a*=1.-.22*(1.-old)*(1.-smoothstep(.0,.012,u))*fd(.06,px);
  a*=mend(q,vec2(7.,2.3),c.b*old*.3,px)*mend(q+vec2(5.,1.),vec2(31.,3.1),c.b*old*.22,px);
  if(px<.05){float k=abs(vn(p*2.1+vec2(0.,vn(p*.4)*3.))-.5);
    a*=1.-(1.-smoothstep(.005,.017+px,k))*step(.7-.2*old,vn(p*.3+3.))*.3*old*fd(.05,px);}
  return a*(1.+grain(p,px)*(.1+.16*old));}

// A roof nobody has seen to, worn 0..1: soot and algae in streaks down the slope, then lichen and cushions of moss, most on the side away from the sun.
// Sheet metal grows little: its paint fades and flakes, and rusts there and along the seams
vec3 shabby_roof(vec3 a,vec3 P,vec3 N,float s,bool metal,float worn,float px){
  float shade=clamp(.5-N.z*1.1,0.,1.),big=vn3(P*.55),streak=vn(vec2(s*2.7,P.y*.35))*.6+vn(vec2(s*9.,P.y*.8+5.))*.4*fd(.11,px);  // north is -z
  a*=1.-worn*(.18+.5*smoothstep(.45,.75,streak));
  if(metal&&a.g>a.r*1.15){  // copper: verdigris run pale down the slope, and brown where it is still coming
    a=mix(a,vec3(.47,.62,.54),worn*.9*smoothstep(.45,.8,vn(vec2(s*3.3+4.,P.y*.3))));
    return mix(a,vec3(.27,.23,.17),worn*.8*smoothstep(.55,.85,big*.6+streak*.5));}
  if(metal){
    a=mix(a,vec3(dot(a,vec3(.33)))*1.25+.05,worn*.4*big);
    float f=vn(vec2(s*5.,P.y*3.))*.6+vn(vec2(s*17.,P.y*11.))*.4*fd(.08,px)+.22*step(fract(s/.55),.16);
    a=mix(a,vec3(.40,.22,.13)*(.7+.6*vn(vec2(s*13.,P.y*9.))),smoothstep(.0,.05,f-(1.02-.5*worn)));
    return a;}
  a=mix(a,vec3(.27,.31,.2),worn*shade*.45*smoothstep(.3,.7,big));  // a green film
  float c=vn3(P*2.1)*.5+vn3(P*6.5)*.32*fd(.15,px)+h3(floor(P*15.))*.18*fd(.066,px)+(big-.5)*.5;
  c+=.09*step(fract(P.y/.2),.35)*fd(.2,px);  // it sits in the laps between the rows
  float mo=smoothstep(0.,.03,c-(.98-worn*(.2+.24*shade)));
  a=mix(a,mix(vec3(.24,.29,.11),vec3(.42,.44,.17),vn3(P*8.))*(.8+.4*h3(floor(P*15.+3.))),mo*.95);
  float li=step(.955-.03*worn,h3(floor(P*9.+7.)))*step(.45,big)*worn*fd(.11,px)*(1.-mo);
  return mix(a,vec3(.62,.62,.5),li*.75);}
// A wooden fence nobody has painted, y above its foot: the paint flakes off to grey wood, first at the boards' ends, and algae climb from the grass
vec3 shabby_fence(vec3 a,vec3 P,vec3 N,float s,float y,float worn,float px){
  float ends=max(smoothstep(.3,0.,y),smoothstep(.7,.95,y)),n=vn(vec2(s*31.,P.y*7.))*.55+vn(vec2(s*67.+3.,P.y*23.))*.45*fd(.04,px)+(vn(P.xz*.8)-.5)*.3;
  vec3 wood=vec3(.46,.43,.38)*(.75+.5*vn(vec2(s*90.,P.y*4.)));
  a=mix(a,wood,smoothstep(0.,.05,n-(1.02-.55*worn-.2*ends*worn))*fd(.12,px*.6));
  float al=clamp(worn*(.25+.75*smoothstep(.75,.05,y+(vn(vec2(s*6.,P.y*3.))-.5)*.5)+.25*step(N.z,0.)),0.,1.);
  return mix(a,a*vec3(.55,.66,.4),al*.85);}

vec3 detail(vec3 a,int m,vec3 P,vec3 N,float px,float al){
  bool wallS=abs(N.y)<.35;vec2 tg=normalize(vec2(-N.z,N.x)+1e-4);float s=dot(P.xz,tg);
  if(m==6&&al<.75){  // horizontal boards (vertex alpha .5, generator.gd): each board's lower edge laps over the next and shades it
    float bd=floor(P.y/.16);a*=1.+(h1(vec2(bd,2.))-.5)*.1*fd(.16,px);
    a*=1.-step(fract(P.y/.16),.16)*.24*fd(.16,px);
  }
  else if(m==6){  // vertical board cladding
    float bd=floor(s/.2);a*=1.+(h1(vec2(bd,1.))-.5)*.12*fd(.2,px);
    a*=1.-step(fract(s/.2),.18)*.22*fd(.2,px);
    if(al>1.01)a=shabby_fence(a,P,N,s,lp.y,al-1.,px);
  }
  else if(m==7){  // brick courses
    float row=floor(P.y/.16),u=s/.5+mod(row,2.)*.5,k=fd(.16,px);
    a*=1.+(h1(vec2(floor(u),row))-.5)*.22*k;
    float j=max(step(fract(u),.08),step(fract(P.y/.16),.16))*k;
    if(al>.75)a=mix(a,vec3(.62,.6,.56),j*.55);
    else a*=(1.-j*.2)*(1.+(vn3(P*.6)-.5)*.3+(vn3(P*4.)-.5)*.14*fd(.25,px));}  // alpha .5 (churches.gd rough): brick under a red wash, its joints only shadows, the wash worn uneven
  else if(m==8&&al<.75){  // alpha .5: dressed stone in courses, each block its own shade
    float row=floor(P.y/.42),u=s/.95+h1(vec2(row,9.)),k=fd(.42,px);vec2 b=vec2(floor(u),row);
    a*=1.+((h1(b)-.5)*.3+(h1(b+7.)-.5)*.1)*k+(vn3(P*5.)-.5)*.16*fd(.2,px);
    a=mix(a,a*vec3(1.08,.96,.82),step(.7,h1(b+3.))*k);
    a*=1.-max(step(fract(u),.035),step(fract(P.y/.42),.07))*.32*fd(.2,px);}
  else if(m==8){a*=1.+(vn3(P*.7)-.5)*.18+(vn3(P*3.)-.5)*.1*fd(.35,px);}  // plinths are geometry now (generator.gd): the ground is no longer at y = 0
  else if(m==9){  // roof rows; flat roofs get speckle
    bool metal=al<.75;float worn=clamp(((metal?.5:1.)-al)*5.,0.,1.);  // generator.gd _shabby
    if(N.y>.97)a*=1.+(h1(floor(P.xz*4.))-.5)*.2*fd(.25,px);
    else if(metal){a*=1.-step(fract(s/.55),.1)*.45*fd(.55,px);a*=.95+.1*fract(s/.55);}  // sheet metal (alpha .5): standing seams down the slope
    else{a*=1.-step(fract(P.y/.2),.3)*.25*fd(.2,px);a*=1.+(h1(vec2(floor(s/.3),floor(P.y/.2)))-.5)*.1*fd(.3,px);}
    if(worn>.02)a=shabby_roof(a,P,N,s,metal,worn,px);}
  else if(m==10&&al<.99){  // ground with its own colour (alpha < 1, Sälka): scree, rock and gravel instead of grass tufts
    float rk=1.-clamp(al*1.4-.2,0.,1.);
    float c=vn(P.xz*.9)*.5+vn(P.xz*3.3)*.3+(.5+grain(P.xz,px))*.2*fd(.2,px);
    a*=mix(1.,c<.4?.72:c>.62?1.15:1.,rk);
    if(N.y<.85)a*=1.-rk*.2*step(.78,fract(P.y*.45+vn(P.xz*.15)*2.))*fd(1.,px);  // strata on the steep faces
    float gk=1.-rk;float g=turf(P.xz,px);a*=mix(clumps(g),1.,rk);}
  else if(m==10){  // grass in tufts and clumps, a few flowers
    float g=turf(P.xz,px);
    a*=clumps(g);
    vec2 fc=floor(P.xz*5.);float fl=h1(fc+.3);
    if(fl>.994&&fd(.2,px)>.5&&length(fract(P.xz*5.)-.3-.4*vec2(h1(fc+5.),h1(fc+8.)))<.28)a=fl>.997?vec3(.95,.92,.8):vec3(.9,.78,.3);}
  else if(m==2&&al<.95){}  // a carriageway: road_surface() below
  else if(m==2){  // existing ROAD class also includes white markings and raised pavements
    bool asphalt=a.r<.34;
    a*=1.+step(.62,vn(P.xz*.22))*.12-step(vn(P.xz*.5+7.),.3)*.1;
    if(asphalt){
      if(px<.12)a*=mix(1.,repair(P.xz,px),1.-smoothstep(.06,.12,px));
      if(px<.025){
        float crack=abs(vn(P.xz*2.1+vec2(0.,vn(P.xz*.4)*3.))-.5);
        float line=1.-smoothstep(.005,.017+px,crack);
        a*=1.-line*step(.59,vn(P.xz*.3+3.))*.32*fd(.033,px);
      }
    }
    a*=1.+grain(P.xz,px)*.16;}
  else if(m==11&&al<.75){}  // stones: laid() below
  else if(m==11&&al<.99)a=gravel_road(a,P.xz,(al-.87)*10.,px);
  else if(m==11)a*=(1.+grain(P.xz,px)*.2)*(.94+.12*vn(P.xz*.7))*stones(P.xz,px);
  else if(m==12&&abs(al-.8)<.02)a*=.85+.3*h1(floor(P.xz*9.));  // uncut grass
  else if(m==12&&al<.95){  // a scrub carpet or a hedge (alpha .9, fjall_generator.gd _scrub; .92-.94, generator.gd _plots): twigs and leaves at a hand's scale, not the crowns' big clumps
    float l=vn3(P*2.8)*.45+vn3(P*7.)*.35*fd(.2,px)+h3(floor(P*14.))*.2*fd(.08,px);
    a*=l>.6?1.28:l<.4?.6:1.;a*=.75+.4*clamp(N.y,0.,1.);}
  else if(m==5||m==12){  // foliage in clumps: lit tops, dark pockets
    float l=vn3(P*1.1)*.6+vn3(P*3.)*.4*fd(.35,px);
    l+=(h3(floor(P*13.))-.5)*.5*fd(.077,px);
    a*=l>.6?1.28:l<.4?.68:1.;a*=.85+.3*clamp(N.y*.5+.5,0.,1.);}
  return a;}

// Bark at p, metres from the tree's foot (generator.gd _tree says which kind): drawn round the trunk by noise in its direction, so there is no seam.
float ridge(vec3 q){return 1.-abs(vn3(q)*2.-1.);}  // 1 along winding lines
float plates(vec2 uv,float n){  // scales n round the trunk: 0 at the edge between two, 1 inside
  vec2 c=floor(uv);float d1=9.,d2=9.;
  for(int j=-1;j<2;j++)for(int i=-1;i<2;i++){vec2 o=c+vec2(float(i),float(j)),k=vec2(mod(o.x,n),o.y);vec2 v=o+.15+.7*vec2(h1(k),h1(k+31.))-uv;float d=length(v);
    if(d<d1){d2=d1;d1=d;}else d2=min(d2,d);}
  return smoothstep(.02,.28,d2-d1);}
vec3 bark(int kind,vec3 a,vec3 p,float id,float px){
  float r=max(length(p.xz),.02),ang=atan(p.x,p.z)/6.2832+.5;vec3 d=vec3(p.x/r,0.,p.z/r);float s=id*37.;
  if(kind==9){  // birch: white with a tan or pink breath, fine lying dashes, dark brows where boughs sat, and a black, split foot
    a*=mix(vec3(1.),vec3(.93,.83,.74),smoothstep(.5,.8,vn3(d*1.3+vec3(s,p.y*1.6,0.)))*.8);
    a*=.93+.1*vn3(vec3(d.x*2.,p.y*14.+s,d.z*2.));  // thin curls of the outer skin, lying round it
    float row=floor(p.y/.03);float dash=step(.66,vn3(vec3(d.x*3.5,row*5.3+s,d.z*3.5)))*step(abs(fract(p.y/.03)-.5),.22);
    a*=1.-.5*dash*fd(.03,px);
    for(int i=0;i<2;i++){  // the brows, in two sets so they do not line up
      float n=3.,hh=.62,x=ang*n+float(i)*.5,y=p.y/hh+float(i)*.37+id*9.;vec2 c=vec2(mod(floor(x),n),floor(y));float k=h1(c+float(i)*17.+floor(id*99.));
      if(k>.6){vec2 q=vec2((fract(x)-.5)*6.2832*r/n,(fract(y)-.35-.3*fract(k*31.))*hh);float wd=r*(.45+.5*fract(k*57.)),u=abs(q.x)/wd;
        float e=q.y+u*u*wd*.55+(vn3(p*40.+s)-.5)*.03;
        a=mix(a,vec3(.13,.115,.1),step(u,1.)*max(step(abs(e),.02*(1.3-u)),step(u,.45)*step(e,0.)*step(-.07*(1.-u*1.5),e)));}}
    float f=ridge(vec3(d.x*2.6,p.y*2.2+s,d.z*2.6)),up=p.y-(.35+.9*id*id)-(vn3(d*2.+s)-.5)*.7;  // how far over the foot's edge, higher on some
    float foot=1.-smoothstep(-.03,.03,up-(f-.6)*1.2+(vn3(p*22.)-.5)*.2);
    vec3 rough=mix(vec3(.12,.105,.095),vec3(.42,.39,.35),smoothstep(.45,.52,vn3(vec3(d.x*6.,p.y*9.+s,d.z*6.)))*fd(.1,px)*.8);
    a=mix(a,rough,foot);
    a=mix(a,vec3(.16,.14,.125),(1.-foot)*step(.95+.05*smoothstep(.1,.9,up),ridge(vec3(d.x*4.,p.y*.9+s,d.z*4.))));}  // cracks running up into the white
  else if(kind==10){  // oak, lime, maple: long furrows between ridges that part and meet, the deeper the thicker the trunk
    float k=1.5+18.*r,w=vn3(vec3(d.x*3.,p.y*4.+s,d.z*3.))*1.2;
    float f=ridge(vec3(d.x*k+w,p.y*2.2+s,d.z*k+w)),g=vn3(vec3(d.x*k*2.5,p.y*14.+s,d.z*k*2.5));
    a*=mix(1.22,.42,smoothstep(.62,.84,f)*fd(.05,px))*(.82+.34*g);}
  else if(kind==11){  // pine: thick grey-brown plates low down, thin orange flakes above
    float n=max(4.,floor(r*42.)),lo=1.-smoothstep(2.2,4.6,p.y+(vn3(d*2.+vec3(0.,p.y*1.5+s,0.))-.5)*1.8);
    float q=plates(vec2(ang*n,p.y*4.2+s),n),t=vn3(vec3(d.x*4.,p.y*6.+s,d.z*4.));
    vec3 low=vec3(.44,.36,.31)*(.8+.4*t)*mix(1.,.32+.68*q,fd(.09,px));
    vec3 high=a*(.8+.42*t)*(1.-.28*step(.6,vn3(vec3(d.x*7.,p.y*17.+s,d.z*7.)))*fd(.06,px));
    a=mix(high,low,lo);}
  else if(kind==12){  // spruce: small round scales
    float n=max(6.,floor(r*70.));a*=(.75+.5*vn3(vec3(d.x*3.,p.y*5.+s,d.z*3.)))*mix(1.,.5+.6*plates(vec2(ang*n,p.y*11.+s),n),fd(.05,px));}
  else{  // aspen, rowan: smooth and greenish grey, dark diamonds in lying rows, rougher at the foot
    a*=.86+.26*vn3(vec3(d.x*1.7,p.y*2.3+s,d.z*1.7));
    float n=6.,y=p.y/.17;vec2 c=vec2(mod(floor(ang*n),n),floor(y));float k=h1(c+floor(id*99.));
    vec2 q=abs(vec2((fract(ang*n)-.3-.4*fract(k*13.))*6.2832*r/n,(fract(y)-.5)*.17));
    a*=1.-.62*step(.55,k)*step(q.x/.022+q.y/.03,1.)*fd(.05,px);
    float f=ridge(vec3(d.x*2.4,p.y*1.8+s,d.z*2.4));a*=1.-.5*smoothstep(.7,.92,f)*(1.-smoothstep(.3,1.5,p.y+(id-.5)));}
  if(kind!=9&&kind!=11)a=mix(a,vec3(.33,.4,.2)*(.7+.6*vn3(p*9.)),smoothstep(.5,.75,vn3(p*2.3+s)+.25*(1.-p.y*.5)-.15)*.55);  // algae and moss, most near the ground
  return a;}

// The cabin behind car glass: a ray from the camera through the pane in car space (x across, y up, z nose) against a few boxes, a wheel ring and the
// cabin shell. The same shapes serve every car; the seats take the colour the generator gives each car. Above the belt line the shell is see-through.
vec2 bx(vec3 o,vec3 id,vec3 lo,vec3 hi){vec3 a=(lo-o)*id,b=(hi-o)*id,mn=min(a,b),mx=max(a,b);return vec2(max(max(mn.x,mn.y),mn.z),min(min(mx.x,mx.y),mx.z));}
void cb(vec3 o,vec3 id,vec3 lo,vec3 hi,vec3 c,inout float t,inout vec3 res){
  vec2 r=bx(o,id,lo,hi);if(r.x>=r.y||r.x<=0.||r.x>=t)return;
  t=r.x;vec3 q=abs((o+r.x/id-(lo+hi)*.5)/(hi-lo));res=c*(q.y>=max(q.x,q.z)?(o.y+r.x/id.y>(lo.y+hi.y)*.5?1.:.4):.7);}
// sun: how much the sun lights the cabin where the view ray ends, by whether the way from there to the sun leaves through glass (the
// greenhouse above the belt line, under the roof) or through the body. Seats do not shade each other.
vec3 cabin(vec3 o,vec3 d,vec3 l,vec3 seat,out float glow,out float sun){
  vec3 id=1./(d+vec3(1e-5));vec2 e=bx(o,id,vec3(-.8,.42,-1.45),vec3(.8,1.4,1.));
  float t=max(e.y,.01);vec3 pe=o+d*t;
  vec3 c=pe.y>.86&&(abs(pe.x)>.7||pe.z<-1.3||pe.z>.95)?g_sky_hor*.7:pe.y>1.3?vec3(.5,.5,.47):pe.y<.5?vec3(.06,.06,.07):vec3(.14,.15,.17)+seat*.25;  // glass, headliner, floor, door panel
  float tw=(.62-o.z)/d.z;vec3 pw=o+d*tw;float rw=length(pw.xy-vec2(.36,.84));
  float t0=t;glow=0.;
  cb(o,id,vec3(-.76,.58,.72),vec3(.76,.9,1.),vec3(.07,.07,.08),t,c);  // dashboard
  if(tw>0.&&tw<t&&rw>.13&&rw<.19){t=tw;c=vec3(.05,.05,.06);}  // steering wheel
  if(t<t0)glow=1.;  // the dashboard is what a lit cabin shows
  for(int i=0;i<2;i++){float sx=i==0?1.:-1.;  // driver at +x
    cb(o,id,vec3(min(sx*.12,sx*.66),.45,-.02),vec3(max(sx*.12,sx*.66),1.02,.16),seat,t,c);  // seat back
    cb(o,id,vec3(min(sx*.12,sx*.66),.42,.16),vec3(max(sx*.12,sx*.66),.58,.62),seat*.8,t,c);  // cushion
    cb(o,id,vec3(min(sx*.28,sx*.5),.98,-.01),vec3(max(sx*.28,sx*.5),1.2,.14),seat,t,c);}  // headrest
  cb(o,id,vec3(-.7,.45,-.78),vec3(.7,.98,-.6),seat,t,c);  // rear bench
  cb(o,id,vec3(-.7,.42,-.6),vec3(.7,.56,-.2),seat*.8,t,c);
  vec3 ph=o+d*t;vec3 q=ph+l*max(bx(ph,1./(l+vec3(1e-5)),vec3(-.8,.42,-1.45),vec3(.8,1.4,1.)).y,0.);
  sun=l.y>0.?smoothstep(.84,.9,q.y)*smoothstep(1.39,1.34,q.y):0.;
  return c*.6;}

vec2 duck_at(vec2 o,float R,float t,vec2 u,float k){  // a duck's place about its spot: slow uneven loops on still water, and in a current (k, u upstream) a sway across it, a little up and back
  float ph=h1(o)*6.283,a=(h1(o+3.)<.5?-.15:.15)*t/R+ph;
  vec2 still=R*(.65+.35*sin(.43*a+ph))*vec2(cos(a),sin(a)),n=vec2(u.y,-u.x);
  return mix(still,n*R*sin(.05*t+ph)+u*R*.4*sin(.031*t+2.*ph),k);}

#include "res://shaders/birds.gdshaderinc"

varying vec2 ditch_w;  // the ground in a ditch: how deep under a wet spring's water it lies, how readily it fills
varying vec3 car_n;  // a car's paint and glass, and the ground in a ditch (generator.gd _ground): the evened-out normal (tools/car_smooth.py)
varying float pig;  // g_pigment where the surface takes part, else 0
varying vec3 thru;  // sunlight that comes out through leaves and grass from behind (Experiment, --pigment), as a share of the sun per colour
varying vec3 cold;  // what the blue shade took from the sky light: light() gives it back where the sun shines
varying vec3 glint;  // fragment() to light(): sun mirrored in dew and ears, there so that it goes out in shadow
const int CAR_COUNT = 8;  // CarModels.TYPES, in the order of the cabin table below

void vertex(){
  if(cls==21&&instanced){
    float phase=h1(MODEL_MATRIX[3].xz+g_o.xz);
    if(INSTANCE_CUSTOM.a>0.)VERTEX=swan_pose(VERTEX,COLOR.a,TIME+phase*19.);
    else VERTEX=perch_pose(VERTEX,COLOR.a,INSTANCE_CUSTOM.xyz,TIME,phase);}
  if(instanced&&cls==21&&INSTANCE_CUSTOM.a>0.){  // swans turn to where they paddle and leave when the water freezes (ducks: ducks.gd)
    vec2 o=MODEL_MATRIX[3].xz+g_o.xz,fl=flow(o);float s=length(MODEL_MATRIX[0].xyz),R=max(INSTANCE_CUSTOM.a*4.,.5),k=smoothstep(.05,.2,length(fl));
    vec2 u=-fl/max(length(fl),1e-4),p=duck_at(o,R,TIME,u,k),h=normalize(duck_at(o,R,TIME+1.,u,k)-p+u*.15*k+vec2(1e-5,0.));
    VERTEX.xz=vec2(VERTEX.x*h.y+VERTEX.z*h.x,-VERTEX.x*h.x+VERTEX.z*h.y);NORMAL.xz=vec2(NORMAL.x*h.y+NORMAL.z*h.x,-NORMAL.x*h.x+NORMAL.z*h.y);
    VERTEX.xz+=p/s;VERTEX.y+=.006*sin(TIME*1.7+h1(o)*9.)/s;
    if(g_snow>.6)VERTEX=vec3(0.);}
  bool lamp=false;vec3 lamp_c=INSTANCE_CUSTOM.rgb;
  if(cls==26){float k=fract(INSTANCE_CUSTOM.a);  // Christmas lights: k is the house's own
    if(k>=g_yule.x)VERTEX=vec3(0.);
    else if(COLOR.a>.1){lamp=fract(k*7.13+.31)<g_yule.y;
      if(COLOR.a>.9){float i=floor(VERTEX.z*5.);vec3 c=vec3(0.,0.,(i+.5)*.2);  // a bulb on a string: drawn at least a pixel wide, or it would flicker far off
        float r=max(min(.034,.07*length(MODEL_MATRIX[2].xyz)),.8*g_pxk*distance((MODEL_MATRIX*vec4(c,1.)).xyz,MAIN_CAM_INV_VIEW_MATRIX[3].xyz));
        VERTEX=c+inverse(mat3(MODEL_MATRIX))*((VERTEX-c)*20.*r);
        if(INSTANCE_CUSTOM.a>=1.){float n=mod(i+floor(h1(MODEL_MATRIX[3].xz+g_o.xz)*4.),4.);lamp_c=n<1.?vec3(1.,.2,.12):n<2.?vec3(.25,.9,.3):n<3.?vec3(.3,.5,1.):vec3(1.,.75,.2);}}}}
  if(cls==29&&g_stakes>.5)VERTEX=vec3(0.);  // summer flowers: out while the stakes are in
  if(cls==25&&g_stakes<.5)VERTEX=vec3(0.);  // snow stakes: out October to May
  if(cls==22&&instanced&&texelFetch(g_crops,ivec2(int(INSTANCE_CUSTOM.a*16.),2),0).r<.5)VERTEX=vec3(0.);  // wrapped bales only in their months
  int part=instanced&&(cls==5||cls==12)?int(COLOR.a*32.+.5):32;  // what this corner of a tree is (generator.gd _tree); 32: not one
  if(instanced&&cls==12&&abs(INSTANCE_CUSTOM.a-.8)<.02)VERTEX.y*=1.-.7*smoothstep(.1,.8,g_snow);  // grass the mower left (generator.gd _rough_grass): the snow lays most of it down
  bool stem=part<16;  // its wood, in one mesh with its crown
  if(part==24&&g_bare>0.){  // the leaves fall: corner by corner a clump is drawn into its bough, some clumps before others, so what hangs on is ragged, and the bare tree is its boughs and twigs
    vec3 c=(COLOR.rgb-vec3(.5,0.,.5))*vec3(14.,20.,14.);float k=h3(floor(COLOR.rgb*255.+.5))*.4+h3(floor(VERTEX*64.+.5))*.25;
    VERTEX=c+(VERTEX-c)*(1.-smoothstep(k,k+.12,g_bare))*(1.-.5*g_bare);}
  if(part==24)lp=mat3(MODEL_MATRIX)*(VERTEX-(COLOR.rgb-vec3(.5,0.,.5))*vec3(14.,20.,14.));  // out from the clump's middle: which way its leaves face
  if(instanced&&(cls==5||cls==12)&&!stem){  // wind in crowns, bushes and hedges: the whole crown leans and swings, more the higher it stands, and the leaves tremble
    vec3 w0=(MODEL_MATRIX*vec4(VERTEX,1.)).xyz+g_o;float hh=max(w0.y-MODEL_MATRIX[3].y,0.),s=wind_k(),g=gusts(MODEL_MATRIX[3].xz+g_o.xz);
    float ph=h1(MODEL_MATRIX[3].xz+g_o.xz)*6.283;
    float sw=.2+1.3*g+(.3+.5*g)*(sin(g_drift.z+ph)*.6+sin(TIME*2.3+ph*1.7)*.4);  // a gust reaches one tree after another: it leans over, and swings while it lasts
    vec2 dir=wind_dir();
    vec3 d=vec3(dir.x,0.,dir.y)*(hh*sqrt(hh)*.014*s*sw)+vec3(sin(TIME*3.1+dot(w0,vec3(1.3,2.1,1.7))),sin(TIME*2.7+dot(w0,vec3(2.2,1.1,1.9)))*.5,sin(TIME*2.9+dot(w0,vec3(1.7,1.4,2.3))))*((.015+.04*g)*s*clamp(hh*.3,.2,1.));
    VERTEX+=inverse(mat3(MODEL_MATRIX))*d;}
  if(cls==24){  // what stands round the walker (sward.gd): a crop, grass or berry sprigs; height and ears from its state on the day, bent by the wind
    int k=int(INSTANCE_CUSTOM.r*16.);vec4 c0=texelFetch(g_crops,ivec2(k,0),0),c1=texelFetch(g_crops,ivec2(k,1),0);
    float id=fract(UV.x),ear=step(1.,UV.x),up=UV.y;
    bool sprig=k>=12;
    vec3 o=MODEL_MATRIX[3].xyz+g_o;
    float far=sprig?SWARD_R*.65:sward_far;
    float h=c0.a*3.*(.8+.4*fract(id*7.3+INSTANCE_CUSTOM.g*5.))*(1.-smoothstep(far*.7,far,distance(o.xz,MAIN_CAM_INV_VIEW_MATRIX[3].xz+g_o.xz)));
    // the small top pieces: a cereal's ears, a reed's panicle, flowers on some stalks of some tufts, berries
    bool top=(k>=1&&k<=3)?c0.a*3.>.45:k==10?true:c1.a>.5&&(sprig?fract(id*5.7+INSTANCE_CUSTOM.b*3.)>.35:(k==8||k==11)&&fract(id*3.1+INSTANCE_CUSTOM.b*7.)>.8);
    if((ear>.5&&!top)||h<.02||g_snow>.6)VERTEX=vec3(0.);
    else{VERTEX.y*=h;VERTEX.xz*=sprig?1.:.6+.4*min(h,1.);col=vec4(INSTANCE_CUSTOM.r,0.,fract(id+INSTANCE_CUSTOM.b),up);
      if(up>0.){  // the foot stands still
      float s=min(wind_k(),1.4)*(sprig?.25:1.),g=gusts(o.xz);vec2 dir=wind_dir();
      float lean=min(s*(.06+.62*g+(.04+.13*g)*sin(TIME*4.6+id*5.+dot(o.xz,vec2(1.1,.8)))),1.15)*up;  // radians: gusts run through the field and lay it over, and it quivers in them
      vec2 b=(dir*sin(lean)+vec2(-dir.y,dir.x)*s*(.02+.06*g)*up*sin(TIME*3.7+id*20.+o.x*2.+o.z))*h*up;
      vec3 mx=MODEL_MATRIX[0].xyz,mz=MODEL_MATRIX[2].xyz;  // the inverse of a turned and stretched, upright tuft
      VERTEX+=vec3(dot(mx.xz,b)/dot(mx,mx),(cos(lean)-1.)*h*up,dot(mz.xz,b)/dot(mz,mz));
      col.g=ear>.5?1.:lean*.4;}}}  // g: 1 a top piece, under .5 a stalk and how far it leans
  wp=(MODEL_MATRIX*vec4(VERTEX,1.)).xyz;
  if(cls==23||cls==15||cls==10)car_n=mat3(MODEL_MATRIX)*NORMAL;
  ditch_w=cls==10&&!instanced?UV:vec2(0.);
  if(cls==28)lp=VERTEX;
  if(cls==23)lp=VERTEX;  // a car's paint: its own space, so the dirt rides with it
  if(cls==15)car_h=h1(MODEL_MATRIX[3].xz+g_o.xz);
  if(cls==4&&instanced&&INSTANCE_CUSTOM.a>29.){lp=mat3(MODEL_MATRIX)*VERTEX;car_h=h1(MODEL_MATRIX[3].xz+g_o.xz);}  // a stone on the fjäll
  if(cls==15){  // each car's greenhouse is stretched onto the reference cabin by a per-type table (CarModels.TYPES order), indexed by the instance alpha (generator.gd)
    const vec4 CT[CAR_COUNT]=vec4[](vec4(-1.45,1.117,1.05,1.191),vec4(-2.07,.819,.93,.915),vec4(-1.44,1.113,.96,1.023),vec4(-1.21,1.284,.89,1.335),
      vec4(-2.13,.837,1.01,.839),vec4(-1.29,1.172,.90,1.266),vec4(-1.73,.944,1.15,1.202),
      vec4(-1.968,0.807,0.923,1.403));  // tail z, z scale, belt y, y scale: printed by tools/bake_car.py
    vec4 k=CT[int(INSTANCE_CUSTOM.a*float(CAR_COUNT-1)+.5)];
    lp=VERTEX;lc=(inverse(MODEL_MATRIX)*vec4(CAMERA_POSITION_WORLD,1.)).xyz;
    lp=vec3(lp.x,(lp.y-k.z)*k.w+.86,-1.45+(lp.z-k.x)*k.y);lc=vec3(lc.x,(lc.y-k.z)*k.w+.86,-1.45+(lc.z-k.x)*k.y);
    ls=(inverse(MODEL_MATRIX)*vec4(g_sun_dir,0.)).xyz;ls=normalize(vec3(ls.x,ls.y*k.w,ls.z*k.y));}
  if(stem){lp=vec3(VERTEX.x,VERTEX.y,VERTEX.z)*length(MODEL_MATRIX[0].xyz);car_h=h1(MODEL_MATRIX[3].xz+g_o.xz);}
  if(cls!=24)col=stem?vec4(COLOR.rgb,2.+float(part)):instanced&&cls!=21?INSTANCE_CUSTOM:COLOR;  // the standing crop set its own above
  if(cls==26)col=COLOR.a>.1?vec4(lamp_c*COLOR.rgb,lamp?COLOR.a>.9?1.:.8:.5):vec4(COLOR.rgb,0.);
  float shabby=0.;
  if(instanced&&cls==6){float q=floor(col.a*.5);col.a-=2.*q;shabby=q/8.;lp=VERTEX;}  // street_wear.gd neglected()
  if(instanced && cls==6 && col.a<.95){ // picket_colour: board centres at .185 + .2*i, rails sit behind them
    float centre=.185+.2*(round(col.a*10.)-1.);
    if(VERTEX.z>0. && abs(VERTEX.x-centre)<.045)
      col.rgb=mix(col.rgb,vec3(.80,.64,.42),.72);
    col.a=1.; // restore vertical wood detail
  }
  if(instanced&&cls==6)col.a=1.+shabby;  // fragment(): over 1 is a fence that has been let go
  if(cls==22&&!instanced){float near=smoothstep(SWARD_R*.7,SWARD_R,distance(wp.xz,MAIN_CAM_INV_VIEW_MATRIX[3].xz));float dy=-COLOR.a*(3.-near*texelFetch(g_crops,ivec2(int(COLOR.r*16.),0),0).a*3.*(.85+.3*h1(floor((wp.xz+g_o.xz)*2.+.5))));wp.y+=dy;VERTEX.y+=dy;}  // a crop's side: built 3 m tall (generator.gd CROP_TOP), its top lowered to the crop
  if(cls==16){float k=smoothstep(.1,.8,g_snow);float dy=-(COLOR.a+.6)*(1.-k);wp.y+=dy;VERTEX.y+=dy;}  // plough ridges (alpha: height) sink under the ground until there is snow, deep enough for a 6 m piece over a hollow
}

// how much of the sky the houses and tree crowns round P hide (0..1): the mean height of what stands round about (the map's mipmaps: squares of
// 2-16 m), over above P, against the square's size. A wall looks only into the squares in front of it, and its foot takes the ground's
float hide(vec2 q,vec2 n,float y,float out_k){float o=0.;
  for(int l=1;l<5;l++){float s=exp2(float(l));o+=clamp((textureLod(ao_map,(q+n*(s*out_k+.4)-ao_rect.xy)*ao_rect.zw,float(l)).r*25.5-y)/s,0.,1.);}
  return o*.25;}
float over_base(vec3 P,vec2 n){  // how high up its house's wall P is; under -1: not on a house in the map
  vec2 u=(P.xz-ao_rect.xy)*ao_rect.zw;
  if(ao_rect.z<=0.||u.x<0.||u.y<0.||u.x>1.||u.y>1.)return -9.;
  vec2 sz=vec2(textureSize(ao_map,0))*ao_rect.zw;
  vec4 t=texelFetch(ao_map,ivec2((P.xz-n*.3-ao_rect.xy)*sz),0);
  if(t.r<=0.||t.g>.995)t=texelFetch(ao_map,ivec2((P.xz-n*1.2-ao_rect.xy)*sz),0);  // a downpipe or pilaster stands out from its wall
  if(t.r<=0.||t.g>.995)return -9.;
  return mod(P.y-t.g/.99*51.2+.5,51.2)-.5;}  // 51.2 m: past the highest walls, or a tower was shaded as if it stood on the ground from 25 m up
// A house wall nobody has seen to, worn 0..1. Paint flakes off to grey wood, most at the foot and on the sides in the sun; falu red never flakes, it wears thin and
// darkens. Render and brick run with soot, render comes off in a few pieces low down. Algae climb from the ground and take the north side
vec3 shabby_wall(vec3 a,int m,vec4 c,vec3 P,vec3 N,float worn,float px){
  vec2 n=normalize(N.xz);
  float s=abs(n.y)>abs(n.x)*1.05?P.x:P.z,  // along the map's axis, not the wall: N is a derivative and trembles, which far from the origin would tear the pattern
    y=over_base(P,n);if(y<-1.)y=9.;
  float north=clamp(.5-n.y*.9,0.,1.),big=vn(vec2(s*.45,P.y*.6)+7.),foot=smoothstep(1.3,.2,y);  // north is -z
  if(m==6){
    vec2 q=c.a>.75?vec2(s*23.,P.y*4.+vn(vec2(s*5.,1.))*4.):vec2(s*2.6+h1(vec2(floor(P.y/.16),4.))*9.,P.y*15.);  // along the boards, each on its own
    float f=vn(q)*.4+vn(q*2.7+3.)*.25*fd(.06,px)+big*.6;
    if(c.a<.75)f+=.1*step(fract(P.y/.16),.4)*fd(.16,px)-.05;  // lying boards let go at their lower edge
    if(c.r>c.g*1.9)a=mix(a,mix(a*.72,vec3(.40,.33,.30),.35),smoothstep(.35,.95,f)*worn*.8);
    else a=mix(a,vec3(.45,.42,.38)*(.75+.5*vn(q*3.1)),smoothstep(0.,.06,f-(1.13-.3*worn-.14*foot*worn+.1*north))*.9);}
  else{
    float run=vn(vec2(s*2.3,P.y*.25))*.6+vn(vec2(s*8.,P.y*.7+5.))*.4*fd(.12,px);
    a*=1.-worn*.3*smoothstep(.5,.8,run);
    if(m==8&&c.a>.75){float f=vn(vec2(s*1.6,P.y*1.9)+11.)*.7+vn(vec2(s*5.,P.y*5.))*.2+vn(vec2(s*17.,P.y*17.))*.1*fd(.06,px),t=.94-.15*worn-.13*foot*worn;
      a=mix(a,vec3(.47,.44,.40)*(.85+.3*vn(vec2(s*30.,P.y*30.))),smoothstep(0.,.015,f-t));
      a*=1.-.3*smoothstep(.03,.0,abs(f-t-.01))*fd(.04,px);}}  // the edge of the render that is left
  float al=worn*clamp(.9*smoothstep(1.1,.05,y+(vn(vec2(s*3.,P.y*1.5))-.5)*.9)+.55*north*smoothstep(.35,.7,big),0.,1.);
  return mix(a,a*vec3(.60,.70,.46),al*.8);}
// How dark the ground is close round a stone, a trunk or a post, 1 in under it to 0, and weaker the smaller it is. The side away from the sun reaches further for the small ones, whose own shadow the shadow map's soft edge blurs out
float foot(vec2 p,float px){
  vec2 u=(p-foot_rect.xy)/4.;if(foot_rect.z<=0.||u.x<0.||u.y<0.||u.x>=foot_rect.z||u.y>=foot_rect.w)return 0.;
  ivec2 c=ivec2(floor(u-.5)),top=ivec2(foot_rect.zw)-1;float k=0.,ragged=(vn(p*5.)-.5)*.35;
  for(int i=0;i<4;i++){ivec2 q=c+ivec2(i&1,i>>1);if(any(lessThan(q,ivec2(0)))||any(greaterThan(q,top)))continue;
    for(int j=0;j<3;j++){vec3 t=texelFetch(foot_map,q+ivec2(0,j*(top.y+1)),0).rgb;if(t.b<=0.)break;
    float r=t.b*8.;vec2 v=p-foot_rect.xy-(vec2(q)+t.rg*4.-1.5)*4.,s=-g_sun_dir.xz/max(g_sun_dir.y,.3)*r*.3*min(dot(g_sun,vec3(.33)),1.)*smoothstep(1.1,.6,r);
    v-=s*clamp(dot(v,s)/max(dot(s,s),1e-4),0.,1.);
    k=max(k,(1.-clamp((length(v)-r*.85)/(.12+.5*r)+ragged,0.,1.))*mix(.5,1.,smoothstep(.1,.5,r))*fd(r+.1,px));}}
  return k;}
float occl(vec3 P,vec3 N){
  vec2 u=(P.xz-ao_rect.xy)*ao_rect.zw;
  if(ao_rect.z<=0.||u.x<0.||u.y<0.||u.x>1.||u.y>1.)return 0.;
  if(abs(N.y)>=.7)return hide(P.xz,N.xz,0.,0.);  // the ground
  vec2 n=normalize(N.xz);float y=over_base(P,n);
  if(y<-1.)return 0.;  // a wall of no house
  return max(hide(P.xz,n,y,.5),hide(P.xz,n,0.,0.)*(1.-smoothstep(0.,1.5,y)));}

// 0 where a house stands between P and the sun: the shadow map cannot tell that from a crown's own shade, which leaves let light through.
// shortcut: houses of this tile within 30 m, by their height over their own ground; march the shadow map if a hill is ever missed
float house_free(vec3 P){
  vec2 d=g_sun_dir.xz/max(length(g_sun_dir.xz),1e-3);float up=max(g_sun_dir.y,.02)/max(length(g_sun_dir.xz),1e-3);
  for(int i=0;i<8;i++){float s=1.5+float(i*(i+2))*.45;vec2 u=(P.xz+d*s-ao_rect.xy)*ao_rect.zw;
    if(ao_rect.z<=0.||u.x<0.||u.y<0.||u.x>1.||u.y>1.)break;
    vec4 t=texelFetch(ao_map,ivec2(u*vec2(textureSize(ao_map,0))),0);
    if(t.r>0.&&t.g<.995){float b=t.g/.99*51.2;b+=51.2*floor((P.y-b)/51.2+.5);if(b+t.r*25.5>P.y+up*s)return 0.;}}
  return 1.;}

#include "res://shaders/dab.gdshaderinc"

float folds(vec3 P,vec3 N,float dist){  // soft, uneven vertical folds in fabric, faded out where they would shimmer
  vec2 tg=normalize(vec2(-N.z,N.x)+1e-4);float x=dot(P.xz,tg);
  return .9+.1*(.6*cos(x*31.+1.7*sin(x*7.3))+.4*cos(x*13.1+1.3))*fd(.2,dist*g_pxk);}

// a field (generator.gd _fields): the parcel's crop on the day, as soil, rows, tramlines, stubble, swaths and flowers; px the pixel's size in metres
vec3 field(vec3 a,vec3 P,float fm,float px,float near){  // near: 1 where the blades stand round the walker
  if(fm+(vn(P.xz*.4)-.5)*.08<.62)return a;  // the headland: the ground's own grass
  float bd=1e12,b2=1e12;int bi=0,bj=0;
  for(int i=0;i<128;i++){if(i>=FPN)break;vec2 d=P.xz-FP[i].xy;float dd=dot(d,d);if(dd<bd){b2=bd;bj=bi;bd=dd;bi=i;}else if(dd<b2){b2=dd;bj=i;}}
  if(FPN>1&&(b2-bd)*.5/max(distance(FP[bi].xy,FP[bj].xy),1.)<1.75+(vn(P.xz*.7)-.5)*.5+(vn(P.xz*3.1)-.5)*.45+(vn(P.xz*13.)-.5)*.35*fd(.08,px))return a;  // the strip between two parcels (generator.gd STRIP)
  vec4 fp=FP[bi];int k=int(fp.z+.5);
  vec4 c0=texelFetch(g_crops,ivec2(k,0),0),c1=texelFetch(g_crops,ivec2(k,1),0);
  vec2 rd=vec2(cos(fp.w),sin(fp.w)),q=P.xz-fp.xy,u=vec2(dot(q,vec2(-rd.y,rd.x)),dot(q,rd));  // u.x across the rows, u.y along them
  float sp=k==5||k==6?.75:.125;  // maize and potatoes in wide rows, the rest drilled
  float fx=max(px,fwidth(u.x)*1.5);  // the pixel's size across the rows: at a low angle far more than px, and the rows would shimmer
  vec3 soil=vec3(.48,.34,.22)*(1.-.3*g_wet)*(.86+.28*(.5+grain(P.xz,px))*fd(.17,px));
  soil*=1.-.16*c1.r*(1.-c1.g)*step(.6,fract(u.x/.35))*fd(.35,fx);  // furrows of the plough
  float r=fract(u.x/sp),cov=1.-c1.r;
  float band=1.-smoothstep(cov-.08,cov+.08,abs(r-.5)*2.);  // the plants along each row, as wide as the cover
  cov=mix(cov,band,c1.g*fd(sp,fx));
  vec3 crop=c0.rgb*(.92+.16*vn(P.xz*.5))*(1.+grain(P.xz,px)*.14);
  float h=c0.a*3.;
  crop*=1.+.2*min(wind_k(),1.4)*(gusts(P.xz)-.35)*smoothstep(.3,.6,h)*(1.-c1.b);  // wind going through the standing crop
  vec3 c=mix(soil,crop,cov);
  // where the blades stand (sward.gd) the ground is what is under them: soil, litter under a ley, straw over it in stubble
  float under=near*step(.04,h);
  c=mix(c,mix(soil*.85,crop,max(c1.b*.5,k==0||k==7?.25:0.)),under);
  if(k==6)c*=1.+c1.g*.2*sin(r*6.283)*fd(.75,fx);  // potato ridges, lit on one side
  if(k>=1&&k<=4){float d=abs(fract(u.x/24.)*24.-12.);c=mix(c,soil*1.1,(1.-smoothstep(.15,.3,abs(d-.9)))*.6*fd(.5,fx)*step(.1,h)*(1.-c1.b));}  // tramlines every 24 m
  if(k==0||k==7)c=mix(c,vec3(.6,.6,.36),c1.b*step(fract(u.x/7.),.17)*fd(1.,fx));  // cut ley: the swaths drying in rows
  else c*=1.+c1.b*(.1*step(.5,fract(u.x/6.))*fd(6.,fx)-.2*step(.8,h1(floor(P.xz*8.)))*fd(.12,px));  // stubble: the combine's passes, dark stalks
  if(k==6)c=mix(c,h1(floor(P.xz*7.)+.5)>.5?vec3(.88,.86,.92):vec3(.72,.62,.82),c1.a*step(.93,h1(floor(P.xz*7.)))*fd(.14,px));  // potato flowers
  return c;}

// The grain stays on the part as the car (or the steering wheel) turns.
// Keep both sides of a pleat on the same piece of checked cloth.
vec3 cabin_surface(vec3 a,vec3 p,vec3 n,float kind){
  vec2 q=n.y>max(n.x,n.z)?p.xz:n.x>n.z?p.zy:p.xy;
  bool plaid=kind>.725&&kind<.875;
  if(plaid)q=kind>.825?p.xy:kind>.775?p.xz:p.zy;
  float px=max(length(dFdx(q)),length(dFdy(q)));
  float fleck=h1(floor(q*320.))-.5;
  float grain=fd(.0031,px)*fleck;
  float nap=(vn(q*95.)-.5)*fd(.011,px);
  if(kind<.625)return a*(1.+.13*grain+.065*nap);  // rubber
  if(kind<.675)return a*(1.+.21*grain+.15*nap);  // carpet
  if(kind<.725)return a*(1.+.16*grain+.13*nap+.08*(vn(q*38.)-.5));  // leather
  if(kind>.99)return a*(1.+.085*grain+.05*nap);  // moulded vinyl
  if(kind>.95)return a*(1.+.08*grain+.07*nap);  // headlining
  if(plaid){
    vec2 d=abs(fract(q/.084+.5)-.5)*.084;
    vec2 bar=1.-smoothstep(vec2(.009),vec2(.011+px),d);
    vec2 thread=1.-smoothstep(vec2(.0006),vec2(.0016+px),abs(d-.015));
    a*=1.-(.18*bar.x+.16*bar.y)*fd(.032,px);
    a*=1.+.17*(thread.x+thread.y)*fd(.005,px);
    float rust=1.-smoothstep(.001,.002+px,abs(d.y-.04));
    a=mix(a,vec3(.62,.35,.21),.4*rust*fd(.009,px));
  }
  float twill=sin((q.x*2.+q.y)*850.)*fd(.0033,px);
  return a*(1.+.16*grain+.13*nap+.038*twill);
}

void fragment(){
  int m=(cls==5||cls==12)&&col.a>1.5?4:cls==28?18:cls;  // a trunk is SOLID, whatever its crown is; a car's cabin is a room
  vec3 N=normalize(cross(dFdx(wp),dFdy(wp)));  // flat facets, like 04's depth normals
  if(dot(N,CAMERA_POSITION_WORLD-wp)<0.)N=-N;
  if(cls==10&&!instanced&&car_n.y>.2)N=normalize(car_n);
  if(cls==23||cls==15)N=normalize(dot(car_n,N)<0.?-car_n:car_n);
  if(cls==28){vec3 n=normalize(mat3(MODEL_MATRIX)*cross(dFdx(lp),dFdy(lp)));N=dot(n,CAMERA_POSITION_WORLD-wp)<0.?-n:n;}  // half a metre from the eye wp is too coarse to take it from
  if(is_line)N=vec3(0.,1.,0.);
  if(cls==12&&instanced&&abs(col.a-.8)<.02)N=normalize(N*.3+vec3(0.,1.,0.));  // uncut grass is lit as the lawn it stands in
  if(cls==12&&instanced&&col.a>.955&&col.a<.995)N=normalize(N*.35+normalize(lp+vec3(0.,.001,0.)));  // a broadleaf crown: light rounds a clump instead of breaking at its facets
  vec3 P=wp+g_o;float dist=length(wp-CAMERA_POSITION_WORLD);
  vec3 a=col.rgb;
  if(cls==28)a=cabin_surface(a,lp,abs(N*mat3(MODEL_MATRIX)),col.a);
  glint=vec3(0.);pig=0.;cold=vec3(0.);thru=vec3(0.);bool tilled=false;
  float wall=!instanced&&m>5&&m<9?((col.a>.75?1.:.5)-col.a)*25.+.25:0.;  // generator.gd _weathered: whole steps of neglect, and half a step on a façade
  if(!FRONT_FACING&&fract(wall)>.5){m=18;a=vec3(.902,.886,.847);}  // a façade's back face (alpha 2 % down, generator.gd _wall) is the room's wall
#ifdef CUTOUT  // only the fence's own shader variant (main.gd) carries a discard
  if(m==14){  // panel fence: vertical wires every 20 cm and paired horizontals; where finer than a pixel, an ordered dither of their coverage
    vec2 tg=normalize(vec2(-N.z,N.x)+1e-4);float s=dot(P.xz,tg);
    bool wire=fract(s/.2)<.18||fract(P.y/.55)<.1;
    ivec2 f=ivec2(FRAGCOORD.xy)%4;
    float open=.3,cell=.2;
    if(abs(N.y)>.7){wire=fract((P.x+2.*P.z)/.14)<.24||fract((P.x-2.*P.z)/.14)<.24;open=.42;cell=.07;}  // lying flat: expanded metal, the floor of a suspension bridge
    if(fd(cell,dist*g_pxk)>.5?!wire:(float(BAYER[f.y*4+f.x])+.5)/16.>open)discard;}
#endif
  float held=0.;  // 1: a leaf still on its hedge
#ifdef CUTOUT
  if(m==12&&g_bare>.3&&abs(col.a-.92)>.005){  // a hedge losing its leaves (generator.gd _hedge_style): cell by cell, down to the twigs with the garden showing between them
    float px=dist*g_pxk,on=1.-smoothstep(.3,.95,g_bare)*(abs(col.a-.93)<.005?.6:1.),n=1.-step(on,h3(floor(P*13.)));
    float tw=min(abs(vn3(P*vec3(17.,2.6,17.)+vec3(P.y*5.,0.,0.))-.5),abs(vn3(P*vec3(14.,2.,14.)+vec3(7.-P.y*7.,3.,P.y*3.))-.5));
    ivec2 f=ivec2(FRAGCOORD.xy)%4;
    if(n<.5&&(fd(.09,px)>.5?tw>.045:(float(BAYER[f.y*4+f.x])+.5)/16.>.5))discard;
    held=n;}
#endif
  float wv=0.;  // water: slow drifting patches and fine ripple lines, so the river reads as moving peat-brown water, not a flat sheet
  if(m==3){float t=TIME*.25;vec2 fl=flow(P.xz);
    float ph=fract(TIME/3.),wa=1.-abs(2.*ph-1.);  // the flow carries the patterns downstream in two phases 1.5 s apart, each restarting while unseen
    vec2 w=mix(wsurf(P.xz-fl*fract(ph+.5)*3.,t),wsurf(P.xz-fl*ph*3.,t),wa);  // still water: both alike, as before
    wv=(w.x-.5)/length(vec2(wa,1.-wa))+.5;float rl=fd(.6,dist*g_pxk)*w.y;
    a*=.8+.35*wv;a=mix(a,a*1.5+.03,rl*.6);
    if(g_fjall>.5&&length(fl)>.02){vec3 tone;float b=cobbles(P.xz+(wv-.5)*.12,1.,dist*g_pxk,tone).x;a=mix(a,vec3(.40,.47,.47)*tone*b,.55);}}  // clear and shallow over its stones, which shift a little as the water moves
  bool cur=m==1&&dot(col.rgb,vec3(1.))>.02;  // glass with curtains drawn behind it (their colour; generator.gd CURTAINS), black: see-through into a room
  if(m==1){float fo=folds(P,N,dist);
    a=col.a<g_win&&cur?vec3(.949,.831,.580)*(.55+.45*col.rgb)*fo:cur?col.rgb*fo*.8:vec3(.118,.141,.173);}  // lit share per preset; a lit curtain glows in its own colour
  if(m==17)a=col.a>.5&&g_tail_on>.5?vec3(1.,.98,.9):vec3(.84,.83,.78);  // headlamps
  if(m==13)a=col.a>.5&&g_tail_on>.5?vec3(1.,.416,.314):vec3(.541,.149,.149);  // tail lamps
  vec3 plain=a;
  a=detail(a,m,P,N,dist*g_pxk,col.a);
  if(m!=18&&wall>=1.&&abs(N.y)<.5)a=shabby_wall(a,m,col,P,N,floor(wall)/5.,dist*g_pxk);
  if(m==2&&col.a<.95)a=road_surface(col,P.xz,dist*g_pxk);
  vec3 flat_n=N;
  if(m==11&&col.a<.75)a=laid(col,P,normalize(CAMERA_POSITION_WORLD-wp),dist*g_pxk,N)*(1.-.35*g_wet);
  if(m==2)a*=1.-.4*g_wet;  // wet asphalt is darker, and mirrors the sky (refl, below)
  if(m==19){  // shop glass (generator.gd SHOPGLASS): a lit room behind the pane by interior mapping, mirrored by the sky; col.r = the kind of room /16, col.g = .5 at the door, col.b = retail, col.a = the floor's height mod 8 m, /8
    vec3 V=normalize(CAMERA_POSITION_WORLD-wp),dd=-V;
    int kind=int(col.r*16.+.5);  // 0 general shop, 1 pizzeria, 2 pharmacy, 3 grocery, 4 kiosk, 5 florist, 6 library
    bool closed=col.b>.5&&g_shops_lit<.5;
    vec2 tg=normalize(vec2(N.z,-N.x)+1e-4);
    float dn=max(dot(dd,-N),.05),ds=dot(dd.xz,tg),s0=(col.g-.5)*32.,y0=P.y;
    float fy=y0-mod(y0-8.*col.a+.04,8.)+.04,cy=fy+3.15;  // floor and ceiling
    float tb=6./dn,tc=dd.y>.001?(cy-y0)/dd.y:1e5,tf=dd.y<-.001?(fy-y0)/dd.y:1e5;
    float tcn=kind==1||kind==4||kind==2?2.2/dn:1e5,tgd=kind==3?3./dn:1e5;  // a counter (pizzeria, kiosk, pharmacy), or a row of gondolas with aisles between (grocery)
    float t=min(tb,min(tc,tf)),hcn=fy+(kind==2?1.0:1.05);
    bool hitc=false,hitg=false;
    if(tcn<t&&abs(s0+ds*tcn)>1.05&&y0+dd.y*tcn<hcn&&y0+dd.y*tcn>fy){t=tcn;hitc=true;}
    float aisle=abs(s0+ds*tgd);
    if(tgd<t&&y0+dd.y*tgd<fy+1.72&&y0+dd.y*tgd>fy&&aisle>1.45&&mod(aisle-1.45,4.6)<3.45){t=tgd;hitg=true;}
    float sh=s0+ds*t,yh=y0+dd.y*t,dep=dn*t;
    vec3 ic;
    if(hitc){ic=kind==1?vec3(.55,.33,.2):vec3(.82,.8,.76);ic*=.8+.2*step(.5,fract(sh*1.7));}  // counter front: wood, or pale laminate
    else if(hitg){  // four shelves, groups of cartons and pale price rails
      float level=(yh-fy)*2.34,row=floor(level),unit=sh*5.,pack=floor(unit);
      vec2 group=vec2(floor(unit*.25),row);
      vec3 goods=mix(vec3(.64,.22,.12),vec3(.21,.41,.42),step(.5,h1(group)));
      goods=mix(goods,vec3(.86,.67,.29),step(.66,h1(group+6.)));
      float v=fract(level);
      ic=goods*(.72+.28*h1(vec2(pack,row)))*(.68+.32*step(.08,fract(unit)));
      if(v>.72+.2*h1(group+3.))ic=vec3(.16,.18,.17);
      if(v<.13)ic=mix(vec3(.47,.45,.38),vec3(.97,.87,.61),step(.68,fract(sh*1.6)));
      if(yh-fy<.12)ic=vec3(.15,.16,.15);}
    else if(t==tb){  // back wall
      float r=(yh-fy)*(kind==6?5.:2.6),row=floor(r),cell=floor(sh*(kind==6?7.:2.2));
      float shelf=step(.3,yh-fy)*step(yh-fy,kind==6?2.8:2.1)*smoothstep(.0,.1,fract(r))*(1.-smoothstep(.8,.95,fract(r)));
      vec3 g=mix(vec3(.75,.25,.2),vec3(.25,.4,.65),h1(vec2(cell,row)));g=mix(g,vec3(.9,.78,.3),step(.7,h1(vec2(cell+7.,row))));
      if(kind==5)g=mix(vec3(.23,.36,.19),vec3(.48,.58,.35),h1(vec2(cell,row)));
      if(kind==6)g=mix(vec3(.4,.22,.14),mix(vec3(.2,.3,.45),vec3(.55,.2,.2),h1(vec2(cell,row))),step(.4,h1(vec2(cell+2.,row))));  // book spines
      if(kind==2)g=mix(vec3(.9,.9,.88),mix(vec3(.2,.55,.4),vec3(.9,.3,.3),h1(vec2(cell,row))),step(.5,h1(vec2(cell+5.,row))));  // medicine boxes
      if(kind==1){shelf=step(1.4,yh-fy)*step(yh-fy,2.5)*step(.18,abs(fract(sh*.5)-.5));g=mix(vec3(.12,.1,.09),vec3(.9,.85,.7),step(.82,h1(vec2(floor(sh*9.),floor((yh-fy)*7.)))));}  // menu boards: dark with rows of light text
      ic=mix(kind==1?vec3(.62,.5,.38):vec3(.72,.7,.64),g*(.55+.45*h1(vec2(cell*3.,row))),shelf);}
    else if(t==tf)ic=(kind==1?vec3(.5,.34,.24):vec3(.6,.6,.56))*(.88+.12*abs(step(.5,fract(sh/.6))-step(.5,fract(dep/.6))));  // floor tiles
    else{float fx=fract(sh/2.4);bool lamp=!closed&&fx>.25&&fx<.75&&(abs(dep-2.)<.3||abs(dep-4.5)<.3);ic=lamp?(kind==1?vec3(1.,.82,.55):vec3(1.,.98,.9))*1.5:vec3(.78,.78,.74);}  // ceiling with light panels
    if(kind==5||kind==0){  // low display close to the glass, leaving the doorway free
      float x=s0+ds*.78/dn,y=y0+dd.y*.78/dn-fy;
      if(abs(x)>1.14&&y>0.&&dep>.78){
        float id=floor(x*1.9),u=fract(x*1.9)-.5,h=.35+.26*h1(vec2(id,3.));
        if(y<h)ic=vec3(.39,.27,.19)*(.84+.16*step(.1,fract(x*5.)));
        if(kind==5){
          float v=y-h;
          if(v>0.&&v<.32&&abs(u)<.23+.35*v)ic=vec3(.54,.28,.18);
          float tall=h1(vec2(id,6.));
          vec2 pos=vec2(u,(v-.48-.14*tall)*(1.55-.42*tall));
          vec2 petals=fract(pos*3.2+vec2(id*.3,0.))-.5;
          if(length(pos)<.38+.12*abs(petals.x))ic=vec3(.18,.37,.19);
          if(tall<.78&&length(pos)<.39&&length(petals)<.41)ic=mix(vec3(.98,.77,.41),vec3(.94,.26,.33),step(.5,h1(vec2(id,2.))));
        }else if(y>h&&y<h+.37&&abs(u)<.35)ic=mix(vec3(.68,.55,.31),vec3(.29,.44,.49),h1(vec2(id,8.)));
      }}
    float night=clamp(g_lamp_i,0.,1.);
    ic*=(.66+.34*night)*exp(-dep*.095);
    if(closed)ic*=mix(vec3(.55,.6,.65),vec3(.035,.05,.075),night)*exp(-dep*.18);  // only borrowed daylight and the sky reflection remain
    else if(col.b>.5)ic*=mix(vec3(1.),vec3(1.23,1.14,1.02),night);
    vec3 R=reflect(-V,N);
    vec3 sk=R.y>0.?mix(g_sky_hor,g_sky_top,clamp(R.y*1.5,0.,1.)):mix(g_sky_hor,g_gnd*1.5,clamp(-R.y*2.,0.,1.));
    float glow=.16+.55*pow(1.-clamp(abs(dot(N,V)),0.,1.),3.);
    a=mix(ic,sk,glow*(closed?1.:1.-.52*night));}
  if(cls==18&&col.a<.75)a*=folds(P,N,dist);  // curtain folds (alpha .5, generator.gd)
  float lmp=0.;  // a room's lamps (generator.gd _lamp): on with its window's lit share; 1 lights the room, 2 a glowing shade
  if(cls==18&&col.a>.755&&col.a<.975){bool sh=col.a>.865;lmp=(col.a-(sh?.87:.76))*10.<g_win?(sh?2.:1.):0.;}
  float cgl=0.,csun=0.;
  if(m==15){a=cabin(lp,normalize(lp-lc),ls,col.rgb,cgl,csun);
    float fr=g_frost*step(.3,car_h)*step(.4,fract(col.a*float(CAR_COUNT-1)+.5));  // parked cars only (traffic.gd marks a moving car's alpha), most of them
    a=mix(a,vec3(.92,.95,.98),clamp(fr*(.8+1.4*vn(lp.zy*5.+lp.x*3.)-.5),0.,.95));}  // frost: patchy, thickest in the corners
  bool tree=m==12&&col.a>.955&&col.a<.995;  // a broadleaf tree's crown: its leaves fall (vertex()), it does not turn into brown twigs
  if(m==4&&col.a>29.)a=rock(N,P,lp,int(col.a-29.5),car_h,dist*g_pxk)*(dot(col.rgb,vec3(.333))/.55);
  else if(m==4&&col.a>2.5){int k=int(col.a-1.5);if(k>8)a=bark(k,col.rgb,lp,car_h,dist*g_pxk);else a=col.rgb*(.8+.4*vn3(P*6.));}
  if(m==12&&instanced&&abs(col.a-.8)<.02)a=mix(a,vec3(.6,.51,.32)*(.75+.5*h1(floor(P.xz*7.))),g_bare*.85);  // uncut grass withers to straw
  else if(m==12&&abs(col.a-.92)>.005){float lu=dot(a,vec3(.3,.59,.11));a=mix(a,mix(g_leaf_a,g_leaf_b,h3(floor(P*.9)))*(col.a<.91?vec3(.62,.46,.7):vec3(1.))*(lu/.3),g_lm*(col.a<.91?.8:1.));
    if(tree){float au=smoothstep(0.,.2,g_leaf_a.r-g_leaf_a.g);  // autumn: maple orange, rowan red with its berries, oak brown, birch and aspen yellow
      a*=mix(vec3(1.),abs(col.a-.97)<.004?vec3(.66,.42,.28):abs(col.a-.96)<.004?vec3(.72,.36,.3):abs(col.a-.99)<.004?vec3(.55,.5,.4):vec3(.7,.78,.42),au);
      if(abs(col.a-.96)<.004)a=mix(a,vec3(.78,.09,.04),smoothstep(0.,.05,au)*step(.91,h3(floor(P*11.)))*fd(.09,dist*g_pxk));}  // dwarf birch (alpha .9) turns red, not yellow; evergreen hedges (alpha .92) stay as they are
    if(!tree)a=mix(a,vec3(.26,.23,.2)*(.65+.7*step(.5,vn3(P*5.))),g_bare*(1.-held));
    if(held*g_bare>.6&&abs(col.a-.93)<.005)a=vec3(.47,.31,.18)*(.7+.6*h3(floor(P*13.)+3.));}
  if(m==10)a=mix(a,g_grass*(dot(a,vec3(.3,.59,.11))/.32),g_gm*col.a);  // alpha: how much of the ground takes the season's tint (rock on Sälka keeps its own colour)
  if(g_parch>0.&&((m==10&&col.a>=.99)||(m==12&&abs(col.a-.8)<.02))){float pw=vn(P.xz*.09+7.)*.65+vn(P.xz*.5)*.35;  // some lawns and slopes dry out first, others stay green
    a=mix(a,vec3(.40,.355,.215)*(dot(a,vec3(.3,.59,.11))/.32),.85*g_parch*smoothstep(.38,.68,pw));}
  if(m==10&&FPN>0){vec2 fu=(P.xz-field_rect.xy)*field_rect.zw;if(fu.x>0.&&fu.y>0.&&fu.x<1.&&fu.y<1.){float fm=textureLod(field_map,fu,0.).r;tilled=fm>.62;if(fm>.5)a=field(a,P,fm,dist*g_pxk,1.-smoothstep(SWARD_R*.7,SWARD_R,distance(wp.xz,CAMERA_POSITION_WORLD.xz)));}}
  if(m==22&&!instanced){vec4 c0=texelFetch(g_crops,ivec2(int(col.r*16.),0),0),c1=texelFetch(g_crops,ivec2(int(col.r*16.),1),0);  // a crop's side: stalks, darker down among them
    vec2 tg=normalize(vec2(-N.z,N.x)+1e-4);float s=dot(P.xz,tg);
    float l=vn3(P*vec3(2.2,1.4,2.2))*.6+vn3(P*5.)*.4*fd(.25,dist*g_pxk);
    a=mix(c0.rgb,vec3(.3,.45,.2),c1.a*(1.-smoothstep(.55,.85,col.a)))*(l>.6?1.22:l<.4?.68:1.)*(.45+.55*smoothstep(0.,.9,col.a))*(.9+.2*step(.5,fract(s*7.))*fd(.14,dist*g_pxk));}
  if(m==24){int k=int(col.r*16.);vec4 c0=texelFetch(g_crops,ivec2(k,0),0),c1=texelFetch(g_crops,ivec2(k,1),0);  // a blade, a leaf, an ear, a flower or a berry
    a=c0.rgb*(.85+.3*fract(col.b*5.3))*mix(.45,1.,k>7&&k<12?max(col.a,.5):col.a);
    if(k>7&&k<12){float t=fract(col.b*23.7),t2=fract(col.b*61.3);  // no two stalks the same green, and last year's dead ones among them, more in some spots
      a*=mix(vec3(1.16,1.04,.7),vec3(.84,1.,1.08),t2);
      if(t<.06+.34*smoothstep(.45,.75,vn(P.xz*.45)))a=mix(vec3(.46,.33,.19),vec3(.74,.64,.42),t2)*mix(.6,1.,col.a);}
    if(k>7&&k<12){vec3 gd=k==8?vec3(.392,.455,.243):k==11?vec3(.369,.353,.227):vec3(.353,.361,.259);  // wild growth comes up out of the ground's own colour (generator.gd _cover_colour)
      gd=mix(gd,g_grass*(dot(gd,vec3(.3,.59,.11))/.32),g_gm)*clumps(turf(P.xz,dist*g_pxk));a=mix(gd*.88,a,smoothstep(.02,.42,col.a+(h1(floor(P.xz*40.))-.5)*.16));}
    if(col.g<.5)a*=1.+.9*col.g*col.a;  // laid over it shows its paler side, so a gust is seen crossing the field
    if(k==4)a=mix(a,vec3(.3,.45,.2)*mix(.6,1.,col.a),c1.a*(1.-smoothstep(.55,.85,col.a)));  // rape: flowers on top, green stalks below
    if(col.g>.5){float t=fract(col.b*11.7);
      a=k==8?(t<.4?vec3(.95,.93,.85):t<.75?vec3(.96,.82,.18):vec3(.6,.4,.75))  // ox-eye daisy, buttercup, clover
        :k==11?vec3(.78,.28,.56)  // fireweed
        :k==10?vec3(.42,.3,.26)*(.85+.3*t)
        :k==12?vec3(.2,.24,.48)
        :k==13?vec3(.72,.08,.1)
        :a*vec3(1.18,1.1,.85);}  // ears
    if(k>=1&&k<=3){  // cereals against the sun: the tops light up round it, and one ear after another flashes as it sways
      vec3 V=normalize(CAMERA_POSITION_WORLD-wp);float t1=fract(col.b*17.3),t2=fract(col.b*41.9);
      vec3 n=normalize(vec3((t1-.5)*.9+.12*wind_k()*sin(TIME*2.1+col.b*40.),1.,(t2-.5)*.9));
      glint=vec3(1.,.9,.7)*col.a*col.a*(col.g>.5?1.:.35)*(1.2*pow(max(dot(-V,g_sun_dir),0.),8.)+9.*pow(max(dot(reflect(-V,n),g_sun_dir),0.),60.));}
    N=normalize(mix(N,vec3(0.,1.,0.),.7));}  // lit like the ground it grows from, not each blade its own facet
  float bare=0.;
  if(m==10){float sd=shore(P.xz);if(sd<4.5){  // the waterline: wet earth, then sand and bare soil in patches up the bank; grass seldom grows into the water
    bool fj=g_fjall>.5;float up=P.y-texelFetch(g_level,ivec2((P.xz-g_shore_rect.xy)*g_shore_rect.zw*vec2(textureSize(g_level,0))),0).r;
    float n=(vn(P.xz*.3)-.5)*.5+(vn(P.xz*2.1)-.5)*.35,w=smoothstep(.25,.75,vn(P.xz*(fj?.07:.03)+9.)),d=max(sd*.7,up*4.)+n;  // how far up the bank: by height, so the strip stays low on a steep one
    if(fj){vec3 tone;vec4 c=cobbles(P.xz,1.-smoothstep(.1+.4*w,.7+.9*w,d),dist*g_pxk,tone);  // washed clean by the spring floods, and fewer stones up into the grass
      a=mix(a,mix(vec3(.55,.55,.53),vec3(.56,.52,.46),vn(P.xz*.6))*tone*c.x,c.y);N=normalize(N+vec3(c.z,0.,c.w)*c.y);bare=c.y;}
    else{vec3 soil=mix(vec3(.27,.197,.13),vec3(.5,.4,.27),smoothstep(.45,.6,vn(P.xz*.05+3.)))*(.75+.5*vn(P.xz*5.))*(.9+.2*h1(floor(P.xz*14.))*fd(.07,dist*g_pxk));  // black-brown earth or sand by long stretches
      bare=.9*(1.-smoothstep(.2+.3*w,.8+.5*w,d));a=mix(a,soil,bare);}
    a*=1.-.3*(1.-smoothstep(.1,.5,d));}}  // darker where it is wet
  if(m==16)a=col.rgb*(.93+.07*h1(floor(P.xz*7.)));
  if(m==23){  // a car's paint (alpha: this car's dirtiness): a dusty or salty film, thickest low on the doors where the road splashes up, washed off by rain
    float lo=1.-smoothstep(.25,1.,lp.y),n=vn(lp.xz*vec2(2.3,1.1)+lp.y*1.7)*.6+vn(lp.xz*9.)*.4*fd(.1,dist*g_pxk);
    float d=clamp(g_dirt*col.a*1.7*(.8+.6*lo)*(.75+.5*n)*(1.-.5*g_puddle),0.,.85);  // summer .35 x a typical car gave a film of about 10 %: it looked clean
    a=mix(a,mix(vec3(.5,.45,.38),vec3(.56,.57,.58),smoothstep(.1,.5,g_snow)),d);  // beige dust, grey road salt where there is snow
    a*=mix(.55,1.,smoothstep(.12,.6,lp.y));  // the underside sits in its own shade: sills and wheel arches are dark where the body meets the ground
    m=4;}  // then it takes snow on the roof and bonnet like any solid
  if(g_rime>0.&&(m==12||m==5||(m==4&&col.a>9.5&&col.a<10.5)))a=mix(a,vec3(.84,.89,.97),g_rime*(.35+.45*vn3(P*7.)));
  if(g_snow>0.&&m!=21&&m!=1&&m!=18&&m!=13&&m!=15&&m!=16&&m!=17&&m!=19&&m!=20&&(m!=27||col.a<.1)){float n=vn(P.xz*.3)*.55+vn(P.xz*1.3)*.3+h1(floor(P.xz*6.))*.15,th=1.-g_snow;
    float cov=smoothstep(th-.05,th+.05,n)*(m==4||(m>5&&m<9)?smoothstep(.75,.92,N.y):smoothstep(.3,.7,N.y));
    if(m==5||m==12)cov*=step(.42,vn3(P*2.2));
    if(m==2)cov*=.8+.15*vn(P.xz*.15);  // packed snow on the road, a little greyer in soft patches; a hard-edged pattern showed the road polygons as lilac planes
    if(m==3)cov=step(.6,g_snow)*.8;
    a=mix(a,vec3(.92,.94,.98)*(.95+.05*h1(floor(P.xz*9.))),cov);}
  if(!instanced&&(m==2||(m>9&&m<13)||m==16)&&N.y>.5)a*=mix(vec3(1.),g_snow>.5?vec3(.62,.70,.82):vec3(.42,.44,.45),foot(P.xz,dist*g_pxk));  // earth and shade close in under what stands there
  if(m==26)a=col.a>.75?col.rgb*(col.a>.9?2.2:1.6):col.rgb*(col.a>.25?.7:1.);  // no snow on them
  bool neon=false;
  if(m==27&&col.a>.1){  // signs.gd: signs shine day and night. Ceiling (.6), dial marks (.8) and lamps (1) follow dusk.
    float k=col.a,t=TIME,power=1.;bool tube=k>.85||k<.5;
    neon=k<.5||abs(k-.7)<.04||abs(k-.9)<.04||g_lamp_i>.05;
    if(k>.3&&k<.5&&(fract(t*.13)<.12?h1(vec2(floor(t*17.),3.))<.55:h1(vec2(floor(t*3.),5.))<.06))power=.28;  // a flickering tube
    if(k<.3&&fract((P.x+P.z)*1.1+floor(t*6.)/3.)<.34)power=.18;  // bulbs that run
    a=neon?(tube?col.rgb*1.8+.1:col.rgb*1.25)*power:k<.65?vec3(.86):tube?mix(col.rgb,vec3(.62),.5)*.8:col.rgb*.92;}
  bool emis=m==27?neon:m==26?col.a>.75:m==1?col.a<g_win&&cur:m==19||((m==13||m==17)&&dot(a,vec3(.3,.59,.11))>.45);
  vec3 nb=cls==28?N*.6:N;float up=cls==28?.45+.4*N.y:N.y;  // no lawn lights a car's roof from below
  vec3 li=g_amb*(.62+.38*up)+g_gnd*(.5-.5*up);  // sky/ground ambient, as in 04
  vec3 ib=max(vec3(g_ibl_r.x+dot(g_ibl_r.yzw,nb),g_ibl_g.x+dot(g_ibl_g.yzw,nb),g_ibl_b.x+dot(g_ibl_b.yzw,nb)),vec3(.02));
  vec3 ib0=vec3(g_ibl_r.x,g_ibl_g.x,g_ibl_b.x);
  li*=mix(vec3(1.),(ib/dot(ib,vec3(.3,.59,.11)))/(ib0/dot(ib0,vec3(.3,.59,.11))),.6);  // image based: how the sky's colour differs where the surface faces (g_amb is already the sky's mean), at the ambient's own brightness
  if(!instanced&&(m==2||m==10||m==11||m==16||((m==4||(m>5&&m<9))&&abs(N.y)<.7)))li*=1.-AO_K*floor(occl(P,N)*4.+.5)/4.;
  if(m!=18&&g_bounce.r>0.)li+=g_bounce*(.5-.5*N.y)*(1.-.8*cloud(P.xz+g_sun_dir.xz*(DECK-P.y)/max(g_sun_dir.y,.08),.12));  // the ground round about lies under the same cloud shadow as this point
  vec3 ex=vec3(0.);
  if(g_shader_lamps>.5&&!emis&&m!=18){  // Mobile: 04's lamp model in the shader; sodium is near-monochrome, so it lights brightness more than colour
    vec3 lum=vec3(dot(a,vec3(.3,.59,.11)));vec3 am=mix(a,lum,.75);
    if(g_lamp_i>0.)for(int i=0;i<24;i++){if(L[i].y<0.)continue;vec3 v=L[i]-P;float dl=length(v);
      float k=1.-length(v.xz)/(max(v.y,0.)*TANA+.4),at=1./(1.+dl*dl*.025);
      ex+=am*g_lamp_col*g_lamp_i*g_fx*at*(smoothstep(-.2,.35,k)*max(0.,dot(N,v/dl))*1.7+.12)*smoothstep(26.,16.,dl);}  // range like the engine spots, or 24 faint glows sum to an orange cast
    for(int i=0;i<4;i++){if(TL[i].y<0.)continue;vec3 v=TL[i]-P;float dl=length(v);ex+=a*tail_col*g_fx*(max(0.,dot(N,v/dl))*1.4+.15)/(1.+dl*dl*1.1);}
    if(g_lamp_i>0.)for(int i=0;i<4;i++){if(HP[i].y<0.)continue;vec3 v=P-HP[i];float dl=length(v);vec3 u=v/dl;  // a white cone from the nose: the road in front lights up as a wedge
      float cone=smoothstep(.9,.985,dot(u,normalize(HD[i])));
      if(dot(HD[i],HD[i])>2.)cone*=.1+.9*smoothstep(3.,22.,dl);  // from behind the wheel the road by the bonnet blinded
      ex+=(a*2.4+.05)*vec3(1.,.97,.88)*g_lamp_i*g_fx*cone*(.3+.7*clamp(-dot(N,u)*5.,0.,1.))*1.6/(1.+dl*dl*.012)*smoothstep(45.,25.,dl);}}
  if(g_lamp_i>0.&&!emis&&m!=1&&m!=18)for(int i=0;i<32;i++){if(WN[i].y<-999.)continue;  // light from lit windows: a fan on the ground in front, fading over ~4 m
    vec3 v=WN[i].xyz-P;if(WN[i].w>9.){float l=length(v);if(WN[i].w>=12.){  // the bonfire: far round it, and never still
      ex+=a*vec3(1.,.5,.18)*g_fx*(WN[i].w-12.)*3.2/(1.+l*l*.022)*smoothstep(48.,20.,l)*(.86+.1*sin(TIME*11.)+.08*sin(TIME*17.3+2.))*(.25+.75*max(0.,dot(N,v/l)));continue;}
      if(l<6.)ex+=a*(WN[i].w>10.5?vec3(.62,.78,1.):vec3(1.,.66,.32))*g_lamp_i*g_fx*.55*exp(-l*.5)*smoothstep(6.,3.,l)*(.3+.7*max(0.,dot(N,v/l)));continue;}
    vec2 n=vec2(cos(WN[i].w),sin(WN[i].w));float d=-dot(v.xz,n),lat=abs(dot(v.xz,vec2(-n.y,n.x)));
    if(d<-.05||d>6.)continue;float dl=length(v);
    ex+=a*win_col*g_lamp_i*g_fx*1.5*smoothstep(.1,.45,d)*exp(-d*.55)*smoothstep(.75+d*.5,.25+d*.3,lat)*(.35+.65*max(0.,dot(N,v/dl)))*step(-.3,v.y);}  // only what lies below the window
  if(g_lamp_i>.05&&!emis&&m!=1&&m!=18&&SN>0){vec3 e=vec3(0.);for(int i=0;i<SN;i++){vec3 v=SG[i].xyz-P;float l=length(v);if(l>SH[i].w)continue;  // the signs' own colours on the ground and the walls round them
    float c=v.y/l,aim=SH[i].w>20.?.04+.96*smoothstep(.34,.56,c):.2+.8*smoothstep(-.15,.5,c);  // a station's lamps sit in the ceiling and shine down: a pool with an edge
    e+=a*SH[i].rgb*g_fx*aim*(.1+.9*max(0.,dot(N,v/l)))/(1.+l*l*.045)*smoothstep(SH[i].w,SH[i].w*.45,l);}
    ex+=e/(1.+max(e.r,max(e.g,e.b))*.9);}  // snow and white walls keep the colour instead of burning out
  float keep=1.;
  if(m==18)li*=1.25;  // indoors a little brighter than the sky light alone, so rooms read from the street, not the sky blue, so paints read; a room gets no sun but where it falls through a window; this stands in for daylight bounced round it; the sun comes in through the engine's shadow map
  if(cls==28&&col.a<.95)li+=g_sky_hor*(.09+.085*max(N.y,0.));  // daylight from the side windows on the upholstery
  float alpha=1.;
  if(cls==28&&(col.a>.99||abs(col.a-.7)<.015)){  // the driver's cabin: a soft sky reflection across the edges of the vinyl
    vec3 eye=normalize(CAMERA_POSITION_WORLD-wp);
    float edge=1.-clamp(dot(N,eye),0.,1.);
    ex+=g_sky_hor*.105*edge*edge*smoothstep(-.2,.35,N.y);
    if(g_lamp_i>.05){
      // Warm spill from the instruments and the radio. lp is in the car's frame for the fixed trim.
      vec3 d=(lp-vec3(.36,.89,.615))*vec3(4.,9.,10.);
      vec3 r=(lp-vec3(.02,.76,.60))*vec3(7.,10.,12.);
      ex+=g_lamp_i*(vec3(.12,.046,.008)*(1.-smoothstep(.1,1.,dot(d,d)))+
                    vec3(.025,.076,.044)*(1.-smoothstep(.03,1.,dot(r,r))));
      // A street lamp passing over the windscreen catches the dash and the wheel.
      for(int i=0;i<3;i++){
        vec3 v=L[i]-P;
        float fall=1.-smoothstep(.1,1.,length(v.xz)/max(v.y*TANA,.1));
        ex+=a*g_lamp_col*g_lamp_i*.4*fall*max(0.,dot(N,normalize(v)));
      }
    }
  }
  if(m==13&&!emis){keep=.65;ex=ex*keep+g_sky_hor*.55*.35;}  // dark tail lamp glass mirrors the sky a little
  if(m==1&&!emis){  // window glass: see-through into the room (GLASS variant), mirroring the sky more at a grazing angle
    vec3 V=normalize(CAMERA_POSITION_WORLD-wp),R=reflect(-V,N);
    vec3 sk=R.y>0.?mix(g_sky_hor,g_sky_top,clamp(R.y*1.5,0.,1.)):mix(g_sky_hor,g_gnd*1.5,clamp(-R.y*2.,0.,1.));
    float F=.1+.75*pow(1.-abs(dot(N,V)),3.);
    if(cur){keep=1.-F;ex=ex*keep+sk*F;}  // curtains behind the pane: they take the light, the glass mirrors the sky over them
    else{keep=0.;ex=mix(sk,g_amb*.25,.35);alpha=clamp((F-.12)*1.6,0.,1.);
      if(col.a<g_win){ex+=vec3(.949,.831,.580)*.55;alpha=max(alpha,.3);}}}  // lit: you see the lamp-lit room through a warm veil, and far off, where the furniture is not drawn, the window still glows  // straight on you mostly see into the room; the sky takes over toward a grazing angle
  if(m==15){  // the pane mirrors the sky, more at a grazing angle, in smeared diagonal streaks
    vec3 V=normalize(CAMERA_POSITION_WORLD-wp),R=reflect(-V,N);
    vec3 sk=R.y>0.?mix(g_sky_hor,g_sky_top,clamp(R.y*1.5,0.,1.)):mix(g_sky_hor,g_gnd*1.5,clamp(-R.y*2.,0.,1.));
    sk*=.85+.35*smoothstep(.45,.55,fract(lp.z*1.1-lp.y*1.8));
    float F=.1+.7*pow(1.-abs(dot(N,V)),3.);keep=1.-F;ex=ex*keep+sk*F+vec3(1.,.55,.25)*cgl*g_lamp_i*.12*keep;}  // lit dashboard at dusk
  float pud=0.;  // standing water on flat roads and gravel after rain: patches of 1-4 m, more the wetter the ground
  if((m==2||m==11)&&g_puddle>.05&&flat_n.y>.97){pud=smoothstep(-.02,.02,vn(P.xz*.42+7.)*.65+vn(P.xz*1.3)*.35-.8+.22*g_puddle-(m==11&&col.a<.75?.08:0.));  // stones drain
    N=normalize(mix(N,flat_n,pud));a=mix(a,a*.55,pud);a=mix(a,a*1.5+.04,drops(P.xz,TIME)*g_rain*pud*fd(.5,dist*g_pxk));}
  if((m==2||m==10||m==11)&&g_rain>.01&&flat_n.y>.9){  // raindrops striking the ground: small rings in two layers, more the harder it rains
    float hit=max(drops(P.xz*2.,TIME*1.6),drops(P.xz*2.+.37,TIME*1.6+.45)*step(.35,g_rain));
    a=mix(a,a*1.5+.14,hit*min(1.,g_rain*1.6)*fd(.12,dist*g_pxk));}
  float down=.3;  // how high in the sky the mirrored ray goes
  float shine=.8;
  if(m==10&&ditch_w.y>.01&&g_snow<.6){  // water in a ditch (generator.gd _ditch_depth): h metres above it, the shore ragged; bare wet earth along it, drier and grassier up the bank
    float h=.26*(1.-g_ditch*ditch_w.y)-ditch_w.x+(vn(P.xz*1.7)-.5)*.09+(vn(P.xz*6.)-.5)*.04+(vn(P.xz*19.)-.5)*.015*fd(.05,dist*g_pxk);
    float mud=1.-smoothstep(.01,.15,h),k=1.-smoothstep(-.012,.0,h);
    a=mix(a,vec3(.17,.13,.085)*(.8+.4*vn(P.xz*9.)),mud*.9);a*=1.-.35*(1.-smoothstep(.0,.05,h));
    float vy=normalize(CAMERA_POSITION_WORLD-wp).y;  // brown to the bottom straight down, the bright sky at a grazing angle, broken by slow ripples
    a=mix(a,mix(a,vec3(.05,.042,.028),smoothstep(.0,-.07,h)),k);N=normalize(mix(N,vec3(0.,1.,0.),k));a=mix(a,a*1.5+.04,drops(P.xz,TIME)*g_rain*k*fd(.5,dist*g_pxk));
    pud=k*(.16+1.15*pow(1.-clamp(vy,0.,1.),2.5))*(.72+.5*mix(.5,vn(P.xz*vec2(2.6,3.4)+TIME*vec2(.12,.09)),fd(.4,dist*g_pxk)));
    pud=max(pud,.14*(1.-smoothstep(.0,.035,h)));down=clamp(vy*1.5,0.,1.);shine=1.05;}  // the wet edge glistens a little
  float refl=max(m==3?.28+.12*wv:m==2?g_wet:m==11&&col.a<.75?g_wet*.6:0.,pud*.95);
  if(m==3&&dist>290.){float up=normalize(CAMERA_POSITION_WORLD-wp).y,F=mix(.72,.98,pow(1.-clamp(up,0.,1.),4.))*(1.-.8*step(.6,g_snow));refl=0.;keep=1.-F;  // open water further off than the scene is mirrored (post.gdshader mirror()): only the sky, by the same share
    ex=ex*keep+mix(g_sky_hor,g_sky_top,smoothstep(-.02,.5,up))*vec3(.9,.87,.8)*F;}
  vec4 mk=vec4(0.);  // the mark of paint this pixel is in (dab())
  if(refl>0.){float r=min(max(refl*.45,pud*.7),.95);keep=1.-r;ex=ex*keep+mix(g_sky_hor,g_sky_top,down)*shine*r;
    vec2 res=VIEWPORT_SIZE,p=floor(SCREEN_UV*res);mat4 VP=PROJECTION_MATRIX*VIEW_MATRIX;VP[3]-=VP*vec4(g_o,0.);
    bool dabs=g_pigment>0.;vec2 q=p;float qw=0.;vec3 qb=vec3(0.);  // the spot the lights below are mirrored at: this pixel, or the middle of its mark, so that a mark is one colour
    if(dabs){mk=dab(P,wp-CAMERA_POSITION_WORLD,m==3?2.:1.);if(m==3)mk.w*=.55+.45*sin(TIME*2.3+h1(mk.xy)*40.);  // on water they come and go
      if(mk.w>0.){vec4 C=VP*vec4(mk.x,P.y,mk.y,1.);q=(C.xy/max(C.w,.01)*.5+.5)*res;qw=mk.z/(dist*g_pxk)*1.3;float h=h1(mk.xy)-.5;qb=vec3(1.+.3*h,1.,1.-.5*h)*mk.w;q.x+=qw*2.*(fract(h*57.)-.5);}}  // some stray out of the streak
    if(g_lamp_i>0.)for(int i=0;i<24;i++){if(L[i].y<0.)continue;  // lamp reflections pulled into broken vertical streaks
      vec4 M=VP*vec4(L[i].x,L[i].y-2.*LAMP_H,L[i].z,1.),B=VP*vec4(L[i].x,L[i].y-LAMP_H,L[i].z,1.);if(M.w<.5)continue;
      vec2 um=(M.xy/M.w*.5+.5)*res,ub=(B.xy/B.w*.5+.5)*res;
      float w=max(clamp(80./M.w,1.,7.),qw),s=clamp((ub.y-q.y)/(ub.y-um.y+(ub.y>um.y?1e-3:-1e-3)),-10.,10.);
      ex+=g_lamp_col*g_lamp_i*g_fx*refl*exp(-pow((q.x-um.x)/w,2.))*smoothstep(-.1,.25,s)*(1.-smoothstep(.9,2.4,s))*(dabs?qb:vec3(step(.35,h1(vec2(p.y,float(i))))))*.9;}
    if(g_lamp_i>.05)for(int i=0;i<SN;i++){  // and drawn out in the wet
      vec4 M=VP*vec4(SG[i].x,SG[i].y-2.*SG[i].w,SG[i].z,1.),B=VP*vec4(SG[i].x,SG[i].y-SG[i].w,SG[i].z,1.);if(M.w<.5)continue;
      vec2 um=(M.xy/M.w*.5+.5)*res,ub=(B.xy/B.w*.5+.5)*res;
      float w=max(clamp(SH[i].w*9./M.w,1.,12.),qw),s=clamp((ub.y-q.y)/(ub.y-um.y+(ub.y>um.y?1e-3:-1e-3)),-10.,10.);
      ex+=SH[i].rgb*g_fx*refl*exp(-pow((q.x-um.x)/w,2.))*smoothstep(-.1,.25,s)*(1.-smoothstep(.9,2.4,s))*(dabs?qb:vec3(step(.35,h1(vec2(p.y,float(i)+80.)))))*.7;}
    for(int i=0;i<4;i++){if(TL[i].y<0.)continue;
      vec4 M=VP*vec4(TL[i].x,TL[i].y-2.*TAIL_H,TL[i].z,1.),B=VP*vec4(TL[i].x,TL[i].y-TAIL_H,TL[i].z,1.);if(M.w<.5)continue;
      vec2 um=(M.xy/M.w*.5+.5)*res,ub=(B.xy/B.w*.5+.5)*res;
      float w=max(clamp(30./M.w,1.,4.),qw),s=clamp((ub.y-q.y)/(ub.y-um.y+(ub.y>um.y?1e-3:-1e-3)),-10.,10.);
      ex+=tail_col*g_fx*refl*exp(-pow((q.x-um.x)/w,2.))*smoothstep(-.1,.25,s)*(1.-smoothstep(1.5,5.,s))*(dabs?qb:vec3(step(.3,h1(vec2(p.y,float(i)+40.)))))*1.2;}}
  if(m==10&&g_dew>.01&&N.y>.9&&!tilled){  // dew: small round drops on the grass, each a tiny mirror of its own tilt, so they twinkle as you move where the sun lines up
    vec2 dq=P.xz*30.,dc=floor(dq);float dh=h1(dc+7.),dh2=h1(dc+13.);
    float drop=step(.7,dh)*(1.-smoothstep(.2,.4,length(dq-dc-.5+(vec2(dh2,fract(dh*31.))-.5)*.3)));
    vec3 Rd=reflect(-normalize(CAMERA_POSITION_WORLD-wp),normalize(vec3((dh-.85)*2.8,1.,(dh2-.5)*1.4)));
    glint=vec3(1.,.98,.92)*drop*pow(max(dot(Rd,g_sun_dir),0.),50.)*g_dew*3.*fd(.05,dist*g_pxk)/max(a,vec3(.05));}
  int blade=m==24&&col.g<.5?int(col.r*16.):0;
  if(g_pigment>0.&&g_sun_dir.y>0.&&g_sun.r>.01&&(m==10&&N.y>.7&&!tilled||blade>7&&blade<12)){  // grass is waxy and shines toward the sun even when dry (Experiment): a muted path over the lawn, faintly in the same marks; each blade near you by itself
    vec3 V=normalize(wp-CAMERA_POSITION_WORLD);float toward=dot(normalize(V.xz),normalize(g_sun_dir.xz+1e-4));
    if(toward>.5){float el=-V.y-g_sun_dir.y,b=blade>0?col.a*(.5+fract(col.b*17.3)):.75+.5*dab(P,V*dist,1.).w;
      float k=pow(toward,18.)*exp(-el*el*5.)*(1.-g_sun_dir.y)*b*2.4;  // as wide as the blades lean, and drawn out from the sun to your feet
      k*=smoothstep(.84,.93,a.g/max(a.r,.01))*(1.-bare)*(1.-bare)*(1.-g_snow);  // bare earth, sand and stones do not
      glint+=vec3(1.,.93,.6)*k;}}
  float gs=(m==15||m==1)&&!emis?.9:cls==23?.4:m==2?refl:0.;  // glossy: the sun in glass, car paint and wet road; it glows (post.gdshader's bloom)
  if(gs>.01&&g_sun_dir.y>0.){vec3 Vg=normalize(CAMERA_POSITION_WORLD-wp),Rg=reflect(-Vg,N);
    float cs=1.-.8*cloud(P.xz+g_sun_dir.xz*(DECK-P.y)/max(g_sun_dir.y,.08),.12);
    float gp=pow(max(dot(Rg,g_sun_dir),0.),m==2?24.:cls==23?60.:150.)*(m==2?.6+.8*vn(P.xz*1.7):1.);
    if(m==2&&g_pigment>0.)gp=max(gp*.2,pow(max(dot(reflect(normalize(vec3(mk.x,P.y,mk.y)-g_o-CAMERA_POSITION_WORLD),normalize(vec3(h1(mk.xy)-.5,8.,h1(mk.yx)-.5))),g_sun_dir),0.),40.)*mk.w*1.1);  // the sun in the same marks, each with a tilt of its own
    ex+=(m==2&&g_pigment>0.?g_sun*vec3(1.15,.95,.62):g_sun)*gs*gp*cs*(1.-occl(P,N))*3.;}
  if(m==18)keep*=smoothstep(145.,115.,dist);  // past the sun's shadow distance (main.gd) rooms would be sunlit through their walls
  vec3 as=a;  // what the sky light paints with
  if(g_pigment>0.&&!emis&&m!=1&&m!=3&&m!=15&&m!=18&&cls!=28){
    pig=g_pigment;
    vec3 blue=mix(g_amb,g_sky_top,.6);
    as=pigment(a,blue,pig*.65*(1.-.75*g_snow)*min(dot(g_sun,vec3(.3,.59,.11)),1.));}  // no sun, no blue shade: overcast stays as it is; over snow the shade is blue already
  if(g_pigment>0.&&g_sun_dir.y>0.&&g_sun.r>.01&&(m==12||m==5||m==24)&&!(m==24&&col.g>.5)){  // leaves and grass with the sun behind them
    vec3 V=normalize(wp-CAMERA_POSITION_WORLD);float toward=max(dot(V,g_sun_dir),0.);
    float rim=1.-abs(dot(tree?normalize(lp+vec3(0.,.001,0.)):N,V));  // thin at a clump's edge, dense in its middle
    float k=m==24?col.a*1.6*toward*toward*toward:(.3*max(-dot(N,g_sun_dir),0.)+toward*toward*toward*toward*(.25+.95*rim*rim))*(tree?1.4:m==5?.4:m==12&&col.a<.91&&col.a>.89?.12:.7);  // a spruce or a hedge is dense, the fjäll's scrub (fjall_generator.gd _scrub) a mat you look down on
    if(k>.01)thru=vec3(1.45,1.2,.4)*k*g_pigment*(1.-g_snow)*house_free(P);}
  float grit=pig>0.&&m>5&&m<9&&abs(N.y)<.5?clamp(pow(max(dot(a,vec3(.3,.59,.11)),.01)/max(dot(plain,vec3(.3,.59,.11)),.01),1.2),.6,1.3):1.;  // a wall's stains and bricks drawn harder in the sun, or its strength washes them out
  ALBEDO=emis?vec3(0.):a*keep*grit;  // engine lights (sun, Forward+ lamps) land on ALBEDO; keep scales them like 04's mix()
  if(cls==28&&abs(col.a-.98)<.009)ALBEDO=vec3(0.);  // a car's lining: the sun would leak in where it lies close under the roof
  cold=(a-as)*li*keep;
  EMISSION=emis?a:as*li*keep+ex;
  if(lmp>1.5){ALBEDO=vec3(0.);EMISSION=a*vec3(1.25,1.05,.8);}else EMISSION+=a*vec3(.62,.48,.32)*lmp;
  NORMAL=normalize((VIEW_MATRIX*vec4(N,0.)).xyz);
  if(m==15){ALBEDO*=csun;NORMAL=normalize((VIEW_MATRIX*vec4(g_sun_dir,0.)).xyz);}  // the cabin is sunlit where the sun comes in through the glass (cabin()), not by the pane's own facing; the engine's shadow at the pane still counts
#ifdef GLASS
  if(!emis){ivec2 f=ivec2(FRAGCOORD.xy)%4;if((float(BAYER[f.y*4+f.x])+.5)/16.>alpha)discard;}  // screen-door glass: a blended pane would vanish under main.gd's post quad, which is drawn from a copy taken before the transparent pass
#endif
}

void light(){
  float nl=max(dot(NORMAL,LIGHT),0.);
  if(LIGHT_IS_DIRECTIONAL){  // sun colour x intensity from the look; ATTENUATION carries the engine shadow; cloud shadows drift over the ground
    float cs=1.-.8*cloud(wp.xz+g_o.xz+g_sun_dir.xz*(DECK-wp.y)/max(g_sun_dir.y,.08),.12);
    vec3 s=g_sun*(nl+glint)*ATTENUATION*cs;
    if(pig>0.){vec3 a=max(ALBEDO,vec3(1e-3));s=(s*pigment(a,g_sun,pig*.75)+cold*smoothstep(0.,.2,nl)*ATTENUATION*cs)/a;}
    s+=g_sun*thru*mix(ATTENUATION,1.,.55)*cs;  // through the crown's own shade
    DIFFUSE_LIGHT+=s;}
  else{vec3 l=LIGHT_COLOR*ATTENUATION*(nl*1.7+.12)*g_lamp;  // lamps and tail lamps: engine spot/omni lights, 04's falloff shape
    if(LIGHT_COLOR.g>.4*LIGHT_COLOR.r){  // sodium street lamp: near-monochrome, so surface colour mostly turns to brightness (red tail lamps keep colour)
      vec3 a=max(ALBEDO,vec3(1e-3));l*=mix(vec3(1.),vec3(dot(a,vec3(.3,.59,.11)))/a,.75);}
    DIFFUSE_LIGHT+=l;}
}
