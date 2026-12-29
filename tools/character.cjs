// Chestnut hair, sprouting beret, linen shirt and teal dungarees.
// Rows run clockwise from south through south-west; the pivot is between the feet.
module.exports = function resident({start,dot,png}) {
  const palette = {
    k:'392738', h:'5b3434', b:'834333', r:'ab5e3a', l:'e18c54',
    m:'924937', a:'cc6a2b', y:'f4a635', g:'ffcc58', t:'ffe78e', n:'fff2ba',
    o:'ba5841', c:'ee7951', p:'f6aa75', s:'ffd29a', f:'ffe1b1', w:'fffbdf',
    d:'24434b', u:'28635d', v:'328575', e:'64b48a', j:'a3d47a', q:'e8eb84',
    x:'e8ac78', z:'555365', i:'a46d4b'
  };
  start(40*14,76*8,0,0);
  for(let row=0;row<8;row++) for(let frame=0;frame<14;frame++){
    const face=Math.min(row,8-row); // front, 3/4, profile, rear 3/4, rear
    const mirror=row>4?1:-1;
    const vx=[0,.71,1,.71,0][face], vy=[1,.71,0,-.71,-1][face];
    const back=face>2, sitting=frame>=11, walking=frame>=3&&!sitting, blink=frame===2||frame===13;
    const phase=(frame-3)*Math.PI/4, step=walking?Math.cos(phase):0;
    const bounce=walking?-Math.round(Math.abs(Math.sin(phase))*1.55):frame===1||frame===12?-1:0;
    const ox=frame*40+20, oy=row*76+3;
    function px(x,y,c){dot(ox+mirror*Math.round(x),oy+Math.round(y),palette[c])}
    function rect(x,y,w,h,c){for(let j=0;j<h;j++) for(let i=0;i<w;i++) px(x+i,y+j,c)}
    function oval(x,y,w,h,c){
      for(let j=-h;j<=h;j++){let n=Math.round(w*Math.sqrt(1-j*j/((h+.36)**2)));rect(x-n,y+j,2*n+1,1,c)}
    }
    function art(x,y,shape){
      shape.split('/').forEach((line,j)=>[...line].forEach((c,i)=>{if(c!=='.') px(x+i,y+j,c)}))
    }
    function limb(x,y,a,b,r,c){
      const n=Math.max(Math.abs(x-a),Math.abs(y-b),1);
      for(let i=0;i<=n;i++)oval(x+(a-x)*i/n,y+(b-y)*i/n,r,r,c)
    }
    const by=39+bounce, tilt=Math.round(step*vx);
    // The counter-swing of the arms opposes the leading foot.
    function shoe(side){
      let forward=side*step, hip=-side*vy*4;
      if(sitting){
        const knee=hip+7*vx, kneeY=48+Math.round(vy*3)+side;
        limb(hip,by+4,knee,kneeY,2,'d');limb(hip,by+4,knee,kneeY,1,'v');
        limb(knee,kneeY,knee,kneeY+10,2,'k');limb(knee,kneeY,knee,kneeY+9,1,'z');
        rect(knee-1,kneeY+8,3,2,'n');oval(knee+1,kneeY+11,3,2,'k');
        oval(knee+1,kneeY+11,2,1,'b');rect(knee+1,kneeY+10,2,1,'l');return
      }
      let x=Math.round(hip+vx*forward*7);
      let y=65+Math.round(vy*forward*1.6+side*vx*.65)-Math.round(walking?Math.max(0,side*Math.sin(phase))*2.6:0);
      const knee=hip+(x-hip)*.6+vx*2,ky=by+15;
      limb(hip,by+5,knee,ky,4,'d');limb(hip,by+5,knee,ky,3,'v');rect(knee-3,ky-3,7,3,'u');
      limb(knee,ky,x,y-1,3,'k');limb(knee,ky,x,y-1,2,'z');
      rect(knee-2,ky-2,5,2,'e');rect(x-2,y-5,4,3,'n');
      rect(x-1,y-2,3,2,'n');
      let tip=x+Math.round(vx);
      oval(tip,y+1,4,3,'k');oval(tip,y+1,3,2,'b');rect(x-2,y-2,5,1,'a');rect(tip,y,2,1,'l');rect(tip-2,y+2,5,1,'i')
    }
    function arm(side){
      let sx=-side*vy*8,sy=by-8+side*vx;
      let x=sx-side*step*vx*5, y=by+5-Math.round(Math.abs(step)*1.5)+side*vx-step*side*vy;
      if(sitting){x+=3*vx;y-=1}
      limb(sx,sy,x,y,3,'k');limb(sx,sy,x,y-1,2,'n');
      limb(sx,sy,x,(y+sy)*.5,2,'w');rect(x-2,y-3,5,2,'x');
      oval(x,y+1,2,2,'k');oval(x,y+1,1,1,'p');px(x,y,'f');rect(x-1,y-1,3,1,'w')
    }
    shoe(-1);shoe(1);arm(-1);
    oval(0,by-3,9,11,'k');oval(0,by-4,8,10,'n');
    rect(-5,by-11,11,9,'w');
    let shift=Math.round(vx*2);
    oval(0,by+3,8,6,'d');rect(-7,by-1,15,7,'v');rect(-6,by+5,13,2,'u');
    rect(shift-4,by-9,2,12,'u');rect(shift+2,by-9,2,12,'u');rect(shift-3,by-4,7,6,'v');rect(shift-2,by-3,5,1,'j');
    rect(shift-3,by-1,7,5,'e');rect(shift-3,by-1,7,1,'j');rect(shift-1,by+1,3,2,'u');
    if(!back){
      rect(shift-3,by,1,1,'t');rect(shift+3,by,1,1,'t');
      rect(shift-1,by+2,3,1,'u');rect(shift-1,by+3,3,1,'v');
    }
    if(face>=2){
      let x=face===4?0:face===3?-4:-6;
      oval(x,by+1,4,5,'k');rect(x-3,by-2,7,7,'b');rect(x-3,by-3,7,4,'r');
      rect(x-2,by-3,5,1,'l');rect(x,by+1,2,2,'g')
    }
    arm(1);
    rect(-7,by-12,15,4,'o');rect(-6,by-12,13,3,'c');rect(-5,by-11,7,1,'g');
    if(!back){rect(shift,by-10,2,2,'c');px(shift+1,by-9,'o')}
    // Head, fringe and directional face.
    const hy=17+bounce;
    const head=(x,y,w,h,c)=>oval(x,hy+y,w,h,c);
    head(0,0,11,10,'k');head(0,0,10,9,'h');
    for(let i=-9;i<=9;i+=3){let h=5+Math.round(Math.abs(i)*.28);head(i,h,2,3,'k');head(i,h-1,1,3,'b')}
    head(0,-1,10,8,'b');
    if(!back){
      const fx=[0,2,4][face], fw=face===2?6:8;
      head(fx,3,fw+1,7,'k');head(fx,3,fw,6,'p');head(fx,3,fw-1,5,'s');rect(fx-4,hy+7,9,2,'p');
      head(fx,5,fw-2,3,'f');
      if(face===2){rect(9,hy+3,3,2,'k');rect(9,hy+3,2,1,'s')}
      for(let i=0;i<4;i++){
        const x=fx-7+i*4;
        head(x,-3,3,4-(i%2),'h');head(x,-4,3,4-(i%2),'r');rect(x-1,hy-2,2,1,'l')
      }
      if(face!==0){head(-6,0,5,7,'h');head(-6,-1,4,6,'b');head(-4,4,2,2,'p');px(-4,hy+4,'c')}
      if(face===0){head(-9,-1,2,6,'b');head(9,-1,2,6,'b')}
      if(face===2){head(-1,0,3,5,'h');head(-2,-1,3,5,'b')}
      for(let ex of [[-4,4],[-2,6],[7]][face]){
        if(blink)rect(ex-1,hy+3,3,1,'h');
        else {
          rect(ex-1,hy+1,3,4,'k');
          rect(ex-1,hy+4,2,1,'b');px(ex-1,hy+2,'w');px(ex,hy+4,'r');px(ex+1,hy+3,'h');
        }
        rect(ex+(ex>0?0:-2),hy+5,3,1,'c')
      }
      if(face<2){rect(fx-1,hy+6,3,1,'o');px(fx+2,hy+5,'o')}
    }else{
      head(0,1,10,7,'b');
      for(let i=-8;i<=8;i+=4){head(i,4,2,4,'h');head(i,3,2,4,'b');rect(i-1,hy+1,2,1,'r')}
      if(face===3)head(10,3,1,2,'p')
    }
    // The beret is assembled from colour bands, a stitched brim and a swaying sprout.
    let brim=back?1:0;
    head(-1,-5+brim,13,7,'k');head(-1,-5+brim,12,6,'a');
    head(-2,-6+brim,11,5,'y');head(-2,-7+brim,10,4,'g');
    head(-4,-8+brim,6,2,'t');rect(-7,hy-9+brim,5,1,'n');
    for(let x=-11;x<=11;x++){
      let y=hy-2+brim-Math.floor(x*x/55);
      px(x,y,'m');px(x,y-1,'a');if(x%3===0)px(x,y-1,'g')
    }
    let sx=-1+tilt,sy=hy-12+brim;
    rect(sx-1,sy-3,2,4,'d');
    art(sx-6,sy-4,'dddd../djjjd./.deejd/..dddu');
    art(sx,sy-5,'..dddd/.djjjd/djeed./dddd..');
    if(face!==4){
      const x=mirror===1?-11:5;
      art(x,hy-5+brim,'..ww.../.wwww../wwyyww./wwaaww./.wwww../..ww...')
    }
  }
  png('resident')
}
