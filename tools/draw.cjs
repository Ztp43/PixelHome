// Run with Node 22+; everything here, from the grain of the floor to the book spines, is drawn locally.
const fs=require('node:fs'), zlib=require('node:zlib'), path=require('node:path');
const out=path.join(__dirname,'..','art');
fs.mkdirSync(out,{recursive:true});
let detail=1;
let W,H,pix,Z,OX,OY,R=0,seed=720;
function start(w,h,x,y){W=w*=detail;H=h*=detail;OX=x;OY=y;pix=Buffer.alloc(w*h*4);Z=new Float32Array(w*h).fill(-1e5)}
function png(name){
 const chunk=(t,d)=>{let b=Buffer.alloc(d.length+12); b.writeUInt32BE(d.length);b.write(t,4);d.copy(b,8);b.writeUInt32BE(zlib.crc32(b.subarray(4,-4)),b.length-4);return b};
 const ih=Buffer.alloc(13);ih.writeUInt32BE(W);ih.writeUInt32BE(H,4);ih[8]=8;ih[9]=6;
 const raw=Buffer.alloc(H*(W*4+1));
 for(let y=0;y<H;y++)pix.copy(raw,y*(W*4+1)+1,y*W*4,(y+1)*W*4);
 fs.writeFileSync(path.join(out,name+'.png'), Buffer.concat([Buffer.from('89504e470d0a1a0a','hex'),chunk('IHDR',ih),chunk('IDAT',zlib.deflateSync(raw)),chunk('IEND',Buffer.alloc(0))]))
}
function rnd(n){seed=(1664525*seed+1013904223)>>>0;return Math.floor(n*seed/4294967296)}
const ink='643e36',oak='d5995e',dark='985936',light='efba77',cream='fff0cb',sage='86b187',rose='dd7760',blue='709995',sun='ffcb58';
const cache={};function shade(c,k){let key=c+':'+k;return cache[key]??=c.match(/../g).map((v,i)=>Math.max(0,Math.min(255,parseInt(v,16)+Math.round(k*[1,1.05,.87][i]))).toString(16).padStart(2,'0')).join('')}
function dot(x,y,c,d=99999){
 x=Math.round(x*detail);y=Math.round(y*detail);
 if(x<0||x>=W||y<0||y>=H)return;
 const i=y*W+x;if(d<Z[i]-1.6)return;Z[i]=d;
 let v=cache[c]??=parseInt(c,16);
 pix[4*i]=v>>16;pix[4*i+1]=(v>>8)&255;pix[4*i+2]=v&255;pix[4*i+3]=c.length===8?v&255:255;
 if(c.length===8){pix[4*i]=v>>>24;pix[4*i+1]=(v>>>16)&255;pix[4*i+2]=(v>>>8)&255}
}
function mix(a,b,k){return a.map((v,i)=>v+(b[i]-v)*k)}
function line(a,b,c){const n=Math.max(1,Math.ceil(detail*Math.max(Math.abs(a[0]-b[0]),Math.abs(a[1]-b[1]))));for(let i=0;i<=n;i++){let [x,y,d]=mix(a,b,i/n);dot(x,y,c,d)}}
function quad(a,b,c,d,col,border){
 const n=Math.ceil(detail*2*Math.max(Math.abs(a[0]-d[0]),Math.abs(a[1]-d[1]),1));
 for(let i=0;i<=n;i++)line(mix(a,d,i/n),mix(b,c,i/n),col);
 if(border){line(a,b,border);line(b,c,border);line(c,d,border);line(d,a,border)}
}
function oval(x,y,rx,ry,c,d){for(let j=-ry;j<=ry;j+=1/detail){let w=Math.round(rx*Math.sqrt(1-j*j/ry/ry));for(let i=-w;i<=w;i+=1/detail)dot(x+i,y+j,c,d)}}
function p(x,y,z){for(let k=0;k<R;k++) [x,y]=[-y,x];return [OX+x-y,OY+(x+y)/2-z,x+y+z]}
function seg(a,b,c){line(p(...a),p(...b),c)}
function flat(x,y,z,w,h,c,b){quad(p(x,y,z),p(x+w,y,z),p(x+w,y+h,z),p(x,y+h,z),c,b)}
function box(x,y,z,w,h,l,c,b=ink){
 const t=z+l, top=p(x,y,t),u=p(x+w,y,t),v=p(x,y+h,t),f=p(x+w,y+h,t);
 const bot=p(x,y,z),bu=p(x+w,y,z),bv=p(x,y+h,z),bf=p(x+w,y+h,z);
 const side=shade(c,-29),end=shade(c,-52);
 if(R===0||R===3)quad(u,f,bf,bu,R===0?side:end,b);else quad(top,v,bv,bot,R===1?end:side,b);
 if(R===0||R===1)quad(v,f,bf,bv,R===0?end:side,b);else quad(top,u,bu,bot,R===2?side:end,b);
 quad(top,u,f,v,c,b)
}
function legs(w,h,z,c=dark){for(const u of [-w,w-4])for(const v of [-h,h-4])box(u,v,0,4,4,z,c)}
function plant(x,y,z,s=1,flower=false){
 let a=5*s;box(x-a,y-a,z,2*a,2*a,8*s,'de885d');box(x-a-1,y-a-1,z+7*s,2*a+2,2*a+2,2,'ffd494');
 let [X,Y,D]=p(x,y,z+8*s);oval(X,Y,Math.round(7*s),Math.round(3*s),dark,D+3);
 for(let j=0;j<9;j++){
 let h=(12+rnd(11))*s, dx=(j-4)*3.1*s,dy=-h+Math.abs(dx)*.62, f=D+9+j*3;
 line([X,Y,f],[X+dx,Y+dy,f],'53613b');
 let col=['6d9146','4a875b','93b94e','b0c769'][j%4],r=Math.max(2,Math.round(4*s));
 oval(X+dx,Y+dy,r,r+2,'3d6743',f);oval(X+dx,Y+dy-1,r-1,r+1,col,f+1);
 line([X+dx,Y+dy+2,f+2],[X+dx-1,Y+dy-2,f+2],shade(col,34));
 if(flower&&j%2){oval(X+dx,Y+dy-4,3,3,'ffb497',f+3);oval(X+dx,Y+dy-4,1,1,'ffe386',f+4)}
 }
}
function room(){
 start(680,516,340,160);
 box(0,0,-17,320,320,17,oak);
 box(-2,-2,-15,324,324,4,dark);box(-2,-2,-6,324,324,5,light);
 for(let y=0;y<320;y+=16)for(let x=0;x<320;){
 let w=Math.min(320-x,x===0&&y%32?32:64);
 let c=['edbc83','f0c78c','eeba80','f3ca94','f4c487'][rnd(5)];
 flat(x,y,0,w,16,c,'cd905f');
 seg([x+1,y+1,0],[x+w-1,y+1,0],shade(c,12));
 for(let i=0;i<6;i++){let r=x+2+rnd(w-11),s=y+3+rnd(11);seg([r,s,0],[r+4+rnd(5),s,0],shade(c,i%2?6:-9))}
 x+=w}
 // Wall planes, lower panelling and trim.
 for(let side=0;side<2;side++){
 const B=(x,y,z,w,h,l,c,b)=> side?box(x,y,z,w,h,l,c,b):box(y,x,z,h,w,l,c,b);
 const S=(x,y,z)=>side?p(x,y,z):p(y,x,z);
 let wall=side?'ffebc1':'ffefd2';
 B(-5,-6,0,326,6,132,shade(wall,26),ink);
 quad(S(0,0,0),S(320,0,0),S(320,0,132),S(0,0,132),wall,ink);
 for(let i=4;i<320;i+=10){
 line(S(i,0,36),S(i,0,130),side?'f6d9ac':'f9e1be');
 for(let j=51;j<=119;j+=27){let v=i+4;line(S(v,0,j-2),S(v,0,j+2),'e9c8a1');line(S(v-1,0,j),S(v+1,0,j),'e9c8a1')}
 }
 for(let i=0;i<320;i+=16)B(i,0,1,16,2,31,side?'a5c7a1':'b8d9b2','638775');
 B(0,0,0,321,4,6,'b78354',ink);B(0,0,31,321,5,5,light,ink);
 B(-4,-7,128,330,11,6,oak,ink);B(-4,-7,133,330,11,3,light,ink);
 B(316,-5,0,8,9,132,oak,ink);
 if(side===0){
 // Blue sky, clouds and meadow framed by honey-coloured curtains.
 const face=(x,z,w,h,c,d=2)=>quad(S(x,d,z),S(x+w,d,z),S(x+w,d,z+h),S(x,d,z+h),c);
 B(96,1,41,128,3,79,oak);
 for(let i=0;i<68;i++)face(102,46+i,116,1,shade('89cbe7',Math.floor((68-i)*.78)),5);
 for(let i=0;i<6;i++){let x=106+rnd(90),z=75+rnd(27);face(x,z,12,3,'fffbeb',6);face(x+4,z+3,6,3,'fffbeb',6)}
 for(let i=103;i<217;i+=3){face(i,45,3,6+rnd(10),'87b575',6);face(i,45,3,4+rnd(6),'b2d179',7)}
 for(let x of [100,158,215])B(x,5,45,4,3,72,cream,'b07649');
 B(100,5,83,118,4,3,cream,'b07649');B(93,3,40,136,13,5,light);B(89,2,119,143,7,4,dark);
 for(let j of [0,1])for(let i=0;i<5;i++){
 let x=j?221-i*6:94+i*6;
 quad(S(x,10,119),S(x+6,10,119),S(x+(j?10:-10)+6,10,48+i),S(x+(j?10:-10),10,48+i),i%2?'ea9260':'ffc079','b86f50')}
 for(let x of [91,210])B(x,10,67,20,3,4,cream,'b67644');
 plant(10,133,46,.65,true)
 }}
 box(-2,-2,0,7,7,135,oak);
 png('room')
}
// Keep the legacy background generator available for the old release.
function furniture(id){
 const bookcol=['bb5643','699499','fbba5b','83a673','d88863','fce1a4'];
 switch(id){
 case 0:case 7:case 31:{ // sofa and upholstered reading chair
 const w=id===0?30:15,c=id===0?'e68763':id===31?'ff9da7':'96b68b';
 legs(w-2,12,7);
 box(-w,-13,5,w*2,26,8,c);
 box(-w,-14,12,w*2,6,24,shade(c,8));
 for(let x=-w+5;x<w-5;x+=w-5)box(x,-7,13,w-5,20,5,shade(c,26));
 for(let x of [-w,w-5])box(x,-10,11,5,25,14,shade(c,4));
 box(-w+7,-6,18,11,5,11,cream,'aa7342');
 for(let j=-w+5;j<w-4;j+=7)seg([j,-7,29],[j+1,-7,29],cream);
 for(let j=0;j<4;j++)box(-w+10+j,-1,21+j,2,1,2,'bf6953','cf8665');
 if(!id)box(w-18,-6,18,10,4,9,'ffc758','a05e39');
 break}
 case 1:
 legs(29,44,8);box(-30,-46,6,60,92,10,oak);box(-30,-46,8,60,5,30,light);
 box(-28,-40,16,56,84,8,cream);
 for(let x of [-25,2])box(x,-38,24,23,14,5,'fff7de','ba916e');
 box(-29,-16,17,58,61,11,'8abdaa');box(-30,-18,26,60,8,4,'c9e4c8','548574');
 for(let t=-4;t<43;t+=9)flat(-28,t,28,56,2,'abd1ac');
 for(let x=-22;x<28;x+=12)for(let y=1;y<41;y+=9)flat(x,y,28,2,2,'fcf6c9');
 break;
 case 2:case 9:case 10:{
 let w=id===10?14:30,h=id===2?25:16;
 legs(w-2,11,h-2);box(-w,-13,h-5,w*2,26,5,id===10?'f6bf79':'e6a969');
 for(let j of [-6,1,8])seg([-w+1,j,h],[w-1,j,h],'cc8b52');
 seg([-w+1,12,h],[w-1,12,h],'ffd493');break}
 case 3:case 4:case 5:case 11:{
 let h=[0,0,0,69,63,20,0,0,0,0,0,24][id];
 legs(27,11,6);box(-29,-12,5,58,24,h-7,id===4?'b27548':'d69359');
 box(-31,-14,h-3,62,28,3,light);
 if(id===4){
 for(let j=0;j<3;j++){
 let z=7+j*17;box(-27,11,z,54,2,16,'855236',ink);
 for(let x=-24;x<22;x+=5){
 const tall=8+rnd(7);
 box(x,12,z+1,4,3,tall,bookcol[rnd(6)],'774c3a');
 seg([x,15,z+tall-2],[x+3,15,z+tall-2],cream)}
 box(-28,12,z-1,56,4,2,oak)}
 }else{
 for(let x of [-27,1]){
 box(x,12,7,26,2,h-12,'f5ba79','905138');
 box(x+2,14,10,22,1,h-18,'f2b77a','b2754a');
 box(x<0?-5:3,15,h/2+1,2,2,3,sun)}
 }
 if(id===5){box(-12,-4,20,24,8,2,'454451');box(-2,-1,21,4,2,6,ink);
 box(-24,-2,25,48,4,28,'524452','382e35');
 box(-21,2,28,42,1,22,'627785','383541');
 for(let i=-17;i<-7;i+=3)seg([i,3,30],[i+11,3,48],'79939b')}
 break}
 case 6:
 legs(11,11,15);box(-13,-13,15,26,26,4,light);
 for(let i of [-12,9])box(i,-12,18,3,4,22,oak);
 box(-12,-13,32,24,5,9,light);box(-10,-7,19,20,17,2,sage);break;
 case 8:
 legs(8,8,13); box(-10,-10,13,20,20,4,'f7bb56');break;
 case 12:case 13:case 14:case 15:{
 let w=[46,46,30,30][id-12],h=[30,14,30,14][id-12],col=['da7859','729f83','e3a644','688f92'][id-12];
 if(id===14){for(let i=0;i<6;i++)oval(OX,OY,57-i*5,28-i*2,[ink,col,cream,col,'f4c05e','f5c565'][i],i+5);oval(OX,OY,11,5,cream,20);break}
 flat(-w,-h,0,2*w,2*h,col,ink);
 flat(-w+3,-h+3,.1,2*w-6,2*h-6,cream);
 flat(-w+5,-h+5,.2,2*w-10,2*h-10,col);
 for(let x=-w+11;x<w-6;x+=12) for(let y=-h+10;y<h-6;y+=11)flat(x,y,.4,4,4,'ffe3a9');
 for(let x of [-w-1,w+1])for(let y=-h+2;y<h;y+=4)seg([x,y,0],[x+Math.sign(x)*1.5,y,0],cream);
 break}
 case 16:plant(0,0,0,.84,true);break;
 case 17:case 26:{
 const h=id===17?15:51;
 box(-6,-6,0,12,12,2,oak);box(-1,-1,2,2,2,h,'d59a46');
 box(-9,-9,h,18,18,5,'ffce6f','a65e3e');box(-7,-7,h+5,14,14,6,'ffea98','bf7b38');
 box(-5,-5,h+11,10,10,3,cream,'d69b55');break}
 case 18:box(-4,-4,0,8,8,9,cream);box(4,-2,2,3,4,5,cream);flat(-3,-3,9,6,6,dark);break;
 case 19:for(let i=0;i<3;i++){box(-8+i,-6,i*4,15,11,4,bookcol[i]);box(-7+i,5,i*4+1,13,1,2,cream,'b78558')} break;
 case 20:box(-7,-3,0,14,6,14,rose);box(-5,3,3,10,1,10,cream);seg([0,4,7],[0,4,11],ink);seg([0,4,7],[3,4,6],ink);break;
 case 21:plant(0,0,0,.69);break;
 case 22:case 23:case 24:case 25:{
 // Wall art pivot is the hanging point. Rotation 0 = right wall; rotation 3 = left.
 let w=[25,11,25,12][id-22],h=[17,12,15,16][id-22];
 box(-w,0,-h,2*w,3,h*2,id===23?dark:oak);
 box(-w+2,3,-h+2,w*2-4,1,h*2-4,id===24?'e3ab6c':cream,'ac7445');
 if(id===22){
 box(-20,4,-12,40,1,24,'9fd2db','b68d66');box(-12,5,3,6,1,6,sun,'ffda7c');
 for(let i=-19;i<=19;i++){
 let hh=Math.floor(6+6*Math.cos((i-9)*.16));seg([i,6,-11],[i,6,-9+hh],'548375');seg([i,7,-11],[i,7,-8+Math.sin(i*.16)*3],'8ab463')}
 }else if(id===23){
 for(let j=0;j<12;j++)seg([Math.round(Math.sin(j*.524)*7),5,Math.round(Math.cos(j*.524)*8)],[Math.round(Math.sin(j*.524)*7),5,Math.round(Math.cos(j*.524)*8)+1],dark);
 seg([0,5,0],[-5,5,3],ink);seg([0,5,0],[2,5,6],ink);
 }else if(id===24){for(let i=-18;i<=12;i+=13){box(i,5,-6+rnd(5),10,1,13,i===-5?'fff3c1':'fee2be','a15a37');box(i+4,6,5,2,1,2,rose)}}
 else {box(-8,4,-12,16,1,24,'e68657','ba5a3c');flat(-4,5,4,8,1,sun);for(let x=-5;x<=5;x++)seg([x,6,-5+Math.abs(x)],[x,6,5-Math.abs(x)],cream)}
 break}
 case 27:plant(0,0,0,2.03);break;
 case 28:box(-9,-9,0,18,18,3,oak);box(-2,-2,3,4,4,56,oak);
 for(let i of [-11,6])box(i,0,45,5,3,7,oak);box(-11,0,44,22,3,3,light);box(5,-2,18,6,8,27,'bd6854');break;
 case 29:box(-12,-12,0,24,24,16,'d69856');for(let j=2;j<17;j+=4)box(-13,-13,j,26,26,2,light,'ad7042');box(-11,-10,16,21,20,4,cream,'b37850');box(-6,-9,19,11,14,3,blue);break
 case 30:{
  box(-8,-8,0,16,16,14,'7cbaca');box(-10,-10,13,20,20,4,'a7d9dc');
  for(const [dx,h] of [[-12,31],[3,43],[13,28]]){
   let x=OX+dx,y=OY-h;
   line([OX,OY-17,60],[x,y,60],'467045');
   oval(x+(dx>0?-3:4),y+9,5,2,'66974c',64);
   for(let k=0;k<8;k++)oval(x+Math.cos(k*.785)*5,y+Math.sin(k*.785)*5,3,3,k%2?'ffad21':'ffda46',70);
   oval(x,y,4,4,'904423',76);oval(x-1,y-1,2,2,'b36729',79)
  }break}
 case 32:{
  const o=(x,y,r,h,c)=>oval(OX+x,OY+y,r,h,c);
  for(const s of [-1,1]){o(s*10,-33,5,5,ink);o(s*10,-33,4,4,oak);o(s*10,-33,2,2,'f8bc8e')}
  o(0,-13,12,13,ink);o(0,-13,11,12,oak);o(0,-11,7,9,cream);
  for(const s of [-1,1]){o(s*9,-3,6,6,ink);o(s*9,-3,5,5,oak);o(s*9,-2,3,3,light)}
  o(0,-26,14,11,ink);o(0,-26,13,10,'e6a66c');
  if(R===0||R===3){
   const d=R===0?-3:3;
   for(let s of [-1,1])o(d+s*6,-27,1,2,'502f31');
   o(d,-23,6,5,cream);o(d,-25,2,1,ink);o(d,-22,1,1,ink)
  }else o(0,-10,4,4,light);
  o(-3,-15,4,3,rose);o(3,-15,4,3,rose);o(0,-15,2,2,sun);break}
 case 33:
  for(let k=0;k<17;k++)oval(OX,OY-k,19,9,k===0||k===16?ink:k===14?cream:'8aa8c3');
  oval(OX,OY-16,18,8,'c6e3ef');oval(OX-3,OY-16,7,3,cream);oval(OX,OY-18,4,3,cream);break;
 case 34:
  flat(-31,-15,0,62,30,'b55456',ink);
  for(let x=-28;x<28;x+=7)for(let y=-12;y<12;y+=6)flat(x,y,1,7,6,((x/7+y/6)%2)?cream:'fa9585');
  break;
 case 35:
  box(-14,-12,0,28,24,43,'78b298');box(-15,-13,43,30,26,3,'a2cca3');
  for(let z of [4,23]){
   box(-12,12,z,24,1,16,ink);
   for(let j=0;j<5;j++)box(-12+5*j,13,z+1,4,2,11+(j%3)*2,bookcol[j]);
   box(-14,12,z-1,28,4,2,light)
  }
  plant(3,1,46,.55);break
 }
}
// Share the seasonal palette and vegetation between town and indoor views.
const outdoors=require('./town.cjs')
outdoors({start,png,dot,shade},true);
if(process.argv.includes('--street')) process.exit(0);
outdoors({start,png,dot,shade});
if(process.argv.includes('--town')) process.exit(0);
detail=2;
start(192*8,192*18,0,0);
for(let i=0;i<36;i++)for(R=0;R<4;R++){
 OX=(i*4+R)%8*192+96;OY=Math.floor(i/2)*192+134;furniture(i)
}
// Weave, timber pores and a highlight on upper-facing edges.
for(let y=1;y<H-1;y++)for(let x=1;x<W-1;x++){
 const i=(y*W+x)*4;if(!pix[i+3])continue;
 const [red,green,blue]=pix.subarray(i,i+3);
 const above=i-4*W;
 const edge=pix[above+3]&&pix[above]<red-42;
 const weave=(x+3*y)%7===0;
 let offset=red>green+22&&green>blue+16?Math.round(Math.sin(y*.61+x*.306)*4)+(weave?-4:0):weave?5:0;
 if(edge)offset+=12;
 for(let j=0;j<3;j++)pix[i+j]=Math.min(255,Math.max(0,pix[i+j]+offset))
}
png('furniture');
// Foreground seat parts overlap the seated figure, even when rotated away.
start(192*4,192*4,0,0);
for(let i=0;i<4;i++)for(R=0;R<4;R++){
 OX=R*192+96;OY=i*192+134;
 if(i===3){
  if(R===1||R===2){
   for(let x of [-12,9])box(x,-12,18,3,4,22,oak);
   box(-12,-13,32,24,5,9,light)
  }
 }else{
  const w=i===0?30:15,c=['e68763','96b68b','ff9da7'][i];
  if(R===1||R===2)box(-w,-14,12,w*2,6,24,shade(c,8));
  box(R<2?w-5:-w,-10,11,5,25,14,shade(c,4))
 }
}
png('seat_front');
// A sleeper under the quilt. The pillow and headboard turn with the bed.
start(192*4,192*2,0,0);
for(let f=0;f<2;f++)for(R=0;R<4;R++){
 OX=R*192+96;OY=f*192+134;
 furniture(1);
 const [x,y]=p(0,-24,32+f);
 const e=(u,v,w,h,c)=>oval(x+u,y+v,w,h,c,155);
 box(-13,-23,25,26,35,10+f,'a4d4bf','689986');
 box(-14,-22,33,28,5,4+f,'f5f3cc','60907e');
 for(let s of [-1,1]){
   const [ax,ay]=p(s*11,-19,38+f);
   oval(ax,ay,4,3,'a96142',145);oval(ax,ay-1,3,2,'ffcf94',148)
 }
 e(0,0,19,14,'55353a');e(0,-1,17,13,'944736');e(-4,-8,8,3,'b45b38');
 e(0,2,13,9,'ffc595');e(0,3,12,7,'ffdfab');
 for(let i=-1;i<=1;i++)e(i*7,-5,5,4,'86412e');
 for(let j of [-1,1]){e(j*6,2,3,1,ink);e(j*9,5,2,1,'f08a68')}
 e(0,6,1,1,'bf5648');
 box(-17,-11,28,34,40,5+f,'a4d4bf','689986');
 box(-19,-15,31,38,6,4+f,'daecc9','60907e');
 for(let t=0;t<28;t+=9)flat(-16,t,33+f,32,2,'bce0b7')
}
png('sleep');
start(192*4,192*12,0,0);
for(let f=0;f<12;f++)for(R=0;R<4;R++){
 OX=R*192+96;OY=f*192+134;
 furniture(5);
 if(R===0||R===3){
  for(let z=29;z<=49;z++)seg([-20,4,z],[20,4,z],shade('3080a9',(z-29)*3));
  for(let x=-18;x<19;x+=6)seg([x,5,29],[x+1,5,32+Math.cos(x+f)],'78e2ac');
  for(let i of [0,1]){
   const x=((f*3+i*19)%34)-17, z=37+6*i+Math.cos(f*1.04);
   for(let j=-2;j<=2;j++)seg([x-3+Math.abs(j),6,z+j],[x+3-Math.abs(j),6,z+j],i?cream:'ff9f34');
   seg([x-4,6,z-2],[x-4,6,z+2],sun);seg([x+1,7,z+1],[x+1,7,z+1],ink)
  }
 }else box(12,-3,27,3,1,2,'8efec1','69d8be')
}
png('aquarium');
detail=1;R=0;start(96,96,48,65);
box(-17,-16,0,34,32,33,'ffe9b9');box(-5,16,0,10,2,20,oak);
box(17,-9,12,2,14,13,'88d4df');box(20,-3,12,1,2,13,cream);
for(let j=0;j<=19;j++)box(-20+j,-19,30+j,40-j*2,38,2,'e0734d','a55238');
plant(17,14,0,.52);png('icon');
require('./character.cjs')({start,dot,png});

require('./architecture.cjs')({start,png,dot,shade});
