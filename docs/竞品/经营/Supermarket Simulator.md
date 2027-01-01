# Supermarket Simulator｜收货箱为什么该放在门边

## 先看手里装了什么

[补货视角](https://shared.akamai.steamstatic.com/store_item_assets/steam/apps/2670630/b40f7ee28a8429e9ad7c6f016cf4e29cfcf6ba8d/ss_b40f7ee28a8429e9ad7c6f016cf4e29cfcf6ba8d.1920x1080.jpg?t=1787758631)下半截是敞开的箱子，前面是一排同色包装和价签。挑的是要填哪一格。换到[收银台](https://shared.akamai.steamstatic.com/store_item_assets/steam/apps/2670630/d7a5a9f57ed36a5552e2892fffda6aa171f9fe95/ss_d7a5a9f57ed36a5552e2892fffda6aa171f9fe95.1920x1080.jpg?t=1787758631)，客人站在正前方，收款屏占了自己这一侧。前者靠包装对货，后者看数对账。再看[送货单和收件人](https://shared.akamai.steamstatic.com/store_item_assets/steam/apps/2670630/d91f873c71a111bc20450066b924ee3ace8aba06/ss_d91f873c71a111bc20450066b924ee3ace8aba06.1920x1080.jpg?t=1787758631)，同一镜头里有姓名、纸箱和门口等货的人。

影片 00:03.45、00:11.12 的纸箱放在街边树下。00:34.12 地图摊在街景上，00:41.79 是车道上的两种交通工具。00:49.45 调店门位置时，门脸还在，两支箭头下能选取消或批准。00:57.12 能看到店员捧箱站在货架前。这里有把握的是改门前可以撤销，不能据此断言已经付清的货款也能退。

## 从街口到柜子

扩店以后，卸货点和货架的距离决定一次补货要穿过几排人。地图适合找本地货源，货到店以后则靠门、空位和货物本身指路。雾港只要让玩家记住雨棚和箱盖上的燕子就够了。先保留玩家自己走过去的几步，省掉每箱反复搬上搬下的表演，也不增加一辆必须驾驶的送货车。

## 回到九号铺

**已核**　[手机清单与送货单](../../../game/ui/handset.gd)在付款前后都给燕子铁箱这个目的地。[订货测试](../../../game/tests/count_entry.gd)的 `cart-review-large` 与 `cart-paid` 中，十二瓶水货款 108 G、运费 50 G。确认后 400 G 变成 242 G，回执写明一楼右侧雨棚。回车改数和重复旧指令均未多扣款。

**再看一趟**　当前数量用例把其他十五件留在清单里，第二页写面包前就可见本行最多九份。仍需把这一步连到[檐下取货](../../../game/tests/shop_landmarks.gd)，等两批到货后只领其中几件，回手机核对账单原数和此刻待领数。

## 取证范围

[官网](https://supermarketsimulator.com/)和[Steam 发行页](https://store.steampowered.com/app/2670630/)可查玩法与配图。按[参考录像流程](../../reference-video.md)核对商店影片《Full Release Trailer》的本地无声画面流，92.01 秒，5515 帧，SHA-256 前十二位 `f9d05b88bb11`。时间码指抽帧位置，未试听或操作原作。
