# 环渊之城 V2 地形验收

[深渊地形调查与设计备忘](design/abyss_geography.md)

[M2 模块库和展厅](town_assets.md)

在 Godot 4.8 打开 `scenes/overworld/AbyssEdgeTownV2.tscn`，按 F6 运行。按 P 显示或隐藏规划图层。WASD 或方向键移动，Tab 在跟随镜头与总览之间切换。F5 仍然启动原游戏。

## 正投影地形重建

按 C 切换正上方的正交镜头，北朝上。按 P 叠加地块和道路。按 B 检查斜视层次。

| 垂直俯视 | 道路与地块 | 斜视 |
| --- | --- | --- |
| ![俯视](screenshots/survey_top.png) | ![放样](screenshots/survey_plan.png) | ![斜视](screenshots/survey_angle.png) |

以提供的 1024 × 1024 图左侧平面为准。生成脚本的 trace 输入为图像像素，Godot 中 X = (u − 350) / 10，Z = (v − 500) / 10。用现有建筑尺度确定每米 10 个图像像素。地面材质仍按每米 40 个美术像素铺设。

| 对照点 | 图上约 (u, v) | 游戏 (X, Z) |
| --- | --- | --- |
| 北院长屋 | 250, 160 | −10, −34 |
| 酒馆至公会桥心 | 245, 410 | −10.5, −9 |
| 东侧栈台根部 | 470, 450 | 12, −5 |
| 东侧风车预留地 | 570, 280 | 22, −22 |
| 广场中心 | 390, 715 | 4, 21.5 |
| 南墙外小屋 | 310, 838 | −4, 33.8 |

图中立面与俯视标高无法逐一对应。保留南林 −4、下城 0、西岸 4.6、公会 5.2、前哨 6.6、北院 10.2 米的游戏标高。桥头、转角和石阶脚适当放宽。南墙外小屋从林间横路进入。东侧栈台末端有护栏，图中绞盘吊索、外壁梯道、风车、钟楼和喷泉模型留待后续制作。

以下旧版截图及其点位供比较，重建以本节与当前脚本为准。

## 南侧林地修订（旧版）

| 调整前 | 同一 C 镜头下的南侧林缘 |
|---|---|
| ![原断崖](screenshots/cliffs_draft.png) | ![林缘](screenshots/woodland_draft.png) |

![从石阶进入林道](screenshots/woodland_foot.png)

集市与南林各自平坦，城墙承托 4 米高差。南侧民居向西南移，屋后 1.8 米宽的沿墙小路连通西侧街口和南门。按 F 可切换树木和树干碰撞。

![沿墙小路](screenshots/woodland_lane.png)
![广场临渊平台](screenshots/woodland_lookout.png)

两条下行路线共用一片林地和一个森林传送口。南门石阶从民居东侧直下。东边从喷泉预留区经木板铺面到弧形观景台，再向南下石阶。广场和观景台是同一块连续的 Lower 地形，木板下铺满实体地面。自动检查对广场至观景台的三列共 123 个点做垂直射线检测。

V2 单独运行时，沿林道向南进入森林的 south_exit，回城落在南门石阶脚下。GameRoot 的场景跳转未改。石阶栏柱与压顶的嵌合在 Blender 源件中有相交提示，已核对接合位置。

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

市集为水平可行走面，两条石阶通往南部森林。原画的钟塔、风车、索道、喷泉、庭院植被及云海不包含在本次地形中。正交图用于测读相对位置，手绘透视和实际游戏画面会有差异。

## M3.1b 草图布局验收（调整前）

F6 运行后按 B 切换斜俯视，按 P 对照道路和旋转地块。Tab 仍提供包含森林出口的远景。

| 原始俯视蓝图 | V2 实机 B 镜头 |
|---|---|
| ![蓝图](design/map_panoramas/01B_abyss_edge_town_topdown_blueprint.png) | ![实机](screenshots/sketch_town.png) |

![分区及道路](screenshots/sketch_plan.png)

每阶段先用上面的蓝图核对相对位置，再对照[全景](design/map_panoramas/01_abyss_edge_town_panorama.png)和[反向视图](design/map_panoramas/01C_abyss_edge_town_reverse_view.png)检查地标轮廓、建筑体量、悬挑关系。材质、像素密度和遮挡按 Beauty Corner 验收。东侧下行、林缘和回城方向按[地形备忘](design/abyss_geography.md)验收。

西侧酒馆邻接石拱桥，公会前台向集市突出，孤儿院居上。下层铁匠铺在西，杂货铺斜向东南广场。保留上城区楼梯的接坡边，喷泉只预留圆形铺地。建筑仍使用 M2 外观，钟塔、风车、悬挑索道与庭院尚待后续制作。B 镜头用于构图比对，实际通行以跟随镜头为准。

## M3.1 主城建筑落位（调整前记录）

![主城总览](screenshots/town_built_overview.png)
![集市出生点](screenshots/town_built_spawn.png)
![西岸酒馆入口](screenshots/town_built_inn.png)

运行时 Buildings 依据规划地块生成七栋建筑和检查站、观测站、绞盘。每个地块 ID 对应同名目录项。下层使用单层民居，上层使用高台民居。建筑正面朝向道路，Approach 对应道路图上的门前停靠点。靠近时显示名称和箭头，当前仅提供外观和碰撞，尚未开放室内交互。

