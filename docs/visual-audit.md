# 雾港杂货铺 · 界面 V3 实机复查

截图和录像由本地构建生成，未随源码提交。复现方式见[界面规范](FogHarbor-UI-Standard.md)。

[托运到收款，约 20 秒，有声](../build/uiv3/FogHarbor-UI.mp4)。720p、30 帧每秒，用独立测试局从第 15 天开门前开始。柜台、预订和收款使用真实交易代码。录像中从预订确认页返回，陶叔随后买走一瓶水。收定金、回看与第 4 天回访分开验证。

| 复查项 | 核对结果 | 画面 |
| --- | --- | --- |
| 陶叔与第二份饭 | 普通买卖用低位短谈。追问才展开纵栏。历史里的按键不再扣货、收款或写入预订。恢复时先回到最新一轮。长文和七项回答单独用测试文本压测 | [短谈](../build/counter-v3/short.png) · [150% 追问](../build/counter-v3/talk-large.png) · [核对](../build/counter-v3/receipt-large.png) · [再见面](../build/counter-v3/revisit.png) |
| 经营 | 三笔委托同屏，仅当前项展开操作。预付和到港状态取自库存。托运详情返回选中货单，收起再打开不重复收费。已备齐的委托计入交付 | [柜台](../build/business-ui/counter-150.png) · [托运](../build/business-ui/freight-100.png) · [排班](../build/business-ui/staff-150.png) · [夜结](../build/business-ui/settle-orders-150.png) |
| 实物和系统 | 背包看轮廓与重量，地图只显示已知线索。工坊按当前方案展示材料，选址时核对空间、缺料及误工。新建独立界面层的按钮能继承字号和焦点 | [背包](../build/v3-field/bag-large.png) · [路线](../build/v3-field/routes-large.png) · [工坊](../build/uiv3/1280/build-150.png) · [选址](../build/uiv3/1280/missing-150.png) · [设置](../build/uiv3/1280/access-150.png) |

[本轮 Windows 独立版](../build/uiv3/FogHarbor.exe)单独导出，保留原发行目录。早期构建首次退出时 Windows 记录过 Intel OpenGL 驱动异常。最终构建分别在 60、180、90、120 帧退出，四次返回码均为 0。720p 调试测试曾在退出时报四个对象未释放，随后开启详细日志的 720p、1080p 复测均未复现。

本轮在 Windows 实机复查常规和 150% 文字、鼠标键盘、隐藏键位、减少动效、连续返回及中断。不含 Web 实机与所有存档组合。人物肖像沿用已有表情原画及裁切，员工补绘了头像，尚缺逐句表情变体。纸张、货物和柜台接触声使用合成音，未录制对白或现场拟音。
