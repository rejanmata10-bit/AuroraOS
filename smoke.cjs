const { chromium, webkit } = require('playwright');
const { pathToFileURL } = require('node:url');
(async () => {
 const browser = await (process.env.ENGINE==='webkit'?webkit.launch():chromium.launch({channel:'chrome'}));
 try {
 const page = await browser.newPage({viewport:{width:390,height:844},isMobile:true,hasTouch:true,reducedMotion:'reduce'});
 const errors=[];
 page.on('pageerror',e=>errors.push(e.message));
 await page.goto(pathToFileURL('AuroraOS/index.html').href);
 for(const id of ['home','store']){
   if(id==='store') await page.evaluate(()=>openApp('store'));
   await page.waitForTimeout(400);
   if(process.env.SCREENSHOTS) await page.screenshot({path:'docs/'+id+'.png'});
 }
 console.log(await page.evaluate(()=>[catalog.length,catalog.filter(a=>a.cat!=='System').length,gameEntries.length,new Set(catalog.map(a=>a.id)).size,installed]));
 await page.evaluate(()=>{
   function check(ok,what){if(!ok)throw Error(what)}
   check(catalog.filter(a=>a.cat!=='System').length===1008 && gameEntries.length===300,'catalog counts');
   check(new Set(catalog.map(a=>a.id)).size===1014 && catalog.every(a=>appBy(a.id)===a),'catalog IDs');
   const id=gameEntries[0].id;
   openStoreDetail(id);
   installApp(id);
   check(read('installed',[]).includes(id),'install');
   openApp(id);
   check(arcade.id===id,'launch');
   openApp('store');
   openStoreDetail(id);
   removeApp(id);
   check(!read('installed',[]).includes(id),'remove');
   goHome();selectHomePage(1);check(homePage===1,'pagination');
   lockScreen();check(!$('lock').hidden,'lock');goHome();
   openApp('clock');stopWatch();check(stopElapsed===0,'idle stopwatch');
   startWatch();stopStart-=2100;stopWatch();check(stopElapsed>=2100,'pause');
   openApp('calc');for(const key of ['AC','2','+','3','×','4','='])calcKey(key);
   check(Number(calculator)===14,'precedence');
 });
 const failures=await page.evaluate(()=>{
   const failures=[];
   installed=catalog.map(a=>a.id);
   for(const a of catalog){
     try{
       current=a.id;
       $('body').replaceChildren();
       renderApp();
       if(!$('body').innerHTML) throw Error('empty');
       for(const el of $('body').querySelectorAll('[onclick]')) if(!el.onclick) throw Error('handler');
     }catch(e){failures.push([a.id,e.message])}
   }
   return failures;
 });
 console.log(failures.length,failures.slice(0,8),errors.slice(0,4));
 if(failures.length||errors.length) process.exitCode=1;
 } finally { await browser.close(); }
})();
