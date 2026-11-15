// Validación de software sin conexión a hardware. Las capturas reproducen un CSV real.
const fs=require('fs'),path=require('path'),http=require('http'),assert=require('assert');
const root=path.resolve(__dirname,'../..');
const pw=process.env.PLAYWRIGHT_PATH||path.join(process.env.USERPROFILE,'.cache/codex-runtimes/codex-primary-runtime/dependencies/node/node_modules/playwright');
const {chromium}=require(pw);
const out=path.join(root,'Validacion_final');fs.mkdirSync(out,{recursive:true});
const results=[];
const server=http.createServer((req,res)=>{let p=path.resolve(root,'.'+decodeURIComponent(req.url.split('?')[0]));if(!p.startsWith(root+path.sep)){res.writeHead(403).end();return;}fs.readFile(p,(e,b)=>{if(e){res.writeHead(404).end();return;}res.setHeader('Content-Type',p.endsWith('.js')?'application/javascript':p.endsWith('.css')?'text/css':p.endsWith('.html')?'text/html':'application/octet-stream');res.end(b);});});
(async()=>{
 await new Promise(r=>server.listen(0,'127.0.0.1',r));
 const browser=await chromium.launch({channel:'chrome',headless:true});
 try{
 const page=await browser.newPage({viewport:{width:1600,height:1000},deviceScaleFactor:1});
 const errors=[];page.on('pageerror',e=>errors.push(e.message));
 await page.goto(require('url').pathToFileURL(path.join(root,'Interfaz/HTML/index.html')).href);
 assert(await page.locator('#activar').isDisabled());results.push('Controles deshabilitados sin conexión');
 await page.evaluate(()=>{window.commands=[];writer={write:async b=>commands.push(new TextDecoder().decode(b).trim()),releaseLock(){}};port={close:async()=>{}};enabled(true);lastRx=performance.now();});
 for(const id of ['1','2','3']){await page.selectOption('#controlador',id);await page.fill('#referencia','40');await page.click('#aplicar');await page.waitForFunction(id=>commands.includes('CTRL='+id),id);}
 results.push('Selección de los tres controladores y referencia');
 await page.click('#activar');await page.waitForFunction(()=>commands.includes('START'));results.push('Activación START');
 await page.click('#avanzar');await page.click('#retroceder');await page.waitForFunction(()=>commands.includes('MOVE=1')&&commands.includes('MOVE=2'));
 await page.evaluate(()=>consume('MOVE,1'));assert((await page.locator('#movimiento').innerText()).includes('confirmada'));results.push('Órdenes de tracción y recepción de confirmación');
 await page.fill('#referencia','71');await page.click('#aplicar');assert((await page.locator('#estado').innerText()).includes('70'));results.push('Rechazo de referencia fuera del rango');
 await page.evaluate(()=>{consume('100,3,1,30,32.55,-2.55,124');consume('línea inválida');consume('100,9,1,30,30,0,120');});
 assert.equal(await page.locator('#angulo').innerText(),'32.5°');assert.equal(await page.locator('#modo').innerText(),'Atraso');assert.equal(await page.evaluate(()=>rows.length),1);results.push('Telemetría, estado confirmado y rechazo de tramas inválidas');
 assert(await page.evaluate(()=>{try{consume('0,3,1,30,30,0,120');return false;}catch{return true;}}));results.push('Detección de reinicio del reloj del emisor');
 const csv=fs.readFileSync(path.join(root,'CONTROL_experimental/Pruebas_experimentales/Adelanto_5cm/atraso_5cm_20261114.csv'),'utf8');
 const lines=csv.trim().split(/\r?\n/).slice(1);
 await page.evaluate(lines=>{rows=[];lines.forEach(consume);lastRx=performance.now();document.querySelector('#referencia').value='30';document.querySelector('#controlador').value='3';document.querySelector('.eyebrow').textContent='REPRODUCCIÓN DE REGISTRO EXPERIMENTAL · SIN CONEXIÓN FÍSICA';document.querySelector('#conectar').textContent='Reproducción para documentación';},lines);
 await page.waitForTimeout(200);
 await page.screenshot({path:path.join(out,'interfaz_registro_atraso.png'),fullPage:true});
 const downloadPromise=page.waitForEvent('download');await page.click('#guardar');const download=await downloadPromise;await download.saveAs(path.join(out,'exportacion_validada.csv'));
 assert.equal(fs.readFileSync(path.join(out,'exportacion_validada.csv'),'utf8').trim().split(/\r?\n/).length,lines.length+1);results.push('Exportación CSV con todas las muestras del registro');
 for(const angle of [-30,0,30,70]){await page.evaluate(angle=>{const [ctx,w,h]=canvas('escena');dibujarMontaje(ctx,w,h,angle,150,0,1,0);},angle);}
 results.push('Renderizado del modelo para -30, 0, 30 y 70 grados');
 await page.click('#parar');await page.waitForFunction(()=>commands.includes('STOP'));results.push('Parada STOP');
 await page.evaluate(()=>lastRx=performance.now()-4000);await page.waitForFunction(()=>!port);assert(await page.locator('#activar').isDisabled());results.push('Desconexión por pérdida de telemetría y bloqueo de controles');
 assert.deepEqual(errors,[]);results.push('Sin errores JavaScript durante la prueba');
 fs.writeFileSync(path.join(out,'validacion_software.json'),JSON.stringify({fecha:new Date().toISOString(),alcance:'Pruebas de navegador con transporte simulado; no prueba física ni certificación de tiempo real',resultado:'APROBADO',comprobaciones:results},null,2));
 console.log(JSON.stringify({resultado:'APROBADO',comprobaciones:results.length}));
 }finally{await browser.close();server.close();}
})().catch(e=>{console.error(e);server.close();process.exitCode=1;});

