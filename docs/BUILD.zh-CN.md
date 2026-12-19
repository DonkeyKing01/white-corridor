# 在本地运行与导出 2.6.0-preview.2.1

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

无界面校验会加载初始场景、七张地图和 57 款座车，输出 `Verified profiles 57` 后自动退出。此模式跳过玩家配置与检查点的加载和保存。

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
| WhiteCorridor-2.6.0-preview.2.1.zip | Windows 程序、玩家手册、测试记录、授权状态与第三方声明 |
| WhiteCorridor-2.6.0-preview.2.1-Source.zip | Godot 工程、资源生成代码、回归测试、文档、第三方声明与仓库配置 |
| SHA256SUMS.txt | 本地导出程序及两个压缩包的 SHA-256 |

仅制作源码包时执行 `python tools/package.py --source-only`。此模式生成独立的 `SHA256SUMS-source.txt`。打包脚本会按文件清单写入内容，并检查压缩包的 CRC。新增资产类型后请同步更新 `tools/package.py`。

### macOS 通用版

安装 Godot 4.5.1 标准版的 macOS 导出模板，完成上面的资源导入，创建 `build` 目录。在 Windows 上选择 `macOS` 预设，输出 ZIP，以保留应用包结构与程序的执行权限。该预设同时包含 arm64 与 x86_64。请将 `tools/macos/WhiteCorridor.svg` 保持在工程上一级的原路径。

