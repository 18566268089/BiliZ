from pathlib import Path
v9=Path(__file__).with_name("render-settings-v9.py")
exec(v9.read_text('utf-8-sig').split('sheet(1350,')[0])
icons.update(search='M17 10a7 7 0 1 1-14 0a7 7 0 1 1 14 0M15 15l6 6',house='M2 11L12 3l10 8M5 9v12h5v-6h4v6h5V9',video='M2 6h14v12H2ZM16 10l6-4v12l-6-4',expand='M3 9V4h6M15 4h6v5M3 15v5h6M15 20h6v-5',plus='M5 12h14M12 5v14',close='M6 6l12 12M18 6L6 18')
W='#FFFFFF'
def tri(x,y,k=1,c=W):
 g(x,y,k);p('M-5 -8L8 0 -5 8Z',c,1,c);end()
def scenes():
 add('<defs><linearGradient id="shade" x2="0" y2="1"><stop stop-color="#11182B" stop-opacity="0"/><stop offset="1" stop-color="#101224" stop-opacity=".91"/></linearGradient>')
 for i,(a,b,c,d) in enumerate([('#6ABFC9','#FFE8B4','#417687','#123F4A'),('#233756','#F77950','#983F46','#2B1634'),('#35386A','#BAABDF','#686FAF','#1D2549'),('#B7C376','#F9DD83','#788A58','#254F40'),('#F6BB8A','#F1CFB5','#A16C5C','#433243')],1):
  add(f'<linearGradient id="bg{i}" x2="0" y2="1"><stop stop-color="{a}"/><stop offset="1" stop-color="{b}"/></linearGradient><g id="scene{i}">')
  r(0,0,320,180,0,f'url(#bg{i})')
  if i==1:
   o(224,69,32,'#FFF1C6');r(0,103,320,77,0,c)
   for j in range(21):p(f'M{(j*73)%290} {106+j*3}h{12+j%4*6}',b,1)
   p('M0 80L48 91 96 133 144 146 241 170 320 150V180H0Z','none',0,d)
   p('M158 125h45l-7 6h-31ZM179 80v41h-24ZM183 87v34h17Z','none',0,W)
   p('M80 55q10-1 14 6q3-9 13-9M117 45q6-2 10 4q1-7 8-8',d,2)
  if i==2:
   for x in range(10,320,50):
    p(f'M{x} 0l-50 142h100z','none',0,'#FFFFFF25');o(x,5,5,b)
   for x in range(0,320,16):
    y=136+int(math.cos(x)*12)
    o(x,y,12,d);r(x-10,y+6,22,50,7,d)
    if x%3==0:p(f'M{x} {y+20}l18 -54',d,6)
   p('M164 135l-8-51 32-12 10 63M167 90l-22-14-10-30M185 84l29 11 20-27',d,10,d);o(173,60,14,d)
  if i==3:
   o(97,58,26,b)
   for j in range(43):o((71*j)%320,(j*19)%102,1,W)
   p('M0 146L88 83 135 117 208 36 320 129V180H0Z','none',0,c)
   p('M164 85L208 36 250 71 217 59 206 70 202 57Z','none',0,'#E0DFF6')
   p('M0 113L128 146 254 84 320 118V180H0Z','none',0,d)
  if i==4:
   for x in range(0,340,32):
    o(x,85+25*math.cos(x),46,c)
   r(0,100,320,80,0,d)
   p('M119 180L176 100 187 100 241 180Z','none',0,b)
   for x in [16,48,80,272,304]:
    p(f'M{x} 0v147M{x} 55l30-36M{x} 76l-30-42',d,6);o(x,4,42,d)
  if i==5:
   o(57,82,85,'#FFDA9C');o(213,96,81,d)
   for j in [73,69,64,59,53,48,42,38]: add(f'<circle cx="213" cy="96" r="{j}" fill="none" stroke="#745765"/>')
   o(213,96,30,c);o(213,96,5,b);p('M298 14l-10 72-35 27',W,6)
   for j in range(9):r(22+j*10,90-(j*19)%34,5,12+2*((j*19)%34),2,d)
  end()
 add('</defs>')
