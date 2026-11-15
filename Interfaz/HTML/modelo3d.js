'use strict';
// Mundo común: viento +X, eje de giro Y y altura Z.
function dibujarMontaje(ctx, width, height, angle, pwm, travel, phase, now) {
  const sub=(a,b)=>a.map((v,i)=>v-b[i]);
  const dot=(a,b)=>a.reduce((s,v,i)=>s+v*b[i],0);
  const cross=(a,b)=>[a[1]*b[2]-a[2]*b[1],a[2]*b[0]-a[0]*b[2],a[0]*b[1]-a[1]*b[0]];
  const unit=v=>{const n=Math.hypot(...v);return v.map(x=>x/n);};
  const eye=[1050,-950,500],target=[390,0,80];
  const forward=unit(sub(target,eye)),right=unit(cross(forward,[0,0,1])),up=cross(right,forward);
  const focal=Math.min(width/1.03,height/.42);
  const project=p=>{const d=sub(p,eye),z=dot(d,forward);return [width*.5+focal*dot(d,right)/z,height*.51-focal*dot(d,up)/z,z];};
  const faces=[];
  function face(points,color){
    const normal=unit(cross(sub(points[1],points[0]),sub(points[2],points[0])));
    const shade=.68+.32*Math.abs(dot(normal,unit([-1,-2,4])));
    const rgb=color.match(/\w\w/g).map(x=>Math.round(parseInt(x,16)*shade));
    faces.push({points,color:'rgb('+rgb.join(',')+')',depth:points.reduce((s,p)=>s+project(p)[2],0)/points.length});
  }
  function solid(v,color){[[0,1,2,3],[4,7,6,5],[0,4,5,1],[3,2,6,7],[0,3,7,4],[1,5,6,2]].forEach(f=>face(f.map(i=>v[i]),color));}
  function box(x0,x1,y0,y1,z0,z1,color){solid([[x0,y0,z1],[x1,y0,z1],[x1,y1,z1],[x0,y1,z1],[x0,y0,z0],[x1,y0,z0],[x1,y1,z0],[x0,y1,z0]],color);}
  function cylinder(center,radius,length,axis,color,segments=24){
    const rings=[[],[]];
    for(let side=0;side<2;side++)for(let i=0;i<segments;i++){
      const a=i*2*Math.PI/segments,p=center.slice();p[axis]+=(side-.5)*length;
      p[(axis+1)%3]+=radius*Math.cos(a);p[(axis+2)%3]+=radius*Math.sin(a);rings[side].push(p);
    }
    face(rings[0].slice().reverse(),color);face(rings[1],color);
    for(let i=0;i<segments;i++)face([rings[0][i],rings[0][(i+1)%segments],rings[1][(i+1)%segments],rings[1][i]],color);
  }
  box(50,790,-125,125,-10,0,'395565');
  // La plataforma queda detrás del montaje; evita oclusiones por su gran tamaño.
  faces.forEach(f=>f.depth+=10000);
  box(567,643,-112,-70,0,12,'956c46');box(567,643,70,112,0,12,'956c46');
  box(592,610,-94,-78,12,238,'ba8958');box(592,610,78,94,12,238,'ba8958');
  box(592,610,-94,94,224,242,'d4a674');
  const pivot=214,a=angle*Math.PI/180;
  const doorVertex=(n,y,d)=>[601+d*Math.sin(a)+n*Math.cos(a),y,pivot-d*Math.cos(a)+n*Math.sin(a)];
  solid([[-3,-70,0],[3,-70,0],[3,70,0],[-3,70,0],[-3,-70,174],[3,-70,174],[3,70,174],[-3,70,174]].map(v=>doorVertex(...v)),'e7eff0');
  cylinder([601,0,pivot],4,182,1,'d4dce0');
  for(const y of [-55,55])box(594,608,y-8,y+8,208,222,'718b98');
  const x=200+travel;
  box(x-72,x+60,-53,53,28,44,'228b83');box(x-58,x+45,-46,46,44,49,'70c5b4');
  box(x-48,x-5,-29,29,49,69,'293d4b');
  for(const axle of [x-45,x+38]){
    cylinder([axle,0,23],4,132,1,'a3b4bc');
    for(const y of [-63,63]){cylinder([axle,y,23],23,16,1,'18242e');cylinder([axle,y+(y<0?-9:9),23],10,2,1,'9aadb7');}
  }
  box(x+5,x+16,-9,9,49,141,'9aadb7');
  const cx=x+15,cz=147,r=57,inner=51,N=36;
  const ringPoint=(xx,rad,t)=>[xx,rad*Math.cos(t),cz+rad*Math.sin(t)];
  for(let i=0;i<N;i++){
    const a=i*2*Math.PI/N,b=(i+1)*2*Math.PI/N;
    face([ringPoint(cx-15,r,a),ringPoint(cx+15,r,a),ringPoint(cx+15,r,b),ringPoint(cx-15,r,b)],'93a8b3');
    face([ringPoint(cx+15,r,a),ringPoint(cx+15,inner,a),ringPoint(cx+15,inner,b),ringPoint(cx+15,r,b)],'d0dfe5');
    face([ringPoint(cx-15,inner,a),ringPoint(cx+15,inner,a),ringPoint(cx+15,inner,b),ringPoint(cx-15,inner,b)],'405e6d');
  }
  cylinder([cx,0,cz],11,25,0,'c5d7df');
  for(let blade=0;blade<5;blade++){
    const f=phase+blade*2*Math.PI/5;
    face([[cx+3,7*Math.cos(f),cz+7*Math.sin(f)],[cx+3,44*Math.cos(f-.13),cz+44*Math.sin(f-.13)],
      [cx+3,48*Math.cos(f+.34),cz+48*Math.sin(f+.34)],[cx+3,15*Math.cos(f+.8),cz+15*Math.sin(f+.8)]],pwm?'55cabc':'718b98');
  }
  faces.sort((a,b)=>b.depth-a.depth).forEach(f=>{
    ctx.beginPath();f.points.forEach((p,i)=>{const [x,y]=project(p);if(i)ctx.lineTo(x,y);else ctx.moveTo(x,y);});
    ctx.closePath();ctx.fillStyle=f.color;ctx.fill();ctx.strokeStyle='rgba(15,35,45,.22)';ctx.lineWidth=.65;ctx.stroke();
  });
  function line(points,color,width=1){ctx.beginPath();points.forEach((p,i)=>{const [x,y]=project(p);if(i)ctx.lineTo(x,y);else ctx.moveTo(x,y);});ctx.strokeStyle=color;ctx.lineWidth=width;ctx.stroke();}
  for(let radius of [22,38,49])line(Array.from({length:49},(_,i)=>ringPoint(cx+17,radius,i*Math.PI/24)),'rgba(215,234,239,.45)');
  if(pwm>0)for(let i=0;i<5;i++){
    const start=cx+70+(now*.055+i*47)%175,y=(i-2)*17,z=cz+(i%2)*12;
    line([[start,y,z],[start+28,y,z],[start+23,y,z+3]],'rgba(115,220,214,.75)',1.3);
  }
}

