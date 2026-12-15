# 大地图构建和检查

`game/valley.gd` 继承基础场景，载入已经预烘焙的 `valley/terrain.scn` 和 `valley/lanes.res`。地形按 80 个可独立裁剪的区块组织，每个区块 48 × 48 个网格单元。场内网格间距 3 米，边界外的格距按二次曲线渐增。路网距离场每米有两个采样点，最大记录距离为 20 米。路网裁剪至战区后共 6.454 公里。

调整 `NETWORK` 或地形高度函数后，从项目根目录运行以下命令。

```powershell
$script=(Resolve-Path 'tools/valley/bake.gd').Path
& godot --headless --path game --script $script
.\tools\valley\inspect.ps1
```

检查脚本按米采样道路中心线，验证 5 处据点的最小空旷半径，按 3 米格距和 2.36 米障碍外扩测试全部 10 对据点的 A* 路径，并拍摄 7 个固定镜头。使用 `--headless` 调用 `inspect.gd` 可单独执行路网检测。

地图是原创虚构场景。树林使用多级简化，选取部分大树实体参与寻路和碰撞。小型树木和远景林带仅作环境装饰。道路和据点均有独立的净空约束。