按 P 会隐藏建筑外观并显示地块，保留实体碰撞。要复查裸地形，可关闭根节点 Buildings Enabled 后重新运行。通行测试分别验证裸地形和实景，实景覆盖六个建成台地的胶囊连通性、十处入口朝向和标记、71 个路线节点以及往返森林。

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

生成器直接定义六块可行走台地、南侧远景、内陆岩基及七个背景山体和支岩。TERRACES 使用 Blender XY 坐标，北为 +Y。west 与 guild 共用临街边线，修改时同步检查邻接的下层轮廓。loft 分层生成压顶、砌墙、凹陷岩层和深渊基座，构建时检查封闭性及非相邻面的自相交。各山体之间在地下及接坡处有意嵌合。导出后在 Blender 回读 GLB，另存临时 blend 再做一次四视图检查。

Godot 只从 Plateau_ 前缀的网格生成行走碰撞和顶面防跌落边界。改变接坡边或高度时需同步修改 terrace_plan.json 与基础设施。当前检查覆盖新增的四处临崖和庭院点位，连续步行还会进入公会东侧平台再返回。

四视图检查通过后运行以下命令。通行检查以 0.4 米间距分别采样六块台地，再用同一角色从出生点连续往返验证坡道，并测试西坡侧挡和南侧崖边。

```sh
godot --headless --path . --import
godot --headless --path . --fixed-fps 60 --script res://tools/qa_walkability_flow.gd
```

## M1.3 街区规划

金色是道路用地，青色是 1.6 米宽的门前通道。下层集市主路宽 2.6 米，台地支路宽 1.8 至 2 米。中央通往上层的石阶水平长度调整到 8 米，给坡脚转弯留出平地。规划层不参与碰撞，按 P 可随时切回地形验收视图。

在 `data/town/terrace_plan.json` 调整布局，重新运行场景查看。单位为米。

- `districts` 定义六处台地的高程和图例色。`junctions` 每项按区域、X、Z 排列。
- `streets` 按节点顺序串联同一平面的路段，bends 用起点/终点指定二次贝塞尔控制点，plazas 指定节点处铺地半径。`crossings` 的 low 和 high 是两端的 Godot XYZ 米制坐标，access 顺序与之对应。
- `plots` 用 access 指向道路节点。center 为世界 XZ 中心，yaw 是绕 Godot Y 轴的角度，零度正面朝 +Z。width 和 depth 是占地宽深。实景检查包含屋檐和外置附属物的外包框。

通行 QA 同时检查地块、道路、门前通道与坡道的冲突，并在地块外多采样 0.3 米的地形。实景测试使用建筑碰撞，沿路线节点逐一走到每个门前再原路返回。修改布局后请重新运行上面的通行检查。

## 森林衔接

东侧深渊保留在城外。临渊观景台的外缘设弧形栏杆，沿南向石阶抵达森林。林地转向西后汇入南门林道。V2 的森林入口位于城墙外，旧版绞盘台、折返台和东侧传送口已移除。

森林定位为深界一层上部，森林神庙解谜后才可乘吊台前往一层下部的晨曦绿谷。区域 ID、神庙条件、存档格式未改。F6 仅验证主城到森林的移动，不挂载 RPG 任务与战斗。F5 仍进入原主城。

PlayerController 的最低有效地面默认 −4.8 米，V2 单独设为 −12.5 米。自动测试使用移动输入走完下坡、切图、回城及上坡，并检查两端出生点不重叠传送区。

## M1.4 基础设施模块

![酒馆至公会的中层拱桥](screenshots/town_bridge.png)

从西侧石阶上到酒馆地块后向东过桥，或从下层集市沿两段石阶之间的谷地穿过桥洞。桥面保留石板路，桥身接入方案 D 遮挡。石阶和木栈道使用平滑通行碰撞，桥面单独使用薄碰撞体。

- `tools/build_town_infrastructure.py` 根据 `crossings` 的 kind 生成 stone 石阶与侧挡土墙、wood 支柱木栈道、arch 石拱桥、pier 临渊装卸栈台。四类模块共用栏杆，`cliff_rails` 另外定义临崖栏杆的两个端点。跨谷桥两端必须在各自台地边界，楼梯上端在崖边、下端落在低台地上。
- `TownRoads.gd` 逐层合并主路、支路与门前通道，按世界坐标铺石板。平路和门前通道改动可直接在 Godot 查看。调整连接设施的端点、宽度、类型或临崖栏杆后，须同步重建 Blender 资产和 Godot 碰撞。
- 在仓库根目录执行以下命令。保存前自行备份对派生文件的手工修改。按上文流程检查导出的 GLB 和源文件，再运行 Godot 导入与通行测试。

```sh
blender -b --factory-startup --python-exit-code 1 -P tools/build_town_infrastructure.py
blender -b -P tools/qa_blender_assets.py -- --blend assets/blender/TownInfrastructure.blend --out /tmp/infrastructure.png
```

源文件 BVH 检查有三处栏柱端部与石沿的接触，北石阶两处，石拱桥一处。栏柱按石沿坡度落在压顶面上。GLB 回读检查未报告异常。
