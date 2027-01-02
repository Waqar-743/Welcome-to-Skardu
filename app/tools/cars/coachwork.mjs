// Y-up lofts in metres. UV cells match the game material selectors.
import {CARS} from '../../src/sim/specs.ts'
import {pack} from './pack.mjs'
import fs from 'node:fs'
const pilot=new Float32Array(fs.readFileSync('.rig/r3-cars/pilot.dat').buffer)
const {sin,cos,PI,hypot,min,max,abs}=Math,tau=2*PI,S=[-1,1]
const add=(a,b,k=1)=>a.map((v,i)=>v+b[i]*k),sub=(a,b)=>add(a,b,-1)
const cross=([a,b,c],[x,y,z])=>[b*z-c*y,c*x-a*z,a*y-b*x]
const unit=a=>a.map(v=>v/(hypot(...a)||1)),seq=(n,f)=>Array.from({length:n+1},(_,i)=>f(i/n,i))
const mix=(a,b,t)=>a+(b-a)*t
const X=[1,0,0],Y=[0,1,0],Z=[0,0,1]
let parts,lod,high,mid,group,ao=1
function face(k,P,ns,uv,flip=false){
 const n=unit(cross(sub(P[1],P[0]),sub(P[2],P[0])))
 const vs=P.map((p,i)=>{
   const [u,v]=uv?.[i]??[+(i===1||i===2),+(i<2)]
   const a=ao*(group==='wheel'?.91:min(1,max(.33,.26+.7*p[1])))
   return [...p,...(ns?.[i]||n).map(x=>flip?-x:x),(k%8+.025+.95*u)/8,(Math.floor(k/8)+.025+.95*v)/8,a,a,a].map(x=>Math.round(x*1e5)/1e5)
 })
 if(flip)vs.reverse()
 const out=parts[(k===11?'glass':group)+lod]
 for(let i=2;i<vs.length;i++)out.push(vs[0],vs[i-1],vs[i])
}
// Surface normal is d(column) cross d(row). Area weighting preserves broad flats.
function loft(k,rows,flip=false,loop=false,map){
 const last=rows.length-1,m=rows[0].length-1
 const N=rows.map((row,i)=>row.map((p,j)=>unit(cross(
  sub(row[j===m?loop?1:m:j+1],row[j===0?loop?m-1:0:j-1]),
  sub(rows[min(last,i+1)][j],rows[max(0,i-1)][j])))))
 for(let i=0;i<last;i++)for(let j=0;j<m;j++){
   const q=[[i,j],[i,j+1],[i+1,j+1],[i+1,j]]
   face(k,q.map(([y,x])=>rows[y][x]),q.map(([y,x])=>N[y][x]),q.map(([y,x])=>map?map(y,x):[x/m,1-y/last]),flip)
 }
}
// Rounded rectangle swept along the remaining axis, with rolled cap edges.
function pad(k,x,y,z,w,h,d,r=0,axis=2,n=high?2:1){
 const a=(axis+1)%3,b=(a+1)%3,s=[w,h,d],u=s[a]/2,v=s[b]/2,t=s[axis]/2
 r=min(r,u*.95,v*.95)
 if(!high&&r<.024||!mid)r=0
 const e=min(t*.54,r*.52)
 function profile(l,inset){
  const row=[]
  for(let i=0;i<4;i++)for(let j=0;j<=(r?n:0);j++){
   const A=(i+j/n)*PI/2,p=[x,y,z]
   p[axis]+=l;p[a]+=(i===0||i===3?1:-1)*(u-r)+(r-inset)*cos(A)
   p[b]+=(i<2?1:-1)*(v-r)+(r-inset)*sin(A);row.push(p)
  }
  return [...row,row[0]]
 }
 const rows=(e?[[-t,e],[-t+e,0],[t-e,0],[t,e]]:[[-t,0],[t,0]]).map(q=>profile(...q))
 if(!r)for(let i=0;i<4;i++)face(k,[rows[0][i],rows[0][i+1],rows[1][i+1],rows[1][i]])
 else loft(k,rows,false,true)
 for(const i of [0,rows.length-1]){
  const p=rows[i].slice(0,-1)
  if(!i)p.reverse()
  face(k,p,undefined,p.map(q=>[.5+(q[a]-[x,y,z][a])/s[a],.5-(q[b]-[x,y,z][b])/s[b]]))
 }
}
function pipe(k,path,r,n=high?8:5,caps=false){
 let h=unit(sub(path[1],path[0])),v=abs(h[1])<.94?Y:X
 const rows=path.map((p,i)=>{
   h=unit(sub(path[min(i+1,path.length-1)],path[max(0,i-1)]))
   const u=unit(cross(v,h));v=cross(h,u)
   return seq(n,t=>add(add(p,u,r*cos(t*tau)),v,r*sin(t*tau)))
 })
 loft(k,rows,false,true)
 if(caps){face(k,rows[0].slice(0,-1).reverse());face(k,rows.at(-1).slice(0,-1))}
}
function build(id,{halfWidth:W,halfLength:L,height:H,axleFront:F,axleRear:A,trackHalf:T,wheelRadius:R}){
 const jeep=id==='jeep',truck=id==='pickup',small=id==='compact',wagon=id==='wagon'
 const sy=H/1.86,B=L-(small?.17:jeep?.225:.295),f=-L+.145,w=W-.065
 const belt=1.21*sy,roof=H-.065,cab=truck?.79:B-.145,arch=R+.075
 function wheel(spare){
   const n=high?48:mid?24:12
   const pos=(x,r,t)=>spare?[.075-r*R*sin(t),1.073+r*R*cos(t),B+.156+x]:[x,r*R*cos(t),r*R*sin(t)]
   function turn(k,profile){
     loft(k,profile.map(([x,r])=>seq(n,t=>pos(x,r,t*tau))),false,true)
   }
   turn(27,high?[[-.105,.49],[-.134,.87],[-.094,.98],[.094,.98],[.115,.952],[.134,.86],[.143,.72],[.12,.49]]:mid?[[-.114,.45],[-.13,.86],[-.095,1],[.095,1],[.135,.86],[.12,.49]]:[[-.12,.48],[-.12,1],[.12,1],[.12,.48]])
   if(high)for(let i=0;i<n;i++)for(const s of S){
     const p=(u,r,x)=>pos(x*s,r,(i+u+(s>0?.24:0)+x*1.6)*tau/n)
     const rows=[[.006,.98],[.012,1],[.102,1],[.132,.925],[.13,.87]].map(([x,r])=>[p(.08,r,x),p(.79,r,x)])
     loft(3,rows,s<0)
     for(let j=0;j<2;j++)face(3,[rows[1][j],rows[2][j],rows[3][j],p(.08+j*.71,.94,.096)],undefined,undefined,(s>0)===!!j)
   }
   turn(4,high?[[.14,.543],[.15,.52],[.146,.485],[.048,.455]]:[[.125,.54],[.125,.44]])
   face(5,seq(n,t=>pos(.046,.51,t*tau)).slice(0,-1))
   face(3,seq(n,t=>pos(-.106,.51,t*tau)).slice(0,-1).reverse())
   if(!mid)return
   for(let i=0;i<8;i++){
    const t=i*tau/8
    const rows=[[.116,.145,.32],[.092,.31,.142],[.127,.493,.108]].map(([x,r,a])=>[pos(x-.036,r,t-a),pos(x,r,t-a+.03),pos(x,r,t+a-.03),pos(x-.036,r,t+a)])
    loft(26,rows,true)
    if(high)pipe(21,[pos(.117,.135,t),pos(.14,.135,t)],.011,5,true)
   }
   turn(5,[[.045,.19],[.124,.19],[.132,.104]])
   face(2,seq(n,t=>pos(.132,.106,t*tau)).slice(0,-1))
 }
 group='wheel';wheel(false);group='body';wheel(true)

 // Side stations follow the actual wheel openings up into the shoulder.
 const frontH=belt-.076
 const top=z=>belt-.076*max(0,min(1,(-.55-z)/(-.55-f)))
 const width=z=>w-.056*max(0,1-(z-f)/.112)**2-.047*max(0,1-(B-z)/.09)**2
 const steps=high?20:mid?10:5
 const stations=[[f,.52],[f+.045,.52],[f+.115,.52]]
 for(const z of [-F,A])for(let i=0;i<=steps;i++){
  const t=.2+(PI-.4)*i/steps
  stations.push([z-arch*cos(t),R+arch*sin(t)])
 }
 for(const z of [-.59,.56,B-.083,B-.025,B])stations.push([z,.52])
 stations.sort((a,b)=>a[0]-b[0])
 const doorEnd=small?.465:.547
 pad(3,0,.495,0,T*1.59,.224,B-f-.03)
 pad(9,0,.71,0,T*1.41,.303,B-f-.14)
 for(const s of S){
  const rows=(mid?[[0,-.037],[.105,-.009],[.45,0],[.78,0],[.9,-.004],[.972,-.027],[1,-.084]]:[[0,-.02],[.85,0],[1,-.084]]).map(([t,a])=>stations.map(([z,y])=>[s*(width(z)+a),mix(y,top(z),t),z]))
  loft(0,rows,s>0)
  loft(0,[rows.at(-1),stations.map(([z])=>[s*(width(z)-.128),top(z)-.013,z]),stations.map(([z,y])=>[s*(width(z)-.133),y,z])],s>0)
  for(const z of [-F,A]){
   const arc=(r,x)=>seq(steps,u=>{
    const a=.2+(PI-.4)*u
    return [s*x,R+r*sin(a),z-r*cos(a)]
   })
   const profile=mid?[[arch+.097,w-.018],[arch+.083,w+.017],[arch+.047,W+.013],[arch+.028,W+.021],[arch,W+.022],[arch-.008,W+.007]]:[[arch+.08,w],[arch,W]]
   loft(2,profile.map(q=>arc(...q)),s<0)
   loft(3,[arc(arch-.008,W+.007),arc(arch-.008,T-.18)],s<0)
   face(3,arc(arch,T-.179),undefined,undefined,s<0)
   if(!mid)continue
   pipe(5,[[0,.364,z],[s*T,R,z]],.067)
   pipe(8,[[s*(T-.18),.35,z],[s*(T-.29),.79,z]],.035)
   loft(3,seq(5,t=>seq(4,u=>[s*(T+.29*(u-.5)),.594-.431*t+.03*(2*u-1)**4,z+arch-.021+.086*t*t-.027*(2*u-1)**2])),s<0)
  }
  const l=-F+arch,r=A-arch
  pad(2,s*(w-.036),.51,(l+r)/2,.142,.129,r-l,.034,0)
  if(mid){
   pipe(5,[[s*(w-.08),.49,l],[s*W,.45,l+.12],[s*W,.45,r-.12],[s*(w-.08),.49,r]],.034)
   for(const end of wagon?[doorEnd,1.117]:[doorEnd]){
    const start=end===doorEnd?-.539:doorEnd
    const points=[[start,belt-.035],[start,.67],[start+.046,.594],[end-.088,.594],[end,.722],[end,belt-.035]]
    pipe(3,points.map(([z,y])=>[s*(w-.002),y,z]),.007,4)
    pad(3,s*w,belt-.156,end-.125,.024,.062,.19,.03,0)
    pad(5,s*(w+.021),belt-.142,end-.125,.044,.027,.144,.012,0)
    if(high)for(const y of [.728,belt-.169]){
     pad(0,s*(w+.012),y,start,.026,.047,.101,.011,0,1)
     pipe(5,[[s*(w+.03),y-.03,start],[s*(w+.03),y+.03,start]],.011,5,true)
    }
   }
   for(const [k,y,a,h] of [[12,belt-.337,.405,.308],[13,belt-.127,.515,.068]])
    face(k,[[-1,-1],[1,-1],[1,1],[-1,1]].map(([i,j])=>[s*(w+.003),y+j*h/2,-.112-s*i*a/2]))
   if(high)for(let i=0;i<5;i++)pad(3,s*w,belt-.177,-.71-i*.047,.014,.098,.022,.01,0,1)
  }
 }
 // Crown wraps down at the nose. Outer rails coincide with the two shoulder lofts.
 const hood=high?[[f-.024,-.083],[f-.023,-.044],[f-.014,-.02],[f+.006,0],[f+.045,.013],[f+.117,.024],[-F,.025],[-.72,.02],[-.55,.012]]:[[f,-.06],[f+.054,.016],[-.55,.012]]
 loft(14,hood.map(([z,h])=>seq(mid?12:4,t=>{
   const q=t*2-1
   return [q*(width(max(f,z))-.079),top(z)+h+.041*(1-q*q)-.037*q**8,z]
 })),true)
 for(const s of S)loft(0,[hood.map(([z,h])=>[s*(width(max(f,z))-.079),top(z)+h-.037,z]),hood.map(([z])=>[s*(width(max(f,z))-.094),top(z)-.105,z])],s<0)
 pad(0,0,(frontH+.445)/2,f+.043,2*w-.088,frontH-.545,.12,.065)
 pad(0,0,(belt+.481)/2,B-.046,2*w-.067,belt-.481,.108,.075)
 const gy=frontH-.231,gw=w-.357
 pad(2,0,gy,f-.037,2*gw,.372,.066,.059)
 if(mid){
  pad(3,0,gy,f-.069,2*gw-.042,.318,.012,.033)
  const bars=truck?1:small?3:2
  for(let i=-bars;i<=bars;i++)pad(i===bars||truck?4:5,0,gy+.116*i/bars,f-.089,2*gw-.064,truck?.035:wagon?.022:.015,.043,.006,2,1)
  if(jeep||wagon)for(const s of S)pad(5,s*gw*.66,gy,f-.103,.023,.31,.027,.006,2,1)
  if(high)for(let i=-7;i<=7;i++)pad(5,i*gw/8,gy,f-.079,.008,.291,.011)
 }
 for(const s of S){
  const x=s*(w-.194),n=high?32:mid?16:8
  const ring=(r,d)=>seq(n,t=>[x+cos(t*tau)*r,gy+sin(t*tau)*r,f-d])
  loft(2,[ring(.16,.012),ring(.153,.047),ring(.138,.055)],true,true)
  loft(21,[ring(.138,.055),ring(.127,.067),ring(.114,.06),ring(.086,.018)],true,true)
  face(24,ring(.103,.035).slice(0,-1).reverse(),undefined,seq(n,t=>[.5+.5*cos(-t*tau),.5+.5*sin(-t*tau)]))
  if(mid){
   loft(11,[ring(.113,.061),ring(.076,.079),ring(.001,.084)],true,true)
   pad(3,s*(w-.143),gy-.19,f-.036,.147,.067,.044,.028)
   pad(8,s*(w-.143),gy-.19,f-.061,.129,.047,.03,.02)
  }
 }
 // Pressed steel with two folds and swept ends, fairlead and recovery loops.
 for(const d of S){
  const z=d<0?f:B
  const stations=mid?[-1,-.965,-.63,-.41,.41,.63,.965,1]:[-1,-.6,.6,1]
  loft(5,(mid?[[.434,.01],[.452,.104],[.478,.131],[.576,.131],[.608,.102],[.608,-.065]]:[[.43,.12],[.6,.12],[.6,-.05]]).map(([y,a])=>stations.map(t=>[t*W,y+.057*max(0,abs(t)-.6),z+d*(a-.37*max(0,abs(t)-.62))])),d<0)
  if(mid)for(const s of S){
   const x=s*.489
   pipe(6,[[x-.054,.508,z+d*.132],...seq(8,t=>[x-.054*cos(t*PI),.402-.052*sin(t*PI),z+d*.151]),[x+.054,.508,z+d*.132]],.017,high?7:4)
  }
 }
 if(mid){
  pad(3,0,.642,f-.076,.485,.176,.124,.04)
  pad(4,0,.634,f-.138,.318,.071,.022,.029)
  pad(3,0,.634,f-.152,.255,.032,.011,.015)
  pad(1,0,.516,f-.134,.281,.085,.011,.01)
 }
 face(13,[[-.379,.463,B+.136],[.379,.463,B+.136],[.379,.58,B+.136],[-.379,.58,B+.136]])

 if(mid){
  const can=-min(.479,w-.239)
  pad(3,0,.898,B+.017,2*w-.328,.54,.025,.045)
  pad(0,0,.898,B+.035,2*w-.351,.51,.035,.043)
  pad(10,can,.908,B+.146,.26,.506,.178,.042)
  for(const s of S){
    const x=s*(w-.136)
    pad(3,x,.866,B+.036,.18,.376,.081,.046)
    for(const [k,y,h] of [[8,.984,.078],[22,.887,.101],[23,.806,.046],[22,.747,.056]])
     pad(k,x,y,B+.086,.146,h,.05,.019,2,1)
    pipe(10,[[can+s*.089,.748,B+.231],[can-s*.089,1.068,B+.231]],.013,5)
    pad(5,can+s*.092,.914,B+.248,.023,.509,.013)
  }
  pipe(10,[[can-.076,1.147,B+.15],[can-.066,1.217,B+.15],[can+.067,1.217,B+.15],[can+.08,1.154,B+.15]],.018)
  pad(5,can,.664,B+.147,.303,.055,.24,.021)
  if(high){
   pad(5,.432,.986,B+.073,.147,.044,.051,.016)
   pipe(5,[[can+.079,1.148,B+.184],[can+.079,1.197,B+.184]],.038,10,true)
   for(const y of [.732,1.083])pad(5,can,y,B+.258,.281,.024,.015)
   for(const s of S)pad(5,.49*s,.485,B+.132,.101,.076,.052,.024,2,1)
  }
  pipe(5,[[.563,.386,B-.22],[.563,.386,B+.102]],.042,12)
 }
 const base=w-.077,up=base-(jeep?.049:small?.096:.093),wind=-.585,apex=jeep?-.312:small?-.173:-.202
 const pane=s=>[[s*base,belt,wind],[s*up,roof,apex],[s*up,roof,cab],[s*base,belt,cab+.076]]
 const [a,b]=S.map(pane)
 face(11,[a[0],a[1],b[1],b[0]])
 if(!jeep){
  face(11,[a[3],b[3],b[2],a[2]])
  // Pressed roof, with turn-down at gutters and a shallow crown.
  const form=mid?[[-.066,-.021],[-.048,.031],[0,.049],[.5,.08],[1,.049],[1.048,.031],[1.066,-.021]]:[[0,.03],[1,.03]]
  loft(1,form.map(([t,h])=>seq(mid?8:4,u=>{
   const x=2*u-1
   return [x*(up+.056),roof+h-.038*x**8, mix(apex,cab,max(0,min(1,t)))+(t<0?t:t>1?t-1:0)]
  })),true)
  pad(9,0,roof-.026,(cab+apex)/2,2*up+.063,.041,cab-apex+.05)
  pipe(2,[a[3],b[3]],.044)
 }else pad(9,0,.931,(B+.702)*.5,w*1.74,.217,B-.702,.07)
 for(const s of S){
  const p=pane(s)
  if(jeep)pipe(2,p,.043,high?10:mid?6:4)
  else pipe(2,[p[0],p[1]],.046,high?10:mid?6:4)
  if(!jeep){
   face(11,p)
   if(!mid)pipe(2,[p[2],p[3]],.046,4)
   if(mid){
    pipe(1,[[s*(up+.04),roof-.009,apex-.039],[s*(up+.04),roof-.009,cab+.036]],.028)
    const post=truck?.095:small?.202:.165
    loft(0,seq(high?5:2,t=>{
      const x=base+(up-base)*t,y=mix(belt,roof,t),z=mix(cab+.076,cab,t)
      return [[s*(x+.026),y,z-post],[s*(x+.052),y,z-.036],[s*(x+.036),y,z+.028],[s*(x-.051),y,z+.058]]
    }),s>0)
   }
   pipe(2,[p[0],p[3]],.035)
   for(const z of wagon?[.54,1.22]:[.54])pipe(2,[[s*base,belt,z],[s*up,roof,z]],.048)
  }else if(mid){
   pipe(5,[[s*base,belt,.661],[s*up,roof,.661],[s*base,belt,cab]],.038)
   if(high)pipe(3,[[s*up,roof-.086,.661],[s*up,roof,.661]],.049)
  }
  if(wagon&&mid)pipe(5,[[s*.57,H-.04,.005],[s*.57,H+.044,.125],[s*.57,H+.044,cab-.17],[s*.57,H-.043,cab-.074]],.024)
  if(truck&&mid)pipe(5,[[s*.66,belt,1.452],[s*.66,roof-.054,cab+.119],[0,roof-.054,cab+.119]],.038)
  if(mid){
   const x=s*(W+.084)
   pipe(5,[p[0],[s*(W+.011),belt+.072,-.556],[x,belt+.136,-.55]],.021)
   pad(2,x,belt+.189,-.55,.211,.15,.089,.071,2,3)
   pad(21,x,belt+.189,-.504,.177,.12,.012,.055)
   pipe(3,[[s*.32-.223,belt+.061,-.59],[s*.32+.223,belt+.076,-.584]],.009)
  }
 }
 if(truck){
  pad(3,0,belt-.055,(cab+B)/2,2*base,.023,B-cab)
  if(mid)for(let i=-5;i<=5;i++)pad(9,i*.121,belt-.041,(cab+B)/2,.051,.014,B-cab-.12)
 }
 for(const [y,z] of [[belt,wind],[roof,apex],[roof,cab],[jeep?roof:roof-.054,.661]])pipe(2,[[-(y===belt?base:up),y,z],[y===belt?base:up,y,z]],.041)
 if(mid){
  pipe(5,[[-base,belt,-.65],[-base,roof-.15,apex-.12],[-base,roof-.097,apex-.214]],.046)
  pad(2,-base,roof-.096,apex-.198,.126,.106,.156,.047)
  for(const s of S){
   const x=s*.39
   pad(9,x,.731*sy,.222,.49,.191,.51,.083)
   pad(9,x,1.12*sy,.487,.46,.714*sy,.158,.101)
   pad(3,x,1.48*sy,.501,.298,.254,.151,.088)
   for(const q of S){
    if(high)pad(2,x+.195*q,1.129*sy,.401,.097,.534,.206,.099,0,3)
    loft(6,[[.84,.309],[1.18,.384],[1.389,.384],[1.441,.424],[1.443,.526],[1.362,.573],[.843,.574]].map(([y,z])=>S.map(t=>[x+q*.099+t*.028,y*sy,z])),false)
   }
  }
  pad(9,0,1.076*sy,-.491,1.78*W,.312,.339,.065)
  if(high){
   for(let i=0;i<pilot.length;i+=45)for(const j of [30,15,0]){
    const v=pilot.subarray(i+j,i+j+15)
    parts.body0.push([v[0],v[1]*sy,v[2],v[3],v[4],v[5],v[10],.5+v[11]*.5,...Array.from(v.slice(6,9),x=>min(1,max(0,x))**2.2)].map(x=>Math.round(x*1e5)/1e5))
   }
   // Centre mirror and a short stalk.
   pipe(5,[[0,roof,apex],[0,roof-.085,apex+.089]],.013)
   pad(2,0,roof-.095,apex+.103,.242,.081,.035,.032)
   pad(21,0,roof-.095,apex+.122,.222,.065,.008,.027)
   for(const x of [.286,.486,.106,.66]){
    const r=x>.2&&x<.6?.089:.047,y=1.16*sy
    pipe(21,[[x,y,-.33],[x,y,-.291]],r,16,true)
    face(15,seq(24,t=>[x+.94*r*cos(t*tau),y+.94*r*sin(t*tau),-.287]).slice(0,-1))
    for(let i=0;i<13;i++){
     const a=-2.35+4.7*i/12
     pipe(1, [.74,.89].map(q=>[x+q*r*sin(a),y+q*r*cos(a),-.284]),.002,3)
    }
    if(r>.05)pipe(16,[[x,y,-.278],[x,y+.067,-.278]],.004,5)
   }
   const steering=(a,r)=>[.39+sin(a)*r,(1.15+cos(a)*r)*sy,-.125-.22*cos(a)*r]
   pipe(19,seq(24,t=>steering(t*tau,.176)),.018)
   for(const a of [-PI/2,PI/2,PI])pipe(19,[steering(a,0),steering(a,.176)],.018)
   pipe(19,[[.39,1.15*sy,-.315],[.39,1.15*sy,-.088]],.054,12,true)
   for(const s of S){
    const p=steering(s*1.34,.176)
    pipe(18,[[.39+s*.222,1.028*sy,.203],p],.056)
    pipe(17,[add(p,Y,-.05),add(p,Y,.055)],.044,10,true)
   }
  }else{
   loft(18,[[.92,.188],[1.32,.235],[1.41,.12]].map(([y,r])=>seq(8,t=>[.39+r*cos(t*tau),y*sy,.262+.14*sin(t*tau)])),true,true)
   loft(1,[[1.397,.076],[1.46,.134],[1.577,.139],[1.656,.094],[1.68,.001]].map(([y,r])=>seq(10,t=>[.39+r*cos(t*tau),y*sy,.266+r*sin(t*tau)])),true,true)
   pad(2,.39,1.55*sy,.141,.231,.08,.05,.03)
   for(const s of S)pipe(18,[[.39+s*.185,1.324*sy,.26],[.39+s*.207,1.047*sy,.158],[.39+s*.161,1.18*sy,-.12]],.061,5)
  }
 }else pad(9,.39,1.312*sy,.287,.38,.568,.26)
}
for(const [id,s] of Object.entries(CARS)){
 parts={}
 for(lod=0;lod<3;lod++){
  high=lod===0;mid=lod<2
  for(const name of ['body','glass','wheel'])parts[name+lod]=[]
  build(id,s)
  const [body,glass,wheel]=['body','glass','wheel'].map(k=>parts[k+lod].length/3)
  console.log(id,lod,body,glass,wheel,'total',body+glass+wheel*4)
 }
 pack(id,parts)
}
