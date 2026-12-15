<div align="center">

# ❄️ White Corridor

**Take the wheel of No. 32. Cross two snowbound junctions and reach the column waiting at the forest edge.**

<p align="center">
  <a href="README.md"><img alt="English" src="https://img.shields.io/badge/English-1f6feb?style=flat-square"></a>
  <a href="README.zh-CN.md"><img alt="简体中文" src="https://img.shields.io/badge/%E7%AE%80%E4%BD%93%E4%B8%AD%E6%96%87-dbeafe?style=flat-square"></a>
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
  <b>Seven factions · 16 campaign chapters · 19 vehicles · Seven maps</b><br>
  <a href="#play">Play</a> · <a href="#footage">Watch gameplay</a> · <a href="#maps">Explore the maps</a> · <a href="#build">Build from source</a> · <a href="docs/说明与史料.md">Field manual (中文)</a>
</p>

<a href="#footage"><img src="docs/media/hero.jpg" width="880" alt="White Corridor • No. 32 crossing a snowy road at dusk"></a>

*A single-player WWII tank game for Windows and macOS. Play offline with a mouse and keyboard. The in-game interface is in Simplified Chinese.*

</div>

---

<a name="play"></a>
## Quick start

**[Windows x64](https://github.com/DonkeyKing01/white-corridor/releases/download/v1.9.0/WhiteCorridor-1.9.zip)** · Extract the entire ZIP and run `WhiteCorridor.exe`. The first scene can take a few seconds to load.

**[macOS Universal 2](https://github.com/DonkeyKing01/white-corridor/releases/download/v1.9.0/WhiteCorridor-1.9-macOS-Universal.zip)** · For Apple silicon and Intel Macs. Extract the ZIP and move `White Corridor.app` to Applications. Some keyboards use Fn + F1 for the controls guide.

The Mac build uses an ad hoc signature and has no Apple Developer ID signature or notarization. [macOS may block the first launch](https://support.apple.com/guide/mac-help/mh40616/mac). Both architectures and the game resources were checked on Windows. Testing on a Mac is pending.

Both builds are also available on [itch.io](https://donkeyking01.itch.io/white-corridor).

**From source** · Open [game/project.godot](game/project.godot) in Godot 4.5.1 Standard. Wait for the import to finish and press **F5**. All runtime assets are included.

### Your first three minutes

Choose **自由作战** (Skirmish) → **太平洋 · 椰林湾** (Pacific) → **3 分钟** → **开始行动** (Start). Set the US and Japan as the two teams and give each **1,200** points to try the setup shown in the clip. The vehicle draw changes with the seed.

| In-game control | Input |
|---|---|
| Drive and brake | **W A S D** · **Space** |
| Look around and zoom | Hold **middle mouse** · **right mouse** and **wheel** |
| View the four capture points | Hold **Tab** or **M** |
| Controls, HUD and fullscreen | **F1** · **H** · **F11** |

<a name="footage"></a>
## In motion

<p align="center">
  <img src="docs/media/gameplay.gif" width="672" alt="Gameplay from the Pacific beach and a snowy road, including the in-game sight">
  <br><sub>Native Godot footage. The Pacific match uses a scripted driver. The winter encounter was staged in the engine.</sub>
</p>

<a name="modes"></a>
## Three ways to play

| Menu | What you do | What decides the outcome |
|---|---|---|
| **经典行动** · Classic | Take No. 32 through the farm junction and the village, then meet the convoy at the forest. | In White Corridor, hold the last zone for 25 seconds in total and clear the remaining opposition. Standard difficulty saves the first two junctions. |
| **阵营战役** · Campaign | Carry mail, restore a connection or escort a convoy across 16 chapters. | Each faction has its own objectives, timer and progress. The German and Soviet campaigns each span three chapters. |
| **自由作战** · Skirmish | Choose both teams, paint schemes and a budget of 600, 900 or 1,200 points per side. | Team eliminations decide the match at time. A tie is a draw. Secured sites provide supplies and respawns. |

**Why leave a captured point?** A crew can stay to recover or head out to help another group. AI vehicles choose destinations and return for supplies. A team can hold more territory and still lose on the scoreboard.

<a name="maps"></a>
## Three landscapes beyond the snow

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

These three in-engine scenes join four winter maps. Terrain and missions draw from historical settings, with routes and objectives designed for play. See the [source notes](docs/说明与史料.md).

<details>
<summary>Open the gallery · Campaign, map and game views</summary>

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

Install [Godot 4.5.1 Standard](https://godotengine.org/download/archive/4.5.1-stable/) and the matching export templates for your platform. Run these PowerShell commands from the repository root with the Godot executable on your PATH.

```powershell
$engine = "godot"
& $engine --headless --path game --import
& $engine --headless --path game -- --verify-assets
New-Item -ItemType Directory -Path build -Force | Out-Null
& $engine --headless --path game --export-release "Windows Desktop" "../build/WhiteCorridor.exe"
python tools/package.py
```

For macOS, replace the last two Windows commands with the following. Set the path to [rcodesign 0.29.0](https://github.com/indygreg/apple-platform-rs/releases/tag/apple-codesign%2F0.29.0) to apply the same ad hoc signing process as the release.

```powershell
& $engine --headless --path game --export-release "macOS" "../build/WhiteCorridor-macOS.zip"
python tools/macos/package_mac.py --rcodesign ./rcodesign.exe
python tools/macos/verify_bundle.py build/WhiteCorridor-1.9-macOS-Universal.zip
```

Python 3.9+ packages the export. Run `python tools/package.py --source-only` for a source archive. [Extended build and asset notes in Chinese](docs/BUILD.zh-CN.md) cover rebuilding fonts, terrain and vehicles.

## Inside the project

| Path | Contents |
|---|---|
| [game/](game/) | Game entry point, Godot scenes, GDScript, shaders, fonts and audio |
| [tools/](tools/) | Terrain, vehicle and audio generators, plus release packaging |
| [tools/tests/](tools/tests/) | Automated playthroughs, map transitions and performance tests |
| [docs/](docs/) | Player manual, historical references, screenshots and benchmark data |

## What was tested

- The 1.9 headless runs completed all **16 chapters** on Standard with a scripted driver. The release check loaded **seven maps** and **19 vehicle profiles**.
- [Six consecutive matches](docs/战区实测.csv) ran for 180 simulated seconds each with 14–19 vehicles. The median simulation step took **0.963 ms** at a fixed 20 Hz. [Rendering measurements](docs/优化与实测.md) are reported separately.

For a reproducible bug report, include the game version, map, mode, difficulty, graphics preset and the shortest sequence of inputs that triggers the problem. Please crop personal information out of screenshots.

## Credits and licensing

Built with [Godot](https://godotengine.org/), Anton and Noto Sans SC. Original code, art, sound and documentation have no open-source license yet. See [NOTICE](NOTICE.md) for the current status and [legal/](legal/) for third-party notices.
