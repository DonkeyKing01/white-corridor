# 战车模型工具

游戏运行直接读取 `game/vehicle/` 下的 Godot 资源。模型、材质噪声和字模由项目原创，车身轮廓、编号、涂装与随车行李均为虚构设定。

## 重建

在项目根目录用 PowerShell 运行以下命令。烘焙工具在 Python 3.13、Godot 4.5.1 上验证过。只编译游戏时可以跳过这一步。

```powershell
python -m pip install --target tools/vehicle/deps numpy scipy embreex
python tools/vehicle/forge.py
$script = (Resolve-Path tools/vehicle/bake.gd).Path
& godot --headless --path game --script $script
.\tools\vehicle\preview.ps1
```

`forge.py` 生成几何、环境光遮蔽与材质噪声数据，`bake.gd` 将它们转换为压缩的 Mesh 和 ImageTexture 资源。预览脚本会调用项目的光照、地形和色调着色器，在本目录写入六张渲染截帧。

## 运行时

车辆分为三个网格。顶点色 RGB 存储带遮蔽的涂装色，Alpha 编码材质类型。轮组通过 UV 存储局部轴心，履带以 UV 存储相邻链节的位置差。UV2 选择轮组、链节和编号字模。泥浆、积雪与磨损使用随车辆运动的三平面纹理采样。

## 林地预览

运行 `./tools/vehicle/treeview.ps1` 可用独立测试场景重拍林地。该场景包含同一套地形、道路、日光、天空和调色，另有五种树木的近景样本。结果文件为 `trees0.png` 至 `trees3.png`。

## 模型分级测试

`forge.py` 同步生成三档几何。近景保留完整模型，中远景简化细小倒角、车轮与履带，沿用相同的字模和动画通道。`bake.gd` 把各档索引合并到同一个 ArrayMesh。Godot 按投影尺寸切换，缩小视场后会恢复细节。

用实际渲染设备运行下列独立测试，依次检查近、中、远景及中景放大的图元数。

```powershell
$testPath = (Resolve-Path tools/vehicle/verify_lod.gd).Path
& godot --path game --resolution 1280x720 --audio-driver Dummy --script $testPath
```

## 1.4 外观与投影检查

`vehicle.gd` 支持 `build(enemy, number, profile)` 和 `set_profile(profile)`。0 与 1 共用橄榄色车体，2 为旧冬季车，3 为方形灰褐冬装，4 为圆形草绿车，5 为宽体灰绿冬装。各车型外观与队伍独立，省略车型参数时按敌我选择默认车型。美术造型采用原创游戏比例。

单独重建新增的三套模型时，运行 `python tools/vehicle/forge.py --variants`，然后在上文的 Godot 烘焙命令末尾追加 `-- --variants`。执行 `.\tools\vehicle\proof14.ps1` 可将六种外观及冬季视场对比写入 `checks/models14`，并验证三组双车的图元变化。图元数仅用于校验细节切换效果。
