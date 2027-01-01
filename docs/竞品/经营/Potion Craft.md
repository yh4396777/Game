# Potion Craft｜秤盘上的一瓶药，还没卖出去

## 看哪只手在动

00:02.14 研钵里的绿料、杵和锅都在画面下沿。00:06.88 看得到风箱、炉火与锅沿。00:11.63 换到园子，右边仍留材料栏，00:16.37 回到桌边，钵里已换了一种料。发行页说明研碎程度和搅拌会影响配制，单看抽帧无法量出每次研磨推进多少。

00:21.12 和 00:25.86 同一组客人在秤旁，药瓶落在盘上，旁边仍能选交货或讲价。[来客与秤](https://shared.akamai.steamstatic.com/store_item_assets/steam/apps/1210320/ss_594f4f435a27c625e0f5c8d3603883c9e293b967.1920x1080.jpg?t=1793194728)、[讲价条](https://shared.akamai.steamstatic.com/store_item_assets/steam/apps/1210320/ss_8f4f9d55123855952e4c83710b6801f6ffab1965.1920x1080.jpg?t=1793194728)能把摆货、定价、交货分开看。反悔的把握只到画面中另有结束交谈的选项。已经加进锅里的料能否全退没有证据。

## 把路线画在手上

[制药桌的路线](https://shared.akamai.steamstatic.com/store_item_assets/steam/apps/1210320/ss_a5197ad5bb35e9899c9e751820cdb9dbc0ceb308.1920x1080.jpg?t=1793194728)从瓶子朝目标绕过去，工具、材料和路线在同一眼内。[花园](https://shared.akamai.steamstatic.com/store_item_assets/steam/apps/1210320/ss_f447d0b33536c3c8137eff3fd21be5126955c8b3.1920x1080.jpg?t=1793194728)负责来料，[地下装置](https://shared.akamai.steamstatic.com/store_item_assets/steam/apps/1210320/ss_a0c1d496af8071557b72dae3dc3f7c01aa9d9c0a.1920x1080.jpg?t=1793194728)靠不同容器的接法提出新问题。房间教玩家在哪里找东西，桌面才决定如何加工。雾港应保留二楼灯、炉口和一楼理货台各自的用途。夜探不照抄配方虚线，以免提前交代未知岔路。

## 炉前能退到哪一步

**已核**　[投料与补货测试](../../../game/tests/production_ui.gd)先做一轮面包，亲手取出后才给设定补货的机会。[挂在机器上的纸牌](../../../game/ui/stock_slip.gd)起初留空，填一件低于一批时不擅自补到两件，撤回再来仍是空白。开工后再看 `production-active`，摘牌会停掉以后补货，本批料不退，做完来托盘取。

**待核**　手动投料和补货牌连着用时，选中、放回和正在消耗这三种状态能否从袋口和材料本身读出。关提示再试，手已松开时不能仍像抓着一件料。

## 取证范围

[官网](https://www.potioncraft.com/)和[Steam 发行页](https://store.steampowered.com/app/1210320/)可查玩法与配图。按[参考录像流程](../../reference-video.md)核对商店影片《Early Access Release Trailer》的本地无声画面流，56.95 秒，3417 帧，SHA-256 前十二位 `092127323a56`。时间码指抽帧位置，未试听或操作原作。
