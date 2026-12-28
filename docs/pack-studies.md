# 随身包的炭笔图集

背包、个人装备、取物、柜台与分料簿共用[炭笔画法](../game/ui/charcoal.gd)。两张透明图集由内置 imagegen 生成，保留原始 PNG 与透明通道。按轮廓取样，也沿用[工位图集](workbench-studies.md)、[分料实物](../game/ui/bench_draw.gd)和原有货物原画。第一次显示物件时，Godot 将货物描在透明图层上并缓存。空格用深灰底，实际占格才铺冷灰纸。排线和颗粒跟着物件旋转，翻转营业牌时保留背面文字。占格沿用库存坐标，台扇两侧的凹口能放其他东西。

## 稀缺和成色

物品表没有独立稀有度。按来源和可再得性在显示层分四档，完整名单见 `rarity` 及同文件的分组。每档的排线间距和炭粒尺寸使用样稿像素。选中时补粗线和角标，与稀缺度无关。成色只读实物的品质分数，夜探中的待带出原料另显示带回后分数，放回原处不扣分。

| 来源 | 例子 | 排线间距 | 炭粒边长 |
| --- | --- | --- | --- |
| 常见补给 | 木板、螺丝、棉绳 | 14 | 4 |
| 工具、手作与特定货源 | 玻璃片、发条、线手套 | 11 | 3 |
| 限量旧件和专门制品 | 南风台扇、系缆手套 | 8 | 2 |
| 剧情原件及其改制 | 旧温室地契、星潮和其两种改制 | 5 | 1 |

## [旧货和设备原图](../game/art/pack_studies.png)

下列为首幅提示词的内容记录，保留取样次序和风格要求。

```text
Single square transparent game sprite atlas of sixteen realistic, isolated graphite and charcoal object studies. Exactly four columns by four rows, no borders or shared surfaces. Worn late-century harbor objects drawn with tactile near-black crosshatching and warm ivory chalk, clear silhouettes, legible at thumbnail size. Avoid colored highlights and simplified polygon art. No text or labels. Each isolated object centered in a separate cell.
Row 1: open vintage suitcase turntable with a vinyl record, metal desk fan, metal coil spring, analog tester with probes.
Row 2: wind-up mantel clock, dark sunglasses, old cloth dockworker cap, hand crank portable radio.
Row 3: closed worn ledger, old folded map, battered notebook with loose papers, open mechanical music box.
Row 4: wire coil on spool, partly wrapped bar of soap, old short fire axe, tied roll of oilskin.
```

## [随身物品和零件原图](../game/art/pocket_studies.png)

```text
Produce a single square TRANSPARENT game sprite atlas, 5 columns and 5 rows of completely separate tiny illustrations. Exactly TWENTY-FIVE cutout icons in a strict equally spaced 5 x 5 grid, every single isolated subject occupying only the center 70 percent of its own cell, clear generous margins. No outline around cells, no border, no paper under the objects, no panel, no heading, no text, no words, no numbers or labels. Transparent gaps are essential for individual cropping. Naturalistic, very detailed monochrome charcoal studies by a single skilled artist with opaque pale ivory chalk highlights and worn black pencil hatching. Soot and faintly warm bone-white palette only. Realistic forms, great clarity and instantly distinct silhouettes on worn late-century coastal harbor and salvage gear. No color, no glow, no gradients, no clip art, no shadows outside the objects. Fill every object with opaque drawing.
ROW ONE left to right: an old workman's leather shoulder satchel with buckle and leather strap folded on top, battered round dial wrist watch, vintage rectangular LCD wrist watch, ornate brass signet ring with black oval stone, scratched anchor identity dog tag hanging from a ring.
ROW TWO: tiny pocket transistor radio with a short antenna, old shipyard lapel pin of a ship in port with crossed anchors, open brass pocket compass with a needle, classic hurricane kerosene lantern with wire guard, tall metallic insulated thermos flask with metal mouth.
ROW THREE: wooden crate with diagonal braces, old stoppered glass bottle, an empty crumpled plastic water bottle without its cap, empty tin food can with open peeled lid, vintage portable water tester with small gauge and probes on bottom.
ROW FOUR: salvaged industrial valve fitting, large shiny steel hex nut, unlit oil lantern braided wick and its brass holder, two short hollow pipes, a sealed cylindrical tin with clamps on lid.
ROW FIVE: round vinyl record with pale circular label featuring tiny crescent emblem, antiquated music box player mechanism brass comb circuit board, miniature sailing ship inside a glass bottle, small first aid kit with cross and bandages, roll of dense insulating electrical tape.
```
