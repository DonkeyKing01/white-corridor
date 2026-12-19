# 白色走廊 2.6.0 Preview 1

这条测试线建立在 [Beta 3](https://github.com/DonkeyKing01/white-corridor/releases/tag/v2.5.0-beta.3) 的战斗和网络系统上，整合了 [LeslieChung156 的 PR #1](https://github.com/DonkeyKing01/white-corridor/pull/1) 中的扩展车辆、建模、撞击、可破坏建筑和乘员语音。完整原始提交为 [562eeb9](https://github.com/DonkeyKing01/white-corridor/tree/562eeb90cf1e6dbaf2fb04f77301c2431c57c932)。感谢作者贡献。

## 第一次玩

- 全员使用 **2.6.0-preview.1**，房间协议为 `WC26.P1`。Preview 使用 `WhiteCorridor44_Preview` 存档目录。首次启动优先读取 Beta 的通用设置和进度，其次读取正式版。此后独立保存。昵称、地址和重连凭据由 Preview 单独管理。
- 单人选「自由作战」。在「我方阵营」和「我的座车」之间选择国家和车辆。「手动编队」允许两边分别翻页。战地档案按方向键换国家，按 **PgUp / PgDn** 翻页。
- 联机在自由作战按 **L**。房主选择地图和双方预算，按局域网或 Tailscale IPv4 地址建房。使用 UDP 32445。好友房保留 **2–4 人、双队长、600 / 900 / 1200 等额点数、每方最多 12 辆、开局选点、击毁价值与据点计分**。房间按 **PgUp / PgDn** 切自己的车表，按住 **Shift** 同时翻页可看对手。按住 **N** 看车组与同步状况。网络设置与重连详见《说明与史料》。
- 阵亡后可选复活点并按 **B** 预约换车。存活时到安全己方据点停车，脱离战斗后可按 **B** 换车。左右切换，**Enter** 确认，**Esc** 收起。预算、玩家车位、部件损伤和装填限制继续生效。

## 扩展车库

自由作战和好友房共有 **9 个阵营、57 种配置**。原有 22 种配置和 35 种新增配置并存。黑豹和鼠式各有一套带「扩展」标记的配置。七国 16 章战役沿用原有车表。

| 新增类别 | 车辆 |
| --- | --- |
| 轻型坦克 | WZ-131、M41 Bulldog、Ru 251、LT-432、T-100 LT、WZ-132、Manticore |
| 中型坦克 | WZ-120、Leopard 1、M48A5、T-54、Centurion 7/1、Type 61、Panther（扩展） |
| 重型坦克 | Tiger II、IS-3、T29、Super Conqueror、IS-7、E 100、Maus（扩展） |
| 坦克歼击车 | Rhm.-Borsig WT、E 25、SU-130PM、T95、Jagdtiger、WZ-120-1G FT、Strv 103B |
| 自行火炮 | G.W. Panther、M53/M55、G.W. Tiger、B-C 155 55、FV3805、212A、M12 |

扩展车型包含战后、试验和设想车辆。PR 的原始目录参考 TankTS 收录的游戏参数。Preview 采用本作统一的点数、耐久、分区防护、部件损伤与火力尺度。自行火炮采用直射。详细数值见随包的 `vehicles.csv`。原始数据来源及估算说明保存在 [贡献者文档](https://github.com/DonkeyKing01/white-corridor/tree/preview/docs/upstream) 中。原 PR 独立车库、2–8 人房间及弹种切换可在原始提交中查阅。

## 战场变化

- 炮弹和车体均可破坏部分建筑及掩体。墙面受损时会显示剩余耐久，完全倒塌后更新通行、瞄准遮挡、小地图与 AI 路线。桥梁和大型吊架仍属于固定地形。战役检查点会记录受损和倒塌状态，旧档默认建筑完好。
- 撞击取决于两车重量与沿接触法线的接近速度。擦碰、追尾与正面相撞的效果各异，持续顶住同一目标只结算一次接触。友车伤害服从房间设置。
- 房主裁定破坏和撞击。建筑状态通过可靠消息传输，客机重连时补齐已发生的变化。常规车辆同步继续使用 Beta 3 的短按开火保护、画面缓冲和独立压缩快照。
- 「设置」中可以分别调整中文合成乘员语音和字幕。音效包含机械运转、击中、撞击和结构破坏反馈。

Windows 完整解压后运行 `WhiteCorridor.exe`。兼容的双显卡电脑可使用 `WhiteCorridor-Stable.exe`。macOS 将 `White Corridor Preview.app` 拖入「应用程序」。Mac 包使用临时签名，尚未进行 Developer ID 签名、公证或 Mac 实机验证。
