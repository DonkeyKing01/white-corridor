# 在本地运行与导出

## 从源码运行

1. 使用 Godot 4.5.1 标准版，导入 `game/project.godot`。
2. 等待首次资源导入完成，按 F5 运行。主场景为 `game/main.tscn`，使用 Forward+ 渲染。
3. 制作 Windows x64 版本时，在 Godot 的导出模板管理器安装匹配版本的标准模板。进入「项目 → 导出」，选 `Windows Desktop`。可执行文件已配置为嵌入式 PCK，导出到仓库根目录下的 `build/WhiteCorridor.exe`。请先建好 build 目录。

Godot 工程自带所需资源、音频和字体子集。Python 仅用于可选的压缩包制作和资源重建。

### 可选命令行流程

以下 PowerShell 命令均从仓库根目录执行。示例使用 PATH 中的 `godot`，也可将 `$engine` 设为本机 Godot 控制台程序的完整路径。命令行程序版本应为 4.5.1。

```powershell
$engine = "godot"
& $engine --headless --path game --import
& $engine --path game
```

无界面校验会加载经典场景、七张地图和 19 款座车，输出 `Verified profiles 19` 后自动退出。此模式跳过玩家配置与检查点的加载和保存。

```powershell
& $engine --headless --path game -- --verify-assets
New-Item -ItemType Directory -Path build -Force | Out-Null
& $engine --headless --path game --export-release "Windows Desktop" "../build/WhiteCorridor.exe"
```

### 可选打包

完成导出后执行 `python tools/package.py`，使用 Python 3.9 或更新版本的标准库即可。脚本在 build 目录生成下列文件。

| 文件 | 内容 |
|---|---|
| WhiteCorridor-1.9.zip | Windows 程序、玩家手册、测试记录、授权状态与第三方声明 |
| WhiteCorridor-1.9-Source.zip | Godot 工程、资源生成代码、回归测试、文档、第三方声明与仓库配置 |
| SHA256SUMS.txt | 本地导出程序及两个压缩包的 SHA-256 |

仅制作源码包时执行 `python tools/package.py --source-only`。此模式生成独立的 `SHA256SUMS-source.txt`。打包脚本会按文件清单写入内容，并检查压缩包的 CRC。新增资产类型后请同步更新 `tools/package.py`。

## 测试和资源重建

```powershell
& $engine --headless --path game --script "$PWD/tools/tests/campaign18.gd"
& $engine --headless --path game --script "$PWD/tools/tests/drives18.gd"
& $engine --headless --path game --script "$PWD/tools/tests/arena_perf18.gd" -- regions rounds=6 hz=20 seconds=180
```

`tools/tests` 收录玩法、自动驾驶、视效与性能测试。需要图形输出的脚本请使用窗口模式。可选的 PowerShell 辅助脚本从环境变量 `GODOT` 或 PATH 中的 `godot` 定位引擎。个别旧版对照测试的可选参数需要另备历史包。

- 地图烘焙见[山谷](../tools/valley/README.md)和[东线](../tools/eastern/README.md)。地形或道路调整后，暮色林场、双岭隘口、沙海驿站、椰林湾、树篱乡依次使用编号 2 至 6，运行 `& $engine --headless --path game --script "$PWD/tools/valley/bake.gd" -- 4` 可重建沙海驿站。
- [车辆美术](../tools/vehicle/README.md)使用 Python 的 NumPy、SciPy、embreex。村庄材质脚本另用 Pillow。游戏内建筑和植被也包含由 GDScript 生成的网格。
- 音频生成脚本在 `tools/audio`，使用 NumPy 和 SciPy。中文字体子集需用 fontTools 与自行准备的 Noto Sans SC 可变字体原文件 `engine/noto.ttf` 重建。修改游戏中文文案后先运行 `python tools/fonts.py`，再运行 `& $engine --headless --path game --script "$PWD/tools/bake_fonts.gd"`。
