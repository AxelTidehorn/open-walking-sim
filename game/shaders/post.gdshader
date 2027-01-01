// Full-screen post pass on a quad in front of the camera: everything of 04's look that is not surface lighting.
// Reads the lit scene (screen texture) and depth only, so it runs in Forward+ and Mobile alike.
// Glass sky-mirror and wet reflections live in world.gdshader, which knows each surface's material; water mirroring the scene is here (mirror()).
// Colour math is in 04's space (sRGB numbers, as three r128 used them); the output is linearised so Godot's sRGB output restores it.
shader_type spatial;
render_mode unshaded, fog_disabled, depth_test_disabled, depth_draw_never, cull_disabled, shadows_disabled;

#define NL 24
#define NT 4
#define NB 8
#define NP 88

global uniform float g_pigment;
global uniform float g_pxk;
global uniform vec3 g_o;  // what is drawn lies this far from its place in the world (main.gd _near_zero); here everything is in the world's places
global uniform float g_cover;
global uniform vec2 g_wind;
global uniform vec2 g_cloud_off;  // metres the deck has drifted with the wind
uniform sampler2D scr : hint_screen_texture, filter_nearest;
uniform sampler2D dep : hint_depth_texture, filter_nearest;
uniform vec3 sun_dir;
uniform vec3 sun_col;
uniform vec3 amb;
uniform vec3 fog_col;
uniform vec3 sky_top;
uniform vec3 sky_hor;
uniform vec3 lamp_col = vec3(1., .6, .26);
uniform float rays;
uniform float srays;
uniform float sun_i;
uniform float glare = 1.;  // atmosphere.gd GLARE_K
uniform float fog_d = 300.;
uniform float mist = 0.;  // ground mist (atmosphere.gd): 0 none, 1 thick
uniform vec2 mist_y = vec2(0., 6.);  // its floor, an absolute height: the low ground around the walker (main.gd), and how fast it thins upward (m)
uniform float lamp_i;
uniform float stars;
uniform float steam = 0.;  // off warm wet asphalt in the sun, 0..1 (atmosphere.gd steam)
uniform sampler2D steam_map : filter_linear, repeat_disable;  // the ground round the walker: road or not, height over the feet (steam.gd)
uniform vec4 steam_rect = vec4(0.);  // the map's corner x, z; 1 / its size; the feet's height
uniform vec3 bank = vec3(1.,0.,0.);  // a shower cloud over the horizon: which way (x, z), and how much of it 0..1 (atmosphere.gd)
uniform vec2 flash = vec2(0.);  // sheet lightning: how bright 0..1, and where along the bank, radians off its middle
uniform float bow = 0.;  // sunshine for a rainbow, 0..1; it needs rain to stand in: the bank or rain here
uniform float aurora = 0.;  // northern lights, 0 none .. 1 a strong display (atmosphere.gd)
uniform mat3 sky_m = mat3(1.);  // world direction to the celestial frame (atmosphere.gd celestial): the stars turn with the night
uniform float moon_k = 1.;  // 1 at night, .3 in daylight: a pale moon whose dark side is just sky (atmosphere.gd)
uniform vec3 moon_dir = vec3(0., -1., 0.);  // where the moon is, in the world
uniform float halo;
uniform float pal_on = 1.;
uniform float dith = 1.;
uniform float fx = 1.;
uniform vec3 L[NL];
uniform vec3 TL[NT];
uniform vec4 pump=vec4(0.);  // the nearest filling station: under the middle of its roof, 1 when there is one
uniform vec3 pump_col;
uniform vec3 PL[8];  // its lamps
uniform vec4 fire=vec4(0.,-1000.,0.,0.);  // the bonfire (festivals.gd): the middle of its foot, how high it burns 0..1
uniform vec3 BD[NB];  // lit LED destination boards facing you (traffic.gd): the middle of the text, y < -999 for none
uniform vec3 BW[NB];  // half the text's length along the board
uniform vec3 pal[NP];
uniform vec3 pal2[NP];  // the next look's palette while the light changes: pixels go over to it in a Bayer pattern
uniform float pal_w = 0.;
uniform bool gl_depth = false;
uniform sampler2D water : filter_nearest;  // the water surface's height on a grid (world_view.gd), -1000 where there is none
uniform float water_mirror=.72;  // the mirror's share looking straight down (world_view.gd from the generator)
uniform vec4 water_rect;  // its corner x, z and 1/width, 1/depth in metres; zero: no water
global uniform float g_snow;
global uniform float g_hot;  // heat over the ground, 0..1 (atmosphere.gd): clear summer middays
global uniform float g_rain;  // rain now (atmosphere.gd): drops ring on the water
global uniform sampler2D g_flow : filter_linear, repeat_disable;  // the rivers' flow (world.gdshader)
global uniform vec4 g_flow_rect;
// photo mode (main.gd): depth of field from focal length, f-number and focus; exposure; sensor noise; sun ghosts
uniform float cam_on = 0.;
uniform float f_m = .05;
uniform float fnum = 2.8;
uniform float focus_d = 5.;
uniform bool af = true;
uniform vec2 af_uv = vec2(.5);
uniform float expo = 1.;
uniform float iso_n = 0.;
uniform float flare = 0.;
uniform float rf = 0.;      // rangefinder finder: a bright patch where a second image lies over the first when the focus matches
uniform float prism = 0.;   // split-prism focusing screen (the manual body): halves of the centre circle slide apart out of focus
uniform float swirl = 0.;   // bokeh squeezed along the radius toward the edges: cat's eyes that circle the centre
uniform float bubble = 0.;  // bokeh with a bright rim
uniform float veil = 0.;    // contrast lost to stray light when the sun is near the frame
uniform vec3 tint = vec3(1.);
// the day's temperature (atmosphere.gd _mood): colour strength, contrast, and the tints of shade and light
uniform float sat = 1.;
uniform float contrast = 1.;
uniform vec3 shade_tint = vec3(1.);
uniform vec3 light_tint = vec3(1.);

const float TANA = .62;
const float LAMP_H = 5.95;  // lamp head above its ground (generator.gd LAMP_H); the ground under a lamp is L.y - LAMP_H
const vec3 tail_col = vec3(1., .2, .14);
const vec3 led_col = vec3(1., .75, .32);  // the boards' amber (traffic.gd ffbf52)
const float GK[4] = float[](.55, .95, 1.35, 1.8);  // sun ghosts: place along the line through the centre, radius, tint
const float GR[4] = float[](.03, .07, .045, .11);
const vec3 GC[4] = vec3[](vec3(1., .6, .3), vec3(.4, .8, .6), vec3(.6, .5, 1.), vec3(1., .8, .5));

float h1(vec2 p){return fract(sin(dot(p,vec2(127.1,311.7)))*43758.5453);}
float vn(vec2 x){vec2 i=floor(x),f=fract(x);f=f*f*(3.-2.*f);return mix(mix(h1(i),h1(i+vec2(1,0)),f.x),mix(h1(i+vec2(0,1)),h1(i+1.),f.x),f.y);}
// the cloud deck, shared by the sky (post.gdshader) and cloud shadows (world.gdshader): two layers drifting at different speeds, so shapes change
const float DECK=1500.;
float cloud(vec2 w,float soft){vec2 q=(w-g_cloud_off)/DECK,q2=(w-g_cloud_off*1.7-vec2(g_cloud_off.y,-g_cloud_off.x)*.35)/DECK;
  float n=vn(q*vec2(.9,4.5))*.6+vn(q2*vec2(2.2,11.))*.4,th=mix(.84,.3,g_cover);return smoothstep(th-soft,th+.2+soft,n);}  // soft: a wider edge (shadows on the ground are blurred by the sun's size)
