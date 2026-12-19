<div align="center">

# ❄️ White Corridor

**Sixteen missions across seven campaigns. Play private PvP with up to seven friends.**

<p align="center">
  <a href="README.md"><img alt="English" src="https://img.shields.io/badge/English-1f6feb?style=flat-square"></a>
  <a href="README.zh-CN.md"><img alt="简体中文" src="https://img.shields.io/badge/%E7%AE%80%E4%BD%93%E4%B8%AD%E6%96%87-dbeafe?style=flat-square"></a>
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
  <b>Nine factions · 16 campaign chapters · 57 vehicle profiles · Seven maps</b><br>
  <a href="#play">Play</a> · <a href="#scoring">Scoring</a> · <a href="#deployment">Starting positions</a> · <a href="#performance">Performance</a> · <a href="#skirmish">Skirmish</a> · <a href="#footage">Watch gameplay</a> · <a href="#maps">Explore the maps</a> · <a href="#build">Build from source</a> · <a href="docs/说明与史料.md">Field manual (中文)</a>
</p>

<a href="#footage"><img src="docs/media/hero.jpg" width="880" alt="White Corridor 1.9 • No. 32 crossing a snowy road at dusk"></a><br>
<sub>White Corridor 1.9 · Winter convoy</sub>

*A WWII tank game with solo missions and private multiplayer for Windows and macOS. Play offline with a mouse and keyboard. The in-game interface is in Simplified Chinese.*

</div>

---

<a name="play"></a>
## 2.6.0 Preview 2.1 · Multiplayer preview

