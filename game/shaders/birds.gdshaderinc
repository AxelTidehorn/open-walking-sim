// Local metres, +Z forward. Alpha tags in world/birds.gd travel with the mesh.
// Flat normals are derived from the transformed positions in world.gdshader.
vec2 bird_turn(vec2 p, vec2 pivot, float angle){
  float c=cos(angle), s=sin(angle);
  return pivot+mat2(vec2(c,s),vec2(-s,c))*(p-pivot);
}

vec3 perch_pose(vec3 p, float part, vec3 rig, float time, float seed){
  vec2 head=rig.xy;
  float t=time*rig.z+seed*37.;
  // A fast turn, a variable hold and a return. Some beats pass without a glance.
  float beat=t/1.65, f=fract(beat);
  vec2 key=vec2(floor(beat),seed);
  float aim=h1(key)*2.-1., hold=.35+.44*h1(key+1.);
  float look=smoothstep(.04,.12,f)*(1.-smoothstep(hold,hold+.09,f));
  float nod=smoothstep(.19,.28,f)*(1.-smoothstep(.34,.48,f))*step(.6,h1(key+2.));
  float breath=sin(t*5.7+.25*sin(t*1.6));
  float shake=fract(t/8.4);
  float ruffle=smoothstep(.04,.06,shake)*(1.-smoothstep(.085,.12,shake));

  if(part<.25){ // Blink around the eye line before turning the head, keeping the bill rigid.
    if(part>.08){
      float blink=1.-smoothstep(.012,.061,abs(mod(t,4.13)-2.1));
      p.y=mix(p.y,head.x*1.04,blink*.94);
    }
    p.yz=bird_turn(p.yz,head,.36*nod+.052*look-.024*breath);
    p.xz=bird_turn(p.xz,vec2(0.,head.y),aim*look*1.08);
  }else if(part<.52){
    // Longer tails swing through a smaller angle. The blackbird often flicks upwards.
    float flick=smoothstep(.62,.67,f)*(1.-smoothstep(.67,.89,f));
    float arc=rig.z<.75?.10:rig.z<1.?.23:.15;
    p.yz=bird_turn(p.yz,vec2(.55*head.x,-head.y),arc*flick*step(.43,h1(key+4.))-.09*nod);
  }else if(part<.8){
    p.x*=1.+ruffle*(.12+.05*sin(69.*t));
    p.y+=head.x*ruffle*(.045+.02*sin(69.*t));
  }
  // Body settles against the legs, leaving toes on the perch.
  float weight=smoothstep(.035,.21,p.y/head.x);
  p.yz=bird_turn(p.yz,vec2(.38*head.x,0.),weight*(.11*nod+.025*breath));
  p.y+=weight*head.x*(.017*breath-.05*nod-.04*ruffle);
  return p;
}

vec3 swan_pose(vec3 p, float part, float t){
  if(part>.9)return p; // fixed body
  // Each joint carries all the rings above it, from the nape down to the
  // breast. Turn back at the nape so the bill reaches water before the head.
  float f=mod(t,19.);
  float dip=smoothstep(2.,3.85,f)*(1.-smoothstep(4.95,7.15,f));
  float y=part<.1?1.:part; // rigid head or neck ring height (world/birds.gd)
  p.xz=bird_turn(p.xz,vec2(0.,.46),.42*sin(.92*t)*smoothstep(.48,.71,y)*(1.-dip));
  p.yz=bird_turn(p.yz,vec2(.776,.389),(-.55*dip+.06*sin(2.1*t))*smoothstep(.74,.80,y));
  p.yz=bird_turn(p.yz,vec2(.725,.344),-.38*dip*smoothstep(.67,.77,y));
  p.yz=bird_turn(p.yz,vec2(.58,.346),.18*dip*smoothstep(.51,.65,y));
  p.yz=bird_turn(p.yz,vec2(.50,.38),(.37*dip+.045*sin(t))*smoothstep(.43,.57,y));
  p.yz=bird_turn(p.yz,vec2(.42,.41),.50*dip*smoothstep(.34,.49,y));
  p.yz=bird_turn(p.yz,vec2(.33,.41),.53*dip*smoothstep(.25,.41,y));
  p.yz=bird_turn(p.yz,vec2(.24,.37),(.50*dip+.025*sin(t*1.2))*smoothstep(.17,.33,y));
  return p;
}
