# 环渊城 · 正投影实体模型

打开 [TownSurvey.blend](../assets/blender/TownSurvey.blend)，按小键盘 0 切换相机与自由视角。默认相机 Plan 朝北。轮廓、铺面、石阶、桥架、建筑、喷泉和相机分属七个集合，可以单独隐藏。生成器从空场景开始，所有几何体和材质都在文件内。

| 北向俯视 | 东南斜视 |
| --- | --- |
| ![俯视](screenshots/maquette_Plan.png) | ![斜视](screenshots/maquette_Axon.png) |

![正视](screenshots/maquette_Front.png)
![东侧](screenshots/maquette_East.png)

## 栈台、道路与风车修订

| 栈台下降装置 | 喷泉西侧分岔 | 谷底风车 |
| --- | --- | --- |
| ![吊笼](screenshots/maquette_Hoist.png) | ![路口](screenshots/maquette_Fork.png) | ![风车](screenshots/maquette_Mill.png) |

栈台末端移除塔屋和两只吊斗，改为卷筒、双滑轮和单个载人吊笼。吊笼位于下降途中，沿栈台轴线距末端 0.50 米。西侧路口整片铺石，两条石阶各与路口共用一条边。谷底风车使用水平轮轴和四片竖直旋转的帆叶，按完整扫掠半径计算，最低点离地约 2.37 米。装置均为静态模型。

## 放样依据

在 1024 × 1024 设计图左侧直接取轮廓和设施位置。用右上立面的米尺估算每米 8 个图像像素，Blender 坐标为 X = (u − 350) / 8、Y = (500 − v) / 8。以崖底为零，保持竖直方向为 Z。贴图坐标按切平面每 3.2 米一格生成，现阶段采用纯色模型材质。

| 图上锚点 | 像素 (u, v) | 台面标高（米） |
| --- | --- | --- |
| 北院主楼 | 245, 151 | 40 |
| 东侧钟楼 | 419, 243 | 35 |
| 西岸酒馆 | 130, 425 | 29 |
| 十字屋顶公会 | 338, 409 | 30 |
| 悬挑栈台外端 | 662, 534 | 30 |
| 喷泉 | 390, 710 | 25 |
| 南门 | 506, 742 | 25 |
| 南侧小屋 | 309, 832 | 21 |
| 谷底风车 | 376, 906 | 3 |

设计图的三视图在台阶、塔楼、东侧梯架的投影上不能逐一对应。以俯视图为准，正侧视辅助确定层次。主门 25 米和谷底 3 米按图面标注解读，其他标高由立面估算。东侧用三层外挑平台和垂梯表达下潜关系。西岸和东侧的风车仍沿用水平叶轮。楼体为体量模型，交叉屋翼、岩层与基础相互嵌接，未制作室内、机械动画或角色碰撞。该文件独立于 Godot 的 F5 和 F6 场景。

## 重建和检查

以下首条命令会覆盖模型文件，手工修改请另存副本。使用 Blender 5.3 在仓库根目录执行。

```sh
blender -b --python-exit-code 1 -P tools/build_survey_maquette.py
blender -b --python-exit-code 1 -P tools/qa_blender_assets.py -- --blend assets/blender/TownSurvey.blend --out /tmp/maquette.png --json-out /tmp/maquette.json
blender -b assets/blender/TownSurvey.blend --python-exit-code 1 -P tools/qa_survey_connections.py
```

四视图检查配合上方完整构图使用。逐对象检查未发现退化面、UV 拉伸、尺度异常或对象内部的 BVH 重叠。独立编辑的细长网格会被逐对象检查标为悬空，涉及踏步包边、栏杆、桥板、屋脊、檐口、铺面、风帆、吊索和附属件。它们的支承体属于其他对象。跨对象检查使用世界坐标 BVH，每侧容差 2.5 厘米，验证 3404 个网格与主体形成单一接触网络。它不能证明结构承重、所有接头双端固定或角色可达。
