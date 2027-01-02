import {run} from '../../src/ui/dev.ts'
const h=await run()
Object.assign(window,{rally:{ready:true},show:h.show,bench:()=>{const start=performance.now();for(let i=0;i<1000;i++)h.update(1/60);return (performance.now()-start)/1000}})
