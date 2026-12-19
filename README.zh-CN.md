<div align="center">

# ❄️ 白色走廊

**七国战役，十六道命令。好友房支持 2–8 人分队对战。**

<p align="center">
  <a href="README.md"><img alt="English" src="https://img.shields.io/badge/English-dbeafe?style=flat-square"></a>
  <a href="README.zh-CN.md"><img alt="简体中文" src="https://img.shields.io/badge/%E7%AE%80%E4%BD%93%E4%B8%AD%E6%96%87-1f6feb?style=flat-square"></a>
</p>

<p align="center">
  <a href="https://github.com/DonkeyKing01/white-corridor/releases/tag/v2.6.0-preview.2.1"><img alt="2.6.0 Preview 2.1" src="https://img.shields.io/badge/Preview-2.6.0--preview.2.1-d19736"></a>
  <a href="https://godotengine.org/download/archive/4.5.1-stable/"><img alt="Godot 4.5.1" src="https://img.shields.io/badge/Godot-4.5.1-478CBF?logo=godotengine&logoColor=white"></a>
  <a href="https://github.com/DonkeyKing01/white-corridor/releases/download/v2.6.0-preview.2.1/WhiteCorridor-2.6.0-preview.2.1.zip"><img alt="Windows x64" src="https://img.shields.io/badge/Windows-x64-1667AB"></a>
  <a href="https://github.com/DonkeyKing01/white-corridor/releases/download/v2.6.0-preview.2.1/WhiteCorridor-2.6.0-preview.2.1-macOS-Universal.zip"><img alt="macOS Universal 2" src="https://img.shields.io/badge/macOS-Universal%202-333333"></a>
  <a href="#modes"><img alt="2–8 players" src="https://img.shields.io/badge/PvP-2%E2%80%938-527450"></a>
  <a href="docs/说明与史料.md"><img alt="Simplified Chinese interface" src="https://img.shields.io/badge/Interface-zh--CN-525962"></a>
</p>

<p align="center">
  <b>九个阵营 · 十六章战役 · 57 种配置 · 七张地图</b><br>
  <a href="#play">开始游戏</a> · <a href="#scoring">胜负规则</a> · <a href="#deployment">开局选点</a> · <a href="#performance">性能优化</a> · <a href="#skirmish">自由作战</a> · <a href="#footage">实机片段</a> · <a href="#maps">战场一览</a> · <a href="#build">源码编译</a> · <a href="docs/说明与史料.md">玩家手册与史料</a>
</p>

<a href="#footage"><img src="docs/media/hero.jpg" width="880" alt="白色走廊 1.9 · 暮色中的雪地车队"></a><br>
<sub>白色走廊 1.9 · 暮色中的雪地车队</sub>

*二战坦克战，支持单人和局域网好友房。支持 Windows 与 macOS 离线运行，简体中文界面，键盘和鼠标操作。*

</div>

---

<a name="play"></a>
## 2.6.0 Preview 2.1 · 好友联机预览版