float b2(vec2 a){a=floor(a);return fract(dot(a,vec2(.5,a.y*.75)));}
float b4(vec2 a){return b2(.5*a)*.25+b2(a);}  // 4x4 Bayer
bool sky(float d){return d<=1e-7;}  // reverse Z: cleared depth is 0
float cl_sky(vec3 cam,vec3 rd){return cloud(cam.xz+rd.xz/max(rd.y,.035)*(DECK-cam.y),0.)*smoothstep(0.,.18,rd.y)*mix(.55,.9,g_cover);}  // how much the cloud deck hides the sky along rd, as the sky draws it
// Northern lights: folded curtains running east-west, hanging from 2.6 down to 1 (in units of ~100 km), a sharp green hem and a fading violet top.
// The view ray is followed up through them, so near the horizon they stand low and long and overhead they gather to a point, as real ones do.
vec3 northern(vec3 rd,float t,int steps,float jit){
  if(aurora<=0.||rd.y<.03)return vec3(0.);
  vec3 c=vec3(0.);float dh=1.6/float(steps);
  for(int i=0;i<steps;i++){float k=(float(i)+jit)/float(steps),h=1.+1.6*k;vec2 q=rd.xz/rd.y*h;if(dot(q,q)>200.)break;
    float fold=(vn(vec2(q.x*.55+t*.012,t*.02))-.5)*2.6+(vn(vec2(q.x*1.9-t*.03,7.+t*.03))-.5)*.7;  // the slow bends, and the folds running along them
    float u=q.y+1.6+fold,l=floor(u/2.4+.5),w=u-l*2.4;  // a curtain every 240 km, the nearest a little north of overhead
    float on=smoothstep(.22,.55,vn(vec2(l*5.3+t*.006,q.x*.22+l*3.)))*smoothstep(-5.5,-4.,l)*(1.-smoothstep(.5,1.5,l));  // not all of them, nor all the way
    float ray=.2+1.1*pow(vn(vec2(q.x*11.+t*.12,l*9.+t*.05))*.6+vn(vec2(q.x*4.-t*.07,l*5.))*.4,1.6);  // the upright rays
    float st=dh*length(rd.xz)/rd.y,wd=mix(.009,.03,k),s=exp(-w*w/(wd+st*st*.5))*sqrt(wd/(wd+st*st*.5))*on*ray;  // never thinner than a step, or it breaks into stripes low down
    c+=s*exp(-k*3.)*smoothstep(0.,.03,k)*mix(vec3(.16,1.,.42),vec3(.55,.22,.75),smoothstep(.25,.9,k));}
  return c*dh*7.*aurora*smoothstep(.03,.16,rd.y);}
float bank_at(vec3 rd){  // how much of the shower cloud lies along rd: a wide wall with a billowing top, round one side of the sky
  if(bank.z<=0.)return 0.;
  float az=atan(rd.z,rd.x),n=vn(vec2(az*3.+20.,rd.y*5.))*.45+abs(vn(vec2(az*8.+50.,rd.y*12.))*2.-1.)*.3+abs(vn(vec2(az*21.,rd.y*30.))*2.-1.)*.16+abs(vn(vec2(az*50.,rd.y*70.))*2.-1.)*.09;
  float side=smoothstep(-.15,.75,dot(normalize(rd.xz+1e-5),bank.xy));
  return smoothstep(0.,.03,(.75*side-.02)*bank.z+(.42-n)*.4*smoothstep(0.,.2,side)-max(rd.y,0.)-.02)*smoothstep(0.,.25,bank.z);}  // folded noise: round heads with creases between them
vec3 bank_col(vec3 rd,float sun_up){  // slate blue under, paler where the rain hangs to the ground in slanting curtains, the billows a little lit
  float az=atan(rd.z,rd.x),y=max(rd.y,0.),n=vn(vec2(az*5.+3.,y*9.))*.6+vn(vec2(az*15.,y*24.))*.4;
  vec3 c=mix(sky_top,vec3(dot(sky_hor,vec3(.33))),.55)*vec3(.5,.55,.62)*(.75+.5*n*smoothstep(.05,.5,y));
  float edge=1.-bank_at(vec3(rd.x,rd.y+.05,rd.z));  // its heads stand in the sun
  c=mix(c,sky_hor*.8+sun_col*sun_i*.22,edge*.55*smoothstep(.03,.2,y));
  if(flash.x>0.){float da=az-atan(bank.y,bank.x)-flash.y;da-=6.28318*floor(da/6.28318+.5);
    c*=1.+vec3(1.6,1.6,1.8)*flash.x*exp(-da*da*5.)*exp(-(y-.16)*(y-.16)*16.)*smoothstep(.25,.8,n);}  // a glow from inside, so its billows show; by the cloud's own light, so it is no brighter by night
  float fall=vn(vec2((az+y*.5)*16.,1.))*smoothstep(.16,.02,y);
  return mix(c,sky_hor*vec3(.6,.65,.7),.25*smoothstep(.12,0.,y)+.35*fall);}
float steam_at(vec3 cam,vec3 rd,float dist,float t,float jit){  // how much steam lies along the view ray: a march through the lowest metre over the road
  float top=steam_rect.w+1.6,t0=0.,t1=min(dist,36.);
  if(cam.y>top){if(rd.y>=0.)return 0.;t0=(cam.y-top)/-rd.y;}
  if(t0>=t1)return 0.;
  float st=(t1-t0)/10.,sum=0.;
  for(int i=0;i<10;i++){float a=t0+st*(float(i)+jit);vec3 p=cam+rd*a;vec2 u=(p.xz-steam_rect.xy)*steam_rect.z;
    if(u.x<0.||u.x>1.||u.y<0.||u.y>1.)continue;
    vec2 m=textureLod(steam_map,u,0.).rg;float h=p.y-steam_rect.w-m.y;if(h<-.3||h>1.1||m.x<.02)continue;
    vec2 q=p.xz-g_wind*t*.12;q+=(vec2(vn(q*.9+t*.25),vn(q*.9+40.-t*.2))-.5)*1.6*max(h,0.);  // it drifts and curls more the higher it gets
    float n=vn(q*.45+9.)*.5+vn(q*1.5+vec2(0.,h*2.-t*.5))*.33+vn(q*4.-vec2(t*.4,h*4.))*.17;  // patches of road, and wisps in them
    sum+=m.x*smoothstep(.44,.72,n-max(h,0.)*.16)*(1.-smoothstep(.1,1.1,h))*smoothstep(36.,26.,a);}
  return 1.-exp(-sum*st*.55*steam);}
vec3 rainbow(vec3 rd){  // round the point opposite the sun: red outside at 42.4 degrees, violet at 40.5; the weaker second one the other way round at 50 to 53
  float a=degrees(acos(clamp(-dot(rd,sun_dir),-1.,1.))),u=(a-40.3)/2.3,v=(53.3-a)/3.4;
  #define ARC(x) (vec3(smoothstep(.45,.85,x)*smoothstep(1.15,.9,x)+.35*smoothstep(-.15,.05,x)*smoothstep(.3,.1,x),smoothstep(.2,.5,x)*smoothstep(.95,.65,x),smoothstep(-.15,.15,x)*smoothstep(.6,.3,x)))
  float az=atan(rd.z,rd.x);return (ARC(u)+ARC(v)*.28)*mix(.35,1.,vn(vec2(az*4.,rd.y*4.)))*smoothstep(.75,.25,rd.y)+vec3(.1)*smoothstep(41.,39.,a)*smoothstep(15.,40.,a);}
vec3 lin(vec3 c){return mix(c/12.92,pow((c+.055)/1.055,vec3(2.4)),step(.04045,c));}

// world position of a pixel at a depth (uses IP, IV, zk, zo from the scope it is used in)
#define WPOS(uv,d) (IV*vec4((IP*vec4((uv)*2.-1.,(d)*zk+zo,1.)).xyz/(IP*vec4((uv)*2.-1.,(d)*zk+zo,1.)).w,1.)).xyz

