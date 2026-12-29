# M2 环渊之城模块库

用 Godot 4.8 打开 `scenes/overworld/TownAssetGallery.tscn` 后按 F6。左右键切换模型，1–4 跳到分类首件，左键拖动旋转，滚轮缩放，R 复位。切换时保留视角，镜头会按模型尺寸自动取景。比较实际大小请看左上角的米制尺寸，或打开 `assets/blender/TownAssets.blend` 并排查看。石板展台仅用于展厅。

![探窟酒馆](screenshots/town_kit_inn.png)
![观测站](screenshots/town_kit_watch.png)

| 分类 | 首批组件 |
|---|---|
| 建筑 | 探窟酒馆、晨星孤儿院、探窟公会、铁匠铺、杂货铺、三种民居 |
| 探窟设施 | 检查站、观测站、绞盘、测距镜 |
| 街具 | 橡木桶、货箱、街灯、长凳 |
| 自然 | 冷杉、幼杉、矮灌丛、碎岩 |

## Godot 组装约定

`TownAssetKit.gd` 读取 `data/town/catalog.json`。调用 `create("inn")` 得到带 Marker3D 的独立外观实例。正面朝局部 +Z，原点在地坪，建筑以墙体中心定位。建筑有 Door、Lamp、Crate，三处固定设施有 Operate。Door 和 Operate 指向交互位置，后续放置时需另留玩家站位与通路。街灯是落地模型，Lamp 预留给壁灯。

`footprint(id)` 返回局部 XZ 平面上的外包矩形，包含挑檐、窗台和把手。目录 bounds 依次为最小 X、最小 Z、最大 X、最大 Z、高度，前后可能不对称。旋转后按四角重新计算占地。plot 对应 terrace_plan.json 的地块 ID。cottage 与 home 共用同一地块，挑选一件即可。M2 暂不写入主城，碰撞、室内、昼夜灯光控制和交互留给场景组装阶段。

## 重建与验收

在仓库根目录用 Blender 5.3 和 Godot 4.8 执行。生成器读取地块宽深，复用 Beauty Corner 的半木筋、曲面瓦顶、老虎窗与 3.2 米平铺材质。修改模型参数后一起更新源文件、目录和各自的 glTF、bin、import 文件。

```sh
blender -b --python-exit-code 1 -P tools/build_town_assets.py -- --roundtrip /tmp/m2round.blend
blender -b -P tools/qa_blender_assets.py -- --batch assets/blender/TownAssets.blend /tmp/m2round.blend --out-dir /tmp --json-out /tmp/m2.json
# 检查两张四视图及 JSON 告警后再导入
godot --headless --path . --import
godot --headless --path . --script res://tools/qa_town_assets.gd
```

首批源模型和导出回读的退化面、UV 拉伸、尺度错误均为 0。源文件有 8 条疑似悬空提示，落在横向梁板和石基上。回读有 11 条，来自拆面后的老虎窗墙片。BVH 分别记录 555 和 211 组相交，包含梁柱嵌墙、瓦顶与山墙或老虎窗交接、金属件套接及树冠和岩块重叠。四视图按整库拍摄，小件可在展厅放大复核。上述检查不覆盖将来摆入主城后的跨模型碰撞。
