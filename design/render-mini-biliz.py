from pathlib import Path
import base64,re
exec(Path(__file__).with_name('render-settings-v9.py').read_text('utf-8-sig').split('sheet(1350,')[0])
logo=base64.b64encode((out.parent/'platform-config/icons/mipmap-xhdpi/ic_launcher.png').read_bytes()).decode()
ink='#1C1D36';mut='#61657D';white='#FFFFFF';violet='#633CE7'
begin(1304,1174,'BiliZ · 通知栏迷你播放器 / 视觉方案对比')
add(f'''<defs>
<linearGradient id="dusk" x2="0" y2="1"><stop stop-color="#493987"/><stop offset=".32" stop-color="#B568A0"/><stop offset=".56" stop-color="#FF947C"/><stop offset=".72" stop-color="#DB7498"/><stop offset="1" stop-color="#432D73"/></linearGradient>
<linearGradient id="left"><stop stop-color="#191331" stop-opacity=".97"/><stop offset=".35" stop-color="#241843" stop-opacity=".92"/><stop offset=".77" stop-color="#382047" stop-opacity=".09"/><stop offset="1" stop-color="#30133F" stop-opacity=".22"/></linearGradient>
<linearGradient id="lower" x2="0" y2="1"><stop stop-color="#120C2C" stop-opacity=".16"/><stop offset=".46" stop-color="#160B33" stop-opacity="0"/><stop offset=".85" stop-color="#1B1335" stop-opacity=".92"/><stop offset="1" stop-color="#16112D"/></linearGradient>
<linearGradient id="alt"><stop stop-color="#251750"/><stop offset="1" stop-color="#5938A6"/></linearGradient>
<clipPath id="large"><rect width="548" height="266" rx="34"/></clipPath>
<clipPath id="small"><rect width="548" height="128" rx="31"/></clipPath>
<clipPath id="avatar"><rect width="96" height="96" rx="25"/></clipPath>
<g id="mascot" clip-path="url(#avatar)"><image width="96" height="96" href="data:image/png;base64,{logo}"/></g>
<g id="city">''')
r(0,0,548,266,0,'url(#dusk)')
rng=random.Random(17)
for _ in range(50):o(rng.randint(0,548),rng.randint(0,103),rng.choice([.5,.8,1]),'#FFF3DF')
for radius in [78,64,54]:add(f'<circle cx="379" cy="113" r="{radius}" opacity=".08" fill="#FFE9AB"/>')
o(379,113,46,'#FFE6AC')
for x,y,w in [(269,110,74),(288,129,119),(390,98,86),(457,82,91),(357,143,88),(245,83,75)]:
 add(f'<path d="M{x} {y}q20 -4 29 -3q8 -6 19 0l{w-48} 3Z" fill="#FFCBAD" opacity=".73"/>')
for x,y in [(308,74),(328,65),(442,110)]:
 p(f'M{x} {y}q7 0 9 5q3 -7 10 -7','#493454',1.6)
p('M0 134L123 136 257 138 301 148 330 137 392 161 431 150 492 132 548 148V191H0Z','none',0,'#A15482')
r(0,175,548,91,0,'#B46593')
for i in range(35):
 x=379+rng.randint(-i,i);y=175+i*2;p(f'M{x-12} {y}h{rng.randint(9,31)}','#FFC896',1.55)
for i in range(53):
 x=i*11;h=rng.randint(5,23)+(22 if x>435 or x<300 else 0)
 r(x,176-h,12,h,0,'#533766')
 if i%2:r(x+1,179-h,3,2,0,'#FFCE96')
p('M477 179L483 74H502L506 179ZM456 78H524V82H456Z','none',0,'#322551')
p('M469 63H514M487 71V41M496 71V38M479 118L506 93M478 146L506 121','#322551',3)
for y in [43,56,83]:p(f'M234 {y-30}Q368 {y+11} 492 {y-3}L548 {y-15}','#3E295E',1.3)
p('M0 232L167 209 339 227 548 182V266H0Z','none',0,'#2C2048')
p('M300 214L548 175M300 221L548 182','#352151',2)
for i in range(8):p(f'M{312+i*32} {212-i*5}v24','#352151',3)
end();add('</defs>')
def use(id,x,y,k=1):
 add(f'<use href="#{id}" transform="translate({x} {y}) scale({k})"/>')
