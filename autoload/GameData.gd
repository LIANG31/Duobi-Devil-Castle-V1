extends Node
## 全域靜態資料庫：卡牌、敵人、關卡。對應 HTML 原型的 CardDB / EnemyDB / Stages。
## 之後要新增卡牌或敵人，只要在這裡加一筆即可。

# 流派顏色（卡牌底色與傷害數字色）
const COLOR_MAP := {
	"basic":  Color("0ea5e9"),  # 藍 基礎
	"attack": Color("ea580c"),  # 橙 攻擊
	"skill":  Color("16a34a"),  # 綠 技能
	"rare":   Color("9333ea"),  # 紫 稀有
}

# 初始牌組
const INIT_DECK := ["A01","A01","A02","A02","A03","A04","A04","A05","A06","A06","A08","A09"]

# 戰利品卡池（戰鬥勝利後可三選一）
const REWARD_POOL := [
	"R01","R02","R03","R04","R05","R06","R07","R08","R09","R10","R11","R12",
	"R13","R14","R15","R16","R17","R18",
	"G01","G02","G03","G04","G05","G06","G07","G08","G09",
	"P01","P02","P03","P04","P05","P06","P07","P08","P09"
]

# ───────────────────────── 卡牌資料 ─────────────────────────
# type: basic / attack / skill / rare
# 可用欄位: cost, dmg, multiDmg(minHit,maxHit), aoe, block, heal, draw,
#           dot(+dotType:"burn"/"freeze"), stun, randomStun, buffMeow, selfDmg,
#           energyBuff, exhaust, 以及各種 id 專屬效果（見 Combat.gd）
const CARD_DB := {
	# ── 基礎牌 (藍) ──
	"A01": {"id":"A01","name":"貓飛踢","cost":1,"type":"basic","dmg":4,"desc":"傷害4點，每有1喵力，則+2攻擊"},
	"A02": {"id":"A02","name":"危機感應","cost":1,"type":"basic","draw":3,"meowOnSpecialDraw":1,"desc":"抽3張牌，若抽到特殊牌，+1貓力"},
	"A03": {"id":"A03","name":"貓撞擊","cost":2,"type":"basic","aoe":true,"dmg":5,"selfDmg":2,"desc":"全體傷害5點、自己傷害2點，若1層喵力，則+8攻擊"},
	"A04": {"id":"A04","name":"貓爪","cost":1,"type":"basic","multiDmg":true,"minHit":1,"maxHit":5,"dmg":2,"desc":"傷害2點、隨機攻擊1到5次"},
	"A05": {"id":"A05","name":"哈氣","cost":1,"type":"basic","block":3,"draw":1,"meowOnSpecialDraw":1,"desc":"+3護甲，抽1張牌，若抽到特殊牌，+1貓力"},
	"A06": {"id":"A06","name":"躲藏","cost":1,"type":"basic","block":5,"desc":"獲得5護甲"},
	"A07": {"id":"A07","name":"凝視","cost":1,"type":"basic","buffMeowRand":[0,1],"desc":"隨機增加0~1喵力"},
	"A08": {"id":"A08","name":"火之爪","cost":1,"type":"basic","dmg":4,"dot":1,"dotType":"burn","block":1,"desc":"傷害4，附加1燃燒，獲得1護甲"},
	"A09": {"id":"A09","name":"冰之牙","cost":1,"type":"basic","aoe":true,"multiDmg":true,"dmg":2,"minHit":1,"maxHit":5,"dot":1,"dotType":"freeze","desc":"全體隨機傷害2點1～5次，附加1冰凍"},

	# ── 攻擊牌 (橙) ──
	"R01": {"id":"R01","name":"利爪出動","cost":2,"type":"attack","desc":"1回合傷害×2倍"},
	"R02": {"id":"R02","name":"辣椒毛球","cost":0,"type":"attack","dot":5,"dotType":"burn","desc":"附加5燃燒"},
	"R03": {"id":"R03","name":"冰沙甩尾","cost":2,"type":"attack","aoe":true,"dmg":4,"multiDmg":true,"minHit":1,"maxHit":3,"randomStun":1,"desc":"全體隨機傷害4點1～3次，隨機暈眩1名敵人"},
	"R04": {"id":"R04","name":"貓咪暴走","cost":3,"type":"attack","multiDmg":true,"dmg":2,"minHit":3,"maxHit":10,"aoe":true,"killMeow":1,"desc":"全體隨機傷害2點，攻擊3～10次，若擊敗敵人+1貓力"},
	"R05": {"id":"R05","name":"魚骨飛鏢","cost":2,"type":"attack","aoe":true,"multiDmg":true,"dmg":2,"minHit":1,"maxHit":5,"repeatChance":0.25,"desc":"全體傷害2點，1~5次，25%機率重複攻擊1次"},
	"R06": {"id":"R06","name":"貓薄荷狂熱","cost":2,"type":"attack","drawDmg":2,"desc":"隨機抽1~5張牌，依抽到牌數乘於2點給於敵人傷害"},
	"R07": {"id":"R07","name":"九命連斬","cost":2,"type":"attack","multiDmg":true,"dmg":1,"minHit":1,"maxHit":18,"heal":5,"desc":"隨機攻擊1~18點，回復5HP"},
	"R08": {"id":"R08","name":"火焰毛球","cost":3,"type":"attack","dmg":10,"dot":5,"dotType":"burn","desc":"傷害10，附加5燃燒"},
	"R09": {"id":"R09","name":"極凍肉球","cost":1,"type":"attack","aoe":true,"dmg":3,"multiDmg":true,"minHit":1,"maxHit":3,"dot":1,"dotType":"freeze","desc":"全體傷害3，1～3次，附加1冰凍"},
	"R10": {"id":"R10","name":"殘影亂舞","cost":2,"type":"attack","multiDmg":true,"dmg":2,"minHit":1,"maxHit":10,"block":5,"desc":"造成2點傷害1～10次，加5裝甲"},
	"R11": {"id":"R11","name":"火烤魚乾","cost":2,"type":"attack","aoe":true,"dmg":5,"dot":5,"dotType":"burn","heal":5,"desc":"全體傷害5點、附加5燃燒、回復5HP"},
	"R12": {"id":"R12","name":"火山噴毛","cost":3,"type":"attack","aoe":true,"dot":15,"dotType":"burn","desc":"全體敵人附加15燃燒"},
	"R13": {"id":"R13","name":"喵喵拳","cost":1,"type":"attack","multiDmg":true,"dmg":2,"minHit":2,"maxHit":6,"freeIfSpecial":true,"desc":"傷害2點，隨機攻擊2~6次，若本回合已有打出特殊牌：消耗變0"},
	"R14": {"id":"R14","name":"連環貓拳","cost":2,"type":"attack","multiDmg":true,"dmg":3,"meowHits":true,"desc":"傷害3點，乘上每層喵力+2次數的傷害"},
	"R15": {"id":"R15","name":"一擊貓拳","cost":2,"type":"attack","dmg":10,"desc":"10點傷害，若每擁有1層喵力，則+10攻擊"},
	"R16": {"id":"R16","name":"冰凍炸毛","cost":2,"type":"attack","aoe":true,"dmg":3,"multiDmg":true,"minHit":1,"maxHit":5,"randFreeze":[1,2],"desc":"全體隨機3傷害1~5次，對敵方全體隨機附加1～2冰凍"},
	"R17": {"id":"R17","name":"挖貓沙","cost":2,"type":"attack","aoe":true,"dmg":3,"buffMeow":1,"desc":"全體3點傷害，獲得1喵力"},
	"R18": {"id":"R18","name":"火焰甩尾","cost":2,"type":"attack","aoe":true,"dmg":5,"bonusIfBurn":5,"desc":"全體傷害5，若有燃燒則+5攻擊"},

	# ── 技能牌 (綠) ──
	"G01": {"id":"G01","name":"舒服午睡","cost":1,"type":"skill","heal":5,"block":5,"desc":"恢復5點HP，獲得5護甲"},
	"G02": {"id":"G02","name":"貓咪哈欠","cost":1,"type":"skill","stun":true,"dot":1,"dotType":"freeze","desc":"敵方一人暈眩，附加1冰凍"},
	"G03": {"id":"G03","name":"可愛大眼睛","cost":1,"type":"skill","block":10,"desc":"本回合護甲+10，連續2回合"},
	"G04": {"id":"G04","name":"貓抓板","cost":1,"type":"skill","draw":3,"buffMeow":1,"desc":"抽3張牌，獲得1喵力"},
	"G05": {"id":"G05","name":"罐罐時間","cost":2,"type":"skill","heal":5,"draw":1,"energyOnSpecialDraw":3,"desc":"恢復5HP，抽1張牌，若抽到特殊牌，恢復增加3能量"},
	"G06": {"id":"G06","name":"貓薄荷","cost":1,"type":"skill","drawRand":[1,3],"energyOnSpecialDraw":2,"desc":"抽1~3張牌，若抽到特殊牌，恢復增加2能量"},
	"G07": {"id":"G07","name":"幸運鈴鐺","cost":2,"type":"skill","draw":3,"stunOnSpecialDraw":true,"desc":"抽3張牌，若抽到特殊牌，全體敵人暈眩1回合"},
	"G08": {"id":"G08","name":"興奮喵喵","cost":2,"type":"skill","buffMeow":3,"draw":1,"meowOnSpecialDraw":2,"desc":"獲得3喵力，抽1張牌，若抽到特殊牌，獲得2喵力"},
	"G09": {"id":"G09","name":"沙發打滾","cost":2,"type":"skill","heal":5,"block":5,"stun":true,"desc":"恢復5點HP，獲得5護甲，敵方一人暈眩"},

	# ── 稀有牌 (紫) ──
	"P01": {"id":"P01","name":"九命怪貓","cost":0,"type":"rare","buffP01":true,"energyBuff":9,"buffMeow":3,"draw":3,"exhaust":true,"desc":"死亡時改為保留1HP，獲得9能量，3喵力，並立即抽3張牌"},
	"P02": {"id":"P02","name":"時空貓洞","cost":0,"type":"rare","extraTurnAnim":true,"exhaust":true,"desc":"立即再行動一次，本回合+3能量"},
	"P03": {"id":"P03","name":"超級罐罐","cost":3,"type":"rare","healPct":0.2,"energyBuff":9,"exhaust":true,"desc":"恢復20%生命值，獲得9能量"},
	"P04": {"id":"P04","name":"喵神祝福","cost":3,"type":"rare","freeCards":true,"exhaust":true,"desc":"本回合所有卡牌能量消耗變0"},
	"P05": {"id":"P05","name":"貓咪軍團","cost":2,"type":"rare","kittenArmy":true,"exhaust":true,"desc":"召喚小貓軍團，攻擊隨機敵人3點10次，敵方獲得5燒傷、5冰凍，我方5喵力"},
	"P06": {"id":"P06","name":"無限貓薄荷","cost":0,"type":"rare","draw":5,"energyOnDraw":true,"exhaust":true,"desc":"抽5張牌，本回合每抽1張牌，恢復1能量"},
	"P07": {"id":"P07","name":"喵星人降臨","cost":3,"type":"rare","randomDmgMin":10,"randomDmgMax":40,"exhaust":true,"desc":"造成全部敵人，隨機10~40點總傷害"},
	"P08": {"id":"P08","name":"喵神審判","cost":3,"type":"rare","stunAll":true,"stunTurns":2,"exhaust":true,"desc":"全體敵人暈眩2回合"},
	"P09": {"id":"P09","name":"終焉喵炮","cost":3,"type":"rare","burnDetonate":9,"exhaust":true,"desc":"若敵人有燒傷，造成燒傷×9點，最高99點傷害"},
}