[下载 Windows x64 版](https://github.com/DonkeyKing01/white-corridor/releases/download/v2.6.0-preview.2.1/WhiteCorridor-2.6.0-preview.2.1.zip) · [下载 macOS 通用版](https://github.com/DonkeyKing01/white-corridor/releases/download/v2.6.0-preview.2.1/WhiteCorridor-2.6.0-preview.2.1-macOS-Universal.zip) · [更新说明与校验文件](https://github.com/DonkeyKing01/white-corridor/releases/tag/v2.6.0-preview.2.1)

建议全员更新至 **2.6.0-preview.2.1**，协议为 `WC26.P2`，进度单独保存。[预览版指南与车型表](docs/PREVIEW.zh-CN.md)

**部署同步热修**　房主会补发选点和开战通知，客机自动重试载入确认和选点请求。等待页会显示同步进度，已确认的位置会保留。Preview 2 与本版可互连。

**按 G 进车库**，筛选 57 种车辆、按 Tab 比较两种弹药、按 V 查看细节，或直接试驾。战斗中按 **E** 切换 AP 穿甲弹和 HE 高爆弹，高爆弹可波及 6 米范围内的车辆和掩体。**B** 保留换车。房主可在大厅改战区、时长和点数，每队最多 4 名真人，AI 补足编队，最多 12 对 12。

<p align="center"><img width="100%" alt="车库中的虎王" src="docs/media/preview2-garage.png"></p>

本版在 Beta 3 双队长对战的基础上整合了 [LeslieChung156 的 PR #1](https://github.com/DonkeyKing01/white-corridor/pull/1)。自由作战和联机新增 35 种车辆配置、建筑破坏、车体撞击及中文乘员语音。战后和试验车型归入扩展车库，战役保留原有 22 款。队长按 PgUp / PgDn 翻页，按住 Shift 翻看对手。

1. 在 **自由作战** 设定地图、时间和双方预算，按 **L**。房主选择局域网或 Tailscale 的 IPv4 地址建房，好友用各自昵称和房主地址加入。
2. 房主与首位加入者各带一队，独立选择国家、座车和编队。双方各有 **600、900 或 1200 点**。其余玩家可换队并选空车，AI 驾驶其余车辆。客人准备后，房主点击「前往部署」。每人可在己方区域自选出发点。
3. **5** 选择据点。队长按 **1 / 2 / 3 / 7** 指挥 AI 跟随、驻守、推进或自主行动。阵亡后或在安全己方据点停车时按 **B** 换车，左右选择，**Enter** 确认。单人自由作战也支持换车。
4. 按住 **N** 查看车组与延迟。客机掉线后由 AI 接手，使用原昵称和地址重连。跨独立的 Tailscale 网络轮流开房时，请[互相共享各自的电脑](https://tailscale.com/docs/features/sharing)，确认房主允许游戏接收 UDP 32445。

[玩家手册](docs/说明与史料.md) · [弱网测试](docs/优化与实测.md) · [各端数据](docs/net-preview-2.csv) · [本地编译与回归](docs/BUILD.zh-CN.md)

七国 16 章加入分路反攻、护送、压制与换防。英国「沙海值守」标准难度需要守住 4 波共 220 秒，团队击毁至少 6 辆，并清除近距离火力。

<p align="center"><img width="49%" alt="Private room" src="docs/media/preview2-room.png"> <img width="49%" alt="HE hits two targets" src="docs/media/preview2-he.png"></p>

## 快速开始

**[Windows x64](https://github.com/DonkeyKing01/white-corridor/releases/download/v2.6.0-preview.2.1/WhiteCorridor-2.6.0-preview.2.1.zip)**　完整解压 ZIP，双击 `WhiteCorridor.exe`，由 Godot 默认选择显卡。首次加载场景和着色器可能需要几秒钟。

**Windows 核显模式**　双显卡笔记本配有 Intel UHD、HD Graphics 或 Iris 核显及 64 位 Vulkan 驱动时，以普通用户身份双击同目录的 `WhiteCorridor-Stable.exe`。主菜单右下角会显示 **ECO**，默认以 1280 × 720 窗口、流畅画质、45 FPS 上限运行。两个入口共用存档，显示设置分开保存。

**[macOS 通用版](https://github.com/DonkeyKing01/white-corridor/releases/download/v2.6.0-preview.2.1/WhiteCorridor-2.6.0-preview.2.1-macOS-Universal.zip)**　适用于 Apple 芯片和 Intel Mac。解压后将 `White Corridor Preview.app` 拖入「应用程序」。部分键盘需按 Fn + F1 查看操作手册。

Mac 版使用临时签名，尚未取得 Apple Developer ID 签名和公证。[macOS 可能拦截首次启动](https://support.apple.com/guide/mac-help/mh40616/mac)。Mac 实机运行待验证。

游戏另有 [itch.io 项目页](https://donkeyking01.itch.io/white-corridor)。

**从源码启动**　用 Godot 4.5.1 标准版导入 [game/project.godot](game/project.godot)，等资源导入完成后按 **F5**。仓库已包含运行所需的模型、场景、音效和字体。

### 第一局，沿着椰林湾开三分钟

选 **自由作战 → 太平洋 · 椰林湾**，双方选美国和日本，编队预算各 **1,200 点**，时长设为 **3 分钟**。点 **选择出发位置**，按 **1** 选 A 点前沿，再按 **Enter** 出发。下方太平洋片段使用相同的阵营、预算和时长。每次抽签，双方抽到的车型和数量都可能变化。

| 想做什么 | 按键 |
|---|---|
| 驾驶和制动 | **W A S D** · **空格** |
| 自由环视、放大和切换倍率 | 按住 **鼠标中键** · **右键** · **滚轮** |
| 查看四个据点的归属 | 按住 **Tab** 或 **M** |
| 查看操作手册、隐藏界面、切换全屏 | **F1** · **H** · **F11** |

<a name="scoring"></a>
## 自由作战，怎样才算赢？

**3 辆鼠式对 12 辆豆坦，双方各花 1,200 点。** 假设两队都没有据点得分和误杀，鼠式击毁 8 辆豆坦，豆坦击毁 3 辆鼠式。选择不同的 **自由作战 → 胜负规则**，赢家就会换边。

| 胜负规则 | 德国 · 鼠式 | 日本 · 九四式轻装甲车（豆坦） | 胜方 |
|---|---:|---:|---|
| **战力积分＋据点控制**（默认） | 8 × 100 = 800 | 3 × 400 = 1,200 | 日本 |
| **纯击毁数** | 8 | 3 | 德国 |

默认规则下，击毁敌车加上该车的编队点数，误毁友车扣除该车的编队点数。四处据点分别计分。

- **首次夺取**　每方每局首次拿下每处据点得 **25 分**。双方各有一次机会，夺回同一处据点时不重复发放。
- **持续控制**　每处据点稳控满 **10 秒得 5 分**。双方争夺或敌方单独进圈压点时暂停计时，守住后继续累计。恢复中立或易主后重新计时。

纯击毁数模式每击毁一辆敌车得 1 分，误杀和据点均不计分。两种规则都在时间到时比较全队总分，分高者胜，同分平局。战役模式继续按章节目标判定。

结算页列出双方的总击毁辆数、击毁价值、战损价值、据点得分和误杀扣分。战损价值仅作统计。

<p align="center">
  <a href="docs/media/scoring-230.png"><img src="docs/media/scoring-230.png" width="900" alt="自由作战胜负规则，3 辆鼠式对 12 辆九四式，双方各 1,200 点"></a>
</p>

<a name="deployment"></a>
## 2.2.1 · 自由作战开局选点

**七张地图都能选座车的出发位置。** 编队完成后，点 **选择出发位置**。按 **1** 或 **2** 选择 A、B 点前沿，按 **3** 在中路集结，按 **4** 从后方基地出发。确认前双方车辆原地待命，确认后开始计时。

<p align="center">
  <a href="docs/media/deployment-221.png"><img src="docs/media/deployment-221.png" width="820" alt="白色走廊 2.2.1 · 诺曼底地图的蓝色部署区内有四个编号出发点，选中的 1 号点标为金色"></a>
  <br><sub>诺曼底 · 树篱乡　鼠式选在 A 点前沿出发，距苹果园 47 米。</sub>
</p>

也可以**左键点击蓝色区域**自选位置。金色标记代表实际落点，虚线指向建议目标，右侧显示直线距离。选点受阻时，游戏会在附近寻找安全位置，或提示你重新选点。

用**方向键**或**滚轮**切换预设点，按 **Enter** 确认出发，按 **Esc** 返回编队。自由作战重新部署时可以再选一次。战役模式沿用原有出发位置。

<a name="performance"></a>
## 2.2.0 · 性能与稳定性

在 **12 对 12** 的对照测试里，普通瞄具每次重绘的 CPU 耗时中位数从 **710 降至 272 微秒**，实时战术地图从 **169 降至 109 微秒**。这组无窗口测试只统计界面绘制指令的准备时间。整局帧率和特定设备上的卡顿仍需结合显卡与渲染环境验证。详见 [2.1 与 2.2 性能对比](docs/性能对比-2.2.csv)和[测试条件](docs/优化与实测.md)。

| 十项优化 | 战斗中有哪些变化 |
|---|---|
| 车辆与 AI | 停车时复用地面采样，占点与补给共用一次位置检查，AI 每次决策只统计一次队友分布。寻路时复用地形高度，近车碰撞减少重复计算。 |
| 瞄具和地图 | 保留镜框刻度与地图底层，战斗中继续更新车辆位置、比分和占领进度。 |
| 烟尘和火光 | 更新粒子时同步判断可见性，烟尘密集时成批提交给渲染器。 |
| 阴影 | 常规版标准档使用固定柔化，精细档保留随距离变化的阴影柔化。仅 **ECO 入口＋流畅画质** 将方向光阴影贴图从 2048 × 2048 降到 1024 × 1024。其他组合保留 2048 × 2048。 |

<details>
<summary>遇到卡顿时，怎样查看本机日志</summary>

Windows 和 macOS 发行版轮换保存 `frame-watch-a.log` 与 `frame-watch-b.log`，每份最多 512 KiB。日志包含渲染方式、显卡、地图、车辆和特效数量，以及游戏更新之间的时间间隔。**诊断数据只保留在本机，游戏不会向外发送。** 反馈卡顿时，可查找事发前后标有 `slow`、`stall` 或 `resume` 的几行。

Windows 在资源管理器地址栏输入 `%APPDATA%\WhiteCorridor44_Preview`。macOS 在访达中按 **⌘⇧G**，输入 `~/Library/Application Support/WhiteCorridor44_Preview`。启动命令末尾加 `-- --no-frame-log` 可关闭当次记录，两个 Windows 入口都支持。详见[启动示例](docs/BUILD.zh-CN.md#frame-log)。

</details>

<a name="skirmish"></a>
## 自由作战 · 维斯瓦河畔，KV-2 对鼠式

**选定阵营，就能看到对应的车型。** 自由作战中，双方都从各自阵营的名单里抽签或手动编队。下列三款车也可在所属阵营的战役中驾驶。

<p align="center">
  <a href="docs/media/kv2-21.png"><img src="docs/media/kv2-21.png" width="820" alt="白色走廊 2.1 · 维斯瓦河畔自由作战，苏联 KV-2 与德国鼠式一对一"></a>
</p>

| 阵营 | 车型 | 编队点数 | 游戏内说明 |
|---|---|---:|---|
| 苏联 | **KV-2 重型坦克** | 275 | 独立模型，近、中、远三档都保留高大的方形炮塔。 |
| 德国 | **鼠式**（Maus） | 400 | 德国原型车，游戏中的参战情节为架空设定。 |
| 日本 | **九四式轻装甲车**（豆坦） | 100 | 在日本的编队名单中选择「九四式」。 |

### 开一局三分钟的对决

1. 进入 **自由作战**，战区选 **维斯瓦河畔**，我方选 **苏联**，对手选 **德国**，时长设为 **3 分钟**。
2. 进入 **手动编队**，分别点两边的 **清空**。用 **＋** 给我方加一辆 KV-2，给对手加一辆鼠式，再点 **应用编队 → 选择出发位置**，选好落点后按 **Enter**。
3. 再赛一局，给苏联加一辆 125 点的 SU-76M，双方就都花了 **400 点**。在想开的车型旁点 **设为座车** 即可换车。

<p align="center">
  <a href="docs/media/lineup21.png"><img src="docs/media/lineup21.png" width="820" alt="白色走廊 2.1 · 手动编队界面，双方各有自己的阵营车型名单"></a>
</p>

每方可编入 **1–12 辆**，含玩家座车。双方预算可选 600、900、1,200 点或 **不限点数**。点 **重新抽签** 可恢复随机编队。**友军伤害** 默认关闭。开启后，误杀扣分取决于所选的[胜负规则](#scoring)。

**从 2.0 升级时**，自由作战会按原顺序保留属于各自阵营的车辆。若某一方的旧编队因此清空，游戏会自动补入该阵营名单上的第一款车。

部署页可预览整车耐久、单发参考伤害、极速、装填时间及正面、侧面、背面的游戏防护分。[对比 57 种配置的游戏数值](docs/vehicles.csv)。

### 对局里看这几处

| 界面 | 玩法 |
|---|---|
| **整车与部件耐久条** | 车型各有速度、耐久、伤害和受损表现。玩家和 AI 驾驶同一车型时，采用相同的伤害规则。 |
| **四个独立部件** | 车体受损会拖慢装填，炮塔或战斗室受损会拖慢瞄准。左右履带分别计算耐久，受损后会减速、跑偏。部件受损后，剩余耐久高于一半为轻伤，降到一半及以下为重伤，归零后持续失效。停车按住 **R 6 秒** 消耗一包抢修。断履带且无包时，可原地作战或按住 **X 3 秒** 弃车，计作阵亡。 |
| **己方据点** | 在己方控制且没有争夺的据点连续补给 4 秒，可补充抢修包并修复轻伤和重伤。失效部件需按 **R** 修理。整车最多恢复耐久上限的 22%。按 **7** 让友车自主选择路线。 |
| **复活地图** | 复活倒计时内可点地图标记或列表，也可按 **0** 自动选择、**1** 回后方基地、**2–5** 选 A–D 中安全的己方据点。选定据点失去安全条件时会自动重选。 |

<p align="center"><img width="49%" alt="Tiger II repair" src="docs/media/preview2-repair.png"> <img width="49%" alt="IS-3 after losing its left track" src="docs/media/preview2-abandon.png"></p>

老兵模式也能看到本车部件状态。想看命中部位和耐久损失，可在 **设置 → 命中提示** 选择 **详细**。

<a name="footage"></a>
## 实机片段 · 1.9

<p align="center">
  <img src="docs/media/gameplay.gif" width="672" alt="从太平洋海滩驶向椰林，切换到雪原和密林的瞄具视角">
  <br><sub>全部画面取自 Godot 原生游戏。太平洋对局由脚本自动驾驶，雪地遭遇战使用引擎编排镜头。</sub>
</p>

<a name="modes"></a>
## 三种玩法

| 模式 | 这局要做什么 | 怎么赢 |
|---|---|---|
| **战役模式** | 送邮袋、接车队、恢复联络。苏德各三章，美、英、日、意、法各两章。 | 每章有单独的目标与时限，七个阵营分别保存进度。 |
| **自由作战** | 选双方阵营和涂装，按预算抽签或逐辆手动编队，再选座车的出发位置。 | 默认按击毁价值、据点和误杀扣分结算，也可选纯击毁数。时间到时分高者胜，同分平局。 |

**占了点，还要留下来吗？** 己方据点可补给和复活，友车也会自己规划路线回去补给。默认规则下，守住两个据点 1 分钟可得 60 分稳控奖励。赶去支援另一队前，先看地图上有没有敌车逼近。

<a name="maps"></a>
## 七张地图 · 2.0 重做了六处战场布局

<p align="center">
  <a href="docs/media/district20.png"><img src="docs/media/district20.png" width="820" alt="白色走廊 2.0 · 重新布局的战场实景"></a>
</p>

「山谷会战」的两条街道绕过钟楼和集市摊位。「维斯瓦河畔」在大桥东侧增设了带路标的冰面渡口。「暮色林场」可以从装卸龙门架下穿行，沿锯齿屋顶的车间驶入堆场。「双岭隘口」的石桥有五个可通车的拱洞。

北非新增干河床和集市道路。诺曼底的乡间小路穿过果园入口，通向庄园前庭。太平洋沿用海滩与丛林两条路线。

### 雪原之外的三处战场 · 1.9 图集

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

三张战区图取自引擎编排镜头。战场参考历史环境，路线和任务按游戏节奏设计，详见[取景与史料](docs/说明与史料.md)。

<details>
<summary>展开 1.9 大图 · 任务简报、据点地图、实机视角</summary>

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

安装 [Godot 4.5.1 标准版](https://godotengine.org/download/archive/4.5.1-stable/) 和目标平台对应的导出模板。以下 PowerShell 命令从仓库根目录执行。把 `godot` 加入 PATH 或将第一行改为控制台程序的完整路径。Windows 核显启动器使用 .NET Framework 自带的 C# 编译器。

```powershell
$engine = "godot"
& $engine --headless --path game --import
& $engine --headless --path game -- --verify-assets
& $engine --headless --path game --script "$PWD/tools/tests/scoring23.gd"
New-Item -ItemType Directory -Path build -Force | Out-Null
& $engine --headless --path game --export-release "Windows Desktop" "../build/WhiteCorridor.exe"
& "$env:WINDIR\Microsoft.NET\Framework64\v4.0.30319\csc.exe" /nologo /target:winexe /platform:x64 /optimize+ /codepage:65001 /reference:System.Windows.Forms.dll /out:build/WhiteCorridor-Stable.exe tools/windows/Stable.cs
python tools/package.py
```

上面最后三条命令用于 Windows 版。制作 macOS 版时，用下面三条替换。示例使用 [rcodesign 0.29.0](https://github.com/indygreg/apple-platform-rs/releases/tag/apple-codesign%2F0.29.0) 重新生成临时签名，请按实际安装位置替换路径。

```powershell
& $engine --headless --path game --export-release "macOS" "../build/WhiteCorridor-macOS.zip"
python tools/macos/package_mac.py --rcodesign ./rcodesign.exe
python tools/macos/verify_bundle.py build/WhiteCorridor-2.6.0-preview.2.1-macOS-Universal.zip
```

最后一步用 Python 3.9 以上版本打包。单独生成源码包可执行 `python tools/package.py --source-only`。字体、地形和车辆资源的制作方法见[编译与资源重建](docs/BUILD.zh-CN.md)。

## 仓库结构

| 目录 | 内容 |
|---|---|
| [game/](game/) | 运行入口、场景、GDScript、着色器、字体和音频 |
| [tools/](tools/) | 地形、车辆和音效生成工具，发行打包脚本 |
| [tools/tests/](tools/tests/) | 自动通关、地图切换与性能测试 |
| [docs/](docs/) | 玩家手册、史料来源、游戏截图和实测记录 |

## 历史实测记录 · 1.9

- 1.9 版用脚本自动驾驶，在标准难度下完成 **16 章**。发行版资源检查覆盖 **7 张地图和 19 款战车**。
- [六局连续换图](docs/战区实测.csv)每局模拟 180 秒，场上 14 至 19 辆车，按 20 Hz 固定步长运行。单步 CPU 耗时中位数为 **0.963 毫秒**。画面渲染另见 [Vulkan 采样与测试条件](docs/优化与实测.md)。

反馈问题时，请附上版本、地图、玩法、难度、画质和最短复现步骤。分享截图前请遮住个人信息。

## 致谢与许可

采用 [Godot](https://godotengine.org/)、Anton 和 Noto Sans SC。项目原创代码、美术、音频及文档的开源许可待定。详见 [NOTICE](NOTICE.md) 和[第三方许可声明](legal/)。
