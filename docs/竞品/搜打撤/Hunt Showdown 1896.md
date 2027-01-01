# Hunt: Showdown 1896｜抬头看见惊起的鸟

直接对照 · 赏金追踪、噪声和撤离　[发行方说明和实机图](https://store.steampowered.com/app/594650/)

## 门洞外面有动静

商店片 00:01.300，暗门洞口是两个人的剪影，天空只有一小块。00:02.300 人离开视线，几只鸟从亮处经过。00:03.100 镜头追上鸟群，枪压在底边，罗盘仍在上沿。门洞、人物、天空一层层让出位置，玩家能够把注意力转向路上发生的变化。这几帧无法证明是谁惊动了鸟。脚步、动物叫声和装填声会泄露位置，依据是发行方说明，未用无声片判断混音。

## 让来路和危险共用一张地图

[溪边](https://shared.akamai.steamstatic.com/store_item_assets/steam/apps/594650/ss_06e8b64880a467d5a29fa0acc49c27b09b24a473.1920x1080.jpg?t=1797515530)有低处的水面，桥横在远处。人在岸上能看见对面和桥底，到溪中就失去了高处的视野。[矿场](https://shared.akamai.steamstatic.com/store_item_assets/steam/apps/594650/77321e59cbedd4bb9c1bab532a9ca02ddd89eb7a/ss_77321e59cbedd4bb9c1bab532a9ca02ddd89eb7a.1920x1080.jpg?t=1797515530)的大轮和坡道从低处就能认出。[木屋](https://shared.akamai.steamstatic.com/store_item_assets/steam/apps/594650/ss_e526d7bc49c9a1e2a1ec5efc953a3330f7c7985f.1920x1080.jpg?t=1797515530)的亮窗只照出半个人，近处有人并不意味着看清了退路。[官方入门指南](https://www.huntshowdown.com/player-guide)写到分区搜线索，也允许玩家直接撞见巢穴。能认出地标的人可以自己决定先去哪边，调查给出的信息应足以改变决定。

## 雾港的慢拆和回头路

在绞盘前，老雷能快些解绳，也能多花一会儿轻手慢解。玩家先认出绞盘，靠近看原绳，再按住决定付出多少时间。途中松手没有拿到东西，花掉的滤罐不补。若已经解开后放回，第二次伸手拿的应是松绳，不能把同一种风险再收一遍。

[街边拆取](../../../game/tests/street_salvage.gd)实走普通、慢拆、手离按钮、满包和滤罐耗尽。[脚步与重物](../../../game/tests/night_pressure.gd)核过快步、负重、隔层与巡逻寻声的状态变化。[绞盘放回](../../../game/tests/field_decision.gd)实际走过键鼠取消、归位、重拿和过门。它们能证明老雷的动作会产生不同后果，不能证明关标记后玩家都能听出楼层和方向。

**下一次复查**　找没看过地图的人，从街侧走近锯架，分别听普通和慢拆的动静，回头指出巡逻从哪边来。另一处可从[岗铃](../../../game/tests/signal_post.gd)和[试车声](../../../game/tests/gantry_shift.gd)复查。重复敲铃不能无限拖住人。电机响时，取样的远处同一声响没有惊动人，离得够近仍会惊动。规则能区分距离，玩家能否听出这个差别还要关提示试听。雾港无需悬赏追猎和全图通报持货人位置。

## 片源核查

[商店片《Hunt: Showdown 1896 - Gameplay trailer》](https://store.steampowered.com/app/594650/)，视频轨 1280 × 720，61.650 秒，3699 帧。按[离线校验流程](../../reference-video.md)完整解码后取帧，文件 SHA-256 前十二位为 `b4e3deba7e8c`。只取无声视频流，未评声音与手感。
