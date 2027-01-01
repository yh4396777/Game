# Arena Breakout: Infinite｜让箱子的把手和街角先露出来

直接对照 · 第一人称撤离，重点看低照度、容器和路径变化　[发行方说明和实机图](https://store.steampowered.com/app/2073620/)

## 光最先落在哪儿

[铁箱](https://shared.akamai.steamstatic.com/store_item_assets/steam/apps/2073620/52ab1c8049b6cebe87aab569ee967ad6d74315a2/ss_52ab1c8049b6cebe87aab569ee967ad6d74315a2.1920x1080.jpg?t=1798513239)比墙面更亮，金属扣件与手边的动作处在同一块光里。周边仍看得见污水和地面，没被物品表占满。[机房柜](https://shared.akamai.steamstatic.com/store_item_assets/steam/apps/2073620/52c4c8be39ce0f25a46d30546ffa224c47a905b6/ss_52c4c8be39ce0f25a46d30546ffa224c47a905b6.1920x1080.jpg?t=1798513239)用一排分隔线和一处小小的亮点引人靠近。[商人画面](https://shared.akamai.steamstatic.com/store_item_assets/steam/apps/2073620/d056abb31c206833a06c838b69157e528bb11007/ss_d056abb31c206833a06c838b69157e528bb11007.1920x1080.jpg?t=1798513239)另给人坐下来的位置，货与报价摆在两边。两类界面的差别来自当时还有没有必要看清脚边。

S7 预览的 00:48.300，光打在台面和背景屏风，00:48.826 到 00:49.420 切到有人前行的楼梯。背包轮廓、扶手和楼梯顶上的亮面让方向在暗处也能辨认。此段含特定赛季内容，不能当成所有地图都有相同敌人、场地或撤离条件的证据。

## 关卡和地图如何变

[农场调整记录](https://www.arenabreakoutinfinite.com/en/news.html?content_id=a139fcbdaf918a44b0aa09daa302bb9a1244)曾说明东西两侧各有一对候选出口，进场时每对激活一处。这里能借鉴的是熟悉的边界和有条件的出口。哪些出口今天仍启用未按当前版本逐一重走。雾港的街巷可用井盖、水位、钉板和实物状态交代一条路眼下为什么难走。

## 用在旧料自取盒与锻工台钳

先看见柜体或台钳，再给提扣、缓拆、取件这些眼前动作。木箱上的反光属于搭扣。拆料时，木板和整块金属在拿之前就要说明窄口问题。进包后仍可站在来源附近决定要不要放回。收起后继续在原处走，不弹选街区的列表，也不自动改走尚未认过的路。

[不同盖板](../../../game/tests/loot_variants.gd)、[连续翻找](../../../game/tests/case_search.gd)、[大件原位放回与水管](../../../game/tests/return_load.gd)已覆盖中断、继续、收手和离开再试。另在专用拆取点发现过放回后再次要求拆机的问题，见[原件复核](../../review/界面比例.md)。这与普通箱盖是两条路径。雨夜弱视条件下把手的识别率、多人分工和随机构造出口不在本轮验收里。

## 片源核查

[商店片《S7-preview》](https://store.steampowered.com/app/2073620/)，视频轨 1280 × 720，131.667 秒，7900 帧。按[离线校验流程](../../reference-video.md)完整解码后取帧，文件 SHA-256 前十二位为 `66994b6dea13`。只取无声视频流，未评声音与手感。
