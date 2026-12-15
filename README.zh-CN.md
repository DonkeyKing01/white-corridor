<div align="center">

# ❄️ 白色走廊

**驾驶 32 号车，穿过两处积雪的路口，去林场接应等候的友军。**

<p align="center">
  <a href="README.md"><img alt="English" src="https://img.shields.io/badge/English-dbeafe?style=flat-square"></a>
  <a href="README.zh-CN.md"><img alt="简体中文" src="https://img.shields.io/badge/%E7%AE%80%E4%BD%93%E4%B8%AD%E6%96%87-1f6feb?style=flat-square"></a>
</p>

<p align="center">
  <a href="#play"><img alt="Version 1.9.0" src="https://img.shields.io/badge/Version-1.9.0-d19736"></a>
  <a href="https://godotengine.org/download/archive/4.5.1-stable/"><img alt="Godot 4.5.1" src="https://img.shields.io/badge/Godot-4.5.1-478CBF?logo=godotengine&logoColor=white"></a>
  <a href="https://github.com/DonkeyKing01/white-corridor/releases/download/v1.9.0/WhiteCorridor-1.9.zip"><img alt="Windows x64" src="https://img.shields.io/badge/Windows-x64-1667AB"></a>
  <a href="https://github.com/DonkeyKing01/white-corridor/releases/download/v1.9.0/WhiteCorridor-1.9-macOS-Universal.zip"><img alt="macOS Universal 2" src="https://img.shields.io/badge/macOS-Universal%202-333333"></a>
  <a href="#modes"><img alt="Single-player PvE" src="https://img.shields.io/badge/PvE-Single%20player-527450"></a>
  <a href="docs/说明与史料.md"><img alt="Simplified Chinese interface" src="https://img.shields.io/badge/Interface-zh--CN-525962"></a>
</p>

<p align="center">
  <b>七个阵营 · 十六章战役 · 十九款战车 · 七张地图</b><br>
  <a href="#play">开始游戏</a> · <a href="#footage">实机片段</a> · <a href="#maps">战场一览</a> · <a href="#build">源码编译</a> · <a href="docs/说明与史料.md">玩家手册与史料</a>
</p>

<a href="#footage"><img src="docs/media/hero.jpg" width="880" alt="白色走廊 · 暮色中的雪地车队"></a>

*一款以二战为背景的单人坦克游戏。支持 Windows 与 macOS 离线运行，简体中文界面，键盘和鼠标操作。*

</div>

---

<a name="play"></a>
## 快速开始

