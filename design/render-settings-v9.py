from pathlib import Path
from html import escape
import json, math, random, xml.etree.ElementTree as ET
out=Path(__file__).parent
themes=[
('樱花粉','D44079','FF83AB','FFF6F9','FFE2ED','311E30','1E161E'),
('海盐蓝','2169CF','75B6FF','F3F8FF','DCEBFF','142C4D','101B2D'),
('薄荷绿','007E6D','52DEC1','F1FAF7','CCF2E7','123A35','0D211F'),
('暮山紫','7852C7','BD9DFF','F8F5FF','EBE2FF','30234C','1B172B'),
('落日橙','C44D20','FF975E','FFF7F0','FFE3CF','48291E','271A16'),
('柚子黄','A26700','FFD356','FFFAE9','FFEBA3','3C301D','211D14'),
('松林青','427442','A4D58A','F5F9F1','E0EED4','223523','152116'),
('莓果红','B72A48','FF7385','FFF5F4','FFDCDD','481C29','27141D'),
('极光靛','414BC9','919BFF','F5F6FF','E1E5FF','20234D','10132C'),
('雾岩灰','414951','E1E5E8','F5F6F6','E1E5E7','1E2429','141719')]
def mix(a,b,f):
 return '#'+''.join('%02x'%round(int(a[i:i+2],16)*(1-f)+int(b[i:i+2],16)*f) for i in [1,3,5])
def palette(i,d):
 name,l,h,bg,tint,ink,night=themes[i]
 a='#'+(h if d else l); b='#'+(night if d else bg); c='#'+ink if not d else '#F6F7FC'
 return dict(bg=b,card=mix(b,c,.065) if d else '#FFFFFF',ink=c,mut=mix(c,b,.39),accent=a,soft=mix(b,a,.19) if d else '#'+tint,line=mix(b,c,.115),on=b if d else '#FFFFFF',track=mix(b,c,.17))
S=[]
def add(v): S.append(v)
def g(x=0,y=0,k=1,attr=''): add(f'<g transform="translate({x} {y}) scale({k})" {attr}>')
def end(): add('</g>')
def r(x,y,w,h,rad,fill,edge='none',sw=1):add(f'<rect x="{x}" y="{y}" width="{w}" height="{h}" rx="{rad}" fill="{fill}" stroke="{edge}" stroke-width="{sw}"/>')
def o(x,y,rad,c):add(f'<circle cx="{x}" cy="{y}" r="{rad}" fill="{c}"/>')
def t(x,y,v,z=15,c='ink',w=500,anchor='start'):
 add(f'<text x="{x}" y="{y}" font-size="{z}" fill="{c}" font-weight="{w}" text-anchor="{anchor}" dominant-baseline="central">{escape(str(v))}</text>')
