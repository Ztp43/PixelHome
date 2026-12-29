// Generate 2x isometric architectural sprites. Output pixels use a 2:1 diamond.
module.exports=function({start,png,dot,shade}){
  const wood=['edbb88','eaca9b','c7b8aa','cb986a','985d48','e4bcc1'];
  start(132*4,68*6,0,0);
  let hash=(x,y)=>{let v=Math.sin(345.87*x+y*891.3)*65432;return v-Math.floor(v)};
  for(let i=0;i<6;i++)for(let k=0;k<4;k++){
    for(let y=-33;y<=33;y++)for(let x=-65;x<=65;x++){
      const a=y+x/2+32,b=y-x/2+32;
      if(Math.min(a,b)<-1||Math.max(a,b)>65)continue;
      const u=(Math.floor(a)+64*(k%2)+128)%128;
      const v=(Math.floor(b)+64*(k>>1)+128)%128;
      const row=v>>5,q=(u+row*46)%128,slab=v%32;
      const n=hash(q>>5,row);
      let t=Math.round(hash(row,0)*14-6+hash(q>>3,v)*5-3);
      if(i===2||i===5){
        t=Math.round(hash(u>>6,v>>6)*10-4+Math.sin((u-v)*.17)*2);
        if((u%64)==0||(v%64)==0)t=-33;
        else if((u%64)<3||(v%64)<3)t=14;
        if(i===5){
          const d=Math.abs(32-u%64)+Math.abs(32-v%64);
          if(d===25||d===26||d<7)t=32;
          if(d===24||d===8)t=-17;
        }
      }else{
        if(q<2||slab===0)t=-35;
        else if(q<4||slab===1)t=17;
        else{
          if(n>.4&&slab%7===4)t-=7;
          t+=Math.round(3*Math.sin(.11*u+.32*row+v*3));
          if(i===4&&slab===4&&q<11)t+=29;
        }
      }
      dot(66+x+132*k,34+y+68*i,shade(wood[i],t));
    }
  }
  png('boards');
  // Frames 0 plain, 1/2 doors, 3/4 windows, 5 original casement,
  // 6/7 open, 8..10 night windows, 11/12 ajar.
  const paper=['ffebce','ffeed5','e5e4e0','dfeaca','d3a674','fae0e2'];
  const rail=['9abd9d','bb9568','9cb5b5','7f9c73','875440','c997a5'];
  start(96*12,300*15,0,0);
  for(let frame=0;frame<15;frame++)for(let i=0;i<6;i++)for(let side=0;side<2;side++){
    const dx=side?-1:1, ox=96*(2*i+side)+48-dx*32, oy=frame*300+266;
    const c='714539',light='ffdb9e',dark='9b6145',brass='fbcb68',ivory='fff5d9';
    const pixel=(x,z,color)=>dot(ox+dx*x,oy+Math.floor(x/2)-z,color);
    const fill=(x,y,w,h,color)=>{
      for(let a=x;a<x+w;a++)for(let b=y;b<y+h;b++)pixel(a,b,color)
    };
    function panel(x,y,w,h,tint,border=c){
      fill(x,y,w,h,border);fill(x+2,y+2,w-4,h-4,tint);
      fill(x+2,y+h-4,w-4,2,shade(tint,16));fill(x+2,y+2,2,h-4,shade(tint,8))
    }
    const tint=shade(paper[i],side?3:-7), trim=shade(rail[i],side?4:-5);
    fill(0,0,66,252,tint);
    for(let a=0;a<64;a+=16){
      fill(a,57,2,190,shade(tint,-11));
      for(let z=78;z<245;z+=36){
        if(i===4){fill(a+4,z,9,2,shade(tint,-18));continue}
        for(let y=-3;y<=3;y++)fill(a+8-Math.floor((3-Math.abs(y))/2),z+y,2+(3-Math.abs(y)),1,shade(tint,-21));
        if(i===3||i===5)for(let d of [-1,1])fill(a+8+d*4,z+3,3,3,i===5?'de8c98':'a4ba77')
      }
    }
    for(let a=0;a<64;a+=32)panel(a,6,33,53,trim,shade(trim,-38));
    for(let [z,h,col] of [[0,12,dark],[3,5,'c48855'],[11,3,light],[56,3,c],[59,5,'d79861'],[64,3,light],[67,2,c],[242,3,dark],[245,4,'f7c57d'],[249,6,dark]])fill(0,z,66,h,col);
    // Visible cap with a narrow dark bevel, abutting the next segment.
    for(let t=0;t<12;t++)fill(0,252+t,66,1,t===11?c:t<3?light:'eaae73');
    if(frame===0)continue;
    if([1,2,6,7,11,12].includes(frame)){
      const elegant=[2,7,12].includes(frame),w=frame<3?54:frame>10?30:5;
      const color=elegant?'7fa898':'d49056';
      panel(0,0,65,198,dark);
      fill(4,0,57,191,'00000000');
      panel(4,0,w,190,color);
      if(w>6){
        for(let z of [12,108])panel(9,z,w-10,68,shade(color,z===12?-12:19),shade(color,-46));
        if(elegant){
          panel(10,110,w-12,64,'afe1e4');
          fill(10,141,w-12,3,ivory);fill(4+(w>>1),111,3,62,ivory)
        }
        panel(w-6,72,7,18,brass);fill(w-6,82,6,4,'fff6ae')
      }
      for(let x of [0,58])panel(x,0,7,198,'e6ae70');
      panel(-2,190,69,12,'efb675');fill(0,194,65,2,light);
      continue;
    }
    const night=frame>=8&&frame!==13,big=[4,9].includes(frame),wide=[5,10,13,14].includes(frame);
    const ground=big?14:83,top=222,x0=wide?0:5,x1=wide?65:60;
    panel(x0-3,ground-5,x1-x0+6,top-ground+12,dark);
    for(let z=ground;z<top;z++)fill(x0,z,x1-x0,1,shade(night?'2e3967':'73badd',Math.round((top-z)*(night?.25:.61))));
    if(night){
      for(let k=0;k<11;k++)fill(8+(k*19)%46,ground+7+(k*13)%(top-ground-13),2,2,'fff8ac');
      if(frame===10)for(let v=-9;v<=9;v++){let w=Math.round(Math.sqrt(81-v*v));fill(43-w,189+v,Math.min(w*2+1,5+Math.max(0,Math.abs(v)-6)*2),1,'ffefa8')}
    }else{
      if(frame!==13)for(let a of [14,30]){fill(a,112+a,20,4,ivory);fill(a+5,116+a,8,4,ivory)}
    }
    for(let x=x0;x<x1;x+=3){
      fill(x,ground,3,10+Math.floor(hash(x,6)*15),night?'354962':'76aa79');
      fill(x,ground,3,6+Math.floor(hash(x,7)*10),night?'233c4d':'acd072')
    }
    for(let k=0;k<16;k++)fill(x0+4+k,top-28+k,4,3,night?'7885ae':'d5f6fb');
    for(let a of [x0,x1-4])fill(a,ground,4,top-ground,ivory);
    if(!wide)fill(31,ground,3,top-ground,ivory);
    fill(x0,164,x1-x0,5,ivory);
    panel(-2,ground-8,69,10,'edb075');panel(-2,top,69,9,light);
    if(!wide)for(let d of [1,-1])for(let z=ground+10;z<top;z++){
      let width=6+Math.floor(7*Math.abs(z-130)/96);
      let x=d>0?0:65-width;
      fill(x,z,width,1,z<132&&z>126?brass:'d87457');
      fill(x+3,z,width-5,1,z<132&&z>126?ivory:'fca675')
    }
  }
  png('walls');
  start(160,160,0,0);
  for(let x=0;x<160;x++)for(let y=0;y<160;y++){
    const t=Math.max(0,1-Math.hypot(x-80,y-80)/80);
    dot(x,y,'ffffff'+Math.round(t*t*255).toString(16).padStart(2,'0'))
  }
  png('light')
}
