// One quadrant per season. All ground edges use the room's 2:1 projection.
// The street renderer places these pieces around the bounds of each floor.
module.exports = function({px,line,rect,oval,poly,shade,rand,season,snow,grass,flower,bush,tree}){
  const ink='563e39',cream='fff1cf',wood='a26143',gold='efb555'
  const leaf=season('78ad50','5c9b55','cc873e','89aa9e')
  const bloom=season('ff99a0','ffe980','ff9566','d05647')
  const stone=season('e8d3ae','e7cfaa','ebcea0','dbe2de')
  // Seamless slabs and lawn. The joints wrap at exactly 128 by 64.
  for(let y=0;y<64;y++)for(let x=0;x<128;x++){
    const a=(x+2*y)%32,b=(x-2*y+128)%32
    const block=(Math.floor((x+2*y)/32)+3*Math.floor((x-2*y)/32)+32)%4
    let v=[-2,0,3,1][block]+(rand(19)===0?rand(12)-6:0)
    if(!a||!b)v=-16
    else if(a===1||b===31)v=12
    px(x,y,shade(stone,v))
  }
  // Rhombus of grass framed by a low stone lip, anchored at (64,96).
  for(let y=-30;y<=30;y++)for(let x=-60;x<=60;x++){
    let d=Math.abs(x)+2*Math.abs(y)
    if(d>60)continue
    let c=d>57?'947b5c':d>51?'f8dbac':shade(grass,rand(9)-4)
    px(64+x,96+y,c)
  }
  for(let i=0;i<34;i++){
    let x=rand(80)-40,y=rand(30)-15
    if(Math.abs(x)+Math.abs(y)*2<43)flower(64+x,96+y,[bloom,cream,'ffde76'][i%3])
  }
  // Grey-blue lane, drain, granite kerbs and painted pedestrian crossing.
  for(let t=0;t<2;t++)for(let x=0;x<128;x++)for(let v=0;v<120;v++){
    let y=64-(x>>1)+v, u=x-(v-60)
    let c=shade(snow?'91a3ae':'849196',rand(22)===0?rand(14)-7:rand(3)-1)
    let k=Math.min(v,119-v)
    if(k<10)c=['b8ac97','fff3ce','e6d9b8','e6d9b8','e6d9b8','a59c8c','aca392','807d74','647071','68767c'][k]
    if(k>=1&&k<=5&&(x-v+128)%24<1)c='aba48f'
    if(k===13||k===14)c='fff1c6'
    if(k>14&&t&&Math.abs(u-64)<22&&v%10<6)c='fff5d9'
    if(v>=59&&v<=61&&!t&&x%64<30)c='ffe5a7'
    if(snow&&k<4+rand(4))c=k===0?'b7c9ce':'f4faff'
    px(128+t*128+x,y,c)
  }
  // Shopfronts include a narrow side wall so the shop still has depth at the corner.
  function shop(id){
    const x=384+320*id+118,y=193
    const aw=id?'398178':'d76149',paint=id?'ebcb9e':'f4dab3',post=id?'365d53':'904f37'
    const p=(u,z,b=0)=>[x+u+b,y+u/2-z-b/2]
    const face=(a,b,z,h,c,edge)=>poly([p(a,z),p(b,z),p(b,h),p(a,h)],c,edge)
    const side=(b,t,z,h,c)=>poly([p(92,z,b),p(92,z,t),p(92,h,t),p(92,h,b)],c,ink)
    poly([p(-96,-3),p(88,-6),p(96,-5,80),p(-96,-3,80)],'563c393a')
    face(-92,92,0,140,paint,ink)
    side(0,80,0,140,shade(paint,-26))
    for(let i=0;i<115;i++){
      let u=rand(172)-87,v=rand(128)+4
      face(u,u+7,v,v+3,shade(paint,i%2?-12:9))
    }
    for(let [z,h,c] of [[0,6,'936249'],[7,11,'c18d62'],[92,96,wood],[96,99,cream],[134,139,wood]]){
      face(-92,92,z,h,c);side(0,80,z,h,shade(c,-22))
    }
    for(let i of [11,48]){
      side(i,i+22,20,65,post);side(i+3,i+19,24,62,'90c3bd')
      side(i+10,i+12,24,62,cream);side(i+3,i+19,45,47,cream)
    }
    for(let i of [-91,-22,17,86]){
      face(i,i+5,4,96,post,ink);face(i,i+2,5,94,shade(post,33))
    }
    for(let a of [-79,27]){
      face(a-3,a+55,13,66,wood,ink)
      for(let j=0;j<3;j++){
        const u=a+j*18
        face(u,u+16,16,62,'466771',ink)
        for(let k=0;k<44;k++)face(u+1,u+15,k+17,k+18,shade('578488',24-Math.floor(k*.85)))
        for(let h of [22,34]){
          face(u,u+16,h,h+2,wood)
          for(let b=1;b<14;b+=5)face(u+b,u+b+3,h+2,h+5+rand(6),['d3a25e','ad6055','fbe4aa','7da180'][rand(4)])
        }
        line(p(u+1,39),p(u+13,55),'9fd6ca');line(p(u+1,42),p(u+11,56),'9fd6ca')
        face(u-1,u,16,63,cream);face(u,u+16,49,50,cream)
      }
      face(a-4,a+56,12,15,cream,ink)
    }
    face(-16,15,2,67,post,ink);face(-13,12,18,61,'79aaa3',ink)
    face(-12,11,46,48,cream);face(-1,1,18,60,cream)
    face(-12,10,4,15,shade(post,16),ink);face(9,11,23,28,gold)
    for(let k=2;k>=0;k--)poly([p(-19,k*2),p(18,k*2),p(18,k*2,-10+k*3),p(-19,k*2,-10+k*3)],k===2?cream:'b09076',ink)
    for(let u of [-74,-18,38]){
      face(u-3,u+37,102,132,post,ink);face(u,u+34,103,131,'8cc6c0')
      face(u+16,u+18,103,131,cream);face(u,u+33,119,121,cream)
      face(u-5,u+39,100,105,wood,ink)
      for(let i=0;i<10;i++){
        let [a,b]=p(u+i*4,106)
        oval(a,b,4,3,'5d8542');flower(a,b,i%2?bloom:cream)
      }
    }
    const tile=id?'548883':'b5654b'
    poly([p(-96,141,-3),p(-96,141,81),p(96,141,81),p(96,141,-3)],snow?'f6f6ec':tile,ink)
    for(let b=0;b<80;b+=8){
      for(let u=-96;u<96;u+=12){
        const c=shade(snow?'eef4f2':tile,rand(12)-5)
        poly([p(u,141,b),p(u+12,141,b),p(u+12,141,b+8),p(u,141,b+8)],c,shade(c,-14))
        line(p(u,141,b+1),p(u+11,141,b+1),shade(c,9))
      }
    }
    for(let i=0;i<4;i++){
      face(-94,94,135+i*2,137+i*2,snow?cream:shade(tile,i*9))
      line(p(-94,135+i*2),p(94,135+i*2),shade(tile,-30))
    }
    // Stripe awning with a valance and scalloped trim.
    face(-89,89,56,76,'734739')
    for(let i=0;i<18;i++){
      const a=-90+i*10,b=a+10,c=i%2?cream:aw
      poly([p(a,80),p(b,80),p(b,66,-19),p(a,66,-19)],snow?shade(c,22):c,shade(c,-14))
      line(p(a,78),p(b,78),snow?'fffefa':shade(c,18))
      poly([p(a,66,-19),p(b,66,-19),p(b,60,-19),p(b-2,57,-19),p(a+2,57,-19),p(a,60,-19)],shade(c,-19),shade(c,-34))
    }
    // A round hanging sign with a loaf or a cup.
    const [a,b]=p(68,86,-21)
    rect(a-2,b-27,5,22,ink);rect(a-3,b-28,22,3,ink)
    oval(a,b,17,17,ink);oval(a,b,15,15,gold);oval(a,b,13,13,post)
    if(id){
      oval(a+6,b,5,4,cream);oval(a+6,b,3,2,post);rect(a-7,b-3,13,7,cream)
      oval(a,b+3,6,3,cream);rect(a-8,b+7,17,1,gold)
      for(let j of [-3,2]){rect(a+j,b-8,1,3,cream);rect(a+j+1,b-6,1,2,cream)}
    }else{
      oval(a,b,10,6,'b77740');oval(a,b-1,10,5,gold)
      for(let d of [-6,-1,4])line([a+d,b-4],[a+d+2,b-1],cream)
    }
  }
  shop(0);shop(1)
  // Trees have the same silhouettes as those used on the town map.
  for(let i=0;i<4;i++)tree(64+128*i,398,[39,40,35,31][i],[1,0,2,1][i])
  // Brass and cast iron lamp, lit by the same time of day as the house.
  const metal='39494b'
  oval(576,410,12,5,'50362d4a')
  for(let [w,h,y,c] of [[8,6,403,metal],[5,14,390,metal],[3,70,324,metal],[1,66,325,'708272'],[6,3,382,gold],[6,3,326,gold]]){
    rect(576-w,y,w*2+1,h,c)
  }
  poly([[562,298],[590,298],[584,324],[568,324]],'ffd471',metal)
  rect(572,300,8,21,'fff1af')
  for(let d of [-1,1])for(let j of [0,1,9])line([576+d*(14-j),298],[576+d*(8-j*.55),324],metal)
  rect(560,297,33,4,metal);rect(567,323,19,4,metal)
  poly([[560,297],[576,282],[592,297]],metal,ink)
  poly([[564,295],[576,284],[573,295]],'638179')
  oval(576,282,3,4,gold)
  if(snow)rect(560,296,33,2,'f6ffff')
  // Outdoor table and parasol.
  oval(704,404,48,12,'634a3938')
  for(let d of [-1,1]){
    for(let x of [-6,6])rect(704+30*d+x,389,3,17,ink)
    oval(704+30*d,389,13,6,ink);oval(704+30*d,387,13,6,'cb8144')
  }
  rect(701,380,6,30,wood);oval(704,380,25,11,ink);oval(704,377,25,11,cream)
  rect(702,315,4,63,wood);rect(703,333,1,44,cream)
  for(let i=0;i<12;i++){
    const rim=k=>[704+Math.cos(k*Math.PI/6)*54,329+Math.sin(k*Math.PI/6)*20]
    let a=rim(i),b=rim(i+1),c=i%2?'e4614d':cream
    poly([[704,297],a,b],shade(c,12-i*2),shade(c,-23))
    if(i<6)poly([a,b,[b[0],b[1]+7],[a[0],a[1]+7]],shade(c,-24),shade(c,-43))
  }
  oval(704,296,4,3,'c44935')
  // Park bench and post box.
  for(let x of [798,857])for(let d of [0,15])rect(x+d,381-(x-798)*.5+d*.5,4,18,ink)
  const board=(x,y,w,h,col)=>poly([[x,y],[x+w,y-w/2],[x+w,y-w/2+h],[x,y+h]],col,ink)
  for(let j=0;j<3;j++)board(790,356+j*9,80,8,'d58542')
  for(let j=0;j<4;j++)board(790+5*j,383+j*2.5,80,4,'f2b362')
  oval(960,408,18,6,'58392945')
  rect(955,370,10,39,ink);rect(956,373,5,33,wood)
  oval(960,356,17,13,ink);oval(960,356,15,11,'e95845')
  rect(943,354,35,29,ink);rect(945,354,31,26,'c74032')
  rect(946,355,29,3,'fa8557');rect(949,360,23,5,ink);rect(949,360,23,1,cream)
  rect(952,369,16,9,cream);line([952,369],[960,374],wood);line([960,374],[968,369],wood)
  if(snow)oval(959,345,14,4,'faffff')
  // Low flower borders sit below the cutaway. Each can be mirrored.
  for(let i=0;i<4;i++){
    let start=i*128+17
    if(i===1){
      for(let d of [14,24])for(let k=0;k<5;k++)line([start,499-d-k],[start+94,452-d-k],k===4?cream:wood)
      for(let u=0;u<=90;u+=18){
        let x=start+u,y=500-u*.5
        rect(x-4,y-33,9,34,wood);rect(x-3,y-32,6,32,'ffdfaa');rect(x-4,y-35,9,4,cream)
      }
      continue
    }
    for(let j=9;j>=0;j--){
      let x=start+j*10,y=496-j*5
      bush(x,y,11,shade(leaf,rand(18)-9))
      if(i!==2)for(let k=0;k<4;k++)flower(x+rand(16)-8,y-rand(9),[bloom,'ffe17b',cream,'ff8464'][k])
    }
  }
  // A continuous elevation for adjacent panes, with matching lit windows at night.
  for(let dark=0;dark<2;dark++){
    const x=640+192*dark,y=430
    let trim=dark?'4c4963':'a96951',wall=dark?'78758a':'ffe3ac'
    for(let j=0;j<3;j++){
      const u=x+j*64+2,roof=dark?'48496a':['c36d51','568e92','d49a5c'][j]
      let h=[22,12,17][j]
      rect(u+5,y+h-10,6,12,trim)
      rect(u,y+h,60,79-h,wall)
      for(let k=0;k<13;k++)rect(u,y+h+k,60,1,shade(roof,(k%4)*5))
      rect(u,y+h+13,60,3,trim)
      for(let k=0;k<3;k++){
        let a=u+6+k*17
        rect(a,y+h+18,13,13,trim)
        rect(a+1,y+h+19,11,10,dark?'ffce74':'a1d9d8')
        rect(a+6,y+h+19,1,10,wall)
        rect(a,y+56,13,20,trim)
        rect(a+2,y+58,9,16,dark?'ffb657':'659399')
      }
      for(let k=0;k<10;k++)rect(u+k*6,y+47,6,10,k%2?(dark?'d2aec0':cream):roof)
      for(let k=0;k<20;k++){
        let a=u+rand(59)
        oval(a,y+76,3,rand(5)+2,dark?'384866':leaf)
      }
    }
    for(let a of [35,123,170]){
      let c=dark?'464864':season('efabb3','83ad59','df8846','eef9ff')
      rect(x+a,y+43,3,35,trim)
      for(let [dx,dy] of [[-5,51],[6,48],[0,37]]){
        oval(x+a+dx,y+dy,10,11,shade(c,-22))
        oval(x+a+dx-1,y+dy-2,9,9,c)
      }
    }
    for(let a=0;a<192;a+=48)for(let k=0;k<24;k++){
      rect(x+a+3+k,y+52-k,3,5,dark?'9ca5ca':'d4f7ef')
    }
  }
  // Small neighbours in walking poses, facing along the diagonal pavement.
  for(let j=0;j<3;j++)for(let i=0;i<4;i++){
    let x=16+i*32+(j===2?512:0),y=j===2?507:187+j*64,coat=['bc573c','427e87','855985'][j]
    let step=[0,4,0,-4][i],bob=i%2
    oval(x,y,10,3,'56342948')
    for(let d of [-1,1]){
      let foot=x+d*(2+step)
      for(let k=-2;k<=2;k++)line([x+k+d*2,y-13],[foot+k,y-bob-2],'464353')
      rect(foot-2,y-3-bob,7,3,ink)
    }
    y-=bob
    rect(x-6,y-25,13,15,ink);rect(x-5,y-24,11,13,coat)
    rect(x-5,y-24,5,13,shade(coat,-15));rect(x-6,y-24,13,3,gold)
    line([x,y-20],[x-step,y-13],ink);oval(x-step,y-14,2,2,'ffc08d')
    oval(x,y-32,10,10,ink);oval(x+3,y-30,7,6,'ffd39b')
    rect(x+6,y-32,2,3,ink);rect(x+3,y-28,3,1,'ef9571')
    oval(x-3,y-36,7,6,['754131','613f39','946039'][j]);rect(x-8,y-32,6,8,ink)
    if(j!==2){
      oval(x,y-40,10,6,coat);rect(x-10,y-39,24,4,shade(coat,32))
      oval(x-2,y-46,3,2,cream)
    }else oval(x-9,y-37,5,6,ink)
  }
}
