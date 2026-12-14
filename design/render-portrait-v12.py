from pathlib import Path
exec(Path(__file__).with_name("render-community-v11.py").read_text("utf-8-sig").split("def player(")[0])
ink='#19243A'; sub='#53627A'; pink='#FF75AA'; teal='#79E4D2'
def grad(name,stops):
 add(f'<linearGradient id="{name}" x1="0" y1="0" x2="0" y2="1">')
 for pos,c,a in stops:add(f'<stop offset="{pos}" stop-color="{c}" stop-opacity="{a}"/>')
 add('</linearGradient>')
def landscape(n):
 rng=random.Random(75+n)
 r(0,0,390,844,0,'url(#skyline'+str(n)+')')
 for _ in range(95 if n else 20):
  x,y=rng.uniform(0,390),rng.uniform(0,270)
  o(round(x,1),round(y,1),rng.choice([.4,.65,1.1]),'#FFF8E7')
 sun=243 if not n else 132
 sy=347 if not n else 298
 for i in range(6):
  add(f'<circle cx="{sun}" cy="{sy}" r="{46+i*16}" opacity=".05" fill="#FFF5C0"/>')
 o(sun,sy,44,'#FFF1C2' if not n else '#EBFEFF')
 if not n:
  for x,y,w in [(0,247,160),(220,299,196),(107,313,95),(0,371,124),(246,362,117),(309,225,151)]:
   add(f'<path d="M{x} {y}q{w*.31} -8 {w*.45} -5 q20 -12 40 0 l{w*.55-40} 6Z" fill="#FFE1B8" opacity=".48"/>')
  for x,y,k in [(153,277,1),(183,258,.7),(285,240,.6),(313,251,.46),(129,312,.48)]:
   g(x,y,k);p('M-13 -5Q-3 -4 0 2Q6 -7 16 -5','#44394A',2);end()
  p('M0 400L52 385 101 409 141 418 180 410 234 427 302 402 349 391 390 398V485H0Z','none',0,'#B26970')
  p('M0 396L55 425 122 438 200 449 281 431 320 438 390 410V474H0Z','none',0,'#764F69')
 else:
  p('M0 386L67 346 103 365 176 309 236 353 289 269 390 368V526H0Z','none',0,'#5573A0')
  p('M240 347L289 269 355 334 305 306 297 318 285 302 273 324 270 313Z','none',0,'#CEE2FA')
  p('M0 335L80 390 114 417 237 365 308 383 390 331V471H0Z','none',0,'#30476E')
  p('M0 379L86 425 146 443 211 414 287 421 390 384V491H0Z','none',0,'#182D4B')
  p('M228 172l81 -32','#AED3F8',1);o(228,172,2,W)
 r(0,450,390,394,0,'url(#sea'+str(n)+')')
 for _ in range(108):
  x=rng.randrange(390);y=rng.randrange(453,720);w=rng.randrange(5,66)
  add(f'<path d="M{x} {y}h{w}" stroke="white" opacity=".19" stroke-width="{rng.choice([.6,1,1.7])}"/>')
 for j in range(65):
  y=451+j*3;x=sun+rng.randrange(-14-j,15+j)
  p(f'M{x-9} {y}h{rng.randrange(4,27)}','#FFD88C' if not n else '#A4E3FF',rng.choice([1,1.5,2.5]))
 if not n:
  p('M0 403L40 414 119 420 147 442 165 453 187 469 122 462 68 474 0 462Z','none',0,'#342D46')
  g(94,418)
  p('M-18 1L-10 -88H10L18 2Z','none',0,'#FFEED6')
  p('M-18 1L-10 -88H-2L0 2Z','none',0,'#AF7780')
  p('M-13 -56H13L15 -39H-15Z','none',0,'#BF454B')
  r(-12,-108,24,20,2,'#473444');r(-8,-105,16,14,1,'#FFF3A5')
  p('M-16 -109L0 -122 16 -109Z','none',0,'#8F3848');p('M0 -122v-9M-17 -87h34M0 -105v14','#382C46',2)
  r(4,-25,5,9,1,'#493A53');r(-49,-22,34,23,1,'#E4AD99');p('M-54 -20l22 -15 21 15Z','none',0,'#9A4454')
  end()
  p('M0 506L58 535 101 546 171 602 262 629 390 558V850H0Z','none',0,'#24203B')
 else:
  p('M160 510h63l-12 9h-40ZM191 443v63h-28ZM196 454v52h22Z','none',0,'#FBE5CA')
  for x,y in [(0,360),(38,453),(351,440),(382,333),(323,504),(69,521)]:
   for j in range(5):
    a=14+j*8;b=y+j*30
    p(f'M{x} {b}l-{a} 60h{2*a}Z','none',0,'#111F36')
  p('M0 542L141 611 243 601 390 530V846H0Z','none',0,'#111F36')