// puff: how much cloud there is, blended stroke by stroke (read at a way between two strokes, thin clouds became flashes of lightning), and how far it faces the sun
vec2 puff(vec3 cam,vec3 rd){vec2 w=cam.xz+rd.xz/max(rd.y,.035)*(DECK-cam.y);float n=smoothstep(.15,.55,cloud(w,.09));
  return vec2(n*smoothstep(0.,.18,rd.y),n>0.?clamp(.6+1.2*(n-smoothstep(.15,.55,cloud(w+normalize(sun_dir.xz+1e-4)*130.,.09))),0.,1.):.5);}
// The strokes of paint the sky has along rd (Experiment, --pigment): the direction whose colour the pixel takes, which is the middle of the stroke on top,
// and over its feathered edge a way between that and the one under it, so the sky is still worked out only once for a pixel.
// They lie on the sky, not on the screen: rows of cells by height, one stroke each, a few cells long and overlapping. They bend round the sun, by night round
// the moon, so one sees where it stands behind the clouds too; further off and under a grey sky they lie level, more unruly before a shower.
// tone: the paint's own shade and its bristles; spice: how much of the horizon's warmth, of the height's blue, and how pale by the sun
vec3 brush(vec3 cam,vec3 rd,float fov,out vec3 tone,out vec3 spice,out vec2 pf){
  float z=exp2(ceil(log2(fov*.0225)))*1.15,el=asin(clamp(rd.y,-1.,1.)),az=atan(rd.z,rd.x),wild=mix(.5,.2,g_cover)+1.1*bank.z;vec3 src=sun_dir.y>-.12?sun_dir:moon_dir;  // they straighten out at dusk before they turn to the moon
  float day=smoothstep(-.12,.1,sun_dir.y),len=mix(.95,mix(1.4,1.75,g_cover),day),wid=mix(.4,.5,day);
  vec3 m[2]=vec3[](rd,rd),k[2]=vec3[](vec3(0.),vec3(0.));float pile[2]=float[](0.,0.);  // 0 the stroke on top, 1 the one under it; k: along and across it, how thick the paint is there
  for(int j=-2;j<3;j++){float row=floor(el/z)+float(j),n=max(floor(6.28319*cos((row+.5)*z)/z),3.),a0=floor((az/6.28319+.5)*n);
    for(int i=-2;i<3;i++){vec2 id=vec2(mod(a0+float(i),n),row);float h=h1(id+3.),h2=h1(id+17.),h3=.02+.98*h1(id+41.);if(h3<=pile[1])continue;
      float ca=((id.x+.5+(h-.5)*.8)/n-.5)*6.28319,ce=(row+.5+(h2-.5)*.8)*z,da=az-ca;da-=6.28319*floor(da/6.28319+.5);
      vec2 v=vec2(da*cos(el),el-ce)/z;if(dot(v,v)>len*len*1.3)continue;
      vec3 C=vec3(cos(ce)*cos(ca),sin(ce),cos(ce)*sin(ca)),east=vec3(-sin(ca),0.,cos(ca));
      vec2 t=vec2(dot(src,east),dot(src,cross(east,C))),u=normalize(vec2(-t.y,t.x)+1e-4);u*=u.x<0.?-1.:1.;
      u=normalize(mix(vec2(1.,0.),u,smoothstep(.45,.9,dot(C,src)-.35*g_cover*day)*smoothstep(0.,.06,abs(sun_dir.y+.12)))+vec2(0.,(fract(h*29.)-.5)*wild));
      vec2 q=vec2(dot(v,u),dot(v,vec2(-u.y,u.x)));q.y+=q.x*q.x*.25*(h2-.5);
      float a=1.-smoothstep(.5,1.,length(q/vec2(len,wid))+(vn(vec2(q.x*2.5,q.y*11.)+id*7.)-.5)*.25);if(a<=0.)continue;
      if(h3>pile[0]){pile[1]=pile[0];m[1]=m[0];k[1]=k[0];pile[0]=h3;m[0]=C;k[0]=vec3(q,a);}
      else{pile[1]=h3;m[1]=C;k[1]=vec3(q,a);}}}
  vec3 mid=rd;tone=vec3(1.);spice=vec3(0.,0.,.5);pf=k[0].z<1.&&k[1].z<1.?puff(cam,rd):vec2(0.);
  for(int i=1;i>=0;i--){float w=k[i].z,l=pile[i],a=fract(l*37.);if(w<=0.||(i==1&&k[0].z>=1.))continue;mid=mix(mid,m[i],w);pf=mix(pf,puff(cam,m[i]),w);
    spice=mix(spice,vec3(smoothstep(.2,0.,a),smoothstep(.8,1.,a),fract(l*53.)),w);
    tone=mix(tone,(1.+.11*(l-.5)+.04*(fract(l*71.)-.5)*vec3(1.,-.6,.4))*(1.+.05*(vn(vec2(k[i].x*1.5,k[i].y*14.)+l*90.)-.5)+.025*clamp(k[i].y*3.,-1.,1.)),w);}
  return normalize(mid);}

// the scene colour of one pixel: sky and clouds, or the lit surface with its rim and haze (dist: its distance)
// still water mirrors the scene: the view ray bounced off a slightly rippled surface, marched through the depth buffer in growing steps;
// what it misses (off screen or into the sky) is the sky's gradient. The river's own sky tint and lamp streaks stay in world.gdshader.
#include "res://shaders/dab.gdshaderinc"
vec2 flow(vec2 q){  // m/s the river runs at q, as world.gdshader
  vec2 u=(q-g_flow_rect.xy)*g_flow_rect.zw;
  return g_flow_rect.z>0.&&u.x>0.&&u.x<1.&&u.y>0.&&u.y<1.?(textureLod(g_flow,u,0.).rg-.5)*3.*(1.-step(.6,g_snow)):vec2(0.);}
vec2 ripple(vec2 q,float t){return vec2(vn(q*vec2(.7,2.3)+vec2(0.,t*.7)),vn(q*vec2(2.1,.8)-vec2(t*.5,0.)))-.5;}
float drops(vec2 q,float t){  // raindrops ringing out on still water: in each 0.5 m cell now and then a ring widens and fades
  vec2 c=floor(q*2.);float h=h1(c),ph=fract(t*1.1+h);vec2 o=(c+.2+.6*vec2(h1(c+3.1),h1(c+7.7)))*.5;
  return (1.-smoothstep(0.,.02,abs(length(q-o)-ph*.22)))*(1.-ph)*step(h1(c+1.3),.7);}
float foam(vec2 q,vec2 fl,float k){vec2 u=q*3.6+vec2(31.,17.);return smoothstep(k,k+.05,max(vn(u),vn(u-fl*1.1)))*smoothstep(.3,.6,vn(q*.23));}  // flecks drawn out along the current, gathered in drifts
// The slope of the waves at q (Experiment, --pigment): three lengths running with the wind and a little across it, at half a real wave's pace, bent and
// gathered by noise so that no two crests are alike; far: metres of water a pixel spans there, over which the short ones even out
vec2 waves(vec2 q,float t,float far){
  float sp=length(g_wind),a=sp>.1?atan(g_wind.y,g_wind.x):.6;vec2 s=vec2(0.);
  float w=vn(q*.21+t*.03)*9.+vn(q*.6-t*.05)*4.,lull=.35+1.3*vn(q*.07-g_wind*t*.02);
  for(int i=0;i<3;i++){float l=i==0?3.4:i==1?1.5:.7,k=6.283/l,b=a+(i==0?.1:i==1?.75:-.6);vec2 d=vec2(cos(b),sin(b));
    s+=d*cos(dot(q,d)*k-.5*sqrt(9.81*k)*t+w*(1.+float(i)*.6))/(1.+far/l*.6);}
  return s*.045*lull*clamp(sp/5.,.35,1.5);}
// the water's height at wu, smooth between the grid's wet cells: by the nearest cell alone the test for water has to be so wide that the low
// edge of a bank mirrored the sky, in teeth as long as a cell
float level(vec2 wu){
  vec2 u=wu*vec2(textureSize(water,0))-.5,f=fract(u);vec2 o=vec2(0.);
  for(int i=0;i<4;i++){ivec2 d=ivec2(i&1,i>>1);float h=texelFetch(water,ivec2(floor(u))+d,0).r;vec2 w=mix(1.-f,f,vec2(d));if(h>-999.)o+=vec2(h,1.)*(w.x*w.y+1e-4);}
  return o.x/max(o.y,1e-6);}