# ───────────────────────── 敵人資料 ─────────────────────────
const ENEMY_DB := {
	"EN01": {"id":"EN01","name":"烏鴉馬伕","hp":15,"minAtk":2,"maxAtk":5,"talks":["流浪漢，你來到不該來的地方了！","嘎哈哈哈！我的馬車只載死人！","讓我送你前往永夜的終點站吧！"]},
	"EN02": {"id":"EN02","name":"巴吉度守衛","hp":15,"minAtk":2,"maxAtk":6,"talks":["我的鼻子聞得到恐懼，也聞得到午餐。","如果你願意自己回地牢，我們都能省點力氣。","等等……員工手冊裡沒寫會遇到這種事啊！","城主說要守護古堡。我以為是看門，不是送命。","其實大門鑰匙一直插在門上。老實說……我也不知道自己在守什麼。"]},
	"EN03": {"id":"EN03","name":"企鵝修士","hp":20,"minAtk":2,"maxAtk":4,"talks":["願鮮血洗淨你的罪孽。","黑暗之神正在注視著你。","跪下懺悔吧，凡人！","地牢深處的亡魂正在呼喚你的名字。","死亡不是終結，而是永恆服役的開始。"]},
	"EN04": {"id":"EN04","name":"蜥蜴人鬥士","hp":30,"minAtk":4,"maxAtk":8,"talks":["你的頭骨值得掛在我的戰利品牆上！","嘶嘶……讓我看看你的血是什麼顏色！","我曾徒手撕裂好幾個你這種獵人！","來吧！別讓我失望！","弱者只配成為怪物的晚餐！"]},
	"EN05": {"id":"EN05","name":"河馬廚師","hp":30,"minAtk":4,"maxAtk":10,"talks":["今晚的主菜終於自己送上門了！","你的肉看起來相當鮮嫩！","地牢裡的貴族們正等著享用你呢！","哈哈哈！我該把你燉成濃湯還是做成肉排？","別亂動，我的菜刀可是很鋒利的！"]},
	"EN06": {"id":"EN06","name":"兔子侍女","hp":10,"minAtk":4,"maxAtk":10,"talks":["客人，請讓我為您準備永眠的床鋪。","城堡主人不喜歡不請自來的訪客。","您的血跡會弄髒地毯的。","真可惜，今晚又得清理屍體了。","請保持安靜，其他客人正在沉睡。"]},
	"EN07": {"id":"EN07","name":"孔雀裁縫","hp":50,"minAtk":4,"maxAtk":10,"talks":["我需要染紅的毛皮來縫製美麗的衣裳!!","你的皮膚紋理真是完美！","讓我量量尺寸吧，死人通常不會反抗。","血紅色永遠是最優雅的顏色。","哈哈哈！你的遺體會成為最傑出的作品！"]},
	"EN08": {"id":"EN08","name":"橘貓法師","hp":30,"minAtk":5,"maxAtk":10,"talks":["喵哈哈哈！你的靈魂將成為我的收藏品！","別擔心，變成骷髏其實不太痛。","黑暗魔法已經鎖定你了！","讓我把你變成地牢裡的新僕從吧！","我最喜歡研究活體解剖魔法了！"]},
	"EN09": {"id":"EN09","name":"山羊書記官","hp":60,"minAtk":4,"maxAtk":10,"talks":["名冊上沒有你的名字，你今天必定無法離開!","你的名字已經登記在亡者簿冊上了。","抵抗毫無意義，命運早已簽署。","城主大人的命令高於一切。","讓我用你的鮮血蓋下最後的印章吧。"]},
	"EN10": {"id":"EN10","name":"魔狼鐵衛","hp":50,"minAtk":4,"maxAtk":10,"talks":["到此為止了，迷途者。你沒有資格面見城主大人。","迷途者，你不是第一個挑戰我的人。","沒有任何人能突破這道防線！","退下吧，否則我將親手撕碎你！","你的勇氣值得敬佩，但毫無意義。"]},
	"EN11": {"id":"EN11","name":"魔城城主","hp":100,"minAtk":4,"maxAtk":10,"isMidBoss":true,"talks":["歡迎來到我的城堡，愚蠢的迷途者!","數百年來，你不是第一個挑戰我的人。","你的鮮血將為我的生命增添力量。","跪下吧，生畜！見證真正的黑暗！","愚蠢你將會埋葬在此地！"]},
	"EN12": {"id":"EN12","name":"黑死之王","hp":200,"minAtk":5,"maxAtk":10,"isBoss":true,"talks":["哈哈哈哈……先治好你的傷吧。","我討厭病死的獵物，那樣太無趣了。","他們稱我為災厄、稱我為瘟疫、稱我為死亡。","你知道嗎？恐懼的氣味，比鮮血更加香甜。","當第一個人咳出黑血時，末日便已降臨。"]},
}