本次发行使用 [rcodesign 0.29.0](https://github.com/indygreg/apple-platform-rs/releases/tag/apple-codesign%2F0.29.0) 重新生成临时签名。请将示例中的程序路径改为本机路径。

```powershell
& $engine --headless --path game --export-release "macOS" "../build/WhiteCorridor-macOS.zip"
python tools/macos/package_mac.py --rcodesign ./rcodesign.exe
python tools/macos/verify_bundle.py build/WhiteCorridor-2.6.0-preview.2.1-macOS-Universal.zip
```

省略 `--rcodesign` 和对应的路径会保留 Godot 的内置签名。打包脚本将应用、文档、第三方声明和启动说明写入 `build/WhiteCorridor-2.6.0-preview.2.1-macOS-Universal.zip`，同时输出同名 `.zip.sha256` 校验文件。

验证脚本检查 ZIP 完整性、执行权限、资源清单、两个 Mach-O 架构和签名哈希。Mac 实机上的首次启动、图形渲染、输入和系统信任检查仍待验证。本次发行采用临时签名，尚未取得 Apple Developer ID 签名和公证。请参阅 [Apple 的应用安全说明](https://support.apple.com/guide/mac-help/mh40616/mac)。

## 2.6.0-preview.2.1 自由作战计分

在「自由作战 → 胜负规则」切换计分方式。默认「战力积分＋据点控制」按击毁敌车的编队点数加分，误毁友车按友车价格扣分。每方首次夺取每处据点得 25 分，稳控每满 10 秒得 5 分。争夺或敌方单独压点会暂停计时，据点中立或易主后重新计时。首次奖励每方每点每局只发一次。「纯击毁数」仅统计击毁敌车的辆数，误杀和据点均不计分。时间到时总分高者胜，同分平局。阵营战役沿用章节目标。

用以下命令运行计分回归。人工核对时可设为 3 辆鼠式对 12 辆豆坦。若击毁数为 8 比 3，双方据点得分与误杀扣分均为零，默认规则下应为 800 比 1,200。结算页可逐项核对双方的总击毁辆数、击毁价值、战损价值、据点得分和误杀扣分。战损价值仅作统计。

```powershell
& $engine --headless --path game --script "$PWD/tools/tests/scoring23.gd"
```

## 2.2.1 开局选点

在 **自由作战** 中点 **选择出发位置**。按 **1–4** 依次选择 A 点前沿、B 点前沿、中路集结或后方基地，也可左键点击蓝色区域自选位置。按 **Enter** 确认后开始计时，按 **Esc** 返回编队。重新部署可再次选点。

[部署逻辑](../game/insertion.gd)检查地面通行、海岸边界和车辆间距，[战术地图界面](../game/insertion_ui.gd)绘制实际落点与建议目标。运行下列无窗口测试可检查七张地图的 12 对 12 部署、单挑、返回编队和重新部署，以及战役的章节开局流程。

```powershell
& $engine --headless --path game --script "$PWD/tools/tests/insertion23.gd"
```

测试通过时输出 `INSERTION23 starts=9 custom_maps=7 failures=0`，覆盖七张地图的自选落点和九次出发。

<a name="frame-log"></a>
## 2.2.0 本机帧日志

发行版进入主菜单后，默认由 [frame_watch.gd](../game/frame_watch.gd) 在后台记录游戏更新间隔。编辑器、无窗口模式与 `--verify-assets` 跳过自动记录。日志包含版本、启动时间、渲染方式、显卡、地图、对局时间、车辆、特效和场景节点数量。**数据只写入本机，游戏不会向外发送。**

日志位于工程的 [Godot 用户数据目录](https://docs.godotengine.org/en/4.5/tutorials/io/data_paths.html)，Windows 为 `%APPDATA%\WhiteCorridor44_Preview`，macOS 为 `~/Library/Application Support/WhiteCorridor44_Preview`。每次启动在 `frame-watch-a.log` 和 `frame-watch-b.log` 之间选择空位或较旧的文件。单份接近 512 KiB 时会从头写入。遇到卡顿，建议先复制本次日志，再重启游戏。

| 标记 | 读法 |
|---|---|
| `sample`、`exit` | 正常运行时约每 15 秒记录一次，退出时追加一条。 |
| `slow` | 相邻两次更新开始时间相隔至少 125 毫秒。`gap_ms` 为采样期内最大更新间隔，`update_ms` 为最长主循环更新时间。 |
| `stall`、`resume` | 约 4 秒没有进入或离开主循环时记录停顿，恢复后另记一条。`phase=update` 表示采样时在更新内，`phase=between` 表示处于两次更新之间。 |

这些标记有助于定位停顿时段。窗口失焦、系统休眠和场景加载也可能拉长更新间隔，判断原因时应对照实际操作和系统记录。

关闭当次记录时，在游戏命令末尾加 `-- --no-frame-log`。Windows 可从仓库根目录运行以下任意一条命令。

```powershell
& .\build\WhiteCorridor.exe -- --no-frame-log
& .\build\WhiteCorridor-Stable.exe -- --no-frame-log
```

macOS 将应用移到「应用程序」目录后，在终端执行下列命令。

```sh
open "/Applications/White Corridor Preview.app" --args -- --no-frame-log
```

## 2.2.0 性能对照

十项优化覆盖车辆与 AI、瞄具、据点地图、烟尘火光和方向光阴影。仅 Windows 的 **ECO 入口＋流畅画质** 使用 1024 × 1024 的方向光阴影贴图，其余组合保留 2048 × 2048。Forward+ 的标准档改用固定阴影柔化，精细档保留可变柔化。详见[逐场对比](性能对比-2.2.csv)和[测试环境与限制](优化与实测.md)。

以下测试使用无窗口模式。`hud22` 逐项预热 35 帧，再取 420 帧的界面 CPU 计时。`watch22` 在独立目录中启动日志线程，主动暂停 4.5 秒，验证停顿、恢复、退出和文件轮换。该暂停仅用于测试。

```powershell
& $engine --headless --fixed-fps 60 --path game --script "$PWD/tools/tests/hud22.gd"
& $engine --headless --path game --script "$PWD/tools/tests/watch22.gd"
```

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

## 2.6.0-preview.2.1 回归与车型资源

在仓库根目录运行下列测试。`migrate21` 使用独立配置检查 2.0 手动编队迁移、东线选车和阵营战役名单。`hud20` 覆盖 22 款车型、自由作战菜单和东线档案。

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

## 私网联机回归

使用 Godot 4.5.1 运行 `& $engine --headless --path game --script "$PWD/tools/tests/deploy_sync.gd"`，以回环地址和临时端口复测双人部署。测试分别忽略第一条载入、选点通知、载入确认、位置请求、位置确认、开战和压缩协商回复，确认只载入一次、座位与选点保留、客机收到连续快照。

`tools/tests/wan25.py` 的 `--miss-deploy` 会让第一位客机忽略初次选点通知，`--guest-exe` 可指定另一版 Windows 客机来跑兼容测试。

Preview 2.1 使用 WC26.P2。房主与第一名客人各带一队，其余玩家加入队内。默认测试双方各花 1200 点。使用 `--breach` 可让扩展车型参与撞击、掩体破坏和断线恢复回归。追加 `--full` 测试 12 对 12。每个进程都要确认自己的出生点。八人回归可加 `--late`，让第六名玩家延迟 2.2 秒进入战场，验证初始快照确认与开局时钟。测试覆盖下令、交火、阵亡选车、复活、掉线和重新接管。脚本缩短了部分场次的计时，并安排初始射界和一次击毁。

```powershell
$engine = (Get-Command godot).Source
foreach ($case in 'hangar','rounds2','repair_room2','ai_repair2','damage15','hud20','extended_fleet','structures3','crew3','duel_rules','friends_ui','duel_spawn','switch3','reconnect25') {
    & $engine --headless --path game --script "$PWD/tools/tests/$case.gd"
    if ($LASTEXITCODE) { throw $case }
}
```

在根目录使用 Python 3 和 Godot 4.5.1，先关闭其他本机测试房间。测试固定使用回环地址和独立测试存档。每次只运行一组。这些命令分别覆盖两人对战、三人对抗和完整的三分钟四人局。

```powershell
python tools/tests/friends25.py --engine (Get-Command godot).Source --count 2 --full --loss
python tools/tests/friends25.py --engine (Get-Command godot).Source --count 3 --loss
python tools/tests/friends25.py --engine (Get-Command godot).Source --count 4 --duration 180
```

同版本的 Windows 导出包也可使用 `--exe build/WhiteCorridor.exe` 代替 `--engine`。自由作战或单人车库按 L 打开联机。游戏在本地保存昵称、上次加入的房主地址和重连凭据。请将 **friends.cfg** 留在自己的设备上。

### Preview 专项

新增 35 款配置的原始资料见 `docs/upstream`。运行 `tools/vehicle/ratings20.gd` 从当前平衡表生成九国 57 种配置的 `docs/vehicles.csv`。

```powershell
foreach ($case in 'extended_fleet','crew3','structures3','save','lineup20','special20') {
    & $engine --headless --path game --script "$PWD/tools/tests/$case.gd"
    if ($LASTEXITCODE) { throw $case }
}
python tools/tests/wan25.py --engine $engine --out checks/duel8 --count 8 --duration 75 --delay 75 --jitter 25 --loss 3 --breach --rounds --late --blackout 48:1.5 --stall --seed 222
python tools/tests/wan25.py --engine $engine --out checks/full8 --count 8 --duration 52 --delay 105 --jitter 37 --loss 5 --full --rounds --stall --blackout 51:1.5 --seed 285
python tools/tests/wan25.py --engine $engine --out checks/breach --count 4 --duration 95 --delay 75 --jitter 25 --loss 3 --breach --blackout 45:2 --stall --seed 222
```

`--breach` 安排两队使用扩展车型，检查撞击、两处建筑的部分损伤、倒塌、离线期间的变化、换车和重连。两个车队各 1200 点。

### 可控弱网测试

在 Windows 上运行 Python 3.9+。每个 `--out` 目录须为新目录，房主使用回环 UDP 32445，中继使用 UDP 32446。测试只向本机回环端点发包。每位玩家运行一个独立进程，保存独立的测试配置和日志。以下命令从仓库根目录执行。

```powershell
$engine = (Get-Command godot).Source
& $engine --headless --path game --script "$PWD/tools/tests/reconnect25.gd"
python tools/tests/wan25.py --engine $engine --out checks/taps --count 2 --pulse --rounds --duration 26 --delay 90 --jitter 35 --loss 4
python tools/tests/wan25.py --engine $engine --out checks/four --duration 32 --delay 75 --jitter 25 --loss 3 --stall
python tools/tests/wan25.py --engine $engine --out checks/link --duration 38 --delay 110 --jitter 40 --loss 5 --blackout 29:1.5
python tools/tests/wan25.py --engine $engine --out checks/long --duration 180 --delay 70 --jitter 24 --loss 3 --stall --blackout 65:1 --blackout 128:2 --seed 222
```

- `--delay` 是单向延迟，`--jitter` 是单向均匀随机抖动的半幅，单位均为毫秒。`--loss` 是每个方向独立的丢包百分比。每个 `--blackout 开始秒数:持续秒数` 从中继启动时算起，按真实时间双向断流。开房、加载与游戏计时彼此独立。
- `--pulse` 设定匀速移动的参照车和可控装填时间。客机间隔两秒点射，每次按住 140 毫秒，偶数次点射额外中断 170 毫秒实时上行输入。比较 `PULSE` 行里发射总数和匀速目标画面速度的绝对误差，单位为米/秒。`--stall` 在四人测试中暂停 2 号客机处理约 530 毫秒。
- 可以用 `--exe build/WhiteCorridor.exe` 代替 `--engine $engine`。跨系统测试使用 WSL2 镜像网络、Ubuntu 24.04、原生 Linux Godot 4.5.1 与同版导出包的游戏资源。把 Linux 可执行文件与 PCK 放在 WSL 文件系统，追加 `--wsl-engine /path/to/godot --wsl-pack /path/to/game.pck --linux-roles 1 3`。角色 0 为房主。互换时指定 `--linux-roles 0 2`。先确认两侧能通过 IPv4 回环地址互发 UDP。
- `summary.json` 记录各端结果和最后一次中继采样。客机 `gap_ms` 记录两次可见更新的间隔，`link_ms` 是 ENet 估算的往返时间，`rtt_ms` 是每 750 毫秒发送的可靠测试消息往返耗时，会受到重传及排队影响。数组顺序为 P50、P95、P99、最大值、样本数。主动重连期间的离线时间单独处理。角色 1、3 在对抗测试中从红方视角显示比分，验证时统一转换到蓝方视角。