vec3 mirror(vec3 c,vec3 P,vec2 uv,mat4 IP,mat4 IV,mat4 VP,vec3 cam,float zk,float zo,float t,int steps){
  vec3 V=normalize(P-cam);
  vec2 fl=flow(P.xz);float ph=fract(t/3.),wa=1.-abs(2.*ph-1.);  // the ripples drift downstream as world.gdshader's patterns do
  vec2 rp=mix(ripple(P.xz-fl*fract(ph+.5)*3.,t),ripple(P.xz-fl*ph*3.,t),wa)/length(vec2(wa,1.-wa));
  vec3 N=normalize(vec3(rp.x*.07,1.,rp.y*.07));vec4 m=vec4(0.);float hm=.5,body=0.,on=0.;  // on: how far this pixel belongs to its stroke, which dissolves into the mirror as it goes
  if(g_pigment>0.&&g_snow<.6){  // in long flat strokes, each of them mirroring one thing: the water drifts with the wind, a river with its current, where a stroke lasts 3 s
    bool runs=length(fl)>.02;float life=fract(t/3.+h1(floor(P.xz/1.7)));vec2 of=runs?fl*(life-.5)*3.:g_wind*t*.03;
    m=dab(vec3(P.x-of.x,P.y,P.z-of.y),P-cam,2.4);hm=h1(m.xy);m.xy+=of;on=m.w>0.?runs?smoothstep(0.,.45,sin(life*3.1416)):1.:0.;m.w*=on;
    float d=length(P-cam);vec2 q=mix(P.xz,m.xy,on),g=waves(q,t,d*d*g_pxk/max(cam.y-P.y,.5));
    V=normalize(vec3(q.x,P.y,q.y)-cam);
    N=normalize(vec3(rp.x*.05-g.x,1.,rp.y*.05-g.y));body=clamp(dot(N.xz,-V.xz)*7.,-1.,1.);}
  vec3 R=reflect(V,N);R.y=abs(R.y);  // at a grazing angle a ripple would turn the ray down, and the lake mirrored its own brown
  vec3 rc=mix(sky_hor,sky_top,smoothstep(-.02,.5,R.y));
  float s=.3;bool sk=true;
  for(int i=0;i<steps;i++){vec3 q=P+R*s;vec4 h=VP*vec4(q,1.);if(h.w<=0.)break;
    vec2 qu=h.xy/h.w*.5+.5;if(qu.x<0.||qu.x>1.||qu.y<0.||qu.y>1.)break;
    float dq=texture(dep,qu).x;
    if(!sky(dq)){vec3 H=WPOS(qu,dq);float ls=length(H-cam),lq=length(q-cam);if(H.y>P.y+.1+lq*.003&&lq>ls&&lq-ls<s*.4+.3){rc=texture(scr,qu).rgb;sk=false;break;}}
    s*=24./float(steps)*.3+1.;}  // 24 steps reach ~150 m; fewer steps stride further; the water itself (H.y) is no hit: far off a pixel spans half a metre of it
  if(sk&&aurora>0.)rc+=northern(R,t,8,.5);
  if(sk&&sun_i>0.){float g=pow(max(dot(R,sun_dir),0.),150.)*4.*(.6+.8*vn(P.xz*2.5+vec2(t*.4,0.)));  // the sun on the ripples: glints that glow
    if(g_pigment>0.){float h=hm;  // in marks of paint, each a small mirror with a tilt of its own, that come and go
      g*=.12;if(m.w>0.)g=max(g,pow(max(dot(reflect(normalize(vec3(m.x,P.y,m.y)-cam),normalize(vec3(h-.5,7.,fract(h*57.)-.5))),sun_dir),0.),150.)*3.*m.w*max(.55+.45*sin(t*2.3+h*40.),0.));}
    rc+=sun_col*sun_i*g;}
  float F=mix(water_mirror,.98,pow(1.-clamp(-V.y,0.,1.),4.))*(1.-.8*step(.6,g_snow));  // Fresnel: more mirror toward the far bank; frozen and snowed over in deep winter (world.gdshader)
  if(g_pigment>0.){F*=1.-.38*max(body,0.);c*=mix(vec3(1.),vec3(.8,1.02,1.2),max(body,0.));  // the side of a wave toward you shows the deep water, the far side the sky
    rc*=(1.+.14*max(-body,0.))*(vec3(1.)+(hm-.5)*vec3(.26,.02,-.22)*on);  // and no two strokes are quite one colour:
    float ac=on*.27;rc=mix(rc,sky_hor*1.12,ac*step(.84,hm));rc=mix(rc,sky_top*vec3(1.12,.95,1.15),ac*step(hm,.16));}  // some hold the sky's warm edge, some its cool height
  vec3 o=mix(c,rc*vec3(.9,.87,.8),F);  // it browns what it mirrors a little
  float sp=length(fl),k=mix(.86,.74,smoothstep(.3,1.3,sp));  // flecks of foam ride the current, more in fast water: what shows the flow, as the mirror stands still
  float fo=mix(foam(P.xz-fl*fract(ph+.5)*3.,fl,k),foam(P.xz-fl*ph*3.,fl,k),wa)*smoothstep(.08,.3,sp)*smoothstep(70.,25.,length(P-cam));
  fo=max(fo,drops(P.xz,t)*g_rain*smoothstep(40.,12.,length(P-cam)));  // raindrops ring on top of the mirror, as the foam does
  return mix(o,c*1.8+.05,fo*.45);}

// ground mist: density exp(-(y-floor)/H), flat below the floor, integrated exactly along the straight view ray from the camera
float mist_tau(vec3 cam,vec3 rd,float dist){
  float a=max(cam.y-mist_y.x,0.)/mist_y.y,b=max(cam.y+rd.y*dist-mist_y.x,0.)/mist_y.y,x=b-a;
  // only the first 800 m: the mist is a near valley layer, not a wall in front of the mountains
  x=max(cam.y+rd.y*min(dist,800.)-mist_y.x,0.)/mist_y.y-a;b=a+x;dist=min(dist,800.);
  return mist*.016*dist*(abs(x)<1e-3?exp(-a):(exp(-a)-exp(-b))/x);}
vec3 mist_col(vec3 cam,vec3 rd,float dist,float sun_up){  // lit by the sky, the sun through the cloud deck (shadow as world.gdshader), brightest toward the sun
  vec3 P=cam+rd*min(dist,200.)*.5;float cs=1.-.8*cloud(P.xz+sun_dir.xz*(DECK-P.y)/max(sun_dir.y,.08),.12);
  return mix(fog_col,sky_hor,.65)*1.12+sun_col*sun_i*cs*(.12+pow(sun_up,8.)*.4*glare);}

