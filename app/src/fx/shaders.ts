import { COMMON } from '../gfx/shared.ts'

// Cells 0..7 are dust and wisps, 8..11 breaking sheets, 12..15 grit.
// A negative opacity adds light without attenuating the wet road below.
const varyings=`
varying vec2 tex;
varying vec3 core, edge;
varying float height, alpha, sunward;
varying vec2 carOffset;
flat varying float cell, stream;
`
export const vertex=COMMON+varyings+`
attribute vec4 origin, velocity, style, tint;
attribute vec2 shape;
uniform float now;
uniform vec3 player;
void main(){
  float age=now-origin.w;
  float life=age/max(velocity.w,.001);
  gl_Position=vec4(2.,2.,2.,1.);
  if(life>=1. || life<0. || velocity.w<=0.)return;
  cell=style.x;
  bool jet=style.z<0.;
  stream=float(jet);
  float size=style.y*(1.+max(0.,style.z)*life);
  vec3 p=origin.xyz+velocity.xyz*age;
  p.y-=style.w*age*age;
  if(jet)p=origin.xyz;
  else if(cell<12.)p.y+=size*shape.y*.27;
  vec3 ray=p-cameraPosition;
  vec3 eye=mat3(viewMatrix)*ray;
  float depth=-eye.z;
  // Cull before rasterization. Fade oversized billboards as the chase camera catches up.
  if(depth<max(.45,size*.94))return;
  vec2 q=position.xy;
  float a=tint.w*(1.+life*.6);
  vec2 v=mat2(cos(a),sin(a),-sin(a),cos(a))*q;
  tex=uv;
  if(jet){
    // Expand the stream along the direction of travel, starting at the contact patch.
    p+=velocity.xyz*uv.y;
    p+=vec3(q.x*size*1.24,0.,0.)*mat3(viewMatrix);
  }else if(cell==16.)p.xz+=size*vec2(q.x,-q.y);
  else{
    if(cell>=8. && cell<12. && tint.w<0.)tex.x=1.-tex.x;
    p+=vec3(v*size*vec2(1.,shape.y),0.)*mat3(viewMatrix);
  }
  height=(p.y-origin.y)/max(.06,size*.13);
  alpha=shape.x*(1.-smoothstep(.22,1.,life))*smoothstep(max(.45,size*.94),max(1.4,size*1.72),depth);
  if(cell<8. && style.z>0.)alpha*=smoothstep(0.,.035,age);
  vec3 target=mat3(viewMatrix)*(player-cameraPosition);
  vec3 view=mat3(viewMatrix)*(p-cameraPosition);
  carOffset=(view.xy*(target.z/min(-.01,view.z))-target.xy)*vec2(.68,.95);
  if(target.z> -2.)carOffset=vec2(3.);
  vec3 dir=normalize(ray);
  float forward=max(dot(dir,uSun),0.);
  sunward=dot(vec3(v*1.7,0.)*mat3(viewMatrix),uSun);
  vec3 sky=skyLight(vec3(0.,.65,0.));
  vec3 sun=uSunColor;
  vec3 light=sky+sun*(.35+.32*uSun.y);
  vec3 rim=sky*1.32+sun*(.93+forward*forward*1.3);
  if(shape.x<0.){
    light=sky*1.4+sun*.68+vec3(.16);
    rim=light*(1.65+forward*forward);
  }
  core=grade(haze(tint.rgb*light,ray,cameraPosition.y));
  edge=grade(haze(tint.rgb*rim,ray,cameraPosition.y));
  gl_Position=projectionMatrix*viewMatrix*vec4(p,1.);
}`
export const fragment=varyings+`
uniform sampler2D sheet;
void main(){
  vec2 v=tex-.5;
  v.x/=mix(1.,.34+tex.y,stream);
  float density, scatter=0.;
  if(cell<16.){
    vec2 st=vec2(mod(cell,4.),3.-floor(cell*.25));
    float mask=texture2D(sheet,(st+clamp(v+.5,0.,1.)*.966+.017)*.25).r;
    float soft=1.-smoothstep(.39,.495,max(abs(v.x),abs(v.y)));
    density=mask*soft*smoothstep(-.1,1.,height);
    scatter=clamp(.42+sunward-.48*mask,0.,1.);
    if(cell>=8.){
      density*=2.25;
      scatter=clamp(mask*1.8,0.,1.);
    }
  }else if(cell==16.){
    density=(1.-smoothstep(.009,.048,abs(length(v)-.414+.012*sin(atan(v.y,v.x)*17.))))*.48;
  }else if(cell==17.){
    density=1.-smoothstep(.025,.19,length(vec2(v.x*2.4,v.y*.46)));
  }else if(cell==18.){
    density=pow(max(0.,1.-2.*length(v)),3.);
  }else{
    density=1.-smoothstep(.21,.33,max(abs(v.x),abs(v.y)*1.58));
  }
  // Keep the projected player readable through overlapping rival trails.
  if(cell<16.)density*=mix(.065,1.,smoothstep(.44,1.77,length(carOffset)));
  float opacity=min(1.,density*abs(alpha));
  gl_FragColor=vec4(mix(core,edge,scatter)*opacity,alpha<0.?0.:opacity);
}`