def thumb(x,y,w,i,rad=10,dur=None):
 h=w*9/16
 g(x,y,w/320)
 u='cut'+str(len(S));add(f'<clipPath id="{u}"><rect width="320" height="180" rx="{rad*320/w}"/></clipPath><g clip-path="url(#{u})">')
 if i: add(f'<use href="#scene{i}"/>')
 else: add('<use href="#art0" transform="translate(0 -72) scale(1.067)"/>')
 if dur:r(0,105,320,75,0,'url(#shade)')
 end();end()
 if dur:t(x+w-9,y+h-13,dur,11,W,650,'end')
def nav(idx):
 r(1,744,388,71,0,'card')
 for k,(ic,title) in enumerate(zip(['house','bookmark','queue'],['首页','收藏','播放列表'])):
  x=65+k*130;col='accent' if idx==k else 'mut'
  if k==idx:r(x-30,750,60,32,16,'soft')
  icon(ic,x,766,22,col);mid(x,797,title,12,col,650)
def pill(x,y,w,title,ic=None,selected=True):
 c='accent' if selected else 'mut';r(x,y,w,36,18,'soft' if selected else 'card','none' if selected else 'line')
 if ic:icon(ic,x+20,y+18,17,c)
 mid(x+w/2+(10 if ic else 0),y+18,title,14,c,650)
def searchbar(x,y,w,q=None):
 r(x,y,w,42,21,'card','line');icon('search',x+21,y+21,19,'mut')
 t(x+40,y+21,q or '搜索视频',14,'ink' if q else 'mut')
 if q:icon('close',x+w-21,y+21,15,'mut')
def discover():
 frame();t(18,72,'首页',25,'ink',750);searchbar(88,50,229);icon('gear',350,71,24)
 t(18,130,'为你推荐',19,'ink',700);icon('refresh',312,130,16,'accent');t(327,130,'换一批',13,'accent',600)
 thumb(16,158,358,0,17);r(16,247,358,112,16,'url(#shade)')
 t(32,308,'城市晚风',24,W,700);t(32,338,'晚风电台   ·   18.6 万播放',12,W)
 o(337,319,21,'#FFFFFF38');tri(339,319,.97)
 for j,(name,up,dur) in enumerate([('去海边，听一场日落','海岸来信','08:36'),('音乐节现场，夏夜返场','放映公社','12:45'),('高山之上的银河','深空手记','06:10'),('林间漫步与自然白噪音','四月小径','32:18')]):
  x=16+j%2*184;y=378+j//2*174
  thumb(x,y,174,j+1,12,dur);t(x+2,y+119,name,14,'ink',650);t(x+2,y+144,up,12,'mut')
 nav(0)
titles=['城市晚风','城市晚风 · 海边的夏天','城市晚风｜现场版','城市晚风与星空','城市晚风 · 轻音乐合集','城市晚风 · 黑胶试听']
ups=['晚风电台','海岸来信','放映公社','深空手记','四月小径','旧唱片店']
dur=['03:48','08:36','12:45','06:10','32:18','04:20']
def row(y,i):
 thumb(17,y,140,i,10,dur[i]);t(171,y+12,titles[i],15,'ink',650)
 t(171,y+43,ups[i],12,'mut');t(171,y+67,['18.6','12.4','9.8','7.2','4.6','2.5'][i]+' 万播放',12,'mut')
def search():
 frame();icon('back',27,71);searchbar(50,50,265,'城市晚风');mid(351,71,'搜索',16,'accent',700)
 t(18,132,'视频结果',19,'ink',700);t(368,132,'综合排序',13,'mut',500,'end')
 for j in range(6):row(169+j*107,j)
def details(playing=False):
 frame();icon('back',26,70);mid(195,70,'视频详情',17,'ink',700)
 thumb(0,99,390,0,0)
 if playing:
  r(0,222,390,96,0,'url(#shade)');icon('pause',26,285,22,W);t(49,285,'1:26 / 3:48',12,W,550);icon('expand',362,285,22,W)
  r(16,305,358,4,2,'#FFFFFF66');r(16,305,135,4,2,'accent');o(151,307,5,W)
 else:
  o(195,209,32,'#16172B99');tri(198,209,1.45)
  r(320,280,54,25,7,'#121422B0');mid(347,292,'03:48',12,W,600)
 t(19,354,'城市晚风',24,'ink',750)
 t(20,389,'18.6 万播放   ·   2026-11-02',13,'mut')
 art(20,414,40,0,20);t(72,434,'晚风电台',15,'ink',650)
 pill(270,416,101,'只听音频','head')
 p('M20 474H370','line',1)
 t(20,505,'简介',17,'ink',700)
 t(20,539,'把江边的风、末班车和城市的灯光，',15,'mut')
 t(20,564,'录进这首黄昏时的歌里。',15,'mut')
 r(18,601,354,54,15,'card','line');icon('queue',43,628,21,'accent');t(65,628,'加入播放列表',15,'ink',600);icon('plus',346,628,18,'mut')

