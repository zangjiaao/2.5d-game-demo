# M2 环渊之城模块库

用 Godot 4.8 打开 `scenes/overworld/TownAssetGallery.tscn` 后按 F6。左右键切换模型，1–4 跳到分类首件，5 并排对照五棵树，6 查看生活装饰，7 查看探窟装备，左键拖动旋转，滚轮缩放，R 复位。切换时保留视角，镜头会按模型尺寸自动取景。比较实际大小请看左上角的米制尺寸，或打开 `assets/blender/TownAssets.blend` 并排查看。石板展台仅用于展厅。

![探窟酒馆](screenshots/town_kit_inn.png)
![观测站](screenshots/town_kit_watch.png)

| 分类 | 当前组件（共 37 项） |
|---|---|
| 建筑 | 探窟酒馆、晨星孤儿院、探窟公会、铁匠铺、杂货铺、三种民居 |
| 探窟设施 | 检查站、观测站、绞盘、测距镜 |
| 街具 | 橡木桶、货箱、街灯、长凳 |
| 自然 | 碎岩、冷杉、幼杉、枯树、迎风斜树、矮灌丛、林间野花、岩蕨、崖壁垂藤、悬崖灌木、外露树根、原版橡树和松树 |
| 生活装饰 | 晾衣架、柴薪架、木板手推车、条纹棚摊 |
| 探窟装备 | 放绳架、探镐架、引路线灯、吊运货笼 |

## M2.3 街巷与探窟出发点

![生活装饰](screenshots/town_life.png)
![探窟装备](screenshots/town_gear.png)

按 6 或 7 后按右键进入该组第一件。模型由 `tools/town_props.py` 定义，随下方命令重建。手推车把手计入占地，摆放时注意右侧余量。棚摊和四件装备的 Operate 位于外包框正前方 0.6 米，布景时需另留玩家通道。吊运货笼顶部横轴中心有 Lift 挂点，局部高度 1.84 米。当前为静态模型，线灯使用自发光玻璃，未增加动态灯。

新增八件源模型及回读件均无退化面、UV 异常或悬空提示。源模型的十处相交来自手推车木轮、铁箍和辐条的嵌合，回读件无相交提示。

## M2.2 植被对照

![同尺度树木对照](screenshots/town_tree_lineup.png)

从左到右为原版松树、冷杉、幼杉、迎风斜树、原版橡树。两个原版条目直接引用 shared 下的 Hero GLB。其余 10 件植被由 `tools/town_foliage.py` 生成。冷杉、幼杉和矮灌丛沿用旧 ID。弯曲树干、枝梢叶片、球面法线和顶点风摆通道来自 Hero 生成器。通过 `TownAssetKit.create` 实例化会接入全局风雨着色器。直接查看 glTF 时，查看器可能把风摆权重当成颜色，请在 Godot 展厅判断最终配色。

崖壁组件的模型原点仍在最低处。将 `Cliff` 标记对准崖沿，局部 +Z 朝谷底一侧。先设旋转，再执行 `plant.global_position += ledge_world - plant.get_node("Cliff").global_position`。垂藤向下约 2.09 米，树根约 1.62 米。悬崖灌木从挂点向外偏生。目录记录静态外包尺寸，风摆空间和树干碰撞需在主城布景时另行处理。

植被源文件和导出回读均无退化面、UV 拉伸或尺度异常。源文件的枯树有三处枝梢被识别为单端悬空，另一端均连接主干。BVH 相交包含交叉透明叶片、枝干和根系的接合。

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
