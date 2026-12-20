# 雾港杂货铺

当前分支是 Windows 测试版 0.6.0-dev，设计基准为 v0.19.0。GitHub 的 v0.5.0 发行包仍为旧版。

## 开始游戏

双击本地构建的 `dist/FogHarbor.exe`。程序未签名，不需要另装 Godot。游戏沿用 `%APPDATA%\FogHarborGrocer`，只恢复当前局的最近有效进度。旧试玩进度不导入。新开一局前请确认是否还需要原进度。

1. 先查旧柜，再到旧街找工具。按 A / D 移动，W / S 走楼梯，E 就近互动。回店装收银台和薄柜、挂牌，睡醒后翻牌营业。
2. Tab 开包，P 看手机，J 看日志。吃喝由你主动决定。睡前可以取消结算，回去补给。死亡结束本局。
3. 打烊后到店门看街区图。沿街步行时从铺门起步，M 查看当前位置和下一段路。走过通道或在门闩处按 E，沿途可改目标。当天回店后不能再出发。
4. Esc 暂停，F1 查键位。可在设置里重新绑定操作，切换大字、深底或减弱动态。

## 工程

使用 Godot 4.8 stable 打开 [game/project.godot](game/project.godot)，按 F5 运行。用 Python 3.11 及以上版本执行 `py -3 tools/play.py test --suite all` 运行回归。安装匹配的导出模板后执行 `py -3 tools/play.py windows`，生成 Windows x64 单文件版与校验值。

[角色模型导出工具](tools/blender_cast.py) · [引擎与素材许可](game/NOTICE.md)
