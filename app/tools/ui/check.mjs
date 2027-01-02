import fs from 'node:fs'
const src=fs.readFileSync('tools/shoot.mjs','utf8')
const tests=`
await cdp('Page.navigate',{url:'http://localhost:5180/tools/ui/test.html'})
for(let j=0;j<100 && !await js('window.rally?.ready');j++)await wait(100)
console.log(log)
for(const [w,h] of [[844,390],[1366,768],[1920,1080],[1024,600]]){
 await cdp('Emulation.setDeviceMetricsOverride',{width:w,height:h,deviceScaleFactor:1,mobile:false})
 for(const screen of 'boot menu map hud countdown warning pause settings controls results wrecked replay loading offline lowGpu webgl'.split(' ')){
 await js("show('"+screen+"')")
 await wait(['menu','boot','loading','offline'].includes(screen)?550:95)
 await shot(screen+w)
 if(screen==='hud')console.log('HUD ms',await js('bench()'))
 if(screen==='menu'){
 for(const k of ['down','enter','right','enter']){await key(k,true);await key(k,false)}
 console.log('keys',await js("document.querySelector('#ui').className+' '+document.querySelector('.row')?.innerText"))
 await key('down',true);await key('down',false)
 await key('left',true);await key('left',false)
 }
 }
}
console.log(log.slice(-10))
`
fs.writeFileSync('/content/check.mjs',src.slice(0,src.indexOf('let n = 0;\nfor (const job'))+tests+src.slice(src.lastIndexOf('ws.close()')))