[Download for Windows x64](https://github.com/DonkeyKing01/white-corridor/releases/download/v2.6.0-preview.2.1/WhiteCorridor-2.6.0-preview.2.1.zip) · [Download for macOS](https://github.com/DonkeyKing01/white-corridor/releases/download/v2.6.0-preview.2.1/WhiteCorridor-2.6.0-preview.2.1-macOS-Universal.zip) · [Release notes and checksums](https://github.com/DonkeyKing01/white-corridor/releases/tag/v2.6.0-preview.2.1)

Update everyone to **2.6.0-preview.2.1** for automatic deployment recovery. Preview 2 and 2.1 share the `WC26.P2` protocol. This build saves progress separately. [Preview guide and vehicle list (中文)](docs/PREVIEW.zh-CN.md)

The host now repeats the deployment invitation and restores confirmed positions. Guests retry loading acknowledgements and spawn requests automatically. A timer shows how long the crew has been waiting.

**G** opens the garage from the title, Skirmish or lobby. Inspect all 57 vehicles, compare ammunition with **Tab**, or test-drive against AI. Press **E** in battle for AP or HE. HE can damage nearby vehicles and cover within 6 m. **B** still changes vehicles. Hosts can adjust map, timer and budget in the lobby. Four drivers per side can play a 12 vs 12 battle with AI.

<p align="center"><img width="100%" alt="Tiger II in the garage" src="docs/media/preview2-garage.png"></p>

This branch integrates [PR #1 by LeslieChung156](https://github.com/DonkeyKing01/white-corridor/pull/1) with the Beta 3 two-captain rules. Skirmish and private PvP gain 35 additional vehicle profiles, destructible buildings, ramming and Mandarin crew calls. The extended roster includes postwar vehicles and prototypes. Campaigns retain their original 22 profiles. Use PgUp / PgDn to browse, or hold Shift to page through the opposing roster.

1. Open **自由作战** (Skirmish), choose the map, time and budget, then press **L**. The host picks a LAN or Tailscale IPv4 address and shares it with guests. Use a distinct nickname on each device.
2. The host and first guest captain opposing teams. Each picks a nation, a personal tank and a roster with a cap of **600, 900 or 1,200 points per side**. Up to six more players can switch teams and claim open seats. AI drives the remaining vehicles. Once all guests are ready, each player picks a starting position in friendly territory.
3. Press **5** to cycle objectives. Captains use **1 / 2 / 3 / 7** to call AI escorts, hold ground, advance or resume independent action. While waiting to respawn or parked at a safe friendly objective, press **B**, use the arrow keys and confirm with **Enter** to change tanks. This also works in solo Skirmish.
4. Hold **N** for the roster and latency. AI takes over a disconnected vehicle. Rejoin with the same nickname and address. To alternate hosts across separate tailnets, [share both computers with each other](https://tailscale.com/docs/features/sharing) and check inbound UDP 32445 on the host.

[Field manual in Chinese](docs/说明与史料.md) · [Network tests](docs/优化与实测.md) · [Results by client](docs/net-preview-2.csv) · [Build instructions](docs/BUILD.zh-CN.md)

All 16 campaign chapters now include optional medals. In the British water tower mission, defend against four waves for 220 seconds, score six team kills and clear the attackers near the tower.

<p align="center"><img width="49%" alt="Private room" src="docs/media/preview2-room.png"> <img width="49%" alt="HE hits two targets" src="docs/media/preview2-he.png"></p>

## Quick start

**[Windows x64](https://github.com/DonkeyKing01/white-corridor/releases/download/v2.6.0-preview.2.1/WhiteCorridor-2.6.0-preview.2.1.zip)** · Extract the entire ZIP and run `WhiteCorridor.exe` for Godot’s default GPU selection. The first scene can take a few seconds to load.

**Windows ECO** · On a dual-GPU laptop with an Intel UHD, HD Graphics or Iris GPU and a 64-bit Vulkan driver, keep both executables together and run `WhiteCorridor-Stable.exe` as a standard user. Look for **ECO** in the main menu. It starts in a 1280 × 720 window at the low preset with a 45 FPS cap. Both launchers share your saves and store graphics settings separately.

**[macOS Universal 2](https://github.com/DonkeyKing01/white-corridor/releases/download/v2.6.0-preview.2.1/WhiteCorridor-2.6.0-preview.2.1-macOS-Universal.zip)** · For Apple silicon and Intel Macs. Extract the ZIP and move `White Corridor Preview.app` to Applications. Some keyboards use Fn + F1 for the controls guide.

The Mac build uses an ad hoc signature and has no Apple Developer ID signature or notarization. [macOS may block the first launch](https://support.apple.com/guide/mac-help/mh40616/mac). Testing on a Mac is pending.

The game also has a page on [itch.io](https://donkeyking01.itch.io/white-corridor).

**From source** · Open [game/project.godot](game/project.godot) in Godot 4.5.1 Standard. Wait for the import to finish and press **F5**. All runtime assets are included.

### Your first three minutes

Choose **自由作战** (Skirmish) → **太平洋 · 椰林湾** (Pacific). To try the setup in the clip, select the US and Japan, set a budget of **1,200** points per team and choose **3 分钟** (three minutes). Select **选择出发位置** (Choose starting position), press **1** to start near A and hit **Enter**. Each draw can give you a different lineup.

| In-game control | Input |
|---|---|
| Drive and brake | **W A S D** · **Space** |
| Look around and zoom | Hold **middle mouse** · **right mouse** and **wheel** |
| View the four capture points | Hold **Tab** or **M** |
| Controls, HUD and fullscreen | **F1** · **H** · **F11** |

<a name="scoring"></a>
## Scoring · How do you win a Skirmish?

**Three Maus tanks face twelve Type 94 tankettes.** Each team costs 1,200 points. Germany destroys eight tankettes and Japan destroys three Maus tanks. With zero objective points and no friendly fire, the winner depends on the rule you pick under **自由作战 → 胜负规则** (Skirmish → Victory rules).

| Rule | Germany · Maus | Japan · Type 94 | Winner |
|---|---:|---:|---|
| **战力积分＋据点控制** · Vehicle value and control points (default) | 8 × 100 = 800 | 3 × 400 = 1,200 | Japan |
| **纯击毁数** · Kills only | 8 | 3 | Germany |

Under the default rule, destroying an enemy vehicle earns its lineup cost. Destroying a friendly vehicle costs your team that vehicle’s value. Each of the four objectives also earns points independently.

- **First capture** · Each team earns **25 points** the first time it takes a given objective in a match. Retaking it earns no second bonus.
- **Holding ground** · Each objective earns **5 points every 10 seconds** under secure control. Its timer pauses while both sides contest it or an enemy occupies it alone. The timer resumes if you keep control and resets if the objective turns neutral or changes hands.

In **Kills only**, each enemy vehicle destroyed earns one point. Friendly kills and objectives score zero. Under either rule the higher team score wins when time runs out. Equal scores mean a draw. Campaign chapters keep their original objectives.

The results screen shows each team’s kills, the value of enemy vehicles destroyed, the value of its own losses, objective points and friendly fire penalties. The value of your own losses is for reference only.

<p align="center">
  <a href="docs/media/scoring-230.png"><img src="docs/media/scoring-230.png" width="900" alt="The victory rules selector with a 1,200-point Maus vs Type 94 match."></a>
</p>

<a name="deployment"></a>
## 2.2.1 · Choose where you start

**All seven Skirmish maps** now let you pick your tank’s starting position after assembling the teams. The clock and both teams wait while you plan. Press **1** or **2** to start near A or B, **3** to assemble in the center or **4** to leave from the rear base.

<p align="center">
  <a href="docs/media/deployment-221.png"><img src="docs/media/deployment-221.png" width="820" alt="White Corridor 2.2.1 · Normandy deployment map with four numbered starting points in the blue zone and the first one selected in gold"></a>
  <br><sub>Normandy · The Maus is set to start 47 metres from the orchard at A.</sub>
</p>

**Left-click inside the blue zone** to pick your own spot. The gold marker shows your starting position. The dashed line points to a suggested objective, and the panel shows the straight-line distance. If the spot is blocked, the game looks for a safe position nearby or asks you to pick again.

Use the **arrow keys** or **mouse wheel** to cycle through presets. Press **Enter** to deploy or **Esc** to return to your lineup. Restarting a Skirmish brings the map back. Campaign keeps their original starting positions.

<a name="performance"></a>
## 2.2.0 · Performance and stability

In a **12 vs. 12** test, the median CPU time to prepare the standard gunsight fell from **710 to 272 µs** per redraw. The live tactical map went from **169 to 109 µs**. These headless tests measure the HUD work on the CPU. Frame rates and stalls on a particular PC still depend on the renderer and hardware. See the [2.1 vs. 2.2 results](docs/性能对比-2.2.csv) and [test conditions](docs/优化与实测.md).

| Ten changes | What happens in a match |
|---|---|
| Vehicle movement and AI | Stationary tanks reuse ground samples. Capture and resupply share one check of vehicle positions. AI crews count teammates once per decision. Routes reuse terrain heights, and nearby tanks need fewer collision calculations. |
| Gunsight and map | The game keeps the scope markings and the map background between frames. Vehicles, scores and capture bars keep updating during play. |
| Smoke and fire | The game checks visibility as it updates particles and batches dense groups for rendering. |
| Shadows | Forward+ Standard uses fixed shadow softness. Fine keeps contact hardening. Only **ECO + 流畅** (Low) reduces the directional shadow map from 2048 × 2048 to 1024 × 1024. All other combinations keep 2048 × 2048. |

<details>
<summary>If the game stalls · Local frame logs</summary>

The Windows and macOS builds keep two files, `frame-watch-a.log` and `frame-watch-b.log`, up to 512 KiB each. They include the renderer, GPU, map, vehicle and effect counts, and gaps between game updates. **All diagnostics stay on your device.** To report a stall, look for the last `slow`, `stall` or `resume` entry around the time it happened.

Find the logs in `%APPDATA%\WhiteCorridor44_Preview` on Windows or `~/Library/Application Support/WhiteCorridor44_Preview` on macOS. Append `-- --no-frame-log` to the game command to disable these logs for one session. Both Windows launchers accept the option. See [launch examples](docs/BUILD.zh-CN.md#frame-log).

</details>

<a name="skirmish"></a>
## Skirmish · KV-2 vs. Maus on the Vistula

**Choose a faction to see its vehicles.** In Skirmish, both random draws and manual lineups use each side’s own roster. You can also drive these three vehicles in their respective campaigns.

<p align="center">
  <a href="docs/media/kv2-21.png"><img src="docs/media/kv2-21.png" width="820" alt="White Corridor 2.1 · A Soviet KV-2 in a one-on-one Skirmish against a German Maus on the Vistula"></a>
</p>

| Faction | Vehicle | Points | In the game |
|---|---|---:|---|
| Soviet Union · 苏联 | **KV-2** | 275 | A dedicated model with a tall, boxy turret at all three levels of detail. |
| Germany · 德国 | **Maus** · 鼠式 | 400 | A German prototype. Its combat appearances in White Corridor are fictional. |
| Japan · 日本 | **Type 94 tankette** · 九四式轻装甲车（豆坦） | 100 | Look for **九四式** on the Japanese roster. |

### Set up the duel

1. Open **自由作战** (Skirmish). Choose **维斯瓦河畔** (Vistula), **苏联** for your side and **德国** for the opposition. Set the timer to three minutes.
2. Open **手动编队** (Manual lineup) and choose **清空** on both sides. Use **+** to add one KV-2 and one Maus to their respective teams. Choose **应用编队 → 选择出发位置**, pick a starting point and press **Enter**.
3. For a rematch, give the Soviet team a 125-point SU-76M. Now each team costs **400 points**. Select **设为座车** beside either Soviet vehicle to choose which one you drive.

<p align="center">
  <a href="docs/media/lineup21.png"><img src="docs/media/lineup21.png" width="820" alt="White Corridor 2.1 · Manual lineup editor with separate national rosters"></a>
</p>

Each side takes **1–12 vehicles**, including yours. Set a shared cap of 600, 900 or 1,200 points, or choose **不限点数** for unlimited points. **重新抽签** restores random teams. **友军伤害** (Friendly fire) is off by default. When enabled, the [victory rule](#scoring) determines the penalty for destroying a friendly vehicle.

**Upgrading from 2.0?** Skirmish keeps eligible vehicles in their original order. If a saved lineup ends up empty, the game adds the first vehicle on that faction’s roster.

The deployment preview shows HP, base damage, top speed, reload time and front, side and rear protection scores. [Compare all 57 vehicles’ game stats](docs/vehicles.csv).

### During the match

| On screen | What it means |
|---|---|
| **Vehicle and part bars** | Each model has its own speed, HP, damage and penalties. Player and AI vehicles of the same model share the damage rules. |
| **Four independent parts** | Hull damage slows reloading. Turret or cabin damage slows aiming. The left and right tracks wear separately, affecting speed and steering. At half HP a part turns critical. At zero it stays disabled until you stop and hold **R for 6 seconds** with a repair kit. With a broken track and no kits you can fight in place or hold **X for 3 seconds** to abandon the tank. This counts as a death. |
| **Friendly point** | Four seconds of uninterrupted resupply at an uncontested friendly point replenish kits, service damaged parts with positive HP and restore up to 22% of vehicle HP. Failed parts require manual repairs. Press **7** to let allied crews pick their own routes. |
| **Respawn map** | During the countdown click a marker or list entry, or press **0** for automatic selection, **1** for base or **2–5** for a safe friendly point A–D. If it becomes unsafe, selection returns to automatic. |

<p align="center"><img width="49%" alt="Tiger II repair" src="docs/media/preview2-repair.png"> <img width="49%" alt="IS-3 after losing its left track" src="docs/media/preview2-abandon.png"></p>

Veteran mode keeps your vehicle’s status visible. For detailed hit reports choose **设置 → 命中提示 → 详细**.

<a name="footage"></a>
## In motion · 1.9

<p align="center">
  <img src="docs/media/gameplay.gif" width="672" alt="Gameplay from the Pacific beach and a snowy road, including the in-game sight">
  <br><sub>Native Godot footage. The Pacific match uses a scripted driver. The winter encounter was staged in the engine.</sub>
</p>

<a name="modes"></a>
## Three ways to play

| Menu | What you do | What decides the outcome |
|---|---|---|
| **战役模式** · Campaign | Carry mail, restore a connection or escort a convoy across 16 chapters. | Each faction has its own objectives, timer and progress. The German and Soviet campaigns each span three chapters. |
| **自由作战** · Skirmish | Set factions and paint schemes, draw random teams or choose each vehicle, then pick a starting position. | Choose vehicle value and control points or kills only. The higher score wins at the time limit. Equal scores mean a draw. |

**Should you stay after taking a point?** Friendly objectives offer supplies and respawns. AI crews choose routes and return for supplies on their own. Under the default rule, holding two uncontested objectives for a minute earns 60 points. Check the map for approaching enemies before heading out to help another crew.

<a name="maps"></a>
## Seven maps · Six redesigned in 2.0

<p align="center">
  <a href="docs/media/district20.png"><img src="docs/media/district20.png" width="820" alt="An in-game view of a redesigned district in White Corridor 2.0"></a>
</p>

The winter valley now has twin streets around a clock tower and market stalls. The Vistula has a marked ice crossing beyond the bridge. At the timber yard, drive under the loading gantry and past the sawtooth roofs. In Twin Ridge Pass, all five stone arches are open.

North Africa adds a dry riverbed and a market road. Normandy has sunken lanes, orchard gates and a manor courtyard. The Pacific keeps its beach and jungle routes.

### Beyond the snow · 1.9 gallery

<table>
<tr>
<td width="33%" align="center"><a href="docs/media/desert.jpg"><img src="docs/media/desert.jpg" alt="North Africa"></a></td>
<td width="33%" align="center"><a href="docs/media/island.jpg"><img src="docs/media/island.jpg" alt="The Pacific"></a></td>
<td width="33%" align="center"><a href="docs/media/normandy.jpg"><img src="docs/media/normandy.jpg" alt="Normandy"></a></td>
</tr>
<tr>
<td valign="top"><b>North Africa</b><br><sub>A rail line cuts through open dunes. The British chapter takes you to the south water tower to wait for a friendly crew.</sub></td>
<td valign="top"><b>The Pacific</b><br><sub>Follow the red dirt road inland or drive along the water. The US campaign sends you from the palm grove to the hillside depot.</sub></td>
<td valign="top"><b>Normandy</b><br><sub>Hedgerows divide the orchards. In the French campaign, meet another vehicle at a site your team holds.</sub></td>
</tr>
</table>

Terrain and missions draw from historical settings, with routes and objectives designed for play. See the [source notes](docs/说明与史料.md).

<details>
<summary>Open the 1.9 gallery · Campaign, map and game views</summary>

**Campaign briefing · Orchard Rendezvous**

![Campaign briefing · Orchard Rendezvous](docs/media/campaign.jpg)

**Tactical map · Normandy**

![Tactical map · Normandy](docs/media/map.jpg)

**Skirmish · Pacific shoreline**

![Skirmish · Pacific shoreline](docs/media/pacific.jpg)

**Skirmish · In-game optics**

![Skirmish · In-game optics](docs/media/sight.jpg)

**Winter · Staged engine shot**

![Winter · Staged engine shot](docs/media/winter.jpg)

</details>

<a name="build"></a>
## Build from source

Install [Godot 4.5.1 Standard](https://godotengine.org/download/archive/4.5.1-stable/) and the matching export templates for your platform. Run these PowerShell commands from the repository root with the Godot executable on your PATH. The Windows ECO launcher uses the .NET Framework C# compiler.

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

For macOS, replace the last three Windows commands with the following. Set the path to [rcodesign 0.29.0](https://github.com/indygreg/apple-platform-rs/releases/tag/apple-codesign%2F0.29.0) to apply the same ad hoc signing process as the release.

```powershell
& $engine --headless --path game --export-release "macOS" "../build/WhiteCorridor-macOS.zip"
python tools/macos/package_mac.py --rcodesign ./rcodesign.exe
python tools/macos/verify_bundle.py build/WhiteCorridor-2.6.0-preview.2.1-macOS-Universal.zip
```

Python 3.9+ packages the export. Run `python tools/package.py --source-only` for a source archive. [Extended build and asset notes in Chinese](docs/BUILD.zh-CN.md) cover rebuilding fonts, terrain and vehicles.

## Inside the project

| Path | Contents |
|---|---|
| [game/](game/) | Game entry point, Godot scenes, GDScript, shaders, fonts and audio |
| [tools/](tools/) | Terrain, vehicle and audio generators, plus release packaging |
| [tools/tests/](tools/tests/) | Automated playthroughs, map transitions and performance tests |
| [docs/](docs/) | Player manual, historical references, screenshots and benchmark data |

## Archived test results · 1.9

- The 1.9 headless runs completed all **16 chapters** on Standard with a scripted driver. The release check loaded **seven maps** and **19 vehicle profiles**.
- [Six consecutive matches](docs/战区实测.csv) ran for 180 simulated seconds each with 14–19 vehicles. The median simulation step took **0.963 ms** at a fixed 20 Hz. [Rendering measurements](docs/优化与实测.md) are reported separately.

For a reproducible bug report, include the game version, map, mode, difficulty, graphics preset and the shortest sequence of inputs that triggers the problem. Please crop personal information out of screenshots.

## Credits and licensing

Built with [Godot](https://godotengine.org/), Anton and Noto Sans SC. Original code, art, sound and documentation have no open-source license yet. See [NOTICE](NOTICE.md) for the current status and [legal/](legal/) for third-party notices.
