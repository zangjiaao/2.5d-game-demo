# 环渊之城 V2 地形验收

在 Godot 4.8 打开 `scenes/overworld/AbyssEdgeTownV2.tscn`，按 F6 运行。按 P 显示或隐藏规划图层。WASD 或方向键移动，Tab 在跟随镜头与总览之间切换。F5 仍然启动原游戏。

![四条临时土坡连接五处台地](screenshots/town_terrain_overview.png)

![下层出生点](screenshots/town_terrain_spawn.png)

从下层出生点向左走西坡到 4.6 米台地，向右走中央坡到 5.2 米台地。站在中央台地向北，左坡通往 10.2 米上层，右坡通往 6.6 米东北台地。坡宽 2.4 米，仅供试走。关闭根节点的 Temporary Crossings 后重新运行会移除坡道并封闭坡顶缺口。悬崖边界为不可见碰撞，远景岩壁没有通行面。

## 源文件与重建

用 Blender 5.3 在仓库根目录执行以下命令。构建会覆盖派生的 TownTerrain.blend 和 TownTerrain.glb，永久轮廓的修整请同步到生成脚本。

```sh
blender -b --factory-startup --python-exit-code 1 -P tools/build_town_terrain.py
blender -b -P tools/qa_blender_assets.py -- --blend assets/blender/TownTerrain.blend --out /tmp/terrain.png
```

脚本从 01_abyss_edge_town_textured.blend 读取五块台地和 41 个岩体，沿用米制比例。台地保留原轮廓并修齐接坡边，岩体下部延入深渊雾层。草地和岩壁仅作地形识别。导出时保持 Plateau_ 前缀、世界坐标及水平台面，Godot 从顶面三角形边界生成防跌落碰撞。修改高度和接坡边后需同步调整 TownTerrain.gd 中的 CROSSINGS 和步行验收路线。

四视图检查通过后运行以下命令。通行检查以 0.4 米间距分别采样五块台地，再用同一角色从出生点连续往返验证坡道，并测试西坡侧挡和南侧崖边。

```sh
godot --headless --path . --import
godot --headless --path . --fixed-fps 60 --script res://tools/qa_walkability_flow.gd
```

## M1.3 街区规划

![五区与建筑预留地](screenshots/town_plan.png)

金色是道路用地，青色是 1.6 米宽的门前通道。下层集市主路宽 2.8 米，台地支路宽 1.6 至 2 米。中央通往上层的临时坡道水平长度调整到 6.2 米，给坡脚转弯留出平地。规划层不参与碰撞，按 P 可随时切回地形验收视图。

在 `data/town/terrace_plan.json` 调整布局，重新运行场景查看。单位为米。

- `districts` 定义五个功能区的高程和图例色。`junctions` 每项按区域、X、Z 排列。
- `streets` 按节点顺序串联同一平面的直角路段。`crossings` 与 TownTerrain.CROSSINGS 顺序一致，每对节点分别连接坡脚和坡顶。
- `plots` 用 access 指向道路节点。门中心与节点同 X，front 是门所在的世界 Z 坐标，建筑沿远离道路的方向延伸。width 和 depth 是占地宽深。公会和观测站尺寸为暂定值，屋檐和外置附属物待资产接入后复核。

通行 QA 同时检查地块、道路、门前通道与坡道的冲突，并在地块外多采样 0.3 米的地形。测试时临时封住所有地块，沿路网逐一走到每个门前再原路返回。修改布局后请重新运行上面的通行检查。

### 东门与镇外森林

F6 运行 V2，沿下层主路向东经过铁匠铺，走到「镇外森林 →」即进入 RuinsCampOverworld 的 south_exit。向南走回主城，落点 from_forest 位于东门内侧 2.3 米。连接路宽 2.4 米，计入道路禁放区。P 隐藏规划后东门指引仍然可见。

此往返仅用于独立场景通行预览，未挂载任务、战斗和存档。F5 仍由 GameRoot 调度原主城。自动检查用移动输入跨场景往返，确认两端落地且没有重叠传送区。