vec3 shade(vec2 uv,float d,mat4 IP,mat4 IV,mat4 VP,vec3 cam,float UP,vec2 res,float zk,float zo,float t,int steps,float lit,out float dist,out float clean){  // clean: how much of the pixel is a star or the moon, which skip the dither and palette
  vec3 rd=normalize(WPOS(uv,.5)-cam);
  float sun_up=max(dot(rd,sun_dir),0.);vec3 c;clean=0.;
  if(sky(d)){
    vec3 see=rd,tone,spice;vec2 pf;bool oil=g_pigment>0.&&steps>20;if(oil){rd=brush(cam,rd,abs(IP[1][1]),tone,spice,pf);sun_up=max(dot(rd,sun_dir),0.);}  // out of focus (steps 8) the strokes melt together
    float y=rd.y;float k=smoothstep(-.02,.5,y),warm=clamp((sky_hor.r-sky_hor.b)*3.,0.,1.);
    c=mix(sky_hor,sky_top,mix(vec3(k),vec3(k*k,k,sqrt(k)),warm));  // under a warm horizon red leaves last and blue comes first, so the way up goes through rose, not grey
    vec2 cq=rd.xz/max(y,.035);  // flat deck: the sky ray meets it DECK metres up, so clouds stretch into streaks toward the horizon
    float cl=oil?pf.x:cloud(cam.xz+cq*(DECK-cam.y),0.)*smoothstep(0.,.18,y);
    vec3 cc=mix(sky_hor*1.08,sun_col*.8+sky_hor*.4,pow(sun_up,14.)*sun_i*glare)*(1.-.18*g_cover*cl);  // heavy cover darkens underneath
    if(oil)cc*=mix(vec3(.82,.87,.97),vec3(1.07,1.04,1.),pf.y);  // warm on the side toward the sun, cool on its back
    c=mix(c,cc,cl*mix(oil?.75:.55,.9,g_cover));
    if(oil)c=mix(mix(c,mix(sky_hor*1.06,sun_col*.7+sky_hor*.4,sun_up*sun_up*sun_i*.6),spice.x*.16),sky_top,spice.y*.16)*tone;  // broken colour: a few strokes of the horizon's warmth or the height's blue among the others
    vec3 mid=rd;rd=see;
    if(stars>0.&&y>0.){  // stars: ~1300 points on the celestial sphere, one cell each, a pixel across, turning with the night; the Milky Way a faint band
      vec3 e=sky_m*rd;float px=2.*abs(IP[1][1])/res.y,S=70.;vec3 q=e*S,ci=floor(q);
      float hs=h1(ci.xz*2.1+ci.y*9.7+31.);
      float fade=smoothstep(0.,.14,y)*(1.-cl);
      if(hs>.93){vec3 hh=vec3(h1(ci.xy+ci.z*17.3),h1(ci.yz*1.3+ci.x*7.1+5.),h1(ci.zx*.7+ci.y*3.3+11.));
        float b=.45+.55*pow(h1(ci.xy*3.7+ci.z),2.),r=px*S*(.6+.4*b);  // a soft point, about two pixels
        vec3 sd=q-(ci+.15+.7*hh);sd-=e*dot(sd,e);  // across the view ray: how far the cell's star sits along it does not dim it
        float st=exp(-dot(sd,sd)/(r*r))*(.85+.15*sin(t*3.+hh.x*40.));
        float a=st*b*clamp(stars*1.8,0.,1.)*fade;c+=mix(vec3(.8,.88,1.),vec3(1.,.9,.72),hh.z)*a;clean=max(clean,min(a*3.,1.));}
      float band=exp(-pow(dot(e,vec3(-.868,-.198,.456))/.16,2.));
      c+=vec3(.75,.82,1.)*band*(.3+.7*(vn(e.xy*7.+e.z*5.)*.6+vn(e.xz*17.)*.4))*stars*.16*fade;}
    if(aurora>0.){vec3 na=northern(rd,t,steps,b4(uv*res))*(1.-cl);c+=na;}
    // the moon: a disc about 1.1 degrees across (twice the real one, so it reads in a picture), lit by the sun's real direction, so it shows its phase
    {float R=.025,mc=dot(rd,moon_dir),pm=2.*abs(IP[1][1])/res.y/R;  // pm: a pixel, in moon radii
     if(mc>.98){vec3 mr=normalize(cross(vec3(0.,1.,0.),moon_dir)),mu=cross(moon_dir,mr);
      vec2 mp=vec2(dot(rd,mr),dot(rd,mu))/R;float r2=dot(mp,mp);
      float full=(1.-dot(moon_dir,sun_dir))*.5,vis=moon_k*(.55+.45*clamp(stars*2.,0.,1.))*(1.-cl*mix(.7,.95,g_cover));
      float edge=(1.-smoothstep(1.-pm,1.+pm,sqrt(r2)))*vis;
      if(edge>0.){vec3 n=mp.x*mr+mp.y*mu-sqrt(max(1.-r2,0.))*moon_dir;
        float lit=smoothstep(-.04,.25,dot(n,sun_dir));edge*=mix(lit,1.,smoothstep(.3,1.,moon_k));  // in daylight only the lit part shows
        float alb=mix(.6,1.,smoothstep(.35,.6,vn(mp*2.6+3.)*.7+vn(mp*6.)*.3));
        vec3 mcol=(vec3(1.,.96,.86)*alb*lit*1.3+vec3(.5,.6,.8)*.05)*mix(1.,.8,r2);
        c=mix(c,mcol,edge);clean=max(clean,edge);}
      c+=vec3(.8,.86,1.)*pow(max(mc,0.),500.)*.25*full*vis;}}
    float bk=bank_at(mid);if(bk>0.){c=mix(c,bank_col(mid,sun_up)*(oil?tone:vec3(1.)),bk*.94);clean*=1.-bk;}
    if(bow>0.&&(bk>0.||g_rain>0.))c+=rainbow(rd)*.17*bow*max(bk,min(g_rain*1.2,1.)*.8);
    c+=sun_col*sun_i*glare*(pow(sun_up,80.)*.5+pow(sun_up,16.)*.08)*(1.-cl*mix(.55,.9,g_cover))*(1.-bk);  // the disc behind the deck
    if(oil)c=mix(c,min(c,mix(vec3(1.05,.94,.66),vec3(1.1,1.05,.86),spice.z)),smoothstep(.85,.97,sun_up));  // round the disc yellow on yellow, not one white hole
    dist=1e4;
    if(mist>0.){float fm=1.-exp(-mist_tau(cam,rd,dist)+mist_tau(cam,rd,40.));c=mix(c,mist_col(cam,rd,dist,sun_up),floor(fm*6.+.5)/6.);}  // the far mist only, so its top lies along the horizon and not as a veil round the walker
  }else{
    vec3 P=WPOS(uv,d);dist=length(P-cam);
    c=texture(scr,uv).rgb;
    if(water_rect.z>0.&&dist<300.){vec2 wu=(P.xz-water_rect.xy)*water_rect.zw;
      if(wu.x>0.&&wu.x<1.&&wu.y>0.&&wu.y<1.&&abs(textureLod(water,wu,0.).r-P.y)<.1+dist*.003&&P.y-level(wu)<.025+dist*.0008)c=mirror(c,P,uv,IP,IV,VP,cam,zk,zo,t,steps);}
    bool emis=dot(c,vec3(.3,.59,.11))>.7;  // lit windows (and lamp cores) keep more colour through the haze
    vec2 uu=uv+vec2(0.,UP/res.y);float du=texture(dep,uu).x;  // rim: the top edge of every silhouette catches the sky
    if(sky(du)||length(WPOS(uu,du)-cam)>dist*1.25+2.)c+=mix(sky_hor,sun_col,.5*sun_i)*.3*fx;
    float th=dist/fog_d,tm=mist>0.?max(mist_tau(cam,rd,dist)-.08,0.):0.;  // -.08: thin mist only shows over distance, and the first band does not cut across things near by
    float f=1.-exp(-th-tm);f=mix(floor(f*6.+.5)/6.,f,smoothstep(300.,1200.,dist));if(emis)f*=.55;  // far away the layers run into a smooth gradient: on a mountain a layer is a contour of distance, which showed as a ribbon along the ridge
      // haze and mist in flat layers, like stage flats; the mist lies low, so roofs and crowns stand out of it
    vec3 fc=mix(fog_col,sun_col*.75+fog_col*.35,pow(sun_up,5.)*sun_i*glare*(.3+.7*lit));  // air in shadow glows less toward the sun
    if(tm>0.)fc=mix(fc,mist_col(cam,rd,dist,sun_up),tm/(th+tm));
    if(bank.z>0.){vec3 hd=normalize(vec3(rd.x,.01,rd.z));float bk=bank_at(hd);fc=mix(fc,bank_col(hd,sun_up),bk*.7);f=max(f,bk*smoothstep(400.,2500.,dist)*.8);}  // the far land lies in its shadow and rain
    c=mix(c,fc,f);
    if(bow>0.&&dist>80.)c+=rainbow(rd)*.12*bow*max(bank.z*bank_at(normalize(vec3(rd.x,.01,rd.z))),min(g_rain*1.2,1.)*.8)*smoothstep(80.,500.,dist);
  }
  return c;
}

