# 环渊之城 V2 地形验收

在 Godot 4.8 打开 `scenes/overworld/AbyssEdgeTownV2.tscn`，按 F6 运行。WASD 或方向键移动，Tab 在跟随镜头与总览之间切换。F5 仍然启动原游戏。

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
