// Render the developer overview exported by night_atlas.gd. No dependencies.
import {readFileSync, writeFileSync} from 'node:fs'
import {join} from 'node:path'
const folder=process.argv[2]
const a=JSON.parse(readFileSync(join(folder,'atlas.json'),'utf8'))
const {nodes,roads}=a, population=Object.entries(nodes)
const entries=population.filter(([,v])=>!v[10]), blocks=population.filter(([,v])=>v[10])
const edges=a.edges.filter(([u,v])=>!nodes[u][10]&&!nodes[v][10])
const side=entries.filter(([,v])=>v[7])
const shortcuts=edges.filter(e=>e[2]==='shortcut')
const degree=(links,sites=false)=>{
  const d=Object.fromEntries(population.map(([id])=>[id,0]))
  for (const [i,j] of links){d[i]++;d[j]++}
  if(sites) for(const [i] of side)d[i]++
  return d
}
const clean=degree(edges.filter(e=>e[2]!=='shortcut')), open=degree(edges),all=degree(edges,true)
const forks=d=>Object.values(d).filter(n=>n>=3).length
const nLoops=edges.length-entries.length+1
const flat=roads.flatMap(r=>r[3]), elevated=flat.flatMap(s=>s[1])
const stats={primary:forks(clean),unlatched:forks(open),all:forks(all),loops:nLoops,
  branches:entries.filter(([id])=>all[id]>=3).map(([id,n])=>[n[0],all[id]]),
  sites:side.map(([,v])=>v[7]),decks:elevated.length,transfers:elevated.length*2,stations:flat.length,
  drops:entries.filter(([,v])=>v[6]).length,boxes:flat.reduce((n,s)=>n+s[2].length,0)}
