// Run with node --experimental-strip-types tools/ui/input-test.mjs
import assert from 'node:assert/strict'
import {bind,drive,readControls,lookBack} from '../../src/ui/input.ts'
import {loadSettings,loadOptions,saveSettings,record} from '../../src/ui/store.ts'
const target=new EventTarget()
const keys=[]
const pad={connected:true,axes:[0,0],buttons:Array.from({length:16},()=>({value:0,pressed:false}))}
Object.assign(globalThis,{window:target,document:target,requestAnimationFrame:()=>0})
navigator.getGamepads=()=>[pad]
let raw='bad'
globalThis.localStorage={getItem:()=>raw,setItem:(_,v)=>{raw=v}}
assert.equal(loadSettings().quality,'medium')
raw='{"options":{"laps":12,"map":"deosai"},"settings":{"master":99}}'
const options=loadOptions()
assert.equal(options.laps,2)
assert.equal(options.map,'deosai')
assert.equal(loadSettings().master,.8)
saveSettings({...loadSettings(),quality:'high'})
assert.equal(loadSettings().quality,'high')
record(options,92)
assert.equal(record(options,120),92)
bind(target,k=>keys.push(k))
drive(true)
const send=(code,event='keydown')=>target.dispatchEvent(Object.assign(new Event(event),{code}))
send('KeyW');send('KeyW','keyup')
assert.equal(readControls().throttle,1)
assert.equal(readControls().throttle,0)
send('KeyQ');send('KeyE')
assert.equal(readControls().shift,-1)
assert.equal(readControls().shift,1)
send('KeyB');send('ArrowLeft')
assert(lookBack());assert.equal(readControls().steer,-1)
target.dispatchEvent(new Event('blur'))
assert(!lookBack());assert.equal(readControls().steer,0)
assert.equal(keys.at(-1),'Escape')
target.dispatchEvent(new Event('focus'))
pad.axes[0]=.57
assert(Math.abs(readControls().steer-.5)<.001)
console.log('Input and storage checks passed')

