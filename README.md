# 雾港杂货铺

**[下载 Windows x64 单文件版](https://github.com/yh4396777/Game/releases/download/v0.5.0-win64/FogHarbor.exe)**　·　[发布说明与校验值](https://github.com/yh4396777/Game/releases/tag/v0.5.0-win64)　·　[试玩指南](docs/first-build.md)

清晨七点，卷帘门响了三下。陶叔攥着 8 G 零钱，想给自己留一瓶水。这笔生意做完，店里还有多少水够撑到明天？

在雨港经营一间杂货铺。白天接待街坊、安排人手，去温室、酒坊和制造间备货。夜里从店门出发，穿过雨巷公寓、轮渡餐厅和南堤仓库。第一次要亲自走，修通近路后才可直接选区。潮水、渡船和当天的生意会改变这趟行程。

## 第一次打开

1. 登录有仓库访问权限的 GitHub 账号，下载 `FogHarbor.exe`。双击运行，无需安装 Godot 或解压资源。当前版本未签名。
2. 选「开始游戏」。先查看旧柜和随身包，再到旧城收集物资。回店后安装收银台和薄柜、上架挂牌，睡一晚后开张。A / D 移动，E 互动，Tab 打开背包，P 打开手机，J 查看日志。
3. 按 Esc 暂停，F1 查看操作。下次从标题页选「继续游戏」。存档在 `%APPDATA%\FogHarborGrocer`。

[街坊生意与沿海货运](docs/coastal.md) · [界面逻辑复查](docs/ui-review.md)

## 工程

使用 Godot 4.8 stable 打开 [game/project.godot](game/project.godot)，按 F5 运行。安装对应的官方导出模板后，可用 Python 3.11 及更高版本运行 `py -3 tools/play.py windows` 生成单文件版和校验值。网页导出和其他启动方式见[构建说明](docs/first-build.md#从源码运行)。

[界面与场景工作流](docs/game-workflow.md) · [七组界面参考](docs/ui-sources.md) · [绘画素材](docs/art-notes.md) · [引擎与字体许可](game/NOTICE.md)
