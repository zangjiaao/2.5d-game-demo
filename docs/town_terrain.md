# 环渊之城 V2 地形验收

[深渊地形调查与设计备忘](design/abyss_geography.md)

[M2 模块库和展厅](town_assets.md)

在 Godot 4.8 打开 `scenes/overworld/AbyssEdgeTownV2.tscn`，按 F6 运行。按 P 显示或隐藏规划图层。WASD 或方向键移动，Tab 在跟随镜头与总览之间切换。F5 仍然启动原游戏。

## 南侧林地修订

| 调整前 | 同一 C 镜头下的南侧林缘 |
|---|---|
| ![原断崖](screenshots/cliffs_draft.png) | ![林缘](screenshots/woodland_draft.png) |

![从石阶进入林道](screenshots/woodland_foot.png)

从出生点向东走至中央台阶前的岔路，向南经过民居东侧，沿短石阶下降 1.2 米到林地，再顺着路走进森林。南侧地平线由背景地形延续，林地可行走范围以防跌落边界为准。F 同时切换两处林缘树木与树干碰撞。

V2 单独运行时，南路和东侧下降栈道都接到现有森林场景的 south_exit。返回时根据出发路径分别落在 from_south 或 from_forest。主线 GameRoot 的场景跳转未改。通行测试覆盖两条路线。新石阶和地形回读无告警，旧栈道梁端及北阶栏柱在源件中的接合提示已复核。

## M3.1c 山城地形比对（南侧修订前）

同一场景按 C 查看正交构图，再按 C 回到玩家视角。B 保留上一版相机的位置、朝向和视场角。P 可叠加道路和地块。要检查纯地形，关闭根节点 Buildings Enabled 后按 F6，再按 C。

| 俯视蓝图 | 当前正交镜头 C |
|---|---|
| ![原稿](design/map_panoramas/01B_abyss_edge_town_topdown_blueprint.png) | ![当前](screenshots/cliffs_draft.png) |

| 原 B 镜头 | 同机位重建后 |
|---|---|
| ![调整前](screenshots/sketch_town.png) | ![调整后](screenshots/cliffs_sketch.png) |

| 隐藏建筑 | 东侧下降与林缘 |
|---|---|
| ![轮廓](screenshots/cliffs_empty.png) | ![下行](screenshots/cliffs_gate.png) |

从左上往右下核对孤儿院后院、西侧酒馆和草坡、拱桥下通道、公会临渊平台、圆形广场外沿。西侧山脊与北侧高地是景观背景。可行走的西侧草坡在酒馆旁，东侧的公会岩台预留悬挑设施接入位置。为打通酒馆侧巷，酒馆向西移动 0.70 米，向南移动 0.48 米。

保留原八个标高和连接点。市集为水平可行走面，下降栈道继续接入森林。原画的钟塔、风车、索道、喷泉、庭院植被及云海不包含在本次地形中。正交图用于测读相对位置，手绘透视和实际游戏画面会有差异。

## M3.1b 草图布局验收（调整前）

F6 运行后按 B 切换斜俯视，按 P 对照道路和旋转地块。Tab 仍提供包含森林出口的远景。

| 原始俯视蓝图 | V2 实机 B 镜头 |
|---|---|
| ![蓝图](design/map_panoramas/01B_abyss_edge_town_topdown_blueprint.png) | ![实机](screenshots/sketch_town.png) |

![分区及道路](screenshots/sketch_plan.png)

每阶段先用上面的蓝图核对相对位置，再对照[全景](design/map_panoramas/01_abyss_edge_town_panorama.png)和[反向视图](design/map_panoramas/01C_abyss_edge_town_reverse_view.png)检查地标轮廓、建筑体量、悬挑关系。材质、像素密度和遮挡按 Beauty Corner 验收。东侧下行、林缘和回城方向按[地形备忘](design/abyss_geography.md)验收。

西侧酒馆邻接石拱桥，公会前台向集市突出，孤儿院居上。下层铁匠铺在西，杂货铺斜向东南广场。保留原有楼梯与下降栈道的接坡边，喷泉只预留圆形铺地。建筑仍使用 M2 外观，钟塔、风车、悬挑索道与庭院尚待后续制作。B 镜头用于构图比对，实际通行以跟随镜头为准。

## M3.1 主城建筑落位（调整前记录）

![主城总览](screenshots/town_built_overview.png)
![集市出生点](screenshots/town_built_spawn.png)
![西岸酒馆入口](screenshots/town_built_inn.png)

运行时 Buildings 依据规划地块生成七栋建筑和检查站、观测站、绞盘。每个地块 ID 对应同名目录项。下层使用单层民居，上层使用高台民居。建筑正面朝向道路，Approach 对应道路图上的门前停靠点。靠近时显示名称和箭头，当前仅提供外观和碰撞，尚未开放室内交互。

按 P 会隐藏建筑外观并显示地块，保留实体碰撞。要复查裸地形，可关闭根节点 Buildings Enabled 后重新运行。通行测试分别验证裸地形和实景，实景覆盖六个建成台地的胶囊连通性、十处入口朝向和标记、53 个路线节点以及往返森林。

## 地形与道路基线

![石阶、拱桥与下潜栈道](screenshots/town_plan.png)

![下层出生点](screenshots/town_terrain_spawn.png)

从下层出生点向左走西坡到 4.6 米台地，向右走中央坡到 5.2 米台地。站在中央台地向北，左坡通往 10.2 米上层，右坡通往 6.6 米东北台地。通路宽 2.4 米。关闭根节点的 Crossings Enabled 后重新运行会移除连接设施并封闭缺口。悬崖边界为不可见碰撞，远景岩壁没有通行面。

## 源文件与重建

