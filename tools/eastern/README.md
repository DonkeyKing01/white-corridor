# 维斯瓦河畔

虚构的波兰河谷聚落，时间设定在 1945 年 1 月。地图范围为 960 × 1240 米，游戏地形与路网由 `game/eastern.gd` 定义。初始点和四个据点坐标见 `SITES_XZ`，道路折线见 `ROUTES`。冰河中心线通过 `river_z(x)` 查询，桥面与冰面均可通行。桥梁两侧的桁架设有碰撞。

修改道路或地形函数后，在仓库根目录使用 PowerShell 重新烘焙并检查地形。Godot 需要能读取游戏已有的导入缓存。

```powershell
$engine = "godot"
& $engine --headless --path game --script "$PWD\tools\eastern\bake.gd"
& $engine --headless --path game --script "$PWD\tools\eastern\inspect.gd"
```

烘焙会更新 `game/eastern/lanes.res` 与 `game/eastern/terrain.scn`。编辑河道时，同步调整 `game/eastern/roads.gdshader` 中顶点至河心的距离函数。

独立检查覆盖 5 个起止点的 10 组双点连通性、每米道路与障碍间距、路网贴图误差和主要地标碰撞。带渲染运行 `inspect.gd` 会在工具目录写入 8 张图片，依次为出发地、风车、南货场、桥面、北站、河谷全景及两张破晓图。拍摄时关闭飘雪，每个机位预热 9 帧并统计 12 帧的环境绘制耗时。完整对局性能应另行测量。
