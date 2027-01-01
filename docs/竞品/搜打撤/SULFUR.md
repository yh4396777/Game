# SULFUR｜一眼看出哪样东西最占地方

邻近对照 · 携行损失、实物格位和烹调组合　[发行方说明和实机图](https://store.steampowered.com/app/2124120/)

## 先看形状再读数字

[装备和存货同屏](https://shared.akamai.steamstatic.com/store_item_assets/steam/apps/2124120/ss_6a4189c456f0f3aa02348d7fe3fb15a3502a4eed.1920x1080.jpg?t=1796806132)，左边的衣服、鞋和帽子都落在人形位置，随身格里有一把横放的短枪，右侧长枪几乎占满一排。饮料瓶、杯子和整份食物不必都塞进同样大小的方框。物件周围统一的暗色空隙，足以让人分清两个并排放的杯子。枪的性能只写在当前那一件旁边。

在[镇内交易图](https://shared.akamai.steamstatic.com/store_item_assets/steam/apps/2124120/ss_3a001bb940be5e3f59ada04744096de2368df9b3.1920x1080.jpg?t=1796806132)，人物一侧仍然用原来的排列。右侧是购物车记号和商店的物品，鼠标下的笔记本电脑占了数格，旁边才有价格。商店图能证明哪边在卖，不能证明点一次就成交，或卖错后允许反悔。

## 从地图回到一口锅

[街巷](https://shared.akamai.steamstatic.com/store_item_assets/steam/apps/2124120/ss_bb72c1f48a82fb9af0ac80cb1c6fbac73d98b26e.1920x1080.jpg?t=1796806132)的门洞、路灯和窄拐角挤在眼前，[荒地](https://shared.akamai.steamstatic.com/store_item_assets/steam/apps/2124120/ss_208624ffe32ade066590946b133d9bc291537622.1920x1080.jpg?t=1796806132)则有连成线的山脊，能从很远认出移动的目标。商店片 01:02.100、01:02.500 和 01:02.900 切换三盘不同的东西，蛋糕、饭团、长骨有不同的占格，底下的烹调按钮一直在同一处。镜头只演示三组材料，没有演示配方是否成功，也没显示在哪里找到这口锅。把操作固定在台面是雾港自己的选择。

## 雾港的复查标准

- [背包](../../../game/tests/pack_snap.gd)查不同占格、试放、手持、翻面和空角。拿起一件只预览它与邻格的接缝，未听过檐铃不显示答案。空间和总重分别试算，不能用价值代替玩家挑拣。
- [手作](../../../game/tests/handcraft.gd)选中成品后保持动作位置，原料、样册和成品沿用同款实物图。[机旁比较](../../../game/tests/bench_materials.gd)核对一批的数量，收起或已经接单的机器不能把同一批料再算一次。
- 继续保留雾港的冷灰纸、排线和实物接触影。荧亮格框和密集武器参数不适合铺面。尚未证明不同显示器上，玩家能只看剪影就分出所有同形小瓶。

## 片源核查

[商店片《2026 SULFUR Gameplay Trailer》](https://store.steampowered.com/app/2124120/)，视频轨 1280 × 720，88.455 秒，2651 帧。按[离线校验流程](../../reference-video.md)完整解码后取帧，文件 SHA-256 前十二位为 `f783ee4c1863`。只取无声视频流，未评声音与手感。
