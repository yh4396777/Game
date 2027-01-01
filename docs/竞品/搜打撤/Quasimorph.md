# Quasimorph｜一件的动作和整箱的动作隔开

直接对照 · 回合制合同搜寻、带货撤出和基地升级　[发行方说明和实机图](https://store.steampowered.com/app/2059170/)

## 一次只问手上这件要怎么处置

商店片 00:27.250，指针停在遗留装备的一格上，旁边展开三种动作，整批拿走则在这扇窗口的底边。00:27.600 第一行高亮，物件和右侧两把武器的余弹数仍可辨。00:27.700 切回狭窄通道。镜头能核到菜单隶属哪一件，不能证明这次按下了哪项、是否又有确认、失败时整批拿走会不会只带一部分。

[人物治疗画面](https://shared.akamai.steamstatic.com/store_item_assets/steam/apps/2059170/ss_3e2fc65813bcf8fc5b36ca6cab1298c04556f9c1.1920x1080.jpg?t=1797523714)左侧是部位和身体状况，右侧是带来的物件。鼠标悬停后才给出一件药品的细项。[强化画面](https://shared.akamai.steamstatic.com/store_item_assets/steam/apps/2059170/a2f664f9fa891c64b55499f20ea8e768b56798e0/ss_a2f664f9fa891c64b55499f20ea8e768b56798e0.1920x1080.jpg?t=1797523714)也让身体部位与候选物在同一视野。这里最有用的是让玩家在动手前看到目标、候选和后果。颜色和格线太密的部分不搬进雾港。

## 进一间房和去一颗行星

[房间和转角](https://shared.akamai.steamstatic.com/store_item_assets/steam/apps/2059170/9abcda4de0461f02ad14879db59e75480b02ad85/ss_9abcda4de0461f02ad14879db59e75480b02ad85.1920x1080.jpg?t=1797523714)只露出部分亮处，门槛外有被墙隔开的通路。[进入楼层](https://shared.akamai.steamstatic.com/store_item_assets/steam/apps/2059170/7777bd8e0c21b7f64e2b7fa2375e46f0d2d762d3/ss_7777bd8e0c21b7f64e2b7fa2375e46f0d2d762d3.1920x1080.jpg?t=1797523714)能看见同一片工业地面与设备，人物占一小格。[轨道图](https://shared.akamai.steamstatic.com/store_item_assets/steam/apps/2059170/ss_17e20c881c58336a24784f9d214ad080aaa912d0.1920x1080.jpg?t=1797523714)才把焦点放到目的地。合同要求玩家带出战利品，回去才有资源改善旗舰。星际目的地和眼前一格所需的信息不该同时塞进拾取框。

## 在雾港核对三次决定

1. 拿一件，右键落在这一件旁边，先看有没有来路可放回。选多件时不能拿其中一件的原位替另外几件作主。取消后再来一遍旧动作无效。
2. 全取在箱边独立操作。先查总重和格子，两者任何一个装不下就留整批，玩家能自己挑最后一瓶水。[整批拿取](../../../game/tests/pack_snap.gd)检验拿不下就原样留下。[副柜补货](../../../game/tests/pack_actions_019.gd)另用十二件货和九个空格，实际补进九件，余三件。
3. 带回的布到第二天再看旧货行、布贴和维修三条路。[同件分料与复访](../../../game/tests/field_decision.gd)核对一经做成布贴，另外两张旧报价都作废。不会在野外右键把店里的生产也做完。

未引入复制角色、阵亡清空及回合制行动点。尚未实测单手键盘玩家面对满背包时从批量切回单件有多快。

## 片源核查

[商店片《1.0ReleaseTrailer》](https://store.steampowered.com/app/2059170/)，视频轨 1280 × 720，96.000 秒，2880 帧。按[离线校验流程](../../reference-video.md)完整解码后取帧，文件 SHA-256 前十二位为 `33b4fe93d9a2`。只取无声视频流，未评声音与手感。