def mid(x,y,v,z=15,c='ink',w=500):t(x,y,v,z,c,w,'middle')
def p(d,c='ink',w=1.8,f='none'):add(f'<path d="{d}" fill="{f}" stroke="{c}" stroke-linecap="round" stroke-linejoin="round" stroke-width="{w}"/>')
icons={
'back':'M19 12H4l7-7M4 12l7 7','next':'M9 6l6 6-6 6','down':'M5 9l7 7 7-7','check':'M4 12l5 5L20 6',
'refresh':'M20 9a8 8 0 1 0 0 6M20 4v5h-5','person':'M8 8a4 4 0 1 1 8 0a4 4 0 1 1-8 0M4 21v-2a8 5 0 0 1 16 0v2',
'grid':'M3 3h7v7H3zM14 3h7v7h-7zM3 14h7v7H3zM14 14h7v7h-7z','list':'M8 5h13M8 12h13M8 19h13M3 5h.5M3 12h.5M3 19h.5',
'bookmark':'M6 4q0-2 2-2h8q2 0 2 2v17l-6-4-6 4Z','queue':'M2 5h12M2 10h10M2 15h7M18 17V5h4M18 17a3 3 0 1 1-6 0a3 3 0 1 1 6 0',
'lyrics':'M5 2h14q2 0 2 2v16q0 2-2 2H5q-2 0-2-2V4q0-2 2-2ZM7 7h10M7 12h10M7 17h5',
'sound':'M2 10v4M7 6v12M12 2v20M17 7v10M22 10v4','moon':'M20 15A9 9 0 0 1 9 3a9.5 9.5 0 1 0 11 12Z',
'sun':'M7 12a5 5 0 1 1 10 0a5 5 0 1 1-10 0M12 1v2M12 21v2M1 12h2M21 12h2M4 4l1.5 1.5M18.5 18.5L20 20M4 20l1.5-1.5M18.5 5.5L20 4',
'system':'M3 12a9 9 0 1 1 18 0a9 9 0 1 1-18 0M12 3v18M15 7v10M18 9v6',
'shuffle':'M2 5c9 0 10 14 20 14l-4-4M22 19l-4 4M2 19q5 0 8-5M14 9q3-4 8-4l-4 4M22 5l-4-4',
'repeat':'M3 11V8q0-2 2-2h16l-4-4M21 6l-4 4M21 13v3q0 2-2 2H3l4-4M3 18l4 4',
'folder':'M2 7V5q0-2 2-2h5l3 3h8q2 0 2 2v10q0 2-2 2H4q-2 0-2-2ZM2 10h20',
'head':'M3 14v-2a9 9 0 1 1 18 0v5M3 13h4v8H5q-2 0-2-2ZM21 13h-4v8h2q2 0 2-2Z',
'palette':'M12 22a10 10 0 1 1 10-10q0 4-5 4h-2q-2 0-1 2t-2 4ZM7 10h.5M11 6h.5M16 9h.5',
'clock':'M2 12a10 10 0 1 1 20 0a10 10 0 1 1-20 0M12 6v6l4 3',
'wifi':'M2 8q10-9 20 0M5 12q7-6 14 0M8 16q4-4 8 0M12 20h.1'}
def icon(name,x,y,size=22,c='ink'):
 g(x-size/2,y-size/2,size/24)
 if name=='gear':
  pts=[]
  for a in range(8):
   for deg,rad in [(-22.5,8),(-13,8),(-8,10.5),(8,10.5),(13,8)]:
    ang=math.radians(45*a+deg);pts.append(f'{12+rad*math.cos(ang):.2f} {12+rad*math.sin(ang):.2f}')
  p('M'+'L'.join(pts)+'Z M8.6 12a3.4 3.4 0 1 1 6.8 0a3.4 3.4 0 1 1-6.8 0',c)
 elif name in ['prev','skip']:
  p('M5 5v14M18 5L8 12l10 7Z' if name=='prev' else 'M19 5v14M6 5l10 7-10 7Z',c,2,c)
 elif name=='pause':
  for a in [6,15]:r(a,4,3.5,16,1.7,c)
 else:p(icons[name],c,2 if name=='check' else 1.8)
 end()
def defs():
 add('<defs>')
 for i,(top,low,sun,far,near) in enumerate([('#5559A0','#FFAE95','#FFE4A9','#875C88','#303154'),('#226D86','#B5EEE3','#FEF4C9','#478B8B','#164357'),('#A24750','#FFC97B','#FFE8C2','#AB5649','#492D48'),('#48589B','#B6B9E9','#FFF6DC','#6F7DA5','#232E51')]):
  add(f'<linearGradient id="sky{i}" x2="0" y2="1"><stop stop-color="{top}"/><stop offset=".64" stop-color="{low}"/><stop offset="1" stop-color="{far}"/></linearGradient>')
  add(f'<g id="art{i}">')
  r(0,0,300,300,0,f'url(#sky{i})')
  rng=random.Random(i+11)
  for j in range(50):o(rng.randrange(300),rng.randrange(116),rng.choice([.35,.55,.85]),'#FFF5DA')
  o([199,95,145,215][i],139,39,sun)
  p('M0 139L50 151 92 172 130 167 159 182 190 175 225 179 265 153 300 150V201H0Z','none',0,far)
  for j in range(60):
   h=rng.randint(5,24)+(20 if j<13 or j>48 else 0);x=j*5
   r(x,202-h,6,h,0,near)
   if j%2:r(x+1,205-h,2,2,0,sun)
  for j in range(23):
   y=205+j*2.5;x=[199,95,145,215][i]+rng.randint(-j,j)
   p(f'M{x-6} {y}h{rng.randint(6,28)}',sun,1.4)
  p('M0 248L80 258 165 269 245 249 300 238V300H0Z','none',0,near)
  p('M0 295L300 257M0 250L300 227M0 255L300 232',near,3)
  for j in range(10):p(f'M{j*34} {250-j*2.6}v45',near,2)
  p('M0 18Q129 120 300 55M0 38Q118 138 300 68',near,1.3)
  p('M42 275L51 42M32 53l38 4M36 69l31 3',near,5)
  p('M102 119q7-1 10 4q1-7 9-9M131 103q4-1 7 3q2-5 6-6',near,1.7)
  end()
 add('</defs>')
