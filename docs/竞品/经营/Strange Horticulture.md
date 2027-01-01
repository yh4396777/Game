# Strange Horticulture｜把顾客的话、手里这件和书上的图放在一起

## 先看差别再做判断

00:13.18 柜口的人先提要求。00:22.26 中间打开一册书，花盆架还在上沿。00:31.35 书里的花形和右边盆栽并列，能直接比花心、花瓣和叶子。到 01:07.69 是打开的信封，01:16.78、01:25.86 又能在纸页旁看到两种轮廓相异的盆栽。不能把隔着几次切镜的植物都算成同一位客人要的那一盆。

[桌上鉴别](https://shared.akamai.steamstatic.com/store_item_assets/steam/apps/1574580/ss_bdf4e7e6ab970f19c95ae96896e9457a95dbdf65.1920x1080.jpg?t=1797512108)保留实物、图鉴、单张便笺和柜前客人。[确认后的标签](https://shared.akamai.steamstatic.com/store_item_assets/steam/apps/1574580/ss_d84ae4b75c238d5664a3bd4edfd74b0b687a1ce8.1920x1080.jpg?t=1797512108)给出辨认结果。选择前能查资料，交错以后能否收回、如何计损，静图和这几帧都未交代。

## 线索该让人走到哪里

[纸图与罗盘线索](https://shared.akamai.steamstatic.com/store_item_assets/steam/apps/1574580/ss_741db5d7020d737ea8aba278e95f7111d7ca8f6e.1920x1080.jpg?t=1797512108)把地貌、纸条和放大镜叠在桌上。发行页把按线索挑地方、带回新植物、认出用途写成一条因果。雾港宜在柜台让人看到老物件与单据的相同编号，夜里再凭仓门结构或招牌验证。纸图不发光标答案，也不让玩家按下去直达仓门。

## 两种长得一样的修理包

**已核**　[手记与纸图](../../review/纸图与手机交叉复查.md)只在取得后露出旧纸，收起回到来处。[柜台](../../../game/ui/sale_grid.gd)已经能按用料拦下错误的自动凑单。[混批用例](../../../game/tests/count_entry.gd)里一包用了麻布和铜片，普通货用了螺丝、铜线、布料。旧图 `sale-mixed` 只能看出货很像。

**现行实现与待测**　混料时用料跟着焦点变，同料不重复展开。当前用例先用键盘选普通包和特殊包，再用鼠标移回普通包，另查实物货架的朗读内容。`countsolo` 单跑已通过。可从 `sale-material-key`、`sale-material-mouse` 取景点复看，仍需让首次接客的人在落笔前指出特殊料。

## 取证范围

[官网](https://www.badviking.com/)和[Steam 发行页](https://store.steampowered.com/app/1574580/)可查玩法与配图。按[参考录像流程](../../reference-video.md)核对商店影片《Release Date Reveal Trailer》的本地无声画面流，109.03 秒，3271 帧，SHA-256 前十二位 `b843c66e760f`。时间码指抽帧位置，未试听或操作原作。