def btn(x,y,size,bg,fg,play=False):
 if play:o(x,y,size/2,bg);g(x,y,size/60);p('M-7 -11L10 0 -7 11Z',fg,2,fg);end()
 else:r(x-size/2,y-size/2,size,size,size*.34,bg);icon('pause',x,y,size*.51,fg)
def mark(x,y,c):
 g(x,y,.85);p('M4 2H23L12 13H21L3 25L9 16H1L12 6H3Z','none',0,c);end()
def card(x,y,light,mode):
 g(x,y)
 big=mode==1;fallback=mode==2
 h=266 if big else 128;fg='#271F42' if light else white;dim='#61577B' if light else '#DAD2F2';accent=violet if light else '#FFD0AD' if not fallback else '#CDBBFF';base='#F0EBFF' if light else 'url(#alt)' if fallback else '#231B40'
 add('<g clip-path="url(#'+('large' if big else 'small')+')">')
 r(0,0,548,h,0,base)
 if not light and not fallback:
  use('city',0,0 if big else -48)
  r(0,0,548,h,0,'url(#left)');r(0,0,548,h,0,'url(#lower)')
 if big:
  mark(23,20,fg);t(53,32,'BiliZ',17,fg,700)
  r(388,16,138,34,17,'#E1D8FF' if light else '#1E153BA8');icon('head',408,33,16,fg);t(425,33,'蓝牙耳机',14,fg,600);icon('next',505,33,15,fg)
  if light:art(23,67,87,0,19)
  tx=129 if light else 25
  t(tx,91,'城市晚风',29,fg,750);t(tx,132,'晚风电台',17,dim,500)
  btn(488,111,66,accent,white if light else '#362039')
  icon('prev',46,207,30,fg);icon('skip',502,207,30,fg)
  r(89,204,370,6,3,'#D4CBEF' if light else '#FFFFFF54')
  r(89,204,140,6,3,accent);o(229,207,8,accent)
  t(89,236,'1:26',14,dim,550);t(460,236,'3:48',14,dim,550,'end')
 else:
  tx=24
  if fallback or light:
   if fallback:use('mascot',20,23,82/96)
   else:art(20,23,82,0,18)
   tx=119
  mark(tx,17,dim);t(tx+26,28,'BiliZ',14,dim,650)
  t(tx,64,'雨夜钢琴曲' if fallback else '城市晚风',22,fg,700);t(tx,96,'深夜放映室' if fallback else '晚风电台',15,dim)
  if not light and not fallback:r(304,26,218,76,38,'#18132EAA')
  icon('prev',346,64,26,fg);btn(413,64,56,accent,white if light else '#2F204D',fallback);icon('skip',480,64,26,fg)
 end();end()
r(0,0,1304,1174,0,'#F4F5FB')
use('mascot',54,45,.72)
t(144,65,'BiliZ',22,violet,800);t(144,105,'通知栏迷你播放器',33,ink,750)
t(1248,68,'ANDROID    /    MEDIA CONTROLS',14,mut,650,'end');t(1248,105,'视觉提案    ·    01',16,mut,550,'end')
p('M54 151H1250','#D9DDEB',1)
for i in range(2):
 x=54+i*612
 t(x,199,'B' if i else 'A',25,violet,750);t(x+38,199,'浅紫唱片' if i else '暮色全景',24,ink,750)
 t(x,240,'方形封面与标题并排，适合画面复杂、文字密集的视频。' if i else '封面铺满卡片，左侧压暗，让歌名和作者始终清晰。',16,mut)
 r(x,280,584,780,34,'#DDE0EF' if i else '#262739')
 for j,(dy,label) in enumerate([(315,'收起   /   播放中'),(515,'展开   /   播放中'),(855,'暂无封面   /   已暂停')]):
  t(x+26,dy,label,15,'#4F5574' if i else '#D4D6E8',600)
  card(x+18,dy+29,i,j)
t(54,1102,'收起时保留上一首、播放或暂停、下一首。展开后可拖动进度条，点卡片回到完整播放器。',16,ink,600)
t(54,1138,'图中为示例曲目。系统媒体卡片的布局、配色与按钮位置由 Android 版本和手机厂商决定。',14,mut)
raw=finish()
ids=set(re.findall('id="([^"]+)"',raw))
assert set(re.findall('(?:href="#|url[(]#)([a-zA-Z0-9]+)',raw))<=ids
dst=out/'BiliZ-mini-player-v1.svg'
dst.write_text(raw,'utf8')
print(dst,dst.stat().st_size)