def listen():
 frame();icon('down',32,71,24);mid(195,63,'正在播放',18,'ink',700);mid(195,85,'纯音频',12,'mut')
 for a in [346,354,362]:o(a,71,2.2,'ink')
 art(47,126,296,0,24);t(30,472,'城市晚风',26,'ink',700);t(31,507,'晚风电台',15,'mut')
 pill(251,455,110,'返回视频','video')
 r(31,609,328,5,3,'track');r(31,609,124,5,3,'accent');o(155,611.5,6,'accent')
 t(31,636,'1:26',12,'mut');t(359,636,'3:48',12,'mut',500,'end')
 o(195,686,34,'accent');icon('pause',195,686,28,'on')
 for x,ic in [(45,'shuffle'),(114,'prev'),(276,'skip'),(345,'repeat')]:icon(ic,x,686,22,'mut' if x in [45,345] else 'ink')
 r(19,754,352,56,15,'card','line');icon('queue',45,782,21,'accent');t(70,782,'播放队列 · 1 首',14,'ink',600);icon('next',346,782,18,'mut')
def back():
 frame();t(20,73,'收藏',28,'ink',700);icon('refresh',250,73);icon('gear',302,73);o(350,73,19,'soft');icon('person',350,73,21,'accent')
 t(20,133,'我的收藏夹',17,'ink',650);t(212,133,'4 个收藏夹',12,'mut');r(294,115,78,36,11,'card','line');r(297,118,36,30,8,'soft');icon('list',315,133,17,'accent');icon('grid',352,133,17,'mut')
 for i,name in enumerate(['深夜随听','海边散步','现场演出','独立音乐']):
  y=174+i*103;r(16,y,358,90,16,'card','line');thumb(26,y+15,106,i);t(146,y+32,name,16,'ink',650);t(146,y+59,str([28,16,52,37][i])+' 个视频',12,'mut');icon('next',350,y+45,18,'mut')
 mini(664);nav(1)

flows=[(discover,'首页推荐','首页新增搜索框，点击视频卡片进入详情。'),(search,'视频搜索','保留关键词及滚动位置，返回时继续浏览。'),(details,'视频详情','点击封面播放视频，也可以直接选择「只听音频」。'),(lambda:details(True),'视频播放','在 1:26 点击「只听音频」，沿用当前播放进度。'),(listen,'纯音频模式','点「返回视频」按当前进度切回，保留歌词入口。'),(back,'收起播放页','切换到底部其他页面，迷你播放器继续控制音频。')]
import re
for page in [0,1,2]:
 both=page==2
 begin(1350,2230 if both else 1150,'Bili听 · v0.7.0 · 视频与音频')
 scenes()
 r(0,0,1350,2230 if both else 1150,0,'#EBEFF5')
 for y in ([0,1] if both else [page]):
  g(0,1080*y if both else 0)
  t(44,56,['发现视频','从视频切到纯音频'][y],32,'#1B2337',760)
  t(45,103,['推荐和搜索共用视频详情页，收藏与播放列表保留原入口。','切换模式时保留同一视频、分 P 和进度。暂停时切换，仍保持暂停。'][y],16,'#536179')
  t(1304,56,'Bili听     /     v0.7.0     ·     0'+str(y+1)+'   /   02',16,'#52647F',600,'end')
  t(1304,102,'界面示意  ·  示例内容',13,'#6A7892',500,'end')
  for j in range(3):
   n=y*3+j;fn,title,note=flows[n];x=45+j*435
   t(x,164,'0'+str(n+1),15,'#C33A6A',700);t(x+36,164,title,20,'#17233A',700)
   g(x,203);render(fn,uid='abcdef'[n]);end()
   t(x+3,1075,note,14,'#485871')
  end()
 raw=finish()
 assert set(re.findall('(?:href="#|url[(]#)([a-zA-Z0-9]+)',raw))<=set(re.findall('id="([^"]+)"',raw))
 name=['BiliVideo-v10-discover','BiliVideo-v10-playback','BiliVideo-UI-review-v10'][page]
 (out/(name+'.svg')).write_text(raw,'utf8')

