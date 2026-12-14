from pathlib import Path
base=Path(__file__).with_name('render-portrait-v12.py').read_text('utf-8-sig')
exec(base.split('begin(1360,1380')[0])
exec(Path(__file__).with_name('render-community-v11.py').read_text('utf-8-sig').split('def overview')[0])
icons['queueadd']='M3 5H18M3 10H14M3 15H10M17 12V22M12 17H22'
star='M12 2L15.1 8.3 22 9.3 17 14.2 18.2 21.1 12 17.9 5.8 21.1 7 14.2 2 9.3 8.9 8.3Z'
def portrait(j):
 screen(j)
 o(351,414,22,'#1019339C')
 g(338,401,26/24)
 p(star,pink if j else W,1.85,pink if j else 'none')
 end()
 add('<g stroke="#252039" stroke-width="2" paint-order="stroke" stroke-linejoin="round">')
 mid(351,447,'已收藏' if j else '收藏',11,W,650)
 end()
def detail():
 frame();icon('back',27,68);mid(195,68,'视频详情',17,'ink',700)
 add('<clipPath id="horizon"><rect y="94" width="390" height="220"/></clipPath><g clip-path="url(#horizon)"><use href="#view0" y="-170"/></g>')
 dan(20,120,'想在这里等一次日落',14);dan(240,154,'风声好治愈',14,'#FFE7B0')
 r(0,218,390,96,0,'url(#shade)');icon('pause',26,274,21,W);t(48,274,'1:26 / 8:36',12,W,600)
 bubble(272,274);icon('tune',318,274,20,W);icon('expand',364,274,21,W)
 r(16,299,358,3,2,'#FFFFFF70');r(16,299,60,3,2,pink);o(76,300.5,5,W)
 tabs();r(180,322,194,36,18,B);t(194,340,'发条弹幕…',13,'mut');icon('next',355,340,15,'mut')
 t(19,402,'去海边，听一场日落',22,'ink',750);t(20,437,'18.6 万播放    ·    1,286 条弹幕    ·    11-02',13,'mut')
 art(20,469,44,1,22);t(75,480,'海岸来信',16,'ink',650);t(75,503,'6.2 万粉丝',12,'mut')
 for x,ic in [(248,'queueadd'),(306,'head')]:
  o(x+22,491,22,'soft');icon(ic,x+22,491,23,'accent')
 icon('next',363,491,17,'mut')
 p('M20 536H370','line',1)
 t(20,569,'沿着海岸线走到灯塔，正好赶上落日。',15)
 t(20,596,'这一段留了海浪和风的原声。',15)
 r(18,631,354,159,17,'card','line');t(34,657,'热门评论',15,'ink',700);t(332,657,'查看全部',12,'accent',550,'end');icon('next',349,657,15,'accent')
 art(34,690,32,3,16);t(78,705,'栀子汽水',14,'ink',600);icon('like',299,705,16,'mut');t(314,705,'368',12,'mut')
 t(35,746,'01:26',14,'accent',600);t(83,746,'这阵风好像真的吹到了耳边。',14)
begin(1360,1250,'Bili听 · 竖屏收藏与视频简介 · 第二版')
exec(base[base.index("add('<defs><clipPath"):base.index("r(0,0,1360,1380")])
grad('shade',[(0,'#121428',0),(1,'#101224',.92)])
r(0,0,1360,1250,0,'#EEF1F7')
t(49,57,'竖屏收藏与视频简介',33,ink,750);t(1308,56,'Bili听     /     v0.9.0     ·     第二版',16,sub,600,'end')
t(50,105,'星标收藏到 B 站，列表加号将音频加入本地播放列表。',16,sub)
t(1308,105,'Android    /    390 × 844',14,sub,550,'end')
for j,(title,caption) in enumerate([('推荐流','未收藏'),('作者主页','已收藏'),('视频详情','简介')]):
 x=50+j*435
 t(x,161,'0'+str(j+1),15,A,700);t(x+36,161,title,20,ink,700);t(x+389,161,caption,14,sub,500,'end')
 r(x,195,390,844,32,'#D3DAE6')
 g(x,189);render(lambda:portrait(j) if j<2 else detail(),uid='abc'[j]);end()
 r(x,1061,390,139,19,W)
 if j<2:
  g(x+22,1082,1);p(star,A,1.8,A if j else 'none');end()
  t(x+59,1095,['收藏入口','收藏状态'][j],16,ink,700)
  t(x+22,1134,['点击评论上方的星标，选择 B 站收藏夹。','同一视频在推荐流和作者主页共享收藏状态。'][j],14,sub)
  t(x+22,1164,['确认后星标变为粉色实心。','再点星标可更换收藏夹或取消收藏。'][j],14,sub)
 else:
  for k,(ic,label) in enumerate([('queueadd','加入播放列表'),('head','只听音频')]):
   xx=x+42+k*192;o(xx,1102,20,'#FFE2ED');icon(ic,xx,1102,22,A);t(xx+31,1102,label,14,ink,650)
  t(x+22,1150,'两个按钮同为 44 × 44，间距 14。',14,sub)
  t(x+22,1175,'长按显示操作名称。',14,sub)
raw=finish()
assert set(re.findall('(?:href="#|url[(]#)([a-zA-Z0-9]+)',raw))<=set(re.findall('id="([^"]+)"',raw))
dst=out/'BiliVideo-v0.9.0-portrait-r2.svg'
dst.write_text(raw,'utf8')
print(dst,dst.stat().st_size)
