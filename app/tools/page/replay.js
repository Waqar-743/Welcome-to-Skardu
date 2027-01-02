(async()=>{const g=window.rally.game,s=g.sim,w=ms=>new Promise(r=>setTimeout(r,ms)),o=[];
// run the race quickly without drawing each step, then let the game show its own ending
g.mode='busy';const c={throttle:1,brake:0,steer:0,handbrake:false,boost:false,shift:0};let n=0;const t=performance.now();
while(g.sim.race.phase!=='finished'&&g.sim.race.phase!=='wrecked'&&n<120*900){g.sim.step(c);g.sim.drainEvents();n++;if(n%3000===0)await w(0);}
o.push('phase '+g.sim.race.phase,'steps '+n,'cpu/step ms '+((performance.now()-t)/n).toFixed(3),JSON.stringify(g.sim.results().map(r=>[r.name??r.car,r.time&&+r.time.toFixed(1)])).slice(0,400));
g.mode='race';await w(4500);[...document.querySelectorAll("button")].find(b=>b.textContent.includes("eplay")).click();await w(9000);o.push('screen '+g.ui.screen+' '+g.mode);return o.join(' | ')})()
