# 在本地运行与导出 2.1.0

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

无界面校验会加载经典场景、七张地图和 22 款座车，输出 `Verified profiles 22` 后自动退出。此模式跳过玩家配置与检查点的加载和保存。

```powershell
& $engine --headless --path game -- --verify-assets
New-Item -ItemType Directory -Path build -Force | Out-Null
& $engine --headless --path game --export-release "Windows Desktop" "../build/WhiteCorridor.exe"
```

### Windows 打包

Windows 双显卡电脑可使用 Intel 核显启动器。将启动器编译到与游戏相同的目录。

~~~powershell
& "$env:WINDIR\Microsoft.NET\Framework64\v4.0.30319\csc.exe" /nologo /target:winexe /optimize+ /platform:x64 /codepage:65001 /out:build\WhiteCorridor-Stable.exe /reference:System.Windows.Forms.dll tools\windows\Stable.cs
~~~

完成导出后执行 `python tools/package.py`，使用 Python 3.9 或更新版本的标准库即可。脚本在 build 目录生成下列文件。

| 文件 | 内容 |
|---|---|
| WhiteCorridor-2.1.zip | Windows 程序、玩家手册、测试记录、授权状态与第三方声明 |
| WhiteCorridor-2.1-Source.zip | Godot 工程、资源生成代码、回归测试、文档、第三方声明与仓库配置 |
| SHA256SUMS.txt | 本地导出程序及两个压缩包的 SHA-256 |

仅制作源码包时执行 `python tools/package.py --source-only`。此模式生成独立的 `SHA256SUMS-source.txt`。打包脚本会按文件清单写入内容，并检查压缩包的 CRC。新增资产类型后请同步更新 `tools/package.py`。

### macOS 通用版

安装 Godot 4.5.1 标准版的 macOS 导出模板，完成上面的资源导入，创建 `build` 目录。在 Windows 上选择 `macOS` 预设，输出 ZIP，以保留应用包结构与程序的执行权限。该预设同时包含 arm64 与 x86_64。请将 `tools/macos/WhiteCorridor.svg` 保持在工程上一级的原路径。

本次发行使用 [rcodesign 0.29.0](https://github.com/indygreg/apple-platform-rs/releases/tag/apple-codesign%2F0.29.0) 重新生成临时签名。请将示例中的程序路径改为本机路径。

```powershell
& $engine --headless --path game --export-release "macOS" "../build/WhiteCorridor-macOS.zip"
python tools/macos/package_mac.py --rcodesign ./rcodesign.exe
python tools/macos/verify_bundle.py build/WhiteCorridor-2.1-macOS-Universal.zip
```

省略 `--rcodesign` 和对应的路径会保留 Godot 的内置签名。打包脚本将应用、文档、第三方声明和启动说明写入 `build/WhiteCorridor-2.1-macOS-Universal.zip`，同时输出同名 `.zip.sha256` 校验文件。

验证脚本检查 ZIP 完整性、执行权限、资源清单、两个 Mach-O 架构和签名哈希。Mac 实机上的首次启动、图形渲染、输入和系统信任检查仍待验证。本次发行采用临时签名，尚未取得 Apple Developer ID 签名和公证。请参阅 [Apple 的应用安全说明](https://support.apple.com/guide/mac-help/mh40616/mac)。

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

## 2.1.0 回归与车型资源

在仓库根目录运行下列测试。`migrate21` 使用独立配置检查 2.0 手动编队迁移、东线选车和阵营战役名单。`hud20` 覆盖 22 款车型、14 项自由作战菜单和东线档案。

```powershell
foreach ($test in @("migrate21","balance20","lineup20","hud20","spawn20","special20","damage15","nav24","drives18")) {
    & $engine --headless --path game --script "$PWD/tools/tests/$test.gd"
    if ($LASTEXITCODE -ne 0) { throw "$test failed ($LASTEXITCODE)" }
}
```

仓库已带烘焙好的车辆资源。德国鼠式、日本九四式轻装甲车（豆坦）和苏联 KV-2 各有独立模型，包含近、中、远三档细节。重建这三款车时，先按[车辆美术指南](../tools/vehicle/README.md)安装依赖，再运行下列命令。脚本名和参数沿用 2.0 的命名。

```powershell
python -B tools/vehicle/bonus20.py
& $engine --headless --path game --script "$PWD/tools/vehicle/bake.gd" -- --bonus20
```

调整游戏数值后，可单独运行 `& $engine --headless --path game --script "$PWD/tools/vehicle/ratings20.gd"`，按阵营重新生成 [docs/vehicles.csv](vehicles.csv)。
