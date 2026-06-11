豆比魔城 The Curse of Black King — Godot 4.6 專案框架
=====================================================

【安裝方式】
1. 把這個壓縮檔的「全部內容」解壓到你的專案資料夾：
      E:\Godot\Duobi Devil Castle V1
   解壓後該資料夾裡應該直接看到 project.godot、autoload\、scenes\、assets\
   （注意：是把 zip 裡的東西放進去，不要多包一層資料夾）

2. 用 Godot 4.6.3 開啟該專案。第一次開啟時 Godot 會自動匯入圖片與字型
   （會跑一下進度條，屬正常）。

3. 按右上角播放鍵（或 F5）即可遊玩。

【操作】
- 滑鼠按住手牌往上拖：
    · 攻擊/指定類卡牌 → 拖到「敵人身上」放開，箭頭變綠色代表可命中。
    · 防禦/補牌/增益類卡牌 → 拖到手牌區上方任意處放開即可施放。
- 右側「結束回合」按鈕：換敵人行動。

【目前已完成（框架）】
- 完整戰鬥引擎：能量、護甲、喵力、連擊(每4點+1能量)、燃燒、冰凍(疊5暈眩)、瘟疫、各種卡牌效果。
- 40+ 張卡牌、12 種敵人、20 層樓、Boss(黑死之王)專屬意圖與瘟疫機制。
- 拖曳指定敵人、回合流程、戰鬥勝利三選一獎勵、下一層、失敗/通關結局。
- 玩家圖、12 敵人圖、背景圖、繁體中文字型皆已內建。

【之後可慢慢補的圖形】
- 卡牌底圖：scenes/Card.tscn 的 $Art（TextureRect）目前留空，可放卡面圖。
- 敵人/玩家：assets/enemies/enXX.png、assets/char/player.png 直接覆蓋即可。
- 背景：assets/bg/ 內的 png；關卡對應在 autoload/GameData.gd 的 STAGES.bg。
- 動畫：玩家/敵人目前是單張圖，sprite sheet 動畫可日後加 AnimatedSprite。

【檔案結構】
  project.godot           專案設定（自動載入、視窗、預設字型）
  autoload/GameData.gd    卡牌/敵人/關卡 資料庫（要加內容改這裡）
  autoload/Game.gd        一場冒險的狀態（生命、牌庫、樓層）
  scenes/Main.*           畫面流程（開場→戰鬥→獎勵→結局）
  scenes/Combat.*         戰鬥場景與引擎
  scenes/Card.*           可拖曳卡牌
  scenes/Enemy.*          敵人單位
  assets/                 圖片與字型
