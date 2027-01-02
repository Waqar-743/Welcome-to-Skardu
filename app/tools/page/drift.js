(async()=>{const g=window.rally.game,w=ms=>new Promise(r=>setTimeout(r,ms)),c=g.sim.cars[0],k=(t,code)=>window.dispatchEvent(new KeyboardEvent(t,{code}));
// follow the bot to the next bend to the left or right, then take over with real keys
while(!(Math.abs(c.steer)>.5&&c.speed>70&&c.s>1200&&c.s<4900))await w(16);const d=c.steer>0?'KeyD':'KeyA';g.sim.setAutopilot(false);k('keydown','KeyW');k('keydown','Space');k('keydown',d);await w(900);g.mode='paused';return d+' '+(c.driftAngle*57.3).toFixed(0)+' deg at '+c.speed.toFixed(0)+' km/h'})()
