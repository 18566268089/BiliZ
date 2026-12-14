from pathlib import Path
exec(Path(__file__).with_name('render-video-v10.py').read_text('utf-8-sig').split('for page in [0,1,2]:')[0])
icons.update(like='M3 10h4v11H3zM7 11l5-6V2q4 0 3 5l-1 3h6q2 0 1 3l-2 7q0 1-3 1H7',chat='M4 4h16q2 0 2 2v10q0 2-2 2h-9l-6 4v-4H4q-2 0-2-2V6q0-2 2-2Z',tune='M3 6h5m4 0h9M3 12h11m4 0h3M3 18h3m4 0h11M8 4h4v4H8zM14 10h4v4h-4zM6 16h4v4H6z',shrink='M9 3v6H3M15 3v6h6M9 21v-6H3M15 21v-6h6')
A='#D44079';I='#202239';M='#626C80';B='#F6F7FB';L='#E4E7EF';P='#FFDBE9'
def bubble(x,y,on=True):
 r(x-14,y-10,28,20,6,P if on else 'none',P if on else W,1.3);mid(x,y,'弹',13,'#80234D' if on else W,700)
 if not on:p(f'M{x-11} {y+12}l22-24',W,1.7)
def dan(x,y,s,size=15,col=W):
 add('<g stroke="#28223C" stroke-width="2.4" stroke-linejoin="round" paint-order="stroke" opacity=".94">');t(x,y,s,size,col,700);end()
def player(on=False):
 frame();icon('back',27,68);mid(195,68,'视频详情',17,'ink',700)
 thumb(0,94,390,0,0)
 if on:
  dan(27,118,'下班路上刚好听到');dan(255,119,'好温柔的风',15,'#FFEAB0');dan(129,149,'耳机党集合！');dan(15,188,'这段和声太美了',15,'#FFE1EE')
 r(0,224,390,90,0,'url(#shade)');icon('pause',25,279,21,W);t(48,279,'1:26 / 3:48',12,W,600)
 bubble(272,279,on);icon('tune',318,279,20,W);icon('expand',364,279,21,W)
 r(16,301,358,3,2,'#FFFFFF70');r(16,301,135,3,2,'#FF77AD');o(151,302,5,W)
def tabs(comment=False):
 r(0,314,390,52,0,'card');p('M0 366H390','line',1)
 for j,(x,s) in enumerate([(36,'简介'),(107,'评论')]):
  c='accent' if j==comment else 'mut';mid(x,340,s,16,c,700)
  if j==comment:r(x-12,360,24,3,2,c)
 t(129,339,'328',11,'mut',600)
def overview(on=False):
 player(on);tabs()
 if on:
  r(180,322,194,36,18,B);t(194,340,'发条弹幕…',13,'mut');icon('next',355,340,15,'mut')
 t(19,403,'城市晚风',23,'ink',750);t(20,438,'18.6 万播放    ·    1,286 条弹幕    ·    11-02',13,'mut')
 art(20,469,42,0,21);t(74,490,'晚风电台',16,'ink',650);pill(267,471,106,'只听音频','head')
 p('M20 535H370','line',1);t(20,568,'把江边的风、末班车和城市的灯光，',15);t(20,594,'录进这首黄昏时的歌里。',15)
 r(18,628,354,52,15,'card','line');icon('queue',43,654,21,'accent');t(65,654,'加入播放列表',15,'ink',600);icon('plus',346,654,18,'mut')
 r(18,703,354,89,16,'card','line');t(34,726,'热门评论',14,'ink',700);t(332,726,'查看全部',12,'accent',550,'end');icon('next',349,726,15,'accent')
 t(34,762,'01:26',14,'accent',600);t(81,762,'这里的和声好像风吹过江面。',14)
def user(y,i,name,when,likes,active=False):
 art(17,y-1,36,i,18);t(65,y+6,name,14,'ink',650)
 if not i:r(128,y-2,25,15,4,A);mid(140,y+5,'UP',10,W,700)
 t(65,y+28,when,11,'mut')
 icon('like',318,y+11,16,'accent' if active else 'mut');t(332,y+12,likes,12,'accent' if active else 'mut',600)
def parent(y):
 user(y,1,'栀子汽水','2 小时前','1,024',True);t(65,y+59,'01:26',15,'accent',650);t(112,y+59,'这里的和声好像风吹过江面。',15)
 t(65,y+86,'回复',12,'mut',550)
def compose(label):
 r(1,752,388,65,0,'card');p('M0 752H390','line',1)
 r(16,764,283,41,20,B);t(33,784,label,14,'mut')
 r(308,764,66,41,20,'soft');mid(341,784,'发送',14,'accent',650)
def comments():
 player(True);tabs(True)
 t(18,394,'全部评论',16,'ink',700);r(255,378,119,31,15,'line');r(257,380,58,27,14,'card');mid(286,393,'最热',13,'accent',650);mid(344,393,'最新',13,'mut')
 parent(429)
 r(64,533,309,69,12,'card');t(76,553,'晚风电台',13,'accent',650);t(134,553,'那天真的录到了江风！',13)
 t(76,580,'查看 26 条回复',13,'accent',600);icon('next',178,580,14,'accent')
 p('M65 618H372','line',1);user(640,3,'海盐冰川','昨天  22:10','368');t(65,699,'在末班车上听完，舍不得摘下耳机。',15);t(65,727,'回复',12,'mut')
 compose('写下你的评论…')