def screen(idx):
 add(f'<g clip-path="url(#screen)"><use href="#view{int(idx==2)}"/>')
 r(0,0,390,844,0,'url(#fade)')
 t(23,24,'22:24',13,W,650);t(283,24,'5G',11,W,650);icon('wifi',314,24,16,W);r(333,18,26,12,3,'none',W);r(335,20,19,8,1,W);r(361,21,2,6,1,W)
 icon('back',28,72,23,W);mid(195,72,'作者主页' if idx else '推荐',18,W,700)
 if not idx:r(183,91,24,3,2,pink)
 for i in range(3):o(346+i*7,72,1.9,W)
 if idx:
  r(16,109,358,100,20,'#10192C99','#FFFFFF40')
  art(30,124,48,1,24);t(90,137,'海岸来信',17,W,700);t(90,161,'6.2 万粉丝   ·   38 个作品',12,'#E0E6F5')
  t(31,189,'把沿途的风景，录给你听。',13,'#F0F3FF')
  r(286,126,72,33,16,'#FFFFFF21','#FFFFFF53');mid(322,142,'作品集',13,W,600)
  r(17,220,115,29,14,'#111932A6');mid(74,234,'作品   '+('12' if idx==1 else '13')+' / 38',12,W,600)
 if idx==1:dan(171,235,'风声好治愈',14,'#FFE7B0')
 if not idx:
  dan(18,132,'想在这里等一次日落',14);dan(238,163,'风声好治愈',14,'#FFE7B0')
 for j,(ic,s) in enumerate([('chat','126' if idx==2 else '328'),('queue','加入列表'),('head','只听音频')]):
  y=490+j*76;o(351,y,21,'#0F162F63');icon(ic,351,y,24,W);mid(351,y+32,s,11,W,600)
 if idx==0:
  o(40,630,21,W);art(20,610,40,1,20);t(71,630,'海岸来信',16,W,700);icon('next',148,630,15,W)
 else:
  r(20,614,116,31,15,'#FFFFFF20');icon('back',38,630,15,W);t(52,630,'返回推荐',13,W,600)
 t(20,682,'星光落在湖面上' if idx==2 else '去海边，听一场日落',22,W,700)
 t(20,717,'夜航日记  /  山谷里的晚安曲' if idx==2 else '海岛漫游  /  灯塔下的黄昏',14,'#E4E8F5')
 icon('pause',28,766,21,W);t(51,766,'0:04 / 5:12' if idx==2 else '1:26 / 8:36',12,W,600)
 r(158,750,129,32,16,'#FFFFFF22');t(174,766,'发条弹幕…',12,'#EDF1FB')
 bubble(315,766,True);icon('tune',360,766,20,W)
 r(18,798,354,3,2,'#FFFFFF55');progress=5 if idx==2 else 59;r(18,798,progress,3,2,pink);o(18+progress,799.5,5,W)
 r(142,829,106,4,2,W);end()
def arrow(x,y,d,c):
 g(x,y,1,f'');add(f'<g transform="rotate({d})">');p('M-9 0H9M2 -7L9 0 2 7',c,2.3);end();end()
def key(x,y,deg,direction,desc,alt=False):
 c='#057166' if alt else '#BB366B'
 o(x+16,y,16,'#CEF0EA' if alt else '#FFE0EB');arrow(x+16,y,deg,c);t(x+45,y,direction,14,c,700);t(x+92,y,desc,15,ink,550)
begin(1360,1380,'Bili听 · v0.9.0 竖屏播放交互设计')
add('<defs><clipPath id="screen"><rect width="390" height="844" rx="33"/></clipPath>')
grad('fade',[(0,'#060F21',.76),(.28,'#070F22',0),(.49,'#0A1023',0),(.77,'#080D1C',.82),(1,'#080B15',.98)])
for n,cols in enumerate([['#3C4475','#DB8383','#FFC585','#DC766E','#302F57'],['#0A1844','#425696','#BCBCE7','#4E88AD','#152947']]):
 grad('skyline'+str(n),[(0,cols[0],1),(.35,cols[1],1),(.54,cols[2],1),(1,cols[1],1)])
 grad('sea'+str(n),[(0,cols[3],1),(.49,cols[4],1),(1,cols[4],1)])
 add(f'<g id="view{n}">');landscape(n);end()
add('</defs>')
r(0,0,1360,1380,0,'#EEF1F7')
t(49,58,'竖屏播放',35,ink,750);t(1308,56,'Bili听     /     v0.9.0     ·     交互设计稿',16,sub,600,'end')
t(50,109,'上下滑动切换视频，左右滑动在推荐和作者主页之间切换。',17,sub)
t(1308,108,'箭头表示手指滑动方向',14,sub,500,'end')
for j,(title,caption) in enumerate([('推荐流','从当前作品进入'),('作者主页','继续播放同一条'),('作者的下一条','仅切换该作者的作品')]):
 x=50+j*435
 t(x,170,'0'+str(j+1),16,A if not j else '#057166',700);t(x+36,170,title,21,ink,700);t(x+389,170,caption,13,sub,500,'end')
 r(x,207,390,844,34,'#D3DAE6')
 g(x,201);render(lambda:screen(j),uid='abc'[j]);end()
 r(x,1073,390,170,19,W)
 for k,(a,d,s) in enumerate([[(90,'下滑','播放下一条推荐'),(-90,'上滑','播放上一条推荐'),(0,'右滑','进入海岸来信的主页')],[(90,'下滑','播放第 13 条作品'),(-90,'上滑','播放第 11 条作品'),(180,'左滑','回到原来的推荐视频')],[(90,'下滑','继续播放第 14 条作品'),(-90,'上滑','回到第 12 条作品'),(180,'左滑','回到原来的推荐视频')]][j]):
  key(x+19,1107+k*51,a,d,s,bool(j))
for j,deg in enumerate([0,90]):
 x=462.5+j*435;o(x,610,21,'#17243D');arrow(x,610,deg,W)
r(50,1272,1260,70,18,'#DFE5F0')
t(72,1307,'返回规则',16,ink,700);t(177,1307,'停留在同一作品时连续播放。切换过作者作品后，左滑返回推荐列表中原视频的离开位置。',15,sub)
raw=finish()
ids=set(re.findall('id="([^"]+)"',raw))
assert set(re.findall('(?:href="#|url[(]#)([a-zA-Z0-9]+)',raw))<=ids
dst=out/'BiliVideo-v0.9.0-portrait.svg'
dst.write_text(raw,'utf8')
print(dst,dst.stat().st_size)

