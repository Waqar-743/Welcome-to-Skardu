// MAP_TEST=smoke or MAP_TEST=full node tools/web/play.mjs OUT
// Keep a single tab and use the real menu. Only automation and instrumentation
// use the development bridge. Screenshots stay outside timed driving samples.
export async function testMaps({gd, js, tap, wait, log, shot, frames, t0}) {
  const assert = (ok, message) => { if (!ok) throw Error(message); };
  const key = code => tap(code, code === 'KeyM' ? 'm' : code,
    {KeyM:77, Enter:13, Escape:27, ArrowLeft:37, ArrowUp:38, ArrowRight:39, ArrowDown:40}[code]);
  const run = body => gd('var r=tree.get_first_node_in_group("rally_control")\n' + body);
  const state = () => run('return main.get_node("/root/World").map_id+"/"+r.screen+("/busy" if r.opening or main.changing or r.pending.is_valid() else "")');
  async function until(predicate, label, seconds = 180) {
    const begin = Date.now();
    while (Date.now()-begin < seconds*1000) {
      if (await predicate()) return;
      await wait(300);
    }
    throw Error('Timeout waiting for ' + label);
  }
  const expect = page => until(async () => (await state()) === page, page);
  const enter = async id => {
    await key('KeyM');
    await key(id === 'deosai' ? 'ArrowRight' : 'ArrowLeft');
    await key('Enter');
    await expect(id+'/menu');
  };
  const report = () => console.log('browser diagnostics', [...new Set(log.filter(l => /error|warning|exception/i.test(l)))].slice(-15));
  try {
    await until(() => js('typeof gd==="function"'), 'bridge');
    await expect('sarfaranga/menu');
    console.log('first menu', (Date.now()-t0)/1000, 's', await js('JSON.stringify(cfg.fileSizes)'));
    const packs = await js('performance.getEntriesByType("resource").filter(e=>e.name.endsWith(".bin")).map(e=>new URL(e.name).pathname.split("/").pop())');
    const extra = await js('performance.getEntriesByType("resource").some(e=>e.name.endsWith(mapManifest))');
    assert(!extra, 'Deosai fetched before selection');
    console.log('initial chunks', packs);
    await shot('menu');
    await key('KeyM');
    await expect('sarfaranga/maps');
    await key('ArrowRight');
    await shot('cards');
    // Simulate a broken list without making a spurious server request.
    await js('window.realFetch=window.fetch; window.fetch=(url, options)=>url===mapManifest?Promise.resolve(new Response("",{status:503})):realFetch(url,options); true');
    await key('Enter');
    await until(() => js('!!rallyMap.error'), 'download error');
    await until(async () => (await run('return r.download_error'))?.includes('503'), 'error UI');
    await shot('broken');
    // Stall the retry until Cancel aborts the actual signal.
    await js('window.fetch=(url,o)=>url===mapManifest?new Promise((_,reject)=>o.signal.addEventListener("abort",()=>{window.aborted=true;reject(Error("cancel"))})):realFetch(url,o); true');
    await key('Enter');
    await key('Escape');
    await expect('sarfaranga/maps');
    assert(await js('window.aborted===true && rallyMap.data===null'), 'Map cancel did not abort');
    console.log('broken download, retry and cancel passed');
    await js('window.fetch=window.realFetch;true');
    await key('ArrowRight');
    const start = Date.now();
    await key('Enter');
    await expect('deosai/menu');
    console.log('Deosai ready', (Date.now()-start)/1000, 's', await js('rallyMap.total'), 'bytes');
    await shot('deosai');
    if (process.env.MAP_TEST === 'full') {
      for (const weather of ['clear','rain']) {
        if (weather === 'rain') {
          for (let i=0; i<5; ++i) await key('ArrowDown');
          await key('ArrowRight');
          await key('Escape');
        }
        await run('r.parse_race("5,Medium,1")\nr.race_arg="5,Medium,1"\nr.auto=true\nreturn 1');
        assert(await run('return str(r.weather)') === (weather === 'clear' ? '0':'1'), 'wrong weather');
        await key('Enter');
        await expect('deosai/drive');
        const begin = log.length;
        const timing = await frames(15);
        console.log(weather, timing);
        // Optional software-renderer functional run. Preserve 1/60 s physics
        // while advancing multiple ticks per rendered frame, as in test_rivals.
        if (process.env.BATCH) await run('Engine.physics_ticks_per_second=6000\nEngine.max_physics_steps_per_frame=512\nEngine.time_scale=100\nreturn 1');
        const result = () => log.slice(begin).find(l => l.startsWith('RACE '));
        await until(result, weather + ' race', 1400);
        if (process.env.BATCH) await run('Engine.physics_ticks_per_second=60\nEngine.max_physics_steps_per_frame=8\nEngine.time_scale=1\nreturn 1');
        await expect('deosai/result');
        console.log(weather, result());
        assert(result().includes('of=6 laps=1') && !/DNF/.test(result()), 'Incomplete race');
        await shot('finish_'+weather);
        await run('r.auto=false\nr.race_arg=""\nreturn 1');
        await key('ArrowUp');
        await key('Enter');
        await expect('deosai/menu');
      }
    }
    await enter('sarfaranga');
    await shot('back');
    if (process.env.MAP_TEST === 'full') {
      await run('r.parse_race("5,Medium,1")\nr.auto=true\nreturn 1');
      await key('Enter');
      await expect('sarfaranga/drive');
      console.log('Sarfaranga rain', await frames(15));
    }
    assert(!log.some(l => /error|exception/i.test(l)), 'Unexpected browser errors');
    console.log('PASS map round trip');
  } catch (error) {
    console.log('last state', await state(), 'job', await js('[rallyMap.error,rallyMap.loaded,rallyMap.total]'));
    await shot('problem');
    throw error;
  } finally { report(); }
}