def art(x,y,w,i=0,rad=14):
 add(f'<svg x="{x}" y="{y}" width="{w}" height="{w}" viewBox="0 0 300 300"><clipPath id="cut{len(S)}"><rect width="300" height="300" rx="{rad*300/w}"/></clipPath><use href="#art{i}" clip-path="url(#cut{len(S)})"/></svg>')
def frame(title=None):
 r(0,0,390,844,32,'bg','line')
 t(24,23,'22:24',13,'ink',700);t(281,23,'5G',11,'ink',700);icon('wifi',314,23,16)
 r(332,17,27,12,3,'none','ink');r(334,19,20,8,1,'ink');r(361,20,2,6,1,'ink')
 r(141,830,108,4,2,'ink')
 if title:icon('back',30,71);t(60,71,title,22,'ink',700)
def mini(y):
 r(14,y,362,66,17,'soft');art(24,y+9,46,0,9)
 t(82,y+20,'城市晚风',15,'ink',650);t(82,y+42,'晚风电台',12,'mut')
 o(295,y+31,18,'accent');icon('pause',295,y+31,21,'on');icon('skip',346,y+31,21)
 r(29,y+62,332,3,2,'track');r(29,y+62,124,3,2,'accent')
def home():
 frame()
 t(20,75,'收藏',28,'ink',750);icon('refresh',252,75);icon('gear',301,75,25,'accent');o(352,75,20,'soft');icon('person',352,75,21,'accent')
 t(20,129,'我的收藏夹',17,'ink',650);t(211,129,'4 个收藏夹',12,'mut')
 r(294,111,78,36,11,'card','line');r(333,114,36,30,8,'soft');icon('list',314,129,17,'mut');icon('grid',351,129,17,'accent')
 for i,name in enumerate(['深夜随听','海边散步','现场演出','独立音乐']):
  x=18+i%2*183;y=168+i//2*233
  r(x,y,171,219,16,'card','line')
  art(x+9,y+9,153,i,11)
  t(x+12,y+179,name,15,'ink',650);t(x+12,y+201,str([28,16,52,37][i])+' 个视频',12,'mut')
 mini(670);r(1,748,388,67,0,'card')
 r(63,754,68,31,16,'soft');icon('bookmark',97,769,21,'accent');icon('queue',292,769,22,'mut')
 mid(97,799,'收藏',12,'accent',700);mid(292,799,'播放列表',12,'mut')
def settings():
 frame('设置')
 r(16,111,358,82,18,'card','line');o(51,152,22,'soft');icon('person',51,152,23,'accent')
 t(86,141,'爱米IME',17,'ink',650);t(86,165,'已登录 B 站',12,'mut');icon('next',349,152,18,'mut')
 def section(y,name,rows):
  t(23,y,name,13,'accent',700)
  r(16,y+22,358,len(rows)*58,17,'card','line')
  for i,(ic,title,val) in enumerate(rows):
   yy=y+51+i*58
   if i:p(f'M64 {yy-29}H357','line',1)
   icon(ic,41,yy,20,'mut');t(64,yy,title,15,'ink',550)
   if type(val)==bool:
    r(311,yy-13,45,26,13,'accent' if val else 'track');o(343 if val else 324,yy,10,'on' if val else 'card')
   else:
    if ic=='palette':o(266,yy,7,'accent')
    t(330,yy,val,13,'mut',500,'end');icon('next',350,yy,16,'mut')
 section(225,'外观',[('palette','主题与配色','樱花粉'),('system','明暗模式','跟随系统')])
 section(396,'播放',[('clock','记住播放进度',True),('head','耳机断开时暂停',True),('sound','启动时自动播放',False)])
 section(625,'歌词与存储',[('lyrics','歌词字号','标准'),('folder','清理图片缓存','86 MB')])
 mid(195,801,'Bili听  ·  Android',12,'mut')
