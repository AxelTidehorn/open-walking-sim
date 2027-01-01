// The irregular mark of paint P lies in on a wet road or on water (issue #236, Experiment; world.gdshader, post.gdshader): its middle in xz, its half width in metres and its brightness, 0 between two.
// It lies on the ground, not on the screen: a grid along one of 32 directions out from the eye, its cells a few pixels large where they are and doubled further off.
// shortcut: a mark is swapped for another where the direction or the doubling changes as you walk; fade between two grids if that is seen
vec4 dab(vec3 P,vec3 v,float wide){  // v: from the eye to P; wide: 1 on the ground, more for the long flat strokes of water
  float d=length(v),t=floor(atan(v.z,v.x)*5.0930+.5)/5.0930,px=d*g_pxk;
  vec2 u=vec2(cos(t),sin(t)),n=vec2(-u.y,u.x);
  vec2 sz=exp2(ceil(log2(vec2(max(px*d/max(-v.y,.1)*2.5,.2),max(px*4.,.06)*wide))+vn(P.xz*.6)*.8-.4));
  vec2 c=vec2(dot(P.xz,u),dot(P.xz,n))/sz;vec4 m=vec4(0.);float best=1.;
  for(int j=-1;j<2;j++)for(int i=-1;i<2;i++){vec2 o=floor(c)+vec2(float(i),float(j)),k=o+sz*7.3+t;
    float h=h1(k),h2=h1(k+17.);vec2 q=o+.5+(vec2(h2,fract(h*31.))-.5)*.8;
    float e=length(c-q)/((.26+.36*fract(h2*23.))*(wide>2.?1.45:1.));
    if(e<best){best=e;q*=sz;m=vec4(u*q.x+n*q.y,sz.y*.5,.3+.85*h*h);}}
  return m;}
