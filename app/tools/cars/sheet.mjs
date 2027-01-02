import {rolldown} from 'rolldown'
import fs from 'node:fs'
import {spawn} from 'node:child_process'
import {pathToFileURL} from 'node:url'
import path from 'node:path'
const dir='.rig/r3-cars/'
const bundle=await rolldown({input:'tools/cars/studio.mjs',platform:'browser'})
await bundle.write({dir,format:'esm'})
fs.writeFileSync(dir+'studio.html','<body><script type=module src=studio.js></script>')
const url=pathToFileURL(dir+'studio.html')+'?lod='+(process.argv[3]||0)
const port=9400+Math.floor(Math.random()*500)
const p=spawn(process.env.CHROME||'C:/Program Files/Google/Chrome/Application/chrome.exe',[
 '--headless=new','--allow-file-access-from-files','--user-data-dir='+path.resolve(dir+'profile'),'--use-angle=swiftshader','--enable-unsafe-swiftshader','--no-first-run','--remote-debugging-port='+port,url
],{stdio:'ignore'})
try{
 let tab
 for(let i=0;i<80&&!tab;i++){
  await new Promise(r=>setTimeout(r,250))
  try{tab=(await (await fetch('http://localhost:'+port+'/json')).json()).find(t=>t.url.includes('studio.html'))}catch{}
 }
 const ws=new WebSocket(tab.webSocketDebuggerUrl)
 await new Promise(r=>ws.onopen=r)
 let content=''
 ws.onmessage=e=>{
  const d=JSON.parse(e.data)
  if(d.result?.result?.value)content=d.result.result.value
  if(d.params?.exceptionDetails)console.error(d.params.exceptionDetails)
 }
 ws.send(JSON.stringify({id:1,method:'Runtime.enable'}))
 for(let i=2;i<160&&!content;i++){
  ws.send(JSON.stringify({id:i,method:'Runtime.evaluate',params:{expression:'document.body?.innerText'}}))
  await new Promise(r=>setTimeout(r,500))
 }
 ws.close()
 if(!content.startsWith('data:'))throw Error(content)
 fs.writeFileSync(dir+process.argv[2]+'.jpg',Buffer.from(content.split(',')[1],'base64'))
}finally{p.kill()}
