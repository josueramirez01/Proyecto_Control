'use strict';
const $ = id => document.getElementById(id);
let port, reader, writer, reading, closing=false, connecting=false;
let rows=[], lastRx=0, queue=Promise.resolve(), moveUntil=0, direction=0, position=0, phase=0, previous=performance.now();
const controls=[...document.querySelectorAll('[data-control]')];
function status(text){$('estado').textContent=text;}
function enabled(value){controls.forEach(b=>b.disabled=!value);}
enabled(false);
async function send(command){
  if(!writer) throw new Error('Conecta el emisor primero.');
  queue=queue.catch(()=>{}).then(()=>writer.write(new TextEncoder().encode(command+'\n')));
  return queue;
}
async function disconnect(message='Desconectado'){
  if(closing) return;
  closing=true; enabled(false); moveUntil=0;
  try{if(writer) await send('STOP');}catch{}
  try{if(reader) await reader.cancel();if(reading) await reading;}catch{}
  try{if(writer) writer.releaseLock();if(port) await port.close();}catch{}
  port=reader=writer=reading=undefined; closing=false;
  $('conectar').textContent='Conectar emisor';$('actividad').textContent='Sin telemetría';status(message);
}
function consume(line){
  if(/^MOVE,[012]$/.test(line)){
    direction=Number(line.at(-1));moveUntil=direction?performance.now()+400:0;
    $('movimiento').textContent='Orden confirmada · posición virtual estimada';return;
  }
  if(line==='OFF'){moveUntil=0;return;}
  const v=line.split(',').map(Number);
  if(v.length!==7||!v.every(Number.isFinite)||![1,2,3].includes(v[1])||![0,1].includes(v[2])) return;
  if(rows.length&&v[0]<rows.at(-1)[0]) throw new Error('Emisor reiniciado. Guarda el registro y reconecta.');
  rows.push(v);lastRx=performance.now();
  $('angulo').textContent=v[4].toFixed(1)+'°';$('error').textContent=v[5].toFixed(1)+'°';$('pwm').textContent=v[6].toFixed(0);
  $('modo').textContent=['PID','Adelanto','Atraso'][v[1]-1];$('actividad').textContent=v[2]?'Control activo':'Control apagado';
  status('Telemetría recibida · referencia '+v[3].toFixed(1)+'°');
}
async function readLoop(){
  const decoder=new TextDecoder();let buffer='';
  try{
    while(true){
      const {value,done}=await reader.read();if(done) break;
      buffer+=decoder.decode(value,{stream:true});
      let index;
      while((index=buffer.indexOf('\n'))>=0){consume(buffer.slice(0,index).trim());buffer=buffer.slice(index+1);}
      if(buffer.length>10000) throw new Error('Trama serie demasiado larga.');
    }
  }catch(err){if(!closing)setTimeout(()=>disconnect(err.message),0);}
  finally{reader?.releaseLock();reader=undefined;}
}
$('conectar').onclick=async()=>{
  if(connecting||closing)return;
  if(port){await disconnect();return;}
  if(!navigator.serial){status('Abre esta página en Chrome o Edge para conectar por USB.');return;}
  if(rows.length&&!confirm('¿Iniciar otra sesión? Guarda primero el registro actual si lo necesitas.'))return;
  connecting=true;
  try{
    port=await navigator.serial.requestPort();await port.open({baudRate:115200});
    writer=port.writable.getWriter();reader=port.readable.getReader();rows=[];lastRx=performance.now();
    reading=readLoop();await send('STOP');await send('CSV');enabled(true);
    $('conectar').textContent='Desconectar';status('Esperando telemetría…');
  }catch(err){await disconnect(err.message);}finally{connecting=false;}
};
async function apply(){
  const r=Number($('referencia').value);
  if(!Number.isFinite(r)||r<=0||r>70)throw new Error('El ángulo debe ser mayor que 0 y hasta 70°.');
  await send('CTRL='+$('controlador').value);await send(r.toFixed(2));
}
function action(id,fn){$(id).onclick=()=>Promise.resolve().then(fn).catch(err=>status(err.message));}
action('aplicar',apply);action('activar',async()=>{await apply();await send('START');});
action('parar',async()=>{moveUntil=0;await send('STOP');});
for(const [id,n] of [['avanzar',1],['retroceder',2]])action(id,async()=>{
  await send('MOVE='+n);$('movimiento').textContent='Esperando confirmación del emisor…';
  setTimeout(()=>{if($('movimiento').textContent.startsWith('Esperando'))$('movimiento').textContent='Sin confirmación MOVE. Revisa el firmware.';},1000);
});
$('guardar').onclick=()=>{
  if(!rows.length){status('Todavía no hay muestras.');return;}
  const csv='tiempo_ms,controlador,activo,referencia_deg,angulo_deg,error_deg,pwm\n'+rows.map(r=>r.join(',')).join('\n');
  const url=URL.createObjectURL(new Blob([csv],{type:'text/csv'}));const a=document.createElement('a');a.href=url;a.download='puerta_'+new Date().toISOString().replaceAll(':','-')+'.csv';a.click();setTimeout(()=>URL.revokeObjectURL(url),1000);
};
setInterval(()=>{
  if(!writer||closing)return;
  if(performance.now()-lastRx>3000){disconnect('Sin telemetría. Parada solicitada.');return;}
  send('PING').catch(err=>disconnect(err.message));
},300);
window.addEventListener('pagehide',()=>{if(writer)send('STOP').catch(()=>{});});
function canvas(id){
  const c=$(id),w=c.clientWidth,h=c.clientHeight,dpr=window.devicePixelRatio||1;
  if(c.width!==Math.round(w*dpr)||c.height!==Math.round(h*dpr)){c.width=Math.round(w*dpr);c.height=Math.round(h*dpr);}
  const ctx=c.getContext('2d');ctx.setTransform(dpr,0,0,dpr,0,0);ctx.clearRect(0,0,w,h);return [ctx,w,h];
}
function plot(id,columns){
  const [c,w,h]=canvas(id),data=rows.slice(-600);let lo=0,hi=1;
  if(data.length){const values=data.flatMap(r=>columns.map(k=>r[k]));lo=Math.min(...values);hi=Math.max(...values);const pad=Math.max(1,(hi-lo)*.12);lo-=pad;hi+=pad;}
  if(id==='grafPWM'){lo=0;hi=255;}
  c.font='10px Segoe UI';
  for(let n=0;n<5;n++){const y=18+n*(h-48)/4;c.strokeStyle='#e4ecf0';c.beginPath();c.moveTo(40,y);c.lineTo(w-12,y);c.stroke();c.fillStyle='#6b8290';c.fillText((hi-(hi-lo)*n/4).toFixed(1),3,y+3);}
  if(!data.length)return;
  const start=data[0][0],span=Math.max(1000,data.at(-1)[0]-start);
  columns.forEach((column,index)=>{c.strokeStyle=index?'#db8737':'#178cbe';c.lineWidth=1.7;c.beginPath();data.forEach((r,i)=>{const x=40+(w-52)*(r[0]-start)/span,y=18+(h-48)*(hi-r[column])/(hi-lo);if(i)c.lineTo(x,y);else c.moveTo(x,y);});c.stroke();});
  c.fillText(((start-rows[0][0])/1000).toFixed(1)+' s',40,h-8);c.textAlign='right';c.fillText(((data.at(-1)[0]-rows[0][0])/1000).toFixed(1)+' s',w-12,h-8);c.textAlign='left';
}
function scene(now,dt){
  const [c,w,h]=canvas('escena'),live=!!port&&rows.length&&now-lastRx<3000;
  const a=(rows.at(-1)?.[4]||0)*Math.PI/180,pwm=live?rows.at(-1)[6]:0;
  if(live&&now<moveUntil)position=Math.max(-65,Math.min(110,position+(direction===1?1:-1)*dt*55));
  phase+=dt*pwm*.035;
  dibujarMontaje(c,w,h,a*180/Math.PI,pwm,position,phase,now);
}
let chartTime=0;
function frame(now){const dt=Math.min(.1,(now-previous)/1000);previous=now;scene(now,dt);if(now-chartTime>150){chartTime=now;plot('grafAngulo',[4,3]);plot('grafError',[5]);plot('grafPWM',[6]);}requestAnimationFrame(frame);}
requestAnimationFrame(frame);
