shader_type spatial;
render_mode cull_disabled;
#include "res://world/lamps.gdshaderinc"
uniform sampler2D albedo : source_color, filter_linear_mipmap;
uniform sampler2D detail : filter_linear_mipmap;
global uniform float snow_cover;
global uniform float wetness;
uniform bool distant;
uniform vec3 base;
uniform vec3 autumn;
uniform float radius;
uniform vec3 swapped;          // around this point (x, z, reach) the detailed tree is drawn instead
varying vec3 tint;
varying float facing;
varying float lateral;
varying float seed;
void vertex(){
 seed=fract(sin(dot(MODEL_MATRIX[3].xz,vec2(.719,1.314)))*673.09);
 // The spray atlas is neutral. Keep the same pigmentation on both LODs.
 vec3 ratio=COLOR.rgb==vec3(1.)?vec3(1.):COLOR.rgb/base;
 tint=autumn*clamp(mix(vec3(1.),ratio,.32),vec3(.83),vec3(1.14));
 // Change pigment gradually from olive to straw. Some shaded forks
 // retain green leaves after the exposed crown has turned.
 float phase = smoothstep(.09,.98,seed + .14*sin(VERTEX.y*1.23+seed*7.));
 if(radius>2.4) tint*=mix(vec3(.41,.74,.54),vec3(.94,.85,.64),phase);
 else if(radius>1.8) tint*=mix(vec3(.42,.91,.60),vec3(.93,1.04,.52),phase);
 else tint*=mix(vec3(.41,.59,.58),vec3(.96,.79,.46),phase);
 float spread=radius>1.0 && radius<1.2 ? 1.01+.2*seed : .97+.12*seed;
 VERTEX.xz*=spread;
 if(!distant){
  tint*=mix(.53,1.,min(1.,length(VERTEX.xz)/radius));
  if(radius>1.8 && radius<2.4) {
   float branch = smoothstep(.7,2.7,VERTEX.y);
   VERTEX.xz *= 1. + branch*.12*sin(3.2*VERTEX.y+seed*17.);
   VERTEX.x += branch*.39*(seed-.5);
  }
 }
 lateral=(MODELVIEW_MATRIX*vec4(VERTEX.x,0.,VERTEX.z,0.)).x/(spread*radius*length(MODEL_MATRIX[0].xyz));
 facing=abs(dot(normalize(MODELVIEW_NORMAL_MATRIX*NORMAL),normalize(-MODELVIEW_MATRIX[3].xyz)));
 if(distant && distance(MODEL_MATRIX[3].xz,swapped.xy)<swapped.z) VERTEX=vec3(0.);
 VERTEX.x+=sin(TIME*1.37+MODEL_MATRIX[3].x+VERTEX.y*.43)*VERTEX.y*.006;
}
void fragment(){
 vec2 uv=UV;
 if(distant && radius>1.0 && radius<1.2){
  float crown=1.-smoothstep(.56,.83,uv.y);
  uv.x+=crown*(.012*sin(uv.y*21.+seed*31.)+.009*sin(uv.y*53.+seed*23.));
  uv.x=.5+(uv.x-.5)*(seed>.5?-1.:1.)*(.94+.15*seed);
  uv.y+=crown*.008*sin(uv.x*16.+seed*17.);
  uv=clamp(uv,vec2(.002),vec2(.998));
 }
 vec4 c=texture(albedo,uv);
 vec3 n=NORMAL;
 vec3 col=tint;
 if(distant){
  vec4 m=texture(detail,uv);
  vec3 baked=m.xyz*2.-1.;
  vec3 front=FRONT_FACING?n:-n;
  float slope=abs(dot(front,VIEW));
  vec3 right=normalize(cross(vec3(0.,1.,0.),VIEW));
  n=normalize(right*(lateral*1.01)+vec3(0.,baked.y*.86,0.)+VIEW*max(.24,abs(baked.z)*slope));
  col=mix(vec3(.83),tint*.68,smoothstep(.0,.43,m.a));
  // Suppress edge-on copies of the fruit tree. They otherwise merge
  // its separate forks into a single dense silhouette.
  c.a*=radius>1.8 && radius<2.4 ? smoothstep(.68,.89,facing) : smoothstep(.29,.69,facing);
 }
 vec3 up=VIEW_MATRIX[1].xyz;
 NORMAL=normalize(n+up*.32);
 ALBEDO=c.rgb*col;
 if (radius<1.5) ALBEDO=mix(ALBEDO,vec3(dot(ALBEDO,vec3(.333)))*vec3(.83,.79,.64),.66);
 ALBEDO = mix(ALBEDO*(1.-.2*wetness),vec3(.56,.61,.66),snow_cover*.57*smoothstep(.3,.9,n.y));
 ALPHA=c.a;
 ALPHA_SCISSOR_THRESHOLD=distant?.31:.405;
 ROUGHNESS=.91;
 SPECULAR=.08;
 // Thin, backlit leaves transmit a little of the warm morning sun.
 EMISSION = ALBEDO * (vec3(.078,.068,.048) + headlights(VERTEX, NORMAL, VIEW_MATRIX));
}