**[Windows x64](https://github.com/DonkeyKing01/white-corridor/releases/download/v1.9.0/WhiteCorridor-1.9.zip)**　完整解压 ZIP，双击 `WhiteCorridor.exe`。首次启动时请等待几秒钟，让游戏准备场景和着色器。

**[macOS 通用版](https://github.com/DonkeyKing01/white-corridor/releases/download/v1.9.0/WhiteCorridor-1.9-macOS-Universal.zip)**　适用于 Apple 芯片和 Intel Mac。解压后将 `White Corridor.app` 拖入「应用程序」。部分键盘需按 Fn + F1 查看操作手册。

Mac 版使用临时签名，尚未取得 Apple Developer ID 签名和公证。[macOS 可能拦截首次启动](https://support.apple.com/guide/mac-help/mh40616/mac)。已在 Windows 上检查双架构程序和游戏资源，Mac 实机运行待验证。

两个版本也可从 [itch.io](https://donkeyking01.itch.io/white-corridor) 下载。

**从源码启动**　用 Godot 4.5.1 标准版导入 [game/project.godot](game/project.godot)，等资源导入完成后按 **F5**。仓库已包含运行所需的模型、场景、音效和字体。

### 第一局，沿着椰林湾开三分钟

选 **自由作战 → 太平洋 · 椰林湾**，双方选美国和日本，编队预算各 **1,200 点**，时长设为 **3 分钟**，点 **开始行动**。这是下方太平洋片段用的设置。每次抽签，双方抽到的车型和数量都可能变化。

| 想做什么 | 按键 |
|---|---|
| 驾驶和制动 | **W A S D** · **空格** |
| 自由环视、放大和切换倍率 | 按住 **鼠标中键** · **右键** · **滚轮** |
| 查看四个据点的归属 | 按住 **Tab** 或 **M** |
| 查看操作手册、隐藏界面、切换全屏 | **F1** · **H** · **F11** |

<a name="footage"></a>
## 实机片段

<p align="center">
  <img src="docs/media/gameplay.gif" width="672" alt="从太平洋海滩驶向椰林，切换到雪原和密林的瞄具视角">
  <br><sub>全部画面取自 Godot 原生游戏。太平洋对局由脚本自动驾驶，雪地遭遇战使用引擎编排镜头。</sub>
</p>

<a name="modes"></a>
## 三种玩法

| 模式 | 这局要做什么 | 怎么赢 |
|---|---|---|
| **经典行动** | 在同名关卡「白色走廊」里，驾驶 32 号车穿过农场岔路和村口，到林场接应友军。 | 在最后一个区域累计坚守 25 秒，并清除剩余敌车。标准难度会在前两个路口保存检查点。 |
| **阵营战役** | 送邮袋、接车队、恢复联络。苏德各三章，美、英、日、意、法各两章。 | 每章有单独的目标与时限，七个阵营分别保存进度。 |
| **自由作战** | 选双方阵营、车型涂装和编队预算。每队可用 600、900 或 1,200 点抽取车辆。 | 时间到时全队击毁数领先的一方获胜，同分算平局。己方据点可补给和重新部署。 |

**占了点，还要留下来吗？** 友车会自己选择路线，也会回到据点补给。你可以等车辆恢复再走，也可以赶去接应另一队。地图上占的地方多，结算时仍可能输在击毁数上。

<a name="maps"></a>
## 雪原之外的三处战场

<table>
<tr>
<td width="33%" align="center"><a href="docs/media/desert.jpg"><img src="docs/media/desert.jpg" alt="北非 · 沙海驿站"></a></td>
<td width="33%" align="center"><a href="docs/media/island.jpg"><img src="docs/media/island.jpg" alt="太平洋 · 椰林湾"></a></td>
<td width="33%" align="center"><a href="docs/media/normandy.jpg"><img src="docs/media/normandy.jpg" alt="诺曼底 · 树篱乡"></a></td>
</tr>
<tr>
<td valign="top"><b>北非 · 沙海驿站</b><br><sub>铁路横穿沙丘。英军的「沙海值守」要你在南水塔等候失联车组。</sub></td>
<td valign="top"><b>太平洋 · 椰林湾</b><br><sub>沿海滩前行，或从红土路穿过密林。在「椰林邮车」里，把刚卸下的邮袋送到山脚仓库。</sub></td>
<td valign="top"><b>诺曼底 · 树篱乡</b><br><sub>树篱将果园一块块分开。「果园路标」要求车队控制两处据点，再与友车在其中一处会合。</sub></td>
</tr>
</table>

三张战区图取自引擎编排镜头。另有山谷会战、维斯瓦河畔、暮色林场和双岭隘口四张冬季地图。战场参考历史环境，路线和任务按游戏节奏设计，详见[取景与史料](docs/说明与史料.md)。

<details>
<summary>展开大图 · 任务简报、据点地图、实机视角</summary>

**法国战役 · 果园路标**

![法国战役 · 果园路标](docs/media/campaign.jpg)

**诺曼底 · 据点地图**

![诺曼底 · 据点地图](docs/media/map.jpg)

**自由作战 · 太平洋海岸**

![自由作战 · 太平洋海岸](docs/media/pacific.jpg)

**自由作战 · 游戏内瞄具**

![自由作战 · 游戏内瞄具](docs/media/sight.jpg)

**冬季战场 · 引擎编排镜头**

![冬季战场 · 引擎编排镜头](docs/media/winter.jpg)

</details>

<a name="build"></a>
## 源码编译

安装 [Godot 4.5.1 标准版](https://godotengine.org/download/archive/4.5.1-stable/) 和目标平台对应的导出模板。以下 PowerShell 命令从仓库根目录执行。把 `godot` 加入 PATH 或将第一行改为控制台程序的完整路径。

```powershell
$engine = "godot"
& $engine --headless --path game --import
& $engine --headless --path game -- --verify-assets
New-Item -ItemType Directory -Path build -Force | Out-Null
& $engine --headless --path game --export-release "Windows Desktop" "../build/WhiteCorridor.exe"
python tools/package.py
```

上面最后两条命令用于 Windows 版。制作 macOS 版时，用下面三条替换。示例使用 [rcodesign 0.29.0](https://github.com/indygreg/apple-platform-rs/releases/tag/apple-codesign%2F0.29.0) 重新生成临时签名，请按实际安装位置替换路径。

```powershell
& $engine --headless --path game --export-release "macOS" "../build/WhiteCorridor-macOS.zip"
python tools/macos/package_mac.py --rcodesign ./rcodesign.exe
python tools/macos/verify_bundle.py build/WhiteCorridor-1.9-macOS-Universal.zip
```

最后一步用 Python 3.9 以上版本打包。单独生成源码包可执行 `python tools/package.py --source-only`。字体、地形和车辆资源的制作方法见[编译与资源重建](docs/BUILD.zh-CN.md)。

## 仓库结构

| 目录 | 内容 |
|---|---|
| [game/](game/) | 运行入口、场景、GDScript、着色器、字体和音频 |
| [tools/](tools/) | 地形、车辆和音效生成工具，发行打包脚本 |
| [tools/tests/](tools/tests/) | 自动通关、地图切换与性能测试 |
| [docs/](docs/) | 玩家手册、史料来源、游戏截图和实测记录 |

## 实测记录

- 1.9 版用脚本自动驾驶，在标准难度下完成 **16 章**。发行版资源检查覆盖 **7 张地图和 19 款战车**。
- [六局连续换图](docs/战区实测.csv)每局模拟 180 秒，场上 14 至 19 辆车，按 20 Hz 固定步长运行。单步 CPU 耗时中位数为 **0.963 毫秒**。画面渲染另见 [Vulkan 采样与测试条件](docs/优化与实测.md)。

反馈问题时，请附上版本、地图、玩法、难度、画质和最短复现步骤。分享截图前请遮住个人信息。

## 致谢与许可

采用 [Godot](https://godotengine.org/)、Anton 和 Noto Sans SC。项目原创代码、美术、音频及文档的开源许可待定。详见 [NOTICE](NOTICE.md) 和[第三方许可声明](legal/)。