def replies():
 player(True);r(0,314,390,436,0,'card');icon('back',26,340,20);t(50,340,'回复  26',16,'ink',700);icon('close',360,340,20,'mut')
 p('M0 365H390','line',1);parent(386);r(0,491,390,8,0,B)
 user(520,0,'晚风电台','1 小时前','582');t(65,577,'那天真的录到了江风！',15);t(65,605,'回复',12,'accent',600)
 p('M65 622H370','line',1);user(643,2,'小橘灯','35 分钟前','36');t(65,699,'回复',14,'mut');t(99,699,'@晚风电台',14,'accent');t(181,699,'难怪这么有画面感！',14);t(65,725,'回复',12,'mut');compose('回复 @晚风电台')
def options():
 player(True);r(0,314,390,506,0,'card');r(173,324,44,4,2,'line');t(18,355,'弹幕设置',19,'ink',700);t(306,355,'恢复默认',13,'mut',500,'end');t(370,355,'完成',15,'accent',700,'end')
 for i,(s,n,f) in enumerate([('不透明度','85%',.85),('显示区域','上半屏',.5),('字号','标准',.5),('滚动速度','1.0×',.45)]):
  y=407+i*54;t(18,y,s,14);r(108,y-2,187,4,2,'line');r(108,y-2,187*f,4,2,'accent');o(108+187*f,y,8,'accent');o(108+187*f,y,3,W);t(370,y,n,13,'accent',650,'end')
 p('M18 600H372','line',1);t(18,632,'显示类型',15,'ink',650)
 for j,s in enumerate(['滚动','顶部','底部']):
  x=18+121*j;r(x,656,111,36,12,'soft' if j!=2 else B);mid(x+55,674,s,14,'accent' if j!=2 else 'mut',600)
  if j!=2:icon('check',x+24,674,14,'accent')
 t(18,730,'屏蔽关键词',15,'ink',650);t(344,730,'2 个',13,'mut',500,'end');icon('next',364,730,17,'mut')
 for j,s in enumerate(['剧透','求关注','添加']):
  x=[18,106,209][j];w=[79,94,78][j];r(x,755,w,33,16,B);t(x+13,771,s,13,'mut' if j<2 else 'accent');icon('close' if j<2 else 'plus',x+w-17,771,14,'mut' if j<2 else 'accent')
def wide():
 add('<clipPath id="wide"><rect width="844" height="390" rx="28"/></clipPath><g clip-path="url(#wide)">')
 thumb(0,-42,844,0,0);r(0,240,844,150,0,'url(#shade)');add('<g transform="translate(844 90) rotate(180)">');r(0,0,844,90,0,'url(#shade)');end()
 icon('back',32,34,24,W);t(66,34,'城市晚风',18,W,700);icon('head',710,34,20,W);t(729,34,'只听音频',14,W,600);icon('tune',810,34,23,W)
 dan(68,89,'下班路上刚好听到',20);dan(396,82,'好温柔的风',20,'#FFEAB0');dan(675,112,'循环第十遍',20)
 dan(217,132,'耳机党集合！',20);dan(48,174,'这段和声太美了',20,'#FFE1EE');dan(527,156,'想念家乡的江边了',20)
 r(28,303,788,4,2,'#FFFFFF66');r(28,303,297,4,2,'#FF77AD');o(325,305,6,W);icon('pause',39,344,26,W);t(68,344,'1:26 / 3:48',15,W,600)
 r(281,324,284,40,20,'#FFFFFF30');t(301,344,'发条弹幕…',15,W);icon('next',544,344,18,W);bubble(695,344);icon('chat',750,344,21,W);icon('shrink',806,344,24,W);r(353,380,138,4,2,W);end()
blocks=[(overview,'视频详情','点「评论」或热门评论卡片，展开评论区。'),(comments,'评论区','切换最热与最新，点时间戳跳到对应片段。'),(replies,'楼中楼','回复时显示对方昵称，返回后保留评论位置。'),(lambda:overview(True),'弹幕播放','点「弹」开关弹幕，点右侧滑杆打开设置。'),(options,'弹幕设置','调节时实时预览，点「完成」保存偏好。'),(wide,'横屏全屏','点气泡从右侧展开评论，退出全屏后保留进度和弹幕设置。')]
for page in range(2):
 width,height=[(1350,1160),(915,1630)][page];begin(width,height,'Bili听 v0.8.0 · 评论与弹幕');scenes()
 r(0,0,width,height,0,'#E9EDF5')
 t(44,54,['边看边聊','画面上的弹幕'][page],32,I,750);t(width-44,54,'Bili听   /   v0.8.0      ·      0'+str(page+1)+'  /  02',16,M,650,'end')
 t(45,99,['视频固定在上方，切换评论和回复时继续播放。','竖屏和横屏共用同一套显示偏好。'][page],16,M)
 t(width-44,99,'交互设计稿   ·   示例数据',13,M,500,'end')
 for j in range(3):
  n=3*page+j;fn,title,note=blocks[n];x=45+j*435 if n!=5 else 36;y=191 if n!=5 else 1160
  t(x,y-43,'0'+str(n+1),15,A,700);t(x+34,y-43,title,19,I,700)
  g(x,y);render(fn,uid='abcdef'[n]);end()
  t(x+2,y+(877 if n!=5 else 421),note,14,M)
 if not page:t(47,1120,'发送、回复和点赞需登录，实际可用性取决于账号及接口权限。',13,M)
 raw=finish()
 assert set(re.findall('(?:href="#|url[(]#)([a-zA-Z0-9]+)',raw))<=set(re.findall('id="([^"]+)"',raw))
 dst=out/('BiliVideo-v0.8.0-'+['comments','danmaku'][page]+'.svg');dst.write_text(raw,'utf8');print(dst,dst.stat().st_size)