# ───────────────────────── 關卡資料 ─────────────────────────
# bg: 背景圖鍵值（對應 assets/bg/ 內檔名，無對應則用預設地牢）
# enemies: 該層可能出現的敵人池； fixedEnemy: 固定單一敵人（菁英/王）
const STAGES := [
	{"id":1,"name":"荒蕪吊橋","lore":"狂風撕扯著腐朽的繩索，橋下是看不見底的黑暗深淵。魔城就在前方。","bg":"s01","color":"e0e0e0","enemies":["EN01","EN02"]},
	{"id":2,"name":"枯死馬廄","lore":"空蕩的馬廄瀰漫著腐草氣味，斷裂的韁繩仍在輕輕晃動，彷彿有看不見的坐騎正在低鳴。","bg":"s02","color":"d4e157","enemies":["EN02","EN01"]},
	{"id":3,"name":"沉重門廳","lore":"巨大的鐵門在身後緩緩關閉。伴隨轟鳴回音，你已踏入魔城真正的領域。","bg":"s03","color":"bcaaa4","enemies":["EN02","EN01"]},
	{"id":4,"name":"薔薇接待廳","lore":"枯萎的黑色薔薇爬滿牆壁，殘破的紅毯通往深處，昔日的華麗只剩詭異。","bg":"s04","color":"f48fb1","enemies":["EN06","EN02"]},
	{"id":5,"name":"雕像長廊","lore":"石像佇立兩側，冰冷的目光緊盯著你。每當夜深時，牠們會悄悄改變位置。","bg":"s05","color":"cfd8dc","fixedEnemy":"EN04"},
	{"id":6,"name":"褪色宴會廳","lore":"長桌上覆蓋厚厚灰塵，腐爛的餐點早已辨不出原貌。彷彿宴會的賓客才剛離席不久。","bg":"s06","color":"ffe082","enemies":["EN06","EN02","EN04"]},
	{"id":7,"name":"灰燼廚房","lore":"爐火早已熄滅，焦黑鍋具散落四處。空氣中仍殘留著某種焦臭味。","bg":"s07","color":"ffab91","enemies":["EN05","EN06"]},
	{"id":8,"name":"塵封侍從房","lore":"潮濕的石牆滲出水珠，破碎酒桶倒臥陰影之中。黑暗深處傳來低沉的咀嚼聲。","bg":"s08","color":"b39ddb","enemies":["EN06","EN02","EN01"]},
	{"id":9,"name":"禮拜堂","lore":"破碎彩窗灑下慘白月光。神像低垂著頭，似乎不願注視這座被詛咒的城堡。","bg":"s09","color":"fff59d","enemies":["EN03"]},
	{"id":10,"name":"鐵血兵營","lore":"殘缺兵器掛滿牆壁，生鏽盔甲依然整齊排列，等待永遠不會到來的出征命令。","bg":"s10","color":"ef9a9a","fixedEnemy":"EN10"},
	{"id":11,"name":"潮鳴地牢","lore":"冰冷水滴從天花板落下，遠方傳來鎖鏈拖行的聲響，彷彿囚犯仍在黑暗中掙扎。","bg":"s11","color":"80deea","enemies":["EN02","EN06","EN07"]},
	{"id":12,"name":"靜默書記室","lore":"羽毛筆停在泛黃羊皮紙上，未完成的紀錄已塵封數百年，卻像有人剛剛離開座位。","bg":"s12","color":"ce93d8","enemies":["EN09"]},
	{"id":13,"name":"遺忘檔案庫","lore":"堆積如山的古老卷宗記載著無數秘密。那些被遺忘的名字，正在黑暗中等待被喚醒。","bg":"s13","color":"bcaaa4","enemies":["EN09"]},
	{"id":14,"name":"城主寢室","lore":"華麗帷幕隨風輕擺，巨大的床鋪空無一人。空氣中卻殘留著主人的氣息。","bg":"s14","color":"f48fb1","enemies":["EN07","EN06","EN10"]},
	{"id":15,"name":"鍍金更衣間","lore":"鑲金鏡面映照出扭曲倒影，華服掛滿牆面，彷彿仍在等待主人盛裝赴宴。","bg":"s15","color":"ffe082","fixedEnemy":"EN07"},
	{"id":16,"name":"盤旋石階","lore":"無盡石階向上延伸，蜿蜒沒入黑暗。每踏出一步，都能聽見回音在塔內徘徊。","bg":"s16","color":"b0bec5","enemies":["EN10"]},
	{"id":17,"name":"永夜尖塔","lore":"這裡距離天空最近，卻看不見一絲曙光。濃厚烏雲永遠籠罩著魔城上空。","bg":"s17","color":"9fa8da","enemies":["EN08"]},
	{"id":18,"name":"星蝕魔導室","lore":"古老法陣仍散發幽藍微光，失控的魔力在空氣中流竄，扭曲著現實與夢境。","bg":"s18","color":"81d4fa","enemies":["EN08"]},
	{"id":19,"name":"城主王座","lore":"巨大的王座矗立於黑暗盡頭。無數挑戰者曾來到此地，卻從未有人真正離開。","bg":"s19","color":"ffab91","fixedEnemy":"EN11"},
	{"id":20,"name":"魔城天台","lore":"暴風席捲整座魔城，猩紅月光照耀著最後的戰場。秘密即將終結。","bg":"s20","color":"ff5252","fixedEnemy":"EN12"},
]

func get_card(id: String) -> Dictionary:
	return (CARD_DB[id] as Dictionary).duplicate(true)

func get_enemy(id: String) -> Dictionary:
	return (ENEMY_DB[id] as Dictionary).duplicate(true)

func type_color(t: String) -> Color:
	return COLOR_MAP.get(t, Color.WHITE)
