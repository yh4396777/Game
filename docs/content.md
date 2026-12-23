# 批量写人物、剧情和视角

在项目根目录生成可编辑的 UTF-8 JSON 草稿。新文件放在 game 外，避免把未审稿件打进游戏。先试三篇证词和一位会来买货的修伞匠。

```powershell
py -3 tools/content.py new .studio/notes.json --prefix watch --count 3
py -3 tools/content.py new .studio/buyers.json --prefix umbrella --template templates/counter_story.json
py -3 tools/content.py check .studio/notes.json .studio/buyers.json
```

改完人物名、物证与文本，确认要加入本局内容时再执行下面的命令。生成草稿会拒绝覆盖已有文件。追加时会一起校验所有草稿、正式表与既有增量，全部通过才替换 [additions.json](../game/data/additions.json)。重复追加会被拒绝。重新启动游戏加载。

```powershell
py -3 tools/content.py add .studio/notes.json .studio/buyers.json
py -3 tools/content.py check
py -3 tools/play.py test --suite story_content
```

## 选一个模板

- [现场证词](../templates/field_note.json)的 voice 只提供视角，不挤占上门客流。先到南堤仓库，再读账簿。两次打开日志，检查第二份证词出现的时间。
- [柜台访谈](../templates/counter_story.json)的 buyer 参加交易。talk.speaker 指向普通买家或熟客。ask 和 reply 是提问与答复，可加 prefix、wear 或 event。听完才会写入故事 ID 对应的线索。不要让两位人物只换名字说同一句话。
- 模板中 `{{id}}` 展开为前缀和三位起的流水号，`{{n}}` 只展开序号。已有角色直接复用 ID，删除模板里多余的 characters 行。量产时保留稳定的英文 ID，姓名和标题允许改。
- 每段故事至少一个 views，pov 为已登记的人物，在同篇内唯一。text 可以直接写中文，也可以写 `@watch_001.note` 引用 strings。人物、城市、主线、支线为四个分组。art 是物品 ID。脚本和未声明的占位符会被拒绝。

## 控制谁在何时知道什么

故事级 when 决定整篇是否出现，视角级 when 只控制那一份证词。多个条件全部满足才放行。无谈话的故事要提供条件。

| 条件 | 例值 | 触发事实 |
| --- | --- | --- |
| visited | depot | 实际进入夜探建筑，不能填街景段名 |
| fact | ledger_read | 完成账簿事件，白名单见[校验代码](../game/story/story_schema.gd) |
| met | clerk | 存在该客人的来店记录 |
| clue | umbrella_001_ticket | 收到上面访谈的线索，不能循环依赖 |

## 扩建边界

人物职业和台词见[人物目录](cast-extension.md)。建筑、房内物资与旧档见[建筑扩展](night-extension.md)。主街、楼层、支线实物、纸图、门闩和沿途补给见[夜探路线](trail.md)。三个增量字段只接受 characters、stories、strings，关卡另改对应表。

新增内容按第一次接触、提前到达、再访、读档、次夜五种情况检查。测试模板时，先在工程副本里执行 add，正式游戏的生产表只保留认可的稿件。
