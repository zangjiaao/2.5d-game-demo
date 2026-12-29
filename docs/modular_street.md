# 模块化建筑与街道生成

在 Godot 4.8 打开 [ModularStreet.tscn](../scenes/overworld/ModularStreet.tscn)，按 F6。沿路使用 WASD 移动，靠近正门按 E 进入，在室内南门按 E 返回。样板街独立于主线和 Beauty Corner。仓库包含生成好的模型、碰撞布局和室内场景，试玩无需安装 Blender。

![Godot 实机画面，出生点正对杂货铺](screenshots/modular_street.png)

## 重新生成

修改 [street.json](../data/town/street.json)，在仓库根目录运行以下命令。Python 仅需标准库，建模依赖 Blender 5.3 自带的 Python 环境。

```bash
python3 tools/town/build.py --blender blender --godot godot
```

可用环境变量 `BLENDER` 和 `GODOT` 指定可执行文件。使用 `--config 路径` 切换输入。输出目录固定为 `generated/town/`，同名文件会被覆盖，清单以外的旧文件不会自动删除。检查 Git 差异后再提交。

修改几何时可先加 `--assets-only`，在 Godot 导入前查看 `generated/town/.source/<id>.png` 的南、东、西、顶四视图。该隐藏目录还包含逐栋 Blender 源文件、独立 GLB、原始 QA 报告和可编辑的 `scatter.blend`。游戏使用较小的 glTF + BIN，引用仓库已有贴图。

## 配置约定

所有尺寸以米为单位，平面使用 Godot X/Z。矩形依次是最小 X、最小 Z、最大 X、最大 Z。当前模板为单排直街，立面固定在 Z=0，朝向 +Z。角色活动范围是建筑前沿至道路南边界，后院和远景仅用于布景。

| 字段 | 含义 |
|---|---|
| `bounds`、`road` | 布景范围和道路禁放区。道路宽度和门前纵深均至少 2 米 |
| `id`、`kind`、`label` | 唯一文件名、建筑类型和进门提示。复制条目时需更换 id 和 x |
| `x`、`width`、`depth` | 门中心横坐标、建筑宽度 7–10 米、进深 5–7 米 |
| `ridge`、`dormers` | 屋脊相对檐口高度 2.5–3.5 米，老虎窗 0–2 个 |
| `decor` | 可选挂件 `sign` 招牌、`lamp` 壁灯、`barrel` 木桶、`flowers` 花箱。招牌沿用酒馆图案 |
| `seed`、`vegetation` | 散布种子，各类模型的抽样权重和占地半径。支持 WallGrass、FlowerBush、FernRock、Cypress |

铁匠铺使用双烟囱与深色石墙，商铺带双雨棚，孤儿院采用宽开间和双老虎窗，民居使用紧凑开间，酒馆采用单烟囱与招牌。外墙、半木筋和弧形瓦顶复用 Beauty Corner 生成函数。平铺纹理按每 3.2 米 128 美术像素投影，门窗等独立图案保留原比例。室内通过继承双层酒馆场景共享楼梯、房间和阳台，按类型配置柜台人物、灯色、名称和返回坐标，家具布局仍共用。

## 空间规则与检查

1. 建筑四周预留 1.2 米供屋檐和挂件使用，门前保留 2.6 米宽的通道直达路边。每个挂点在清单里以相对门中心的 X、高度、向南距离表示，场景中对应同名 Marker3D。
2. Geometry Nodes 在地块面上执行最小间距 1.45 米的泊松盘采样。Geometry Proximity 计算到建筑、门前通道和道路面的距离，Delete Geometry 清除过近的点。Python 对实际半径对应的方形占地再次检查边界与重叠。Godot 根据旋转后的模型包围盒缩放并实例化植被。
3. `qa_blender_assets.py` 在合并网格上检查 UV、退化面、悬空构件与 BVH 相交。生成器补查闭合壳体朝向、法线连续性和越界顶点。`tools/town/gate.py` 按构件名限定允许的连接，包括屋瓦搭接梁木、老虎窗嵌入屋面、穿顶烟道、桶箍和窗台花箱。水平挑楼板和烟囱盖由下方主体支撑，薄杆端点算法对这两类板件的提示保留在原始报告中。其他未识别的接触会使构建失败。
4. `qa_walkability_flow.gd` 运行原有双层室内和街角检查，再检查样板街胶囊连通性、1 米宽入口净空及连续步行往返。`qa_doors.gd` 单独触发交互并检查室内场景与返回位置。最后执行项目基础和物理回归测试。