用 Blender 5.3 在仓库根目录执行以下命令。构建会覆盖派生的 TownTerrain.blend 和 TownTerrain.glb，永久轮廓的修整请同步到生成脚本。

```sh
blender -b --factory-startup --python-exit-code 1 -P tools/build_town_terrain.py
blender -b -P tools/qa_blender_assets.py -- --blend assets/blender/TownTerrain.blend --out /tmp/terrain.png
```

生成器直接定义九块可行走台地、南侧远景及八个背景山体和支岩。TERRACES 使用 Blender XY 坐标，北为 +Y。WEST 与 GUILD 共用临街边线，修改时同步检查邻接的下层轮廓。loft 分层生成压顶、砌墙、凹陷岩层和深渊基座，构建时检查封闭性及非相邻面的自相交。各山体之间在地下及接坡处有意嵌合。导出后在 Blender 回读 GLB，另存临时 blend 再做一次四视图检查。

Godot 只从 Plateau_ 前缀的网格生成行走碰撞和顶面防跌落边界。改变接坡边或高度时需同步修改 terrace_plan.json 与基础设施。当前检查覆盖新增的四处临崖和庭院点位，连续步行还会进入公会东侧平台再返回。

四视图检查通过后运行以下命令。通行检查以 0.4 米间距分别采样九块台地，再用同一角色从出生点连续往返验证坡道，并测试西坡侧挡和南侧崖边。

```sh
godot --headless --path . --import
godot --headless --path . --fixed-fps 60 --script res://tools/qa_walkability_flow.gd
```

## M1.3 街区规划

金色是道路用地，青色是 1.6 米宽的门前通道。下层集市主路宽 2.8 米，台地支路宽 1.6 至 2 米。中央通往上层的石阶水平长度调整到 6.2 米，给坡脚转弯留出平地。规划层不参与碰撞，按 P 可随时切回地形验收视图。

在 `data/town/terrace_plan.json` 调整布局，重新运行场景查看。单位为米。

- `districts` 定义九处台地的高程和图例色。`junctions` 每项按区域、X、Z 排列。
- `streets` 按节点顺序串联同一平面的路段，bends 用起点/终点指定二次贝塞尔控制点，plazas 指定节点处铺地半径。`crossings` 的 low 和 high 是两端的 Godot XYZ 米制坐标，access 顺序与之对应。
- `plots` 用 access 指向道路节点。center 为世界 XZ 中心，yaw 是绕 Godot Y 轴的角度，零度正面朝 +Z。width 和 depth 是占地宽深。实景检查包含屋檐和外置附属物的外包框。

通行 QA 同时检查地块、道路、门前通道与坡道的冲突，并在地块外多采样 0.3 米的地形。实景测试使用建筑碰撞，沿 69 个路线节点逐一走到每个门前再原路返回。修改布局后请重新运行上面的通行检查。

## M1.3.1 沿崖下潜

从集市沿主路向东经过检查站，沿第一段坡道到绞盘台（−4 米），向北下至折返台（−8 米），再向东走至浅渊林口（−12 米）。抵达林口标记后进入森林南口，往南走可回到林口，再沿原路上行。高度为本地场景的相对高差。

![从绞盘台看折返路线](screenshots/town_descent.png)

接近东侧崖口时镜头自动切换为俯瞰视角。F 切换林缘树木和树干碰撞，P 切换规划层。树木使用独立的 ForestPreview 节点，未写入地形 GLB。检查站和绞盘已落位，三段木栈道连接各台地。

森林定位为深界一层上部，森林神庙解谜后才可乘吊台前往一层下部的晨曦绿谷。区域 ID、神庙条件、存档格式未改。F6 仅验证主城到森林的移动，不挂载 RPG 任务与战斗。F5 仍进入原主城。

PlayerController 的最低有效地面默认 −4.8 米，V2 单独设为 −12.5 米。自动测试使用移动输入走完下坡、切图、回城及上坡，并检查两端出生点不重叠传送区。

## M1.4 基础设施模块

![酒馆至公会的中层拱桥](screenshots/town_bridge.png)

从西侧石阶上到酒馆地块后向东过桥，或从下层集市沿两段石阶之间的谷地穿过桥洞。桥面保留石板路，桥身接入方案 D 遮挡。石阶和木栈道使用平滑通行碰撞，桥面单独使用薄碰撞体。

- `tools/build_town_infrastructure.py` 根据 `crossings` 的 kind 生成 stone 石阶与侧挡土墙、wood 支柱木栈道、arch 石拱桥。三类模块共用栏杆，`cliff_rails` 另外定义临崖栏杆的两个端点。跨谷桥两端必须在各自台地边界，楼梯上端在崖边、下端落在低台地上。
- `TownRoads.gd` 逐层合并主路、支路与门前通道，按世界坐标铺石板。平路和门前通道改动可直接在 Godot 查看。调整连接设施的端点、宽度、类型或临崖栏杆后，须同步重建 Blender 资产和 Godot 碰撞。
- 在仓库根目录执行以下命令。保存前自行备份对派生文件的手工修改。按上文流程检查导出的 GLB 和源文件，再运行 Godot 导入与通行测试。

```sh
blender -b --factory-startup --python-exit-code 1 -P tools/build_town_infrastructure.py
blender -b -P tools/qa_blender_assets.py -- --blend assets/blender/TownInfrastructure.blend --out /tmp/infrastructure.png
```

本版源文件检查有七处提示。三段栈道的六根斜梁低端均埋入地形 0.34 米，单独检查设施时缺少地形支承。北石阶一处栏柱与石沿的接触被 BVH 标记，两者按同一坡度在坡面上方 0.10 米处共面。GLB 回读检查未报告异常。修改结构后应按新坐标重新核对。
