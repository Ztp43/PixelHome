// Original town atlas. Town rendering and outdoor navigation share one street plan.
module.exports=function({start,png,dot,shade},street=false){
const map=require('../art/town.json'),W=street?1024:720,H=street?560:450,unit=map.unit
start(W*2,H*2,0,0)
for(let s=0;s<4;s++){
  let seed=947
  const rand=n=>((seed=(1664525*seed+1013904223)>>>0)>>>8)%n
  const season=(...cs)=>cs[s], snow=s===3,clay='915138',ink='5f433a',red='cf5840',wood='a16543',white='fff2ce'
  const grass=season('a9cf79','8ac573','d8bf6f','dae6e2'),edge=season('62965a','508e58','ac804d','869fba')
  const X=s%2*W,Y=(s>>1)*H
  const px=(x,y,c)=>{x=Math.round(x);y=Math.round(y)+(street?48:0);if(x>=0&&x<W&&y>=0&&y<H)dot(X+x,Y+y,c)}
  function line([x,y],[u,v],c){
    let n=Math.max(1,Math.ceil(Math.max(Math.abs(x-u),Math.abs(y-v))))
    for(let i=0;i<=n;i++)px(x+(u-x)*i/n,y+(v-y)*i/n,c)
  }
  function rect(x,y,w,h,c){for(let j=0;j<h;j++)line([x,y+j],[x+w-1,y+j],c)}
  function oval(x,y,w,h,c){
    for(let j=-h;j<=h;j++){let u=Math.round(w*Math.sqrt(1-(j/h)**2));line([x-u,y+j],[x+u,y+j],c)}
  }
  function poly(points,c,b){
    const ys=points.map(p=>p[1])
    for(let y=Math.ceil(Math.min(...ys));y<Math.max(...ys);y++){
      let xs=[]
      for(let i=0;i<points.length;i++){
        let [x1,y1]=points[i],[x2,y2]=points[(i+1)%points.length]
        if((y1<=y&&y2>y)||(y1>y&&y2<=y))xs.push(x1+(y-y1)*(x2-x1)/(y2-y1))
      }
      xs.sort((a,b)=>a-b)
      for(let k=0;k+1<xs.length;k+=2)line([xs[k],y],[xs[k+1],y],c)
    }
    if(b)points.forEach((p,i)=>line(p,points[(i+1)%points.length],b))
  }
  const screen=(a,b,z=0)=>[map.origin[0]+unit*(a-b),map.origin[1]+unit*(a+b)/2-z]
  const tile=(a,b,w,h,c,border)=>poly([screen(a,b),screen(a+w,b),screen(a+w,b+h),screen(a,b+h)],c,border)
  const inside=(a,b,[x,y,u,v])=>a>=x&&a<=u&&b>=y&&b<=v
  const road=(a,b)=>map.roads.some(r=>inside(a,b,r))
  const [left,right]=map.river
  const ground=(x,y)=>[(y-map.origin[1]+(x-map.origin[0])/2)/unit,(y-map.origin[1]-(x-map.origin[0])/2)/unit]
  function tuft(x,y,c){
    rect(x,y,3,1,c);px(x-1,y-1,c);px(x+1,y-2,c);px(x+3,y-1,c)
  }
  function flower(x,y,c){
    rect(x,y-2,1,3,'658747');px(x+1,y-1,'769644')
    rect(x-1,y-4,3,3,c);rect(x-2,y-3,5,1,c);px(x,y-3,'ffe69b')
  }
  function bush(x,y,r=10,colour=season('76aa54','599b56','c99840','89a99d')){
    const h=Math.ceil(r*.75)
    oval(x,y,r+1,h+1,shade(colour,-44))
    oval(x,y-1,r,h,shade(colour,-16))
    oval(x-1,y-3,r-1,h-1,snow?'edf4ef':colour)
    for(let j=0;j<r;j++){
      let a=rand(r*2-3)-r+2,b=rand(h)-h
      if(a*a+b*b<r*r)rect(x+a,y+b-2,rand(3)+1,1,snow?'ffffff':shade(colour,j%2?-9:32))
    }
  }
  function tree(x,y,r=16,kind=0){
    const bark='835438',h=Math.round(r*2.35)
    oval(x+4,y+1,r+4,Math.round(r*.42),street?'38442048':shade(grass,-31))
    rect(x-3,y-h,7,h,ink);rect(x-2,y-h,4,h,bark);rect(x-2,y-10,2,8,'b27c4a')
    line([x-2,y-4],[x-5,y],bark)
    if(kind===2){
      for(let k=0;k<3;k++){
        let w=r-k*3,cy=y-8-k*Math.round(r*.7)
        poly([[x-w,cy],[x,cy-w*2],[x+w,cy],[x,cy+5]],['396b58','437e5b','509365'][k],'365f4c')
        poly([[x-w+1,cy-2],[x,cy-w*2+2],[x+2,cy+1]],snow?'eff6eb':'76ac61')
        for(let i=-w+2;i<w;i+=4)rect(x+i,cy-rand(4),3,2,snow?'dae9ec':'82ae61')
      }
      return
    }
    let leaf=kind===1?season('eea7b4','98bd55','df7740','b2c9c6'):season('8fbc52','62a758','dca041','829f9e')
    for(const [a,b,z] of [[-.56,.44,.67],[.5,.44,.74],[-.12,.65,.71],[.54,-.1,.65],[-.51,-.09,.76],[0,-.5,.76]]){
      bush(x+Math.round(a*r),y-h+Math.round(b*r),Math.round(z*r),shade(leaf,Math.round(-b*21-a*8)))
    }
    if(kind===1&&!snow)for(let i=0;i<12;i++){
      let a=rand(2*r)-r,b=rand(2*r)-r
      if(a*a+b*b<r*r)rect(x+a,y-h+b,3,2,s===0?'ffebd6':s===2?'ffbe63':'e7eb7a')
    }
  }
  if(street){
    require('./street.cjs')({px,line,rect,oval,poly,shade,rand,season,snow,grass,flower,bush,tree})
    continue
  }
  // Hazy hill village behind the playable streets.
  rect(0,0,W,H,grass)
  for(let j=0;j<102;j++)rect(0,j,W,1,shade(season('96d6e6','7ecbdc','f8c599','a8c5df'),Math.floor(j/5)*3))
  for(let i=0;i<19;i++){
    let x=rand(W),y=rand(55)
    for(let n=0;n<3;n++)oval(x+10*n,y,10+rand(9),3+rand(5),'fff9e5')
  }
  for(let k=0;k<3;k++)for(let x=0;x<W;x+=2){
    let y=Math.round(40+13*k+8*Math.sin(x*.034+k*2)+7*Math.sin(x*.066+k)+3*Math.sin(x*.15))
    rect(x,y,2,98-y,[season('afd1c6','a0cabb','e3c398','cedde1'),season('8cbcaa','79b79b','cbad74','adc3d4'),season('76a68a','67a87f','bd935a','94acb7')][k])
  }
  for(let k=0;k<2;k++)for(let i=-3;i<43;i++){
    let x=19*i+rand(11), y=71+k*20+rand(9), h=8+rand(13)
    rect(x,y-h,18,h,k?'f5ddb1':'f2d7b3')
    poly([[x-2,y-h],[x+4,y-h-7],[x+14,y-h-7],[x+20,y-h]],snow?'f5f8ec':['cc8665','839489','d8996b','a97865'][rand(4)])
    rect(x+4,y-h+3,3,4,'926d59');rect(x+11,y-h+3,3,4,'a37d66')
  }
  for(let i=-2;i<62;i++)bush(i*13,98+rand(6),10+rand(8),season('85b475','65a16b','cf9b56','bfcfda'))
  for(let i=0;i<5100;i++){
    let x=rand(W),y=110+rand(342)
    rect(x,y,2+rand(5),1,shade(grass,rand(2)?9:-9));if(rand(13)===0)tuft(x,y,shade(grass,-19))
  }
  // Diagonal river, stone banks, reeds and trails of white foam.
  for(let x=0;x<W;x++){
    const y=Math.round(screen(left,0)[1]-(x-screen(left,0)[0])/2)
    for(let j=-3;j<53;j++){
      let c=shade('53bfc4',Math.round((j-10)/2)+rand(5))
      if(j<-1||j>49)c=edge
      else if(j===-1||j===49)c='fae0ab'
      else if(j<7)c=j===6?'547c7b':(x+j*2)%14<2?'8e8879':'aca793'
      else if(j<13)c=shade('438e9e',(j-7)*7)
      else if(j>45)c='95e1d0'
      px(x,y+j,c)
    }
  }
  for(let i=0;i<300;i++){
    let x=rand(W),y=Math.round(map.origin[1]+left*unit-(x-map.origin[0])/2+12+rand(34))
    rect(x,y,rand(8)+2,1,i%3?'98e5d9':'e1fff2')
    if(i%25===0){oval(x,y,6,2,'489782');oval(x,y-1,5,2,'8bc463');flower(x,y,'ffe4eb')}
  }
  // Paving and kerbs use exactly the walkable cells in the plan.
  for(let a=-21;a<=21;a++)for(let b=-21;b<=21;b++)if(road(a,b)&&!(a>=8&&a<=11)){
    let base=inside(a,b,[-3,-3,3,3])?'f0d6aa':'f2d198'
    tile(a-.5,b-.5,1,1,shade(base,rand(9)-4))
    for(let i=0;i<5;i++){
      const [x,y]=screen(a+(rand(9)-4)/10,b+(rand(9)-4)/10)
      rect(x,y,2+rand(3),1,shade(base,i%2?16:-15))
    }
    for(let [du,dv] of [[1,0],[0,1],[-1,0],[0,-1]])if(!road(a+du,b+dv)){
      let x=a+(du||-1)*.5,y=b+(dv||-1)*.5
      tile(x-.05*du,y-.05*dv,du?.1:1,dv?.1:1,'fff0c4','c9a170')
    }
  }
  function fence(a,b,u,v,rail='eed294',posts='9d613d'){
    let n=Math.ceil(Math.hypot(a-u,b-v)/1.3)
    for(let z of [3,7])for(let k=0;k<3;k++)line(screen(a,b,z+k),screen(u,v,z+k),k===2?rail:posts)
    for(let i=0;i<=n;i++){
      let [x,y]=screen(a+(u-a)*i/n,b+(v-b)*i/n)
      rect(x-2,y-11,5,12,posts);rect(x-1,y-10,2,11,rail);rect(x-2,y-11,5,2,white)
    }
  }
  for(let i=0;i<18;i++)tile(7.25+i*.25,-1.5,.25,3,i%2?'dca472':'edbc82','996444')
  fence(7.25,-1.55,11.75,-1.55);fence(7.25,1.55,11.75,1.55)
  fence(7,2.5,7,9.8);fence(7,-7.5,7,-2.5)
  // Park benches, flower beds and the central wellspring.
  function bed(a,b,n){
    tile(a,b,n,.76,'a66b45','714632')
    for(let i=0;i<n*4;i++){
      let [x,y]=screen(a+.25*i,b+.45,4)
      oval(x,y,5,3,'58874f');flower(x,y-1,['ffe78a','fff4cf','f97965'][rand(3)])
    }
  }
  function bench(a,b){
    for(let p of [0,1.6]){
      let [x,y]=screen(a+p,b)
      rect(x-1,y-9,3,10,ink);rect(x-6,y-3,3,7,ink)
    }
    for(let z of [4,8,11])for(let i=0;i<3;i++)line(screen(a-.2,b,z+i),screen(a+1.9,b,z+i),[ink,wood,'ecb974'][i])
    poly([screen(a-.2,b,4),screen(a+1.9,b,4),screen(a+1.9,b+.6,4),screen(a-.2,b+.6,4)],'da9454',ink)
  }
  bed(2,6.2,2.1);bench(2.2,5.6)
  bed(-9,2,4);bed(-7,13.5,3);bed(11.9,-2.6,2.2)
  function fountain(){
    let [x,y]=screen(0,0)
    for(let z=0;z<6;z++)oval(x,y-z,25,12,['826759','ad8260','e5b080','a9846c','eed1a3','ffefcb'][z])
    oval(x,y-6,20,9,'579b9c');oval(x,y-5,19,8,'7dd6ce')
    for(let i=0;i<12;i++)rect(x+rand(26)-13,y-rand(8),4,1,'def4db')
    rect(x-4,y-24,9,19,'98775f');rect(x-3,y-24,5,18,'f4d492')
    for(let z=0;z<6;z++)oval(x,y-14-z,6+z,3+Math.floor(z/2),z===5?'fff3cf':'d4a878')
    oval(x,y-19,8,3,'79d2cf');oval(x,y-23,4,4,'f8bf59');oval(x-1,y-24,2,2,'fff5b1')
  }
  fountain()
  // The same sloped wall coordinates carry windows, masonry and timber trim.
  function cottage(cx,cy,w,d,h,roof,kind,flip=false){
    const p=(a,b,z)=>[cx+(flip?-1:1)*(a-b),cy+(a+b)/2-z]
    let peak=Math.round(w*.85), tim=kind==='library'?'78483a':'975234'
    if(kind==='small')peak=Math.round(w*.64)
    let wall=kind==='clock'?'ead5ae':kind==='mill'?'eed3a2':'ffe9be'
    const base=[p(-w,-d,0),p(w,-d,0),p(w,d,0),p(-w,d,0)]
    poly(base.map(([x,y])=>[x+6,y+3]),shade(grass,-40))
    for(let side of [1,0]){
      const l=side?d:w, c=shade(wall,side?-26:-4)
      const q=(u,z)=>side?p(w,u,z):p(u,d,z)
      const strip=(a,z,b,t,col,border)=>poly([q(a,z),q(b,z),q(b,t),q(a,t)],col,border)
      strip(-l,0,l,h,c,ink)
      for(let i=0;i<l;i++){
        let u=rand(l*2-5)-l+1,z=rand(h-4)+1
        strip(u,z,u+3,z+1,shade(c,-15))
      }
      strip(-l,0,l,4,'cf9f72',ink);strip(-l,4,l,6,'f5ce94')
      strip(-l,h-5,l,h,shade(c,-23))
      for(let x of [-l,l-2]){
        strip(x,0,x+2,h,tim);line(q(x,1),q(x,h),ink)
      }
      function pane(x,z,a=5,hh=12){
        strip(x-a-2,z-2,x+a+2,z+hh+2,tim,ink)
        strip(x-a-1,z-1,x+a+1,z+hh+1,white)
        strip(x-a,z,x+a,z+hh,kind==='small'?'ffcd75':'539395',ink)
        strip(x-a+1,z+1,x+a-1,z+hh*.6,'93d4cd')
        line(q(x-a+1,z+hh-4),q(x-1,z+hh-1),'e0ffff')
        strip(x-1,z,x,z+hh,white)
        strip(x-a,z+hh*.56,x+a,z+hh*.56+1,white)
        strip(x-a-2,z-2,x+a+2,z,wood,ink)
        if(kind==='home'||kind==='library'){
          let [u,v]=q(x,z-2)
          for(let j=-a;j<=a;j+=3){
            oval(u+j,v+j*(side?-.5:.5)*(flip?-1:1),3,2,'618943')
            flower(u+j,v+j*(side?-.5:.5)*(flip?-1:1),j%2?'f68069':'fff5b4')
          }
        }
      }
      if(side){
        for(let i of (l>22?[-.6,0,.6]:[0]))pane(Math.round(i*l),9,l>22?5:4,l>22?14:8)
        if(h>42)for(let i of [-.55,.55])pane(Math.round(i*l),31,5,9)
      }else{
        let door=Math.min(23,h-3),dw=l>=24?7:4
        strip(-dw-2,0,dw+2,door+1,tim,ink)
        strip(-dw,0,dw,door,kind==='home'?'598573':'ad683d',ink)
        for(let j=-dw+2;j<dw;j+=3)line(q(j,2),q(j,door-1),kind==='home'?'487368':'885136')
        strip(-dw+2,door-9,dw-2,door-2,'f9d889',ink)
        strip(dw-3,8,dw-2,9,'ffe173')
        poly([q(-dw-2,2),q(dw+2,2),p(dw+2,d+4,1),p(-dw-2,d+4,1)],'e4c19b',ink)
        if(l>=24)for(let x of [-l+9,l-9])pane(x,10,5,12)
        if(kind==='market'||kind==='library'){
          let aw=kind==='market'?'d95341':'44857c'
          for(let i=-l+2,j=0;i<l-2;i+=6,j++){
            let hue=j%2?white:aw
            let b=Math.min(i+6,l-2)
            poly([q(i,31),q(b,31),p(b,d+10,25),p(i,d+10,25)],hue,shade(hue,-16))
            poly([p(i,d+10,25),p(b,d+10,25),p(b,d+10,21),p(i,d+10,21)],shade(hue,-20),shade(hue,-31))
          }
        }
      }
    }
    poly([p(-w,d,h),p(0,d,h+peak),p(w,d,h)],wall,ink)
    for(let k=-1;k<=1;k++){
      let x=k*w*.44
      line(p(x,d,h),p(x,d,h+peak*(1-Math.abs(x)/w)),wood)
    }
    for(let z=0;z<3;z++)line(p(-w,d,h-z),p(w,d,h-z),z===1?'bd7742':tim)
    if(w>21){
      let [x,y]=p(0,d,h+peak*.42)
      oval(x,y,6,6,ink);oval(x,y,5,5,'f8d593');oval(x,y,4,4,'508a92')
      rect(x-3,y,7,1,white);rect(x,y-3,1,7,white)
    }
    function roofPoint(i,b,j,sign){
      return p(sign*j*(w+4)/i,b,h+peak+3-j*(peak+4)/i)
    }
    let n=Math.round(w/4)
    for(let sign of [-1,1]){
      let col=shade(roof,sign<0?10:-16)
      for(let j=n-1;j>=0;j--){
        let left=-d-4
        for(let a=left;a<d+4;){
          let b=Math.min(d+4,a+(j%2&&a===left?3:7))
          const u=(k,r)=>roofPoint(n,r,k,sign)
          let sh=shade(col,rand(13)-6)
          if(snow&&j<n-1)sh=sign===1?'c9ddea':'eef3f3'
          poly([u(j,a),u(j,b),u(j+1,b),u(j+1,a)],sh,shade(sh,-13))
          line(u(j+1,a),u(j+1,b),shade(sh,-24))
          if(!snow)line(u(j,a),u(j,b),shade(col,15))
          a=b
        }
      }
      let a=p(0,d+4,h+peak+3),b=p(sign*(w+4),d+4,h-1)
      for(let j=4;j>=0;j--)line([a[0],a[1]+j],[b[0],b[1]+j],[ink,roof,white,'c88b5e',ink][j])
      for(let z=0;z<=3;z++)line(p(sign*(w+4),d+4,h-1-z),p(sign*(w+4),-d-4,h-1-z),[ink,roof,wood,ink][z])
    }
    for(let j=0;j<3;j++)line(p(0,-d-4,h+peak+3+j),p(0,d+4,h+peak+3+j),[ink,roof,snow?'ffffff':shade(roof,38)][j])
    if(kind==='home'||kind==='library'||kind==='small'){
      let [x,y]=p(7,-d*.6,h+peak-4)
      rect(x-4,y-15,10,19,ink);rect(x-3,y-13,8,16,'bb6b4e')
      for(let k=0;k<4;k++)rect(x-3+k%2*3,y-3*k,4,1,'e6966a')
      rect(x-5,y-16,12,4,ink);rect(x-4,y-15,10,2,snow?'ffffff':'e18a62')
    }
  }
  // Two flagstones, piers and their neighbours' gardens frame the playable map.
  for(let i=0;i<45;i++){
    let x=rand(W),y=120+rand(322)
    let [a,b]=ground(x,y)
    if(a>6.5&&a<12.5||road(Math.round(a),Math.round(b)))continue
    for(let j=0;j<6;j++)flower(x+rand(13),y+rand(5),['fffac6','f6a987','f6f1ec'][j%3])
  }
  for(let i=0;i<42;i++){
    let x=rand(W),y=116+rand(36)
    if(Math.abs(x-360)<68||Math.abs(x-144)<58||Math.abs(x-576)<60)continue
    tree(x,y,10+rand(8),rand(3))
  }
  for(const [x,y,r,k] of [[24,170,22,2],[54,159,20,1],[93,149,12,0],[243,171,17,1],[280,151,15,0],[428,151,18,1],[472,159,13,2],[657,157,21,0],[690,154,18,1],[13,244,19,0],[53,223,17,2],[83,226,14,1],[232,265,14,1],[481,264,14,0],[402,315,10,1],[77,279,17,0],[32,297,20,1],[305,336,14,2],[86,397,20,2],[32,388,22,0],[608,419,25,0],[552,403,20,1],[703,366,16,2],[672,391,20,0],[636,268,15,1],[692,248,17,0]])tree(x,y,r,k)
  for(let x=0;x<W;x+=22){
    let y=433+rand(33)
    if(x<185||x>284)tree(x,y,12+rand(14),rand(3))
  }
  for(let [x,y,w,col] of [[23,202,17,'729885'],[61,349,18,'d6864e'],[697,302,18,'6a879b'],[345,411,19,'cc7754'],[476,383,18,'718fa4'],[676,156,14,'bd7851']])cottage(x,y,w,w-2,23,col,'small')
  for(let [x,y] of [[54,252],[115,235],[239,316],[262,188],[408,186],[375,199],[493,191],[656,334],[126,365],[604,364],[639,373],[254,390],[391,412],[8,327]]){
    for(let i=0;i<4;i++)bush(x+9*i,y+3*Math.abs(i-2),7)
  }
  fence(-10,-9,-10,-2.6);fence(-10,-10,-2.7,-10)
  fence(-9.7,-2.5,-7.6,-2.5);fence(-4.6,-2.5,-2.5,-2.5);fence(-2.5,-2.5,-2.5,-9)
  for(const place of map.places){
    const [x,y]=screen(...place.center)
    switch(place.id){
      case 'home':
        cottage(x,y,32,32,43,'de6441','home')
        bed(-4.6,-2.7,1.8)
        // A scarlet letterbox by the front step.
        rect(x-31,y+18,4,15,ink);rect(x-35,y+14,11,8,ink);rect(x-34,y+15,9,6,'da5038')
        rect(x-33,y+16,7,2,white)
        break
      case 'market':
        cottage(x,y,34,27,33,'598e7f','market',true)
        for(let j=0;j<3;j++){
          let u=x+43+j*7,v=y+17-j*4
          rect(u,v,8,8,ink);rect(u+1,v+1,6,6,'d18d4d');rect(u+2,v+2,4,1,white)
          oval(u+4,v-1,3,3,j?'df6650':'f5cc56')
        }
        break
      case 'clock':
        cottage(x,y,37,26,35,'538aa0','clock')
        rect(x-15,y-82,31,49,ink);rect(x-14,y-80,29,46,'efca8d');rect(x-13,y-80,8,46,'b47b54')
        for(let j=-1;j<=1;j++)rect(x+5+j*6,y-52,3,12,'825e44')
        for(let j=0;j<3;j++)rect(x-17,y-81+j*11,35,3,wood)
        oval(x+3,y-68,13,13,ink);oval(x+3,y-68,12,12,'ffc560');oval(x+3,y-68,10,10,white)
        for(let i=0;i<12;i++)px(x+3+Math.sin(i*Math.PI/6)*9,y-68+Math.cos(i*Math.PI/6)*9,ink)
        poly([[x-22,y-81],[x,y-107],[x+21,y-81]],'45758a',ink)
        poly([[x-22,y-81],[x,y-107],[x-5,y-81]],snow?'ffffff':'82b3b2',ink)
        rect(x-21,y-82,43,2,'f1ac4f');oval(x,y-106,3,3,'ffce52')
        break
      case 'mill':
        cottage(x,y,30,26,38,'c77948','mill',true)
        rect(x-15,y-54,11,26,ink);rect(x-14,y-53,9,24,'a45d37')
        break
      case 'library':
        cottage(x,y,32,27,40,'697da3','library')
        break
    }
  }
  lampPosts()
  function lampPosts(){
    // Lamps light up in the runtime pass during twilight.
    for(let [a,b] of map.lamps){
      let [x,y]=screen(a,b)
      oval(x,y,4,2,shade(grass,-42));rect(x-1,y-20,3,21,'58463c')
      rect(x-3,y-26,7,9,ink);rect(x-2,y-25,5,6,'f4b749');rect(x-1,y-25,3,5,'ffefaf')
      rect(x-4,y-27,9,2,ink);rect(x-2,y-29,5,2,'61685b')
    }
  }
}
png(street?'street':'town')
}