void vertex(){POSITION=vec4(VERTEX.xy,1.,1.);}

void fragment(){
  mat4 IP=INV_PROJECTION_MATRIX,IV=INV_VIEW_MATRIX,VP=PROJECTION_MATRIX*VIEW_MATRIX;
  IV[3].xyz+=g_o;VP[3]-=VP*vec4(g_o,0.);
  vec3 cam=CAMERA_POSITION_WORLD+g_o;
  vec2 res=VIEWPORT_SIZE;
  float UP=sign(PROJECTION_MATRIX[1][1]);  // which way world-up runs in uv
  float zk=gl_depth?2.:1.,zo=gl_depth?-1.:0.;  // OpenGL (Compatibility/web) NDC depth runs -1..1
  #define TOUV(w) (((VP*vec4((w),1.)).xy/(VP*vec4((w),1.)).w)*.5+.5)
  vec2 p=floor(SCREEN_UV*res);
  vec2 pq=(SCREEN_UV-.5)*vec2(res.x/res.y,1.);float prq=length(pq);
  if(prism>0.&&cam_on>.5&&prq<.2){float Sp=max(focus_d,f_m*2.),Kp=f_m*f_m/(fnum*(Sp-f_m))/.024*res.y*.5;  // the same blur as below, signed: in front of the focus one way, behind it the other
    float dp=texture(dep,SCREEN_UV).x;float Dp=sky(dp)?1e4:length(WPOS(SCREEN_UV,dp)-cam);
    float sh=clamp(Kp*(Dp-Sp)/Dp*16.,-26.,26.);
    if(prq<.1)p.x+=pq.y<0.?sh:-sh;  // the two halves of the image
    else p.x+=(fract((pq.x*.8+pq.y)*70.)-.5)*2.*sh*.7;}  // the microprism collar: facets that shatter the image
  if(g_hot>0.){  // heat shimmer: far ground just under the horizon wavers sideways, at most one pixel, in slow bands
    float dh=texture(dep,SCREEN_UV).x;
    if(!sky(dh)){vec3 Ph=WPOS(SCREEN_UV,dh);float dd=length(Ph-cam);float sl=(cam.y-Ph.y)/dd;
      p.x+=floor(sin(p.y*.45+TIME*2.6+sin(p.x*.03+TIME*.5)*2.)*.9*g_hot*smoothstep(90.,220.,dd)*smoothstep(.0,.015,sl)*(1.-smoothstep(.04,.12,sl))+.5);}}
  // horizontal strokes: runs of a row shift a pixel, only onto a neighbour of similar colour at about the same distance (stays inside surfaces)
  float run=floor((p.x+h1(vec2(p.y,3.))*24.)/(6.+floor(h1(vec2(p.y,9.))*10.)));
  float jx=floor((h1(vec2(p.y,run))-.5)*2.7+.5)*fx;
  vec2 uv0=(p+.5)/res,uv=(vec2(clamp(p.x+jx,0.,res.x-1.),p.y)+.5)/res;
  float d0=texture(dep,uv0).x,dj=texture(dep,uv).x;
  bool same;
  if(sky(d0))same=sky(dj)&&g_pigment<=0.&&stars<=0.&&dot(normalize(WPOS(uv0,.5)-cam),moon_dir)<.999;  // no strokes on a starry sky or round the moon: they tear small discs
  else{float l0=length(WPOS(uv0,d0)-cam);vec3 e=abs(texture(scr,uv).rgb-texture(scr,uv0).rgb);same=!sky(dj)&&max(e.r,max(e.g,e.b))<.12&&abs(length(WPOS(uv,dj)-cam)-l0)<.03*l0+.05;}
  if(!same)uv=uv0;
  float d=texture(dep,uv).x;
  vec3 rd=normalize(WPOS(uv,.5)-cam);
  float sun_up=max(dot(rd,sun_dir),0.),dist;
  // volumetric sun shafts from the depth buffer: march the screen line from this pixel toward the sun (away from it when the sun is behind).
  // That line is the plane of the view ray and the sun, so every surface on it shades the view ray exactly where its shadow crosses it:
  // W = cam + a*rd + b*sun_dir with b>0 puts Q(a) in shadow. Neighbouring samples on one surface shade the stretch between them.
  // shortcut: only what the depth buffer sees casts shafts (the backs of things and anything off the frame count as open air, so light
  // shines in from beyond the edge). Upgrade: march a sun depth map when there is one.
  float lit=1.;  // the share of the view ray in sunlight
  if(rays>0.&&sun_i>0.&&fx>0.){float tm=sky(d)?160.:min(length(WPOS(uv,d)-cam),160.),cs=dot(rd,sun_dir),n=max(1.-cs*cs,1e-4),ap=-1.,lp=0.,sh[12];
    for(int i=0;i<12;i++)sh[i]=0.;
    vec4 sp=VP*vec4(cam+sun_dir*1000.,1.);vec2 dl=(sp.xy/sp.w*.5+.5-uv)*sign(sp.w);
    vec2 te=mix((1.-uv)/max(dl,1e-6),-uv/min(dl,-1e-6),step(dl,vec2(0.)));float tE=min(min(te.x,te.y),sp.w>0.?1.:1e6);  // to the sun or the frame's edge
    for(int k=0;k<20;k++){vec2 q=uv+dl*tE*(float(k)+.5)/20.;float dq=texture(dep,q).x,a=-1.,l=0.;
      if(!sky(dq)){vec3 v=WPOS(q,dq)-cam;l=length(v);float vr=dot(v,rd),vs=dot(v,sun_dir);if((vs-cs*vr)/n*sun_dir.y>.3)a=(vr-cs*vs)/n;}  // b: the way from Q(a) to W; bumps under 30 cm cast nothing (the ground's own unevenness at a low sun)
      if(a>=0.){float lo=a,hi=a;if(ap>=0.&&abs(l-lp)<l*.25+1.){lo=min(a,ap);hi=max(a,ap);}
        if(lo<tm)for(int i=int(sqrt(lo/tm)*12.);i<=int(sqrt(min(hi/tm,1.))*11.99);i++)sh[i]=1.;}
      ap=a;lp=l;}
    lit=12.;for(int i=0;i<12;i++)lit-=sh[i];lit=floor(lit/2.+.5)/6.;}  // six clean bands, never dithered
  float clean,other;bool oil=g_pigment>0.&&sky(d);  // the painted sky
  vec3 c=shade(uv,d,IP,IV,VP,cam,UP,res,zk,zo,TIME,24,lit,dist,clean);
  // photo mode: circle of confusion = f^2/(N(S-f)) |D-S|/D on a 24 mm high frame, gathered over a disc of pixels
  float S=focus_d;
  if(af){float da=texture(dep,af_uv).x;S=sky(da)?1e4:length(WPOS(af_uv,da)-cam);}
  S=max(S,f_m*2.);
  float K=f_m*f_m/(fnum*(S-f_m))/.024*res.y*.5;  // blur radius in pixels per unit of |D-S|/D
  #define COC(D) min(K*abs((D)-S)/(D),12.)
  float cc=cam_on>.5?COC(dist):0.;
  vec2 asp0=vec2(res.x/res.y,1.),rv=(uv0-.5)*asp0;float rr=length(rv)/length(.5*asp0);vec2 rn=rv/max(length(rv),1e-4);
  if(cc>.7){vec3 acc=c;float wsum=1.;  // shortcut: a sharp pixel gathers nothing, so a blurred foreground ends hard against a sharp background
    for(int i=1;i<20;i++){float r=sqrt(float(i)/19.)*cc,a=float(i)*2.39996;
      vec2 o=vec2(cos(a),sin(a))*r;o-=rn*dot(o,rn)*swirl*rr*.8;  // swirl: the disc flattens along the radius, more toward the edges
      vec2 su=clamp((p+.5+o)/res,0.,1.);float ds=texture(dep,su).x,Ds;
      vec3 cs=shade(su,ds,IP,IV,VP,cam,UP,res,zk,zo,TIME,8,lit,Ds,other);
      float cs_=COC(Ds);if(Ds>dist)cs_=min(cs_,cc);  // what lies behind may not blur over what is in front
      float w=clamp(cs_-r+1.,0.,1.)*mix(1.,.3+1.6*r/cc,bubble);acc+=cs*w;wsum+=w;}
    c=acc/wsum;}
  if(steam>0.&&fx>0.){float sm=steam_at(cam,rd,dist,TIME,b4(p.yx));c=mix(c,mix(fog_col,sky_hor,.5)*.8+sun_col*sun_i*(.14+.45*pow(sun_up,3.)),min(sm,.6));}  // lit like the mist, brightest toward the sun
  vec3 bare=c;
  if(rays>0.&&sun_i>0.)c+=sun_col*rays*fx*lit*(pow(sun_up,6.)*.5+.08)*(1.-exp(-min(dist,160.)/90.));
  if(sun_i>0.){vec4 sc=VP*vec4(cam+sun_dir*1000.,1.);
    if(sc.w>0.){vec2 su=sc.xy/sc.w*.5+.5;float vis=0.,open=1.-bank_at(sun_dir);  // open: the shower cloud hides the sun, its halo and its shafts
      if(srays>0.&&length(su-.5)<1.5&&length((uv-su)*asp0)<1.3){vec2 dl=(uv-su)/36.,q=uv;float acc=0.,w=1.;  // beyond these the shafts have faded to nothing (r0, on)
        vec2 asp=vec2(res.x/res.y,1.);for(int i=0;i<36;i++){q-=dl;float near=1.-smoothstep(.0,.32,length((q-su)*asp));if(near>0.){vec2 qc=clamp(q,0.,1.);  // houses, trees and the cloud deck cut the shafts
          acc+=(sky(texture(dep,qc).x)?1.-cl_sky(cam,normalize(WPOS(qc,.5)-cam)):0.)*w*near;}w*=.97;}
        // long shafts, also with the sun a little off the frame (it shines in past a house or through the trees); thicker in haze and mist
        float r0=length((uv-su)*asp),on=1.-smoothstep(.75,1.5,length(su-.5)),hz=clamp(380./fog_d,1.,2.5);
        float sh=acc/10.*(1.-smoothstep(0.,1.3,r0))*srays*1.6*hz*on*fx;  // smooth (they were five clean bands); x1.6 stands in for the missing volumetric part
        c+=sun_col*sh*.5*open;}
      for(int i=0;i<5;i++)vis+=sky(texture(dep,clamp(su+vec2(float(i-2)*.006,0.),0.,1.)).x)?1.:0.;vis*=(1.-cl_sky(cam,sun_dir))*open/5.;  // a cloud over the sun dims its halo and ghosts
      float r=length(p-su*res)/res.y;c+=sun_col*halo*fx*vis*(pow(max(0.,1.-r/.2),2.4)*.5+smoothstep(.05,.02,r)*.8);  // the disc has a soft edge
      if(cam_on>.5&&flare>0.){vec2 asp=vec2(res.x/res.y,1.);float on2=1.-smoothstep(.45,.9,length(su-.5));  // ghosts mirrored through the centre
        for(int g=0;g<4;g++){vec2 gp=su+(vec2(.5)-su)*GK[g];float gl=length((uv-gp)*asp),gr=GR[g];
          c+=sun_col*GC[g]*flare*vis*on2*sun_i*.45*smoothstep(gr,gr*.8,gl)*(.4+.6*smoothstep(gr*.4,gr,gl));}}}}
  if(oil)c=mix(bare,c,mix(.35,1.,smoothstep(.9988,.9997,sun_up)));  // the sun is its disc and the rings round it; the whole glare over them was one white hole
  // lamps: dusty cones and round halos (24 nearest)
  if(lamp_i>0.)for(int i=0;i<NL;i++){if(L[i].y<0.)continue;
    vec2 o=cam.xz-L[i].xz,r2=rd.xz;float tc=clamp(-dot(o,r2)/(dot(r2,r2)+1e-5),0.,min(dist,400.));
    vec3 Q=cam+rd*tc;float hh=L[i].y-Q.y,k=1.-length(Q.xz-L[i].xz)/(max(hh,0.)*TANA+.15);
    float cone=hh>0.&&Q.y>L[i].y-LAMP_H?smoothstep(0.,.7,k)*(1.-hh/LAMP_H*.65)*exp(-tc/(fog_d*1.4)):0.;
    vec4 lc=VP*vec4(L[i],1.);float hl=0.,core=0.;
    if(lc.w>0.){vec2 su=lc.xy/lc.w*.5+.5;vec2 sc2=clamp(su,0.,1.);float dv=texture(dep,sc2).x;
      float vis=(sky(dv)||length(WPOS(sc2,dv)-cam)>lc.w-.6?1.:0.)*step(0.,su.x)*step(su.x,1.)*step(0.,su.y)*step(su.y,1.);
      float r=length(p-su*res)/res.y*270.,s=clamp(700./lc.w,2.5,30.);
      float rc0=max(s*.14,.8);core=vis*smoothstep(rc0*1.5,rc0*.6,r);hl=vis*(pow(max(0.,1.-r/s),2.)*.8)+core*1.2;  // soft-edged core
      if(cam_on>.5){float cb=COC(lc.w)*270./res.y;  // out of focus, the lamp spreads into a bokeh disc; swirl squeezes it, bubble rims it
        vec2 dv2=(p-su*res)/res.y*270.,ln=(su-.5)*vec2(res.x/res.y,1.);float lr=length(ln)/length(.5*vec2(res.x/res.y,1.));ln/=max(length(ln),1e-4);
        float rb=length(dv2+ln*dot(dv2,ln)*(1./max(1.-swirl*lr*.8,.2)-1.));
        if(cb>s*.14){float disc=smoothstep(cb+.7,cb-.7,rb)*mix(.6+.4*smoothstep(cb*.5,cb,rb),.15+1.4*smoothstep(cb*.6,cb,rb),bubble)*min(1.,pow(max(s*.4,1.5)/cb,2.)*2.);
          hl=mix(hl,vis*disc*1.6,smoothstep(s*.14,s*.5,cb));core*=1.-smoothstep(s*.14,s*.3,cb);}}}
    float ml=mist*exp(-max(L[i].y-mist_y.x,0.)/mist_y.y);  // the mist round the lamp head: a wide glow in banded rings
    vec3 Lc=L[i]-cam;float t3=clamp(dot(Lc,rd),0.,dist),dp=length(Lc-rd*t3);
    float mg=min(ml*exp(-t3/200.)*2./(1.+dp*dp*.5),1.);c+=lamp_col*lamp_i*fx*mg*.4;
    float cw=min(cone*(.2+.3*ml)*lamp_i*fx,.4);c=c*(1.-cw*vec3(0.,.3,.55))+lamp_col*vec3(1.,.8,.5)*cw;  // dusty cone: sodium glow swallows the blue behind it, so it stays orange instead of mixing to khaki
    c+=lamp_col*lamp_i*fx*hl*.55+vec3(.25,.3,.2)*lamp_i*fx*core*.4;}  // the lamp itself burns paler than its light
  if(pump.w>0.&&lamp_i>.05){  // the nearest filling station: the air under its roof glows, more in mist, and its lamps burn red at the rim as on film
    vec3 F=pump.xyz-cam,sq=vec3(1.,2.2,1.);float t=clamp(dot(F*sq,rd*sq)/dot(rd*sq,rd*sq),0.,dist),l=length((rd*t-F)*sq);
    c+=pump_col*fx*(exp(-l*l*.03)*.14+exp(-l*.16)*(.08+.45*mist))*max(1.-c,0.)*smoothstep(0.,14.,t);
    for(int i=0;i<8;i++){vec4 lc=VP*vec4(PL[i],1.);if(lc.w<=.3)continue;vec2 su=lc.xy/lc.w*.5+.5;if(su.x<0.||su.x>1.||su.y<0.||su.y>1.)continue;
      float dv=texture(dep,su).x,vis=sky(dv)||length(WPOS(su,dv)-cam)>length(PL[i]-cam)-.7?1.:0.,r=length(p-su*res)/res.y*270.,s=clamp(260./lc.w,2.5,26.);
      c+=(vec3(1.,.26,.14)*pow(max(0.,1.-r/s),1.6)*.75+vec3(.9,1.,.95)*smoothstep(s*.3,s*.12,r))*fx*vis;}}
  if(fire.w>0.){  // the air glows close round the flames: by how near the line of sight passes them, a shape taller than wide that narrows upward
    vec3 F=fire.xyz-cam+vec3(0.,1.9*fire.w+.3,0.),sq=vec3(1.,.55,1.);float t=clamp(dot(F*sq,rd*sq)/dot(rd*sq,rd*sq),0.,dist);
    vec3 q=(rd*t-F)*sq;q.xz*=1.+.12*clamp(q.y,-1.,4.);float l=length(q),fl=.92+.05*sin(TIME*9.)+.05*sin(TIME*14.3+1.);
    float g=min((exp(-l*l*.2)*.65+exp(-l*.36)*.45)*fx*fire.w*fl,1.);c*=1.-g*vec3(0.,.25,.6)*(1.-smoothstep(.5,.9,c.r));  // it swallows the blue behind it, as the lamps' cones do
    c+=vec3(1.,.42,.08)*g*.95*max(1.-c,0.);}
  for(int i=0;i<NT;i++){if(TL[i].y<0.)continue;vec4 lc=VP*vec4(TL[i],1.);if(lc.w<=0.)continue;  // small red halos round lit tail lamps
    vec2 su=lc.xy/lc.w*.5+.5;if(su.x<0.||su.x>1.||su.y<0.||su.y>1.)continue;float dv=texture(dep,su).x;
    float vis=sky(dv)||length(WPOS(su,dv)-cam)>lc.w-.15?1.:0.,r=length(p-su*res)/res.y*270.,s=clamp(170./lc.w,2.,16.);
    c+=tail_col*halo*fx*vis*pow(max(0.,1.-r/s),2.)*.9;}
  for(int i=0;i<NB;i++){if(BD[i].y<-999.)continue;vec4 lc=VP*vec4(BD[i],1.);if(lc.w<=.5)continue;  // a soft amber glow along each lit LED board's text
    vec2 su=lc.xy/lc.w*.5+.5;if(su.x<-.2||su.x>1.2||su.y<-.2||su.y>1.2)continue;vec2 sc2=clamp(su,0.,1.);float dv=texture(dep,sc2).x;
    float vis=sky(dv)||length(WPOS(sc2,dv)-cam)>lc.w-.4?1.:0.;
    vec4 la=VP*vec4(BD[i]-BW[i],1.),lb=VP*vec4(BD[i]+BW[i],1.);if(la.w<=.5||lb.w<=.5)continue;
    vec2 a=(la.xy/la.w*.5+.5)*res,ab=(lb.xy/lb.w*.5+.5)*res-a;float t=clamp(dot(p-a,ab)/max(dot(ab,ab),1e-3),0.,1.);
    float r=length(p-a-ab*t)/res.y*270.,s=clamp(170./lc.w,2.,12.);
    c+=led_col*halo*fx*vis*pow(max(0.,1.-r/s),2.)*.85;}
  if(cam_on>.5&&veil>0.&&sun_i>0.){vec4 sv=VP*vec4(cam+sun_dir*1000.,1.);  // stray light: the nearer the sun to the frame, the paler the shadows
    if(sv.w>0.){float ds2=length((sv.xy/sv.w)*vec2(res.x/res.y,1.));c=mix(c,sun_col*.85+fog_col*.3,veil*.45*sun_i*smoothstep(2.2,.6,ds2));}}
  float lu=dot(c,vec3(.3,.59,.11));
  c=mix(vec3(lu),c,sat)*mix(shade_tint,light_tint,smoothstep(.15,.7,lu));c=max((c-.45)*contrast+.45,0.);
  if(cam_on>.5){c*=tint;c=pow(pow(max(c,0.),vec3(2.2))*expo,vec3(1./2.2));  // exposure in light, not in sRGB numbers
    c+=(h1(p+fract(TIME*13.)*vec2(57.,91.))-.5)*iso_n*(.5+.5*(1.-dot(clamp(c,0.,1.),vec3(.3,.59,.11))));}  // sensor noise, stronger in the shadows
  if(prism>0.&&cam_on>.5){if(abs(prq-.1)<.0035||abs(prq-.2)<.003||(prq<.1&&abs(pq.y)<.0016))c*=.35;else if(prq<.2)c*=1.06;}  // the rings and the split line, and the screen's slightly brighter centre
  if(rf>0.&&abs(pq.x)<.07&&abs(pq.y)<.05){float dr=texture(dep,uv0).x,Dr=sky(dr)?1e4:length(WPOS(uv0,dr)-cam);  // the second image, shifted by the parallax of a short base
    float shr=clamp((1./Dr-1./max(focus_d,.3))*.25*res.y,-80.,80.);vec2 uvr=(vec2(clamp(p.x+shr,0.,res.x-1.),p.y)+.5)/res;float distr;
    c=mix(c,shade(uvr,texture(dep,uvr).x,IP,IV,VP,cam,UP,res,zk,zo,TIME,8,lit,distr,other)*vec3(1.06,1.,.78),.5)*1.1;}  // the patch's gold mirror
  float srf=sky(d)?0.:g_pigment*min(sun_i,1.);  // --pigment (Experiment, #229): what the sun lights stays under white, so a wall keeps its grain, and the bloom lies round it
  vec3 bl=min(max(c-mix(1.15,1.7,srf),0.),vec3(1.2));  // what is brighter than 1.15 (the sun, lamps, sun glints, lit windows) glows: it is added over 1 after the palette (the world environment's glow takes it)
  c=mix(c,.65+.5*(c-.65),step(.65,c)*srf);
  c=mix(c,.85+.15*(1.-exp(-(c-.85)/.15)),step(.85,c));  // tone mapping: a soft shoulder over .85 instead of clipping, so what the sun lights keeps its gradation
  c=clamp(c,0.,1.);
  vec3 smooth_c=c;
  if(dith>0.)c+=(b4(p)-.5)*.06;
  // palette snap: the palette sets the steps of light and tints them, the hue is mostly the scene's own (HUE_KEEP), in small steps.
  // Taking the palette's whole colour turned everything it had no entry for (shade, haze, mist) grey.
  if(pal_on>.5){bool two=pal_w>b4(p+vec2(1.,2.))*1.0667+.02;vec3 best=pal[0];float bd=1e9;
    for(int i=0;i<NP;i++){vec3 pc=two?pal2[i]:pal[i],e=c-pc;float l=dot(e,vec3(.32,.5,.18));vec3 k=e-l;float dd=l*l+2.*dot(k*k,vec3(.32,.5,.18));if(dd<bd){bd=dd;best=pc;}}
    const vec3 W=vec3(.3,.59,.11);const float HUE_KEEP=.7;
    float lc=dot(c,W),bl=mix(dot(best,W),floor(lc*48.+.5)/48.,srf*smoothstep(.5,.7,lc));vec3 own=floor((c-dot(c,W))*32.+.5)/32.;c=bl+mix(best-bl,own,HUE_KEEP);}
  c=mix(c,smooth_c,clean);
  ALBEDO=lin(clamp(c,0.,1.))+bl;
}