const openAll=degree(a.edges,true)
const wings=[...new Set(blocks.map(([,v])=>v[10]))].sort((a,b)=>nodes[a+'_entry'][1]-nodes[b+'_entry'][1])
const width=v=>v[15]-v[14]
for(const [id,v] of blocks){
  if(!Number.isInteger(v[12])||!(width(v)>0))throw Error('Missing floor or bounds for '+id)
}
stats.rooms=blocks.length
stats.mainWidth=a.mainWidth
stats.roomPaths=blocks.reduce((n,[,v])=>n+width(v),0)
stats.totalForks=forks(openAll)
stats.allLoops=a.edges.length-population.length+1
stats.fullForks=population.filter(([id])=>openAll[id]>=3).map(([id,n])=>[n[13],n[0],openAll[id]])
stats.initialForks=forks(degree(a.edges.filter(([u,v,type])=>type!=='shortcut'&&nodes[v][11]!=='secret'),true))
stats.direct=a.direct
stats.wings=wings
const fmt=n=>n.toLocaleString('en-US')
const W=2400,H=3430
const art=[]
const paper='#12232b',ink='#eee7d0',quiet='#a7bcc0',amber='#f2c073',teal='#75d3c5',line='#48626a',red='#f59370',ice='#98c3e4'
const escape=s=>String(s).replaceAll('&','&amp;').replaceAll('<','&lt;').replaceAll('>','&gt;')
function add(x){art.push(x)}
function label(x,y,s,size=19,color=ink,align='middle',weight=400,tracking=0){
  add('<text x="'+x+'" y="'+y+'" font-size="'+size+'" fill="'+color+'" text-anchor="'+align+'" font-weight="'+weight+'" letter-spacing="'+tracking+'">'+escape(s)+'</text>')
}
function rect(x,y,w,h,fill,r=0,stroke='none',sw=1){
  add('<rect x="'+x+'" y="'+y+'" width="'+w+'" height="'+h+'" rx="'+r+'" fill="'+fill+'" stroke="'+stroke+'" stroke-width="'+sw+'"/>')
}
function path(p,color,width=2,dash='',fill='none'){
  add('<path d="'+p+'" fill="'+fill+'" stroke="'+color+'" stroke-width="'+width+'" stroke-linecap="round" stroke-linejoin="round" stroke-dasharray="'+(dash||'none')+'"/>')
}
function dot(x,y,r,fill,stroke='none',sw=1){
  add('<circle cx="'+x+'" cy="'+y+'" r="'+r+'" fill="'+fill+'" stroke="'+stroke+'" stroke-width="'+sw+'"/>')
}
function diamond(x,y,r,col){path('M'+x+' '+(y-r)+'l'+r+' '+r+' -'+r+' '+r+' -'+r+' -'+r+'Z',col,1,'',col)}
add('<svg xmlns="http://www.w3.org/2000/svg" width="'+W+'" height="'+H+'" viewBox="0 0 '+W+' '+H+'" font-family="Microsoft YaHei, Noto Sans CJK SC, sans-serif"><title>雾港杂货铺 · 夜探总平面与六区室内剖面</title>')
rect(0,0,W,H,paper)
for(let x=40;x<W;x+=40)path('M'+x+' 160V770','#1a3039',1)
for(let y=160;y<=770;y+=40)path('M40 '+y+'H2360','#1a3039',1)
label(64,54,'雾港杂货铺    /    开发用图    01',18,amber,'start',600,3)
label(62,118,'夜探总平面',49,ink,'start',700,4)
label(417,113,'街面与室内分别绘制    ·    开闩后双向通行',22,quiet,'start')
const nums=[[entries.length+' / '+stats.rooms,'街区地段 / 楼内房间'],[stats.initialForks+' → '+stats.totalForks,'含室内岔口   初始至全开'],[stats.allLoops+' 环','全开独立回路'],[fmt(a.mainWidth),'主路展开宽度   px']]
nums.forEach(([num,name],i)=>{const x=1265+282*i;path('M'+(x-32)+' 47v69',line,1);label(x,79,num,35,i==1?teal:ink,'start',600);label(x,114,name,18,quiet,'start')})
path('M60 148H2340',line,2)
const col=[amber,teal,'#ee946f','#c5d897','#d4acd6',ice]
const xx=i=>98+Math.floor(i/3)*398+(i%3)*106
const pos=id=>[xx(nodes[id][1]),[289,475,664][nodes[id][2]]]
const fl=['B1','1F','2F','3F']
for(let i=0;i<6;i++){
 const x=xx(3*i+1), y=i%2?274:653
 label(x,y,'0'+(i+1)+'   '+a.zones[nodes[entries.find(([,v])=>v[1]===i*3&&v[2]===1)[0]][9]].name,26,col[i],'middle',600,2)
 label(x,y+34,'↳  '+nodes[wings[i]+'_entry'][13],19,ink)
}
for (const [s,t,type] of edges) {
 if(type==='shortcut')continue
 const [x,y]=pos(s),[u,v]=pos(t)
 const r=roads.findIndex(road=>road[1][0]===s&&road[1][1]===t)
 if(r!==-1){
   path('M'+x+' '+(y-4)+'H'+u+'M'+x+' '+(y+4)+'H'+u,amber,3)
   label((x+u)/2,y-28,roads[r][0],20,amber,'middle',600)
   label((x+u)/2,y+38,'12.6 s',16,amber)
 }else if(type==='stair'){
   const sy=y+(v-y)*.52
   path('M'+x+' '+y+'V'+sy+'H'+u+'V'+v,teal,3)
   for(let j=-2;j<=2;j++)path('M'+(x-7)+' '+(y+(v-y)*.43+j*6)+'h14',teal,2)
 }else path('M'+x+' '+y+'L'+u+' '+v,y===475?ink:teal,4)
}
// Shortcuts use lettered ports to avoid drawing fictitious intersections.
for(const [id,data] of entries){
 const [name,c,row,b,t,kind,drop,site]=data
 const [x,y]=pos(id), color=col[Math.floor(c/3)]
 const junction=open[id]>2
 rect(x-44,y-23,88,46,paper,8)
 if(junction)rect(x-44,y-23,88,46,'#223c44',8,color,2)
 label(x,y+7,name,19,ink,'middle',junction?600:400)
 const orientation=(row===0||row===1&&Math.floor(c/3)%2)?-1:1
 const floor=fl[b]+(b===t?'':'–'+fl[t])
 label(x,y+orientation*43+5,floor+(drop?' ↓':''),15,quiet)
 if(site){
   const ty=y+orientation*78
   path('M'+x+' '+(ty-orientation*22)+'v'+(orientation*6),color,2)
   rect(x-48,ty-16,96,33,'#284149',3)
   label(x,ty+6,site,16.5,color,'middle',600)
 }
 const ports=shortcuts.flatMap(([u,v],i)=>u===id||v===id?[String.fromCharCode(65+i)]:[])
 if(ports.length){
   const top=y-orientation*26
   for(let j=0;j<ports.length;j++){
     const px=x+31-j*24
     dot(px,top,11,'#43332e',red,1.6)
     label(px,top+5,ports[j],14,red,'middle',700)
   }
 }
}
path('M60 785H2340',line,1.5)
label(65,829,'背面开闩',21,red,'start',600)
shortcuts.forEach(([s,t,,n],i)=>{
 const x=307+i*507
 dot(x,821,14,'#43332e',red,1.4)
 label(x,827,String.fromCharCode(65+i),16,red,'middle',700)
 label(x+29,829,n+'    '+nodes[s][0]+' → '+nodes[t][0],19,ink,'start')
})
label(65,876,'上图框线为街面岔口   ·   侧挂色块为原有的 10 个可入地点   ·   框上字母为四条跨区近路   ·   ↓ 单向跳落   ·   每条连接街 4 块，展开 '+fmt(a.direct)+' px',19,quiet,'start')
path('M60 907H2340',line,2)
const SCALE=.122, GAP=23, STEP=95
const floorName=n=>n>0?n+'F':'B'+(1-n)
const tags={entry:'前门',link:'后门',hall:'',store:'物资',evidence:'物证',listen:'听声',watch:'',verdict:'查证',secret:'密室'}
const layouts={
  villa:[60,1004,790,645],dorm:[868,1004,612,645],salon:[1498,1004,842,645],
  mill:[60,1667,1650,449],sewer:[60,2134,1650,575],tower:[1728,1667,612,1042]
}
const devices={villa:'投影对焦',dorm:'夜班打卡',salon:'换杯复位',mill:'断电换带',sewer:'双罐调水',tower:'调频收报'}
if(Object.keys(a.inside).length!==wings.length)throw Error('Missing interior shortcut pair')
stats.buildings={}
stats.links=a.edges.length+side.length
stats.nodes=population.length+side.length
stats.roomLinks=a.edges.length-edges.length
stats.insideLinks=Object.keys(a.inside).length
stats.widths=[...new Set(blocks.map(([,v])=>width(v)))].sort((a,b)=>a-b)
stats.floorRange=[Math.min(...blocks.map(([,v])=>v[12])),Math.max(...blocks.map(([,v])=>v[12]))]
label(65,958,'楼内剖面',32,ink,'start',600)
label(266,957,'房宽按可走距离等比绘制，单位 px。全图层距一致。粗线为平走，细线为过门，金色虚线通密室。',19,quiet,'start')
label(2335,957,'红色虚线为楼内捷径，箭头从开闩侧出发。交叉处不互通。',19,red,'end')
for(const [i,wing] of wings.entries()){
 const rooms=blocks.filter(([,v])=>v[10]===wing), c=col[i], [lx,ty,bw,bh]=layouts[wing]
 const [start]=a.edges.find(([u,v])=>v===wing+'_entry'&&!nodes[u][10])
 const [,back]=a.edges.find(([u,v,kind])=>u===wing+'_link'&&kind==='shortcut'&&!nodes[v][10])
 const connections=a.edges.filter(([u,v])=>nodes[u][10]===wing&&nodes[v][10]===wing)
 const shortcuts=connections.filter(([, ,kind])=>kind==='shortcut')
 if(shortcuts.length!==1)throw Error('Expected one internal route at '+wing)
 const [from,to,,name,latch]=shortcuts[0]
 if(a.inside[latch]?.join('/')!==[from,to].join('/'))throw Error('Route changed at '+wing)
 const levels=[...new Set(rooms.map(([,v])=>v[12]))].sort((a,b)=>b-a)
 const footprint=levels.map(z=>{
   const list=rooms.filter(([,v])=>v[12]===z).sort(([,a],[,b])=>a[1]-b[1])
   const span=list.reduce((s,[,v])=>s+width(v),0)
   return {z,list,span,len:span*SCALE+(list.length-1)*GAP}
 })
 // A secret room may sit beside another room while only a door elsewhere leads to it.
 const spans=[]
 for(const {list} of footprint){
   let previous=null
   for(const [id,v] of list){
     if(!connections.some(([u,t,kind])=>u===previous&&t===id&&kind==='walk'))spans.push(0)
     spans[spans.length-1]+=width(v)
     previous=id
   }
 }
 const area=stats.buildings[wing]={
   name:rooms[0][1][13],rooms:rooms.length,levels,distances:footprint.map(({span})=>span),
   longestWalk:Math.max(...spans),widestFloor:Math.max(...footprint.map(({span})=>span)),width:footprint.reduce((s,{span})=>s+span,0),
   forks:rooms.filter(([id])=>openAll[id]>=3).length,loops:connections.length-rooms.length+1,
   entry:start,back,shortcut:{from,to,name},device:devices[wing]
 }
 if(levels.length!==levels[0]-levels.at(-1)+1||levels.length*STEP>bh-140)throw Error('Check levels of '+wing)
 rect(lx,ty,bw,bh,'#162c35',8,line)
 label(lx+23,ty+39,'0'+(i+1)+'   '+area.name,24,c,'start',600)
 label(lx+bw-23,ty+38,nodes[start][0]+' 进   /   后门到 '+nodes[back][0],17,quiet,'end')
 label(lx+23,ty+70,levels.length+' 层   ·   '+area.rooms+' 间   ·   '+fmt(area.width)+' px   ·   '+area.forks+' 处岔口   ·   '+area.loops+' 条独立回路',16,quiet,'start')
 label(lx+bw-23,ty+70,devices[wing],17,c,'end',600)
 const loc={}
 const cx=lx+bw/2+16
 const bottom=ty+bh-57-(bh-144-levels.length*STEP)/2-STEP/2
 for(const {z,list,len} of footprint){
   const y=bottom-(z-levels.at(-1))*STEP
   let x=cx-len/2
   // 灯塔的主井上下对齐，左右耳室只占一侧。
   if(wing==='tower'){
     const k=list.findIndex(([,v])=>v[1]===nodes.tower_entry[1])
     x=cx-list.slice(0,k).reduce((sum,[,v])=>sum+width(v)*SCALE+GAP,0)-width(list[k][1])*SCALE/2
   }
   if(x<lx+51||x+len>lx+bw-12)throw Error('Room overflow in '+wing+' / '+z)
   path('M'+(lx+51)+' '+y+'H'+(lx+bw-16),'#253f47',1,'4 7')
   label(lx+30,y+6,floorName(z),17,c)
   for(const [id,v] of list){
     const w=width(v)*SCALE
     loc[id]={x:x+w/2,y,w}
     x+=w+GAP
   }
 }
 for(const [u,v,kind] of connections){
   const {x,y,w}=loc[u], {x:tx,y:by,w:tw}=loc[v], direct=kind==='walk', secret=nodes[v][11]==='secret'
   if(kind==='shortcut')continue
   if(direct&&(y!==by||Math.abs(tx-x-(w+tw)/2-GAP)>.01))throw Error('Discontinuous floor at '+u)
   let d='M'+x+' '+y+'L'+tx+' '+by
   if(y===by&&Math.abs(x-tx)>(w+tw)/2+GAP+1){
     d='M'+x+' '+y+'v-42H'+tx+'V'+by
   }else if(y!==by){
     const mid=(y+by)/2
     d='M'+x+' '+y+' C'+x+' '+mid+' '+tx+' '+mid+' '+tx+' '+by
   }
   path(d,secret?amber:direct?c:teal,direct?5:2.5,secret?'5 5':'')
 }
 // 借道条件只改变临时通行资格，图上箭头始终表示永久开闩方向。
 const origin=loc[from],target=loc[to]
 let route='M'+origin.x+' '+origin.y
 if(origin.y===target.y){
   route+='v42H'+target.x+'V'+target.y
 }else if(wing==='salon'){
   route+='v42H'+(lx+bw-23)+'V'+(target.y+42)+'H'+target.x+'V'+target.y
 }else if(wing==='dorm'){
   route+='H'+(lx+66)+'V'+(target.y-42)+'H'+target.x+'V'+target.y
 }else{
   const lane=wing==='tower'?origin.x-80:lx+58
   route+='H'+lane+'V'+target.y+'H'+target.x
 }
 path(route,red,2.6,'8 5')
 for(const [id,v] of rooms){
   const {x,y,w}=loc[id], role=v[11], tag=tags[role], dark=role==='secret'
   rect(x-w/2,y-29,w,58,dark?'#43382e':tag?'#243e47':'#192e36',4,dark?amber:tag?c:line,1.7)
   label(x,y-3,v[0],Math.min(17,Math.floor((w-8)/v[0].length)),ink,'middle',500)
   label(x,y+18,(tag?tag+'  ':'')+width(v),14,dark?amber:tag?c:quiet)
   if(id===from||id===to){
      const x1=x+w/2-5,y1=y-27
      dot(x1,y1,8.5,red,paper,2)
      if(id===from)path('M'+(x1-3)+' '+(y1-4)+'l7 4 -7 4Z',paper,1,'',paper)
      else dot(x1,y1,3,paper)
   }
 }
 path('M'+(lx+23)+' '+(ty+bh-53)+'h'+(bw-46),line,1)
 label(lx+23,ty+bh-20,name+'    '+nodes[from][0]+' → '+nodes[to][0],17.5,red,'start',500)
 label(lx+bw-23,ty+bh-20,'最长平走  '+fmt(area.longestWalk)+' px',16,quiet,'end')
}
add('<g transform="translate(0 630)">')
path('M60 2097H2340',line,2)
label(63,2151,'可选旧街',33,ink,'start',600)
label(288,2150,flat.length+' 个站段    /    每站 '+a.span+' 街块    /    每线保留 '+fmt(a.lineWidth)+' px',21,quiet,'start')
label(1218,2150,'着色站段由直街侧门接入。折线为夹层，虚线接通货梯，圆点为机关，菱形为谜题。',20,teal,'start')
const x0=219, step=131.7
for(let j=0;j<16;j++)label(x0+(j+.5)*step,2192,String(j+1).padStart(2,'0'),16,quiet)
for (let i=0;i<roads.length;i++){
 const [name,,base,stops]=roads[i],y=2249+i*95
 label(65,y-9,'0'+(i+1)+'  '+name,23,amber,'start',600)
 label(66,y+21,'基面  '+fl[base],16,quiet,'start')
 for (let j=0;j<stops.length;j++){
   const [n,decks,,job]=stops[j],x=x0+step*j,p=k=>x+step*(k+.5)/a.span
   if(job.length)rect(x+1,y-45,step-2,82,'#203a41',4)
   label(x+step/2,y-19,n,19,job.length?ink:quiet,'middle',job.length?600:400)
   path('M'+x+' '+(y+12)+'h'+step,quiet,2)
   for(const [start,end,sign] of decks){
     const level=y+12-sign*17
     path('M'+p(start)+' '+(y+12)+'V'+level+'H'+p(end)+'V'+(y+12),teal,2.3)
     const l=start<30?19:45
     path('M'+p(l)+' '+level+'V'+(y+12),ice,1.65,'2 3')
     if(job.length&&job[2]>=start&&job[2]<=end){
       if(job[4])diamond(p(job[2]),level,6,amber)
       else dot(p(job[2]),level,4.7,red)
     }
   }
   dot(p(a.platform),y+12,2.6,ink)
 }
}
path('M60 2680H2340',line,1.6)
label(64,2729,'楼内总走道  '+fmt(stats.roomPaths)+' px    /    '+floorName(stats.floorRange[0])+' 至 '+floorName(stats.floorRange[1])+'    /    五条直街共 '+fmt(a.direct*roads.length)+' px    /    可选旧街有 '+elevated.length+' 段夹层与 '+(2*elevated.length)+' 个常设上下口',23,ink,'start',500)
label(64,2773,'岔口统计含室内与建筑入口，按相邻地点 ≥ 3 计。旧街、船班、平行绕门和楼内梯口单列。楼内走道合计按每间各走一次计算，实际行程随选路变化。',18,quiet,'start')
label(2334,2773,'FOG HARBOR    /    01',16,amber,'end',600,2)
add('</g></svg>')
writeFileSync(join(folder,'harbor.svg'),art.join('\n'))
writeFileSync(join(folder,'summary.json'),JSON.stringify(stats,null,2))
console.log(stats.rooms,stats.mainWidth,stats.initialForks,stats.totalForks,stats.allLoops,stats.roomPaths)