def player():
 frame()
 icon('down',32,71,24);mid(195,63,'正在播放',18,'ink',700);mid(195,85,'深夜随听',12,'mut')
 for a in [346,354,362]:o(a,71,2.2,'ink')
 art(47,137,296,0,24)
 t(30,482,'城市晚风',26,'ink',700);t(31,521,'晚风电台',15,'mut')
 r(31,609,328,5,3,'track');r(31,609,124,5,3,'accent');o(155,611.5,6,'accent')
 t(31,636,'1:26',12,'mut');t(359,636,'3:48',12,'mut',500,'end')
 o(195,686,34,'accent');icon('pause',195,686,28,'on')
 for x,ic in [(45,'shuffle'),(114,'prev'),(276,'skip'),(345,'repeat')]:icon(ic,x,686,22,'mut' if x in [45,345] else 'ink')
 r(19,754,352,56,15,'card','line');icon('queue',45,782,21,'accent');t(70,782,'播放队列 · 28 首',14,'ink',600);icon('next',346,782,18,'mut')
def chooser():
 frame('主题与配色')
 t(358,70,'应用',15,'accent',700,'end')
 r(18,114,354,46,14,'line')
 for j,(ic,name) in enumerate([('system','跟随系统'),('sun','浅色'),('moon','深色')]):
  if not j:r(22,118,115,38,11,'card')
  x=43+119*j;icon(ic,x,137,17,'accent' if not j else 'mut');t(x+16,137,name,13,'accent' if not j else 'mut',600)
 t(20,194,'效果预览',16,'ink',650)
 r(18,219,354,138,17,'card','line');art(31,232,74,0,10)
 t(120,250,'城市晚风',17,'ink',700);t(120,279,'晚风电台',13,'mut')
 o(329,267,22,'accent');icon('pause',329,267,21,'on')
 r(34,327,321,4,2,'track');r(34,327,120,4,2,'accent');o(154,329,5,'accent')
 t(20,394,'主题色',16,'ink',650)
 for i,th in enumerate(themes):
  x=18+i%2*182;y=420+i//2*66
  r(x,y,172,56,14,'card','accent' if i==0 else 'line',1.8 if not i else 1)
  o(x+28,y+28,16,'#'+th[1]);o(x+35,y+34,8,'#'+th[2])
  t(x+54,y+28,th[0],15,'ink',600)
  if i==0:icon('check',x+148,y+28,18,'accent')
 mid(195,780,'点选预览，点击「应用」保存',13,'mut')
def render(fn,i=0,d=False,uid=''):
 start=len(S);fn();s=''.join(S[start:]);del S[start:]
 for k,v in palette(i,d).items():s=s.replace('"'+k+'"','"'+v+'"')
 add(s.replace('cut','cut'+uid))
def begin(w,h,title):
 S.clear()
 add(f'<svg xmlns="http://www.w3.org/2000/svg" width="{w}" height="{h}" viewBox="0 0 {w} {h}" font-family="Microsoft YaHei, PingFang SC, Noto Sans CJK SC, sans-serif"><title>{title}</title>')
 defs()
def finish():
 add('</svg>')
 raw=''.join(S)
 root=ET.fromstring(raw)
 ids=[e.get('id') for e in root.iter() if e.get('id')]
 assert len(ids)==len(set(ids))
 return raw
def sheet(w,h,title,sub):
 begin(w,h,title)
 r(0,0,w,h,0,'#EAEFF4')
 t(47,53,title,29,'#19253A',720)
 t(48,96,sub,16,'#596A80')
 t(w-48,54,'Bili听    /    ANDROID    09',15,'#556A84',650,'end')
sheet(1350,1072,'设置与主题','收藏页右上角进入设置。点选主题可先看效果，应用后同步到播放器、歌词、迷你播放器和底部导航。')
for i,(fn,name) in enumerate(zip([home,settings,chooser],['收藏页 · 设置入口','设置','主题与配色'])):
 x=45+i*435
 t(x+2,159,'0'+str(i+1),15,'#CC356E',700);t(x+39,159,name,19,'#19253A',700)
 g(x,195);render(fn,uid='abc'[i]);end()
(out/'BiliVideo-UI-review-v9.svg').write_text(finish(),'utf8')
sheet(1550,1584,'十套主题   /   播放器','上排展示浅色，下排展示深色。每一套都支持浅色、深色和跟随系统，视频原封面保持不变。')
for i,th in enumerate(themes):
 x=45+i%5*295;y=157+i//5*700;d=i>=5
 t(x,y,f'{i+1:02}',15,'#657990',650);t(x+34,y,th[0],19,'#19253A',700)
 for j,k in enumerate(['bg','soft','accent','ink']):o(x+191+20*j,y,8,palette(i,d)[k])
 g(x,y+32,.705);render(player,i,d,chr(97+i));end()
