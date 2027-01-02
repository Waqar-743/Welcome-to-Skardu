(async()=>{const g=window.rally.game,e=g.state.engine,w=e.world,gl=e.renderer.getContext(),px=new Uint8Array(4);g.mode='paused';
const t=async()=>{const s=performance.now();let n=0;while(performance.now()-s<600){e.draw(performance.now(),16);gl.readPixels(0,0,1,1,6408,5121,px);n++;}return (performance.now()-s)/n;};
const o=e.scene.children.filter(c=>c!==w.root),cars=o.filter(c=>c.getObjectByProperty('isSkinnedMesh',true)||/car|jeep/i.test(c.name)),V={base:[]};
const side=g.side.root;V.side=[side];V.fx=[g.fx.mesh];V.cars=o.filter(c=>c!==side&&c!==g.fx.mesh);V.shadow='s';V.cpu='c';V.tinycars='tc';V.tinyside='ts';V.tinyground='tg';V.tinygrass='tgr';V.tiny='t';
side.children.forEach((c,i)=>{let tri=0;c.traverse(m=>{if(m.geometry&&m.visible)tri+=(m.geometry.index?.count??m.geometry.attributes.position?.count??0)/3*(m.isInstancedMesh?m.count:1)});if(c.visible)V['s'+i+(c.name||'')+'/'+Math.round(tri)]=[c]});
const r={};const P=e.pipeline,S=P.scale;for(let k=0;k<3;k++)for(const n in V){let h=V[n],tiny=false;if(typeof h==='string'){tiny=h[0]==='t';h={tc:V.cars,ts:V.side,tg:[w.terrain.mesh],tgr:[w.grass.mesh]}[h]||[];}
const R=e.renderer,old=R.render;if(V[n]==='c'){const s=performance.now();for(let i=0;i<40;i++)e.draw(performance.now(),16);(r[n]??=[]).push(+((performance.now()-s)/40).toFixed(1));gl.readPixels(0,0,1,1,6408,5121,px);continue;}
if(V[n]==='s'){R.shadowMap.autoUpdate=false}if(tiny){P.scale=.04;P.resize()}h.forEach(c=>c.visible=false);(r[n]??=[]).push(+(await t()).toFixed(1));h.forEach(c=>c.visible=true);R.shadowMap.autoUpdate=true;if(tiny){P.scale=S;P.resize()}}
return JSON.stringify(r)})()