(out/'BiliVideo-themes-v9.svg').write_text(finish(),'utf8')
# Shared phone artwork and colour tokens for the offline preview
begin(390,844,'收藏');home();homeSvg=finish()
begin(390,844,'设置');settings();settingsSvg=finish()
begin(390,844,'正在播放');player();playerSvg=finish()
# Reuse definitions only once in the document.
def trim(s,uid):
 return s[:s.index('<defs>')]+s[s.index('</defs>')+7:].replace('cut','cut'+uid)
preview=[homeSvg,trim(settingsSvg,'settings'),trim(playerSvg,'player')]
html="""<!doctype html><html lang="zh-CN"><meta charset="utf-8"><meta name="viewport" content="width=device-width,initial-scale=1"><title>Bili听 · 主题试色</title>
<style>
*{box-sizing:border-box}body{margin:0;background:#e9eef4;color:#18253a;font:15px "Microsoft YaHei",sans-serif}main{max-width:1440px;margin:0 auto;display:grid;grid-template-columns:258px 1fr;gap:30px;padding:32px}
h1{font-size:25px;margin:12px 0 24px}small{color:#58687f}button{cursor:pointer;background:#ffffffa8;border:1px solid #d8dfe8;border-radius:12px;font:inherit;color:inherit;display:flex;align-items:center;gap:9px;padding:11px 14px}
button[aria-pressed=true]{background:white;border-color:var(--hot);box-shadow:inset 0 0 0 1px var(--hot);font-weight:bold}
button[aria-pressed=true]:after{content:'✓';margin-left:auto;color:var(--hot)}#colors{display:grid;gap:7px;margin:16px 0}#mode{display:flex;gap:5px}#mode button{font-size:13px;padding:10px;flex:auto;justify-content:center}#mode button:after{display:none}i{width:24px;height:24px;border-radius:50%}section{display:grid;grid-template-columns:repeat(3,minmax(0,1fr));gap:20px;align-content:start}svg{display:block;width:100%;height:auto}p{color:#58687f;line-height:1.7;font-size:13px}aside{align-self:start}
@media(max-width:930px){main{display:block;padding:16px}#colors{grid-template-columns:repeat(5,1fr)}button{font-size:13px;padding:8px;gap:5px}i{width:16px;height:16px}section{gap:8px}}
@media(max-width:650px){#colors{grid-template-columns:repeat(3,1fr)}section{display:flex;overflow-x:auto;scroll-snap-type:x mandatory}section svg{flex:0 0 90%;scroll-snap-align:center}h1{margin:4px 0 10px;font-size:20px}p{margin:5px 0}}
</style><main><aside><small>Bili听　/　09</small><h1>主题试色</h1><div id="mode"></div><div id="colors"></div><p>选择配色和明暗模式，对比收藏、设置和播放页。手机上可横滑查看。仅预览，不会修改应用设置。</p></aside><section></section></main><script>
const themes=THEMES, views=VIEWS, forms=['跟随系统','浅色','深色'],mq=matchMedia('(prefers-color-scheme:dark)');
let choice=0,mode=0;
function paint(){
 const d=mode===2||(mode===0&&mq.matches), pal=themes[choice][1][+d];
 document.body.style.setProperty('--hot',themes[choice][1][0].accent);
 document.querySelector('section').innerHTML=views.map(v=>v.replaceAll('樱花粉',themes[choice][0]).replaceAll('跟随系统',forms[mode]).replace(/(fill|stroke)="([a-z]+)"/g,(m,k,c)=>pal[c]?k+'="'+pal[c]+'"':m)).join('');
 document.querySelectorAll('#colors button').forEach((b,j)=>{b.setAttribute('aria-pressed',choice===j);b.querySelector('i').style.background=themes[j][1][+d].accent});
 document.querySelectorAll('#mode button').forEach((b,j)=>b.setAttribute('aria-pressed',mode===j));
}
for(const [j,name] of forms.entries()){let b=document.createElement('button');b.textContent=name;b.onclick=()=>{mode=j;paint()};document.querySelector('#mode').append(b)}
themes.forEach(([name],j)=>{let b=document.createElement('button');b.innerHTML='<i></i>'+name;b.onclick=()=>{choice=j;paint()};document.querySelector('#colors').append(b)});
mq.addEventListener('change',paint);paint();
</script></html>"""
(out/'BiliVideo-theme-preview-v9.html').write_text(html.replace('THEMES',json.dumps([[th[0],[palette(i,d) for d in [False,True]]] for i,th in enumerate(themes)],ensure_ascii=False)).replace('VIEWS',json.dumps(preview,ensure_ascii=False)),'utf8')

