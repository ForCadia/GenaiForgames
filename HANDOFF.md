# EverFront 交接文档

写给下一个接手的人或 AI 会话，也给作者本人核对“现在到底是什么状态”。写于 2026-12-12，数值和测试结果都是当天从代码里读出来、实际跑出来的。

**这份文档和其他文档冲突时，以这份为准。** `AGENTS.md` 是按时间追加的规则流水账，里面很多条已经被后面的推翻；`LEVEL_FOUR.md`、`LEVEL_MODES.md`、`README.md` 等也有过时内容，见第 11 节。

通用做法（PixelLab 出图、场景搭建、音效、测试、打包）写成了 skill，放在 `F:\AI_Shared_Notes\skills\godot-pixel-2d\`，换项目也能用。

---

## 0. 现在的状态（先读这一节）

| 项目 | 状态 |
|---|---|
| 游戏 | EverFront，横版自动卷轴射击，Godot 4.7.2，GDScript。五关 + 无尽，五个 Boss，内容完整可玩 |
| 最后改动 | 2026-12-12：Creed Workshop 开场 logo 和程序图标、构筑树缺字、回盾数字、爆炸跟着轨道走、音乐改回只用原曲。之前的大改动是 2026-11-29 |
| **Git** | 到 12 月 12 日换图标为止的改动都已提交并推送到 GitHub（公开仓库），见第 12 节 |
| 最新安装包 | 桌面 `EverFront_Web.zip`（52 MB）、`EverFront_Windows.zip`（129 MB），12 月 12 日换完图标后重新打的，和当前代码一致 |
| itch 页面 | https://creedworkshop.itch.io/everfront （账号改过名，旧地址 williamzhuz.itch.io/everfront 会自动跳过来）。作者自己上传；新包传没传上去没有记录 |
| 课程提交 | 论文、发布说明、演示文稿在 `marketing/final/` 和桌面的 `EverFront_Final_Submission`。Canvas 交没交没有记录 |
| 测试 | 26 个里 12 个通过、14 个失败。失败的都是测试没跟上规则，见第 8 节 |

**最先该做的**：第 10 节的待办按重要程度排好了。

---

## 1. 五分钟上手

Godot 在 `C:\Users\lenovo\Desktop\Godot_v4.7.2-stable_win64.exe`，下面写成 `godot`。在 Git Bash 里、项目根目录运行。

```bash
godot --path .                                     # 打开游戏
godot --headless --path . --editor --quit          # 加了新素材后导入一次
godot --headless --path . --check-only --script res://main.gd     # 只查语法
godot --headless --audio-driver Dummy --path . --script res://tests/level_five_smoke.gd -- --lab-test
godot --headless --audio-driver Dummy --path . --script res://tests/pressure_report.gd            # 各阶段威胁分
godot --audio-driver Dummy --path . --resolution 960x720 --script res://tests/capture_level_five.gd -- --lab-test   # 静音截图
godot --audio-driver Dummy --path . --windowed --resolution 1920x1440 --position 4000,4000 --fixed-fps 60 --disable-vsync --script res://tests/capture_store.gd -- --lab-test level4   # 商店截图：演示 AI 真打，输出 tmp/store_capture/；不写场景名就全部重拍
```

一次跑一组测试，带超时：

```bash
python F:/AI_Shared_Notes/skills/godot-pixel-2d/scripts/run_smoke.py . C:/Users/lenovo/Desktop/Godot_v4.7.2-stable_win64.exe "tests/level_*_smoke.gd" "tests/menu_demo_smoke.gd" -- --lab-test
```

`--lab-test` 让存档和设置只用内存，不碰作者的真实进度。**测试都要带上它。**

快速看某个内容：主菜单右下角 **Development mode** 进去，所有关卡、所有天赋都是开的；旁边的 **DEV / BOSS** 可以直接打五个 Boss 里的任意一个。

---

## 2. 游戏内容

核心：屏幕一直往前走，一下就死，选对枪打对甲。护盾能挡，但耗能量。

### 2.1 关卡

每关固定是**四个阶段 + 一个 Boss**。

| 关 | 名字 | 敌人身份 | 各阶段威胁分/秒 | 上层轨道数 | Boss（血） |
|---|---|---|---|---|---|
| 01 | FRONTLINE 前线突围 | 教学：轻炮塔、地刺、激光门、重炮塔 | 不计 | 0 / 2 / 3 / 3 | 眼球 SENTINEL（24，外加 36 点护甲） |
| 02 | SIGNAL BREACH 信号封锁 | 轻炮塔、自爆机、激光门 | 24.4 / 23.8 / 26.7 / 28.0 | 3 / 2 / 3 / 3 | 铁堡垒 IRON BASTION（48） |
| 03 | IRON CITADEL 钢铁堡垒 | 重炮塔、盾兵、平台上的狙击、空中兵 | 32.8 / 31.7 / 31.5 / 34.5 | 3 / 2 / 3 / 4 | 剑刃机甲 GUNBLADE（24，全身要穿甲） |
| 04 | STORMFRONT 风暴前线 | 冲锋兵、地雷群、火箭兵、迫击炮、自爆机 | 23.2 / 32.2 / 32.9 / 33.8 | 3 / 2 / 3 / 3 | 运输机 RAZORWING（40） |
| 05 | TOXIC REFINERY 毒雾炼厂 | 步行机甲、投弹机、地雷群、迫击炮、平台上的火箭兵 | 18.1 / 19.7 / 24.3 / 26.4 | 3 / 3 / 3 / 3 | 蝎子 DEATHSTALKER（44） |

- 第五关比第三、四关稀疏，是作者嫌刷怪太多之后减的。
- 解锁顺序 01 → 02 → 03 → 04 → 05；通过 03 时第四关和无尽一起开。开发模式全开。
- 关卡数据：第一关在 `game_data.gd` 的 `SEGMENTS`，二到五关在 `campaign_data.gd`。空的上层轨道由 `endless_data.add_rails` 自动插入，大约每 7 秒一段，避开激光门。

### 2.2 敌人

| 敌人 | 血 | 得分 / 金币 | 威胁分 | 行为 | 玩家怎么应对 |
|---|---|---|---|---|---|
| 轻炮塔 | 2 | 100 / 3 | 25 | 每 1.25 秒一发，520 px/s | 打、蹲、挡 |
| 重炮塔 | 破甲一发 + 一发 | 300 / 7 | 75 | 蓄力后一道 1400 px 激光 | 穿甲枪 |
| 自爆机 | 2 | 150 / 4 | 35 | 上空盘旋 2.6 秒，警告后俯冲 | 打掉、挡 |
| 空中兵 | 3 | 180 / 4 | 40 | 盘旋，三连发两轮后离开 | 打 |
| 激光门 | 1 | 100 / 4 | 40 | 横穿屏幕 | 滑铲 |
| 地刺 | — | — | 25 | 地面一组 | 跳、盾可清掉 |
| 冲锋兵 | 2 | 150 / 3 | 30 | 比轨道快 110 px/s 冲过来 | 打、跳 |
| 迫击炮兵 | 3 | 180 / 4 | 40 | 最多两发，落在发射时玩家的位置 | 走开 |
| 盾兵 | 3 | 220 / 5 | 45 | 正面要穿甲 | 穿甲枪、跳过去 |
| 狙击手 | 2 | 200 / 4 | 45 | 水平红线 0.9 秒 + 锁定 0.35 秒，再一枪 1500 px/s；挡它要 2.5 倍能量 | 蹲、跳、换轨道 |
| 火箭兵 | 3 | 200 / 5 | 45 | 最多两发直射火箭，朝左，最多偏 14 度，不追踪 | 打掉火箭 |
| 地雷机器人 | 1 | 60 / 1 | 12 × 3 | 三个一组，碰到就爆 | 打、跳 |
| 步行机甲 | 3，全身甲 | 260 / 6 | 60 | 胸口高度两连发，停 3 秒 | 穿甲枪、蹲 |
| 投弹机 | 2 | 200 / 4 | 40 | 飞过时扔两颗炸弹，炸弹带着飞机的速度 | 保持移动 |

穿甲枪对士兵一发算 2 点伤害，步枪算 1 点。后八种都在 `ground_trooper.gd` 的 `STATS` 表里。

### 2.3 无尽模式

- 每波随机一种配比（`endless_data.PROFILES` 五种），十五种敌人和障碍都可能出现。每五波一个 Boss，按 眼球 → 铁堡垒 → 机甲 → 运输机 → 蝎子 循环。
- 每打完一个 Boss 换一张背景：默认 → 信号 → 火山灰 → 风暴 → 毒雾。
- Boss 每五波加 25% 基础血，出招间歇 ×0.9，最低一半。实测第 5 / 10 / 15 / 20 / 25 / 30 波的血：24 / 60 / 36 / 70 / 88 / 54。
- 难度只改场上威胁分上限和出生间隔：简单 50 / 0.9 秒，普通 100 / 0.6，困难 150 / 0.4。
- 每波结束三选一天赋（`endless_talents.gd`，19 种），只在本局有效。

### 2.4 玩家能力（当前规则）

- **自动切枪、自动换弹、自动开盾都是常驻的**，不用买（`main._assist()`）。按 2 手动切穿甲枪会锁住，按 1 解锁。
- 护盾：上限 100，恢复 8.125/秒（基础 × 0.5 × 1.3），买了终极回盾是 32.5/秒；挡一下耗 18；耗尽后短暂锁定。
- 手雷：捡，按 F，清屏；对 Boss 掉 1 点血。
- 上层轨道：普通跳穿上去站住，**双击下蹲**掉下来，单次下蹲还是下蹲。轨道不挡子弹。
- 操作键位表在 `ui/ui_strings.gd` 的 `CONTROLS_ROWS`。

### 2.5 构筑树

21 个节点，三条线各 7 个，`build_data.gd`。两个终极天赋在 11 月 29 日换了内容，**节点 id 没变，为了老存档兼容**：

| id | 现在的名字 | 效果 |
|---|---|---|
| `auto_guard` | 终极·缓冲护盾 | 挡一下少耗 6，击杀多回 2 |
| `auto_weapon` | 终极·换弹电容 | 射击间隔 −8%，换弹完成回 10 点护盾 |

开发存档算作拥有全部节点（`progression.all_unlocked`）。

天赋文字里的回盾数字是乘过 0.5 和 1.3 之后的实际值。改 `REGEN_BOOST` 或 `GUARD_REGEN_MULTIPLIER` 时要一起改文字，`level_five_smoke` 会检查两者是否一致。

### 2.6 第一关教程

`ui/tutorial_coach.gd`。八步：移动、射击、手雷、护盾、地刺、激光、上层轨道、重甲。每种东西第一次出现时暂停、压暗、亮框、显示大按键。**八步教完之前炮塔不开火**（`turret_base.hold_fire`）。12 月 12 日实测：教完前敌方子弹和激光都是 0，教完后恢复。因为“重甲”那一步要到第四阶段才出现，所以第一关前三个阶段没有敌方火力。设置里关掉教程，炮塔就从头开火。

### 2.7 开场 logo 和图标

每次启动先放 5.6 秒的 Creed Workshop 动画（`ui/logo_intro.gd`，视频在 `assets/video/`），任意键或点击跳过，F10 仍是静音。音量、静音、全屏在开场就生效。Windows 用 1080p60，网页用 720p30，两个包各自只带自己那份。网页版：浏览器允许放声音就直接播，不允许就先显示 CLICK TO START，点一下再播。

动画是作者看过定下来的，不裁切、不改节奏、不换色。源文件在 `F:\AI_Shared_Notes\CreedWorkshop_Intro\`。游戏窗口是 4:3，所以上下有黑边，字标是从画面下沿升起来的，不是从窗口底部。

游戏图标是主角头盔侧脸加护盾和火花，PixelLab 按 `helmet.png` 和商店封面生成（作者要求单独给游戏生成一个，替换了当天先用的 Creed 字标图标）。`icon.ico`（Windows 的 exe、窗口和任务栏）48 像素以上是整幅，32 以下只裁头盔和护盾边，缩小后才看得清。`icon.png` 是项目图标，`icon_web.png`（裁近版）是网页标签页图标。三个都在 `project.godot` 的 `[application]` 里设置，导出预设里的图标留空即可。1024 像素的原图在桌面 `EverFront_Icon`；Creed 字标图标留给工作室用，在桌面 `Creed_Icon`。

### 2.8 音乐和音效

| 场合 | 曲子 |
|---|---|
| 主菜单、所有阶段、无尽所有波次 | `untitled_loop60.ogg`，一直循环，中间不重头 |
| 所有 Boss | `chase_mode_loop60.ogg` |

进出 Boss 战有 1.5 秒交叉淡入淡出（`music_player.gd`）。作者 12 月 12 日定的：除了 Boss 都用最初那首。`factory_loops.mp3` 还在仓库里，但不再使用，网页包也不带它。音量全部在 `audio_mix.gd` 的表里：音乐比校准值高 6 dB（作者要求翻倍），开火类音效低 6 dB（作者要求减半）。新敌人的音效是 OpenGameArt 的 CC0 真实录音，来源在 `assets/sfx/cc0/SOURCES.md`。`world_audio.gd` 里同一个非爆炸音效 60 毫秒内只播一次。

---

## 3. 代码地图

| 文件 | 管什么 |
|---|---|
| `ui/logo_intro.gd` / `.tscn` | 启动场景：Creed Workshop 开场 logo，播完或按任意键后切到 `main.tscn` |
| `main.gd`（2420 行） | 主循环、玩家、子弹、刷怪、碰撞、Boss 流程、无尽流程、背景、绘制。最大也最容易改坏的文件 |
| `game_data.gd` | 画面尺寸、玩家物理、枪、第一关时间线、眼球 Boss |
| `campaign_data.gd` | 二到五关的阶段数据，字母代号见文件头注释 |
| `endless_data.gd` / `endless_talents.gd` | 无尽刷怪配比、自动插轨道、Boss 成长 / 局内天赋 |
| `threat_budget.gd` | 威胁分、上限、出生间隔 |
| `ground_trooper.gd` | 八种新敌人（含投弹机） |
| `homing_missile.gd` | 火箭兵的火箭。名字是旧的，**现在不追踪** |
| `turret_base.gd`、`kamikaze_drone.gd`、`aerial_rifleman.gd`、`laser_gate_enemy.gd` | 老敌人 |
| `eyeball_boss.gd`、`iron_boss.gd` + `iron_boss_data.gd`、`mecha_boss.gd` + `mecha_boss_data.gd`、`mecha_boss_frames.gd`、`gunship_boss.gd`、`scorpion_boss.gd` | 五个 Boss |
| `explosion_fx.gd` | 五种爆炸图集 |
| `player_visual.gd`、`player_cape.gd` | 主角分层绘制、瞄准、披风 |
| `build_data.gd`、`progression.gd`、`combat_balance.gd` | 构筑树、存档、护盾和 Boss 护甲数值 |
| `music_player.gd`、`world_audio.gd`、`weapon_audio.gd`、`audio_mix.gd` | 音乐、世界音效、枪声、音量表 |
| `ui/menu.gd`、`ui/level_select.gd`、`ui/build_tree*.gd`、`ui/settings_page.gd` | 标题、选关、构筑树、设置 |
| `ui/hud.gd`、`ui/boss_hud.gd`、`ui/overlays.gd`、`ui/boss_intro.gd`、`ui/endless_reward.gd` | 战斗界面、Boss 血条、暂停 / 死亡 / 胜利、Boss 出场、无尽选卡 |
| `ui/menu_demo.gd` | 主菜单后面那局真实的演示战斗 |
| `ui/scene_filter.gd` | 按背景色相给全屏调色，网页版关闭 |
| `ui/translations.gd` | 中英对照，写法是 英文 → 中文 |
| `lab_panel.gd`、`lab_telemetry.gd` | Lab B 的调参和记录。入口已撤，但默认参数仍被战斗代码读取，**不要删** |

`main.gd` 里按功能找函数：

| 想改 | 看 |
|---|---|
| 玩家移动、跳、蹲、上下轨道 | `_update_player`、`_resolve_floor`、`_spawn_platform` |
| 开火、换弹、自动切枪 | `_fire`、`_emit_player_round`、`_reload`、`_auto_select_weapon`、`_assist` |
| 刷怪和限流 | `_update_segment`、`_spawn_event`、`_spawn_enemy`、`_active_threat_points` |
| 敌人的弹丸 | `_on_shell_requested`（抛物线）、`_on_styled_round`（平射）、`_on_missile_requested`、`PROJECTILES` |
| 受伤、护盾 | `_receive`、`_guard_hit_cost`、`guard_regen`、`_die` |
| 选 Boss、Boss 血量 | `_start_boss`、`_boss_damage`、`_mechanical_actor` |
| 无尽流程 | `_advance_endless`、`choose_endless_talent`、`_continue_endless` |
| 背景 | `BACKDROPS`、`ENDLESS_BACKDROPS`、`_set_backdrop` |

### 常见改动怎么做

**加一种地面敌人**
1. `ground_trooper.gd`：`STATS` 加一行；`_ready` 里设初始间隔；`advance` 的 `match` 里加行为。
2. `threat_budget.gd` 的 `COSTS`、`build_data.gd` 的 `COIN_VALUES` 各加一个数。
3. `campaign_data.gd` 的 `TOKEN_TYPES` 给它一个字母，写进阶段；`endless_data.gd` 的 `TYPES` 和**每个** `PROFILES` 权重数组末尾各加一项，长度必须一致。
4. 弹丸图加进 `PROJECTILES`，音效加进 `world_audio.gd` 和 `audio_mix.gd`。
5. 能站在上层轨道上的加进 `PLATFORM_RIDERS`。
6. 跑 `level_four_smoke`、`level_five_smoke`、`pressure_report`。

**加一关**：`LEVELS` 加一项（名字、描述、底色、背景名），写四个阶段，最后一个带 `boss_kind`；`segments()` 里接上；`BACKDROPS` 加三层；`progression.gd` 里两处解锁上限 `4` 要加大；`ui/level_select.gd` 的 `THUMBS` 加图（选关页现在是 3 × 2 正好放满，第六格是构筑树，加第六关要改版式）。

**加一个 Boss**：照 `scorpion_boss.gd` 的接口写（`set_difficulty`、`reset_for_battle`、`finish_intro`、`advance`、`core_position`、`start_death` 等）；`main.gd` 里搜 `is_scorpion_boss`，每一处都要加对应分支；`ui/boss_hud.gd`、`ui/boss_intro.gd` 加名字；`ui/menu.gd` 加测试入口；无尽的 `roster` 加一项。

**改界面文字**：代码里写英文，`ui/translations.gd` 加一行 英文 → 中文。构筑树和天赋相反，数据里是中文，也要在对照表里有英文。

---

## 4. 作者定下的规矩（当前有效的）

违反过、被指出来过的都在这里。

**美术**
- 序列帧不能被裁：在留白画布上生成，逐帧查贴边像素为 0。
- 朝向要和移动方向一致，看真实截图。
- 不用占位图形：圆圈、火花粒子都不行。
- 每种武器一个弹丸图，每种来源一种爆炸，每种敌人自己的声音。
- 弹幕靠速度和大小变明显，**不加光圈、不画轨迹线、不画落点标记**。
- 敌人保持生成时的原色，不用着色器换色。
- 背景暗，避开橙红色。
- 运输机的炮塔画在机身**上面**（改过三次，这是最后的要求）。
- 上层轨道用厚的那张图，下面有深色支柱，每张图六根。

**战斗**
- 地面敌人的弹丸要带上轨道的速度；落在地上的爆炸也跟着轨道走（`main._update_fx`，`level_five_smoke` 会检查）。
- 火箭直射，不追踪，不减速。
- 弹幕不要太密。第五关刷怪不要多。
- 判定不读动画帧，用计时器。
- 难度用威胁分调，不用机器人逐帧试玩。
- 每关四阶段 + 一个 Boss，不要每阶段一个 Boss。
- 激光门和上层轨道不同屏。

**界面**
- 文字能少就少，不要 AI 味的说明句。
- 中英文要一致，不能混。
- 只能用游戏字体里有的字符。网页版没有系统字体兜底，缺字会变成方块。负号写普通的 `-`，不要用长减号（U+2212）。检查脚本是 skill 里的 `glyph_check.py`。
- 底部黑底提示条已经去掉，不要恢复。
- 网页版主菜单的演示战斗要保留。
- 启动先放 Creed Workshop 开场，动画本身不能改。

**协作**
- 中文回复。
- 可以开窗口测试，但必须静音。
- 音效好坏由作者听，AI 不要下结论。
- 提交、推送、上传、发布都由作者决定。
- 不要编造测试者、数据、时间、费用。没有记录就写没有记录。

**已经作废、但在旧文档里还能看到的**：第四关每阶段一个 Boss；红色落点标记；火箭追踪；单击下蹲掉下轨道、实心轨道、双击跳上轨道；每一阶段底部的按键提示；自动护盾和智能切枪要买；战斗曲一首放完换下一首、按阶段或波次换曲；运输机炮塔画在机身后面。

---

## 5. 美术素材

| 目录 | 内容 |
|---|---|
| `assets/backgrounds/{signal,ashfall,stormfront,toxic}` | 二到五关背景，各三层 |
| `assets/enemies/pixellab` | 新敌人。`*_base.png` 是立绘源图，不在游戏里用；其余是单行序列帧，128 或 192 px 一格 |
| `assets/boss_gunship`、`assets/boss_scorpion` | 运输机、蝎子，256 px 一格。蝎子走路图是倒序的，因为它面朝玩家后退 |
| `assets/projectiles` | 六种弹丸 |
| `assets/vfx/explosions` | 五种爆炸图集，来源和 PixelLab 特效 id 在同目录 `SOURCES.md` |
| `assets/track` | 上层轨道和支柱 |
| `assets/retro_shooter/sheet.png` | 作者提供的素材表：金币、枪口火光、火箭、旧爆炸 |

- 第四、五关美术用 PixelLab 生成，任务 id 在 `LEVEL_FOUR.md` 后半和 `ASSET_LOG.csv`。生成次数两份记录不一致：`AGENTS.md` 写约 265，`LEVEL_FOUR.md` 写约 401；论文按作者要求写 265。
- `ASSET_LOG.csv` 158 行。**11 月 29 日晚加的 28 个文件没有登记**：新的蝎子走路图、三种弹丸、四张爆炸图、`factory_loops.mp3`、全部 CC0 音效等。其中 `bomber_fly.png` 那行写的还是旧的 4 帧悬停版，现在是 8 帧平飞。
- 还有 105 行的原始生成工具没有记录，权利状态是 UNCONFIRMED。

---

## 6. 存档

| 文件（`user://`，即 `%APPDATA%\Godot\app_userdata\EverFront`） | 内容 |
|---|---|
| `progression.cfg` | 开发存档：钱包、已买天赋、纪录 |
| `profiles/<名字的哈希>.cfg` | 每个名字一份存档 |
| `settings.cfg` | 音量、语言、全屏、教程开关 |

访客存档只在内存里，离开就清空。默认语言英文。

---

## 7. 网页版

- Compatibility 渲染器，单线程，导出参数在 `export_presets.cfg` 的 `[preset.1]`（`[preset.0]` 是 Windows，别改错）。
- 体积：pck 42.3 MB + wasm 39.5 MB。靠 `exclude_filter` 排除没用到的素材，从 90 MB 降下来。还能再去掉约 1.5 MB（`helmet.png`、`sheild.jpg`、`groundstab.png`、`background_moon_overlay.png`）。
- 为了流畅，网页版关掉了全屏调色（`main.gd` 里 `OS.has_feature("web")`）。画面颜色和 Windows 版略有不同，是有意的。
- 主菜单的演示战斗在网页上保留，停在菜单时会比较吃性能，进关卡后停止。
- 作者反馈过“玩的时候 itch 上比 Windows 卡”。关掉调色之后有没有好转，**没有反馈记录**。如果还卡，下一步可以试：网页上减少披风的计算、减少粒子、把背景从三层减到两层。一次只改一样。
- 声音必须用 Stream 模式（`default_playback_type.web=0`），Sample 模式实测没有声音。

---

## 8. 测试现状（2026-12-12 实跑）

26 个测试，**12 个通过，14 个失败**。失败的逐个查过原因：都是测试里写的规则或数字过时了，没有发现是游戏功能坏了。

通过：`level_four`、`level_five`、`menu_demo`、`player_hud`、`turret`、`shield`、`settings`、`language`、`ui`、`ui_audio`、`coin_audio`、`airtime`（文件名都带 `_smoke.gd`）。之后又加了 `logo_intro`，也通过，所以现在是 27 个里 13 个通过。

| 失败的测试 | 停在 | 测试里的旧假设 | 现在的规则 |
|---|---|---|---|
| `boss` | 140 行 | Boss 一开始就能出招 | 先播 5.1 秒出场 |
| `grenade` | 48 行 | 同上，进 Boss 测试立刻能扔手雷 | 同上 |
| `player_profiles` | 7 行 | 同上，立刻能打死 Boss | 同上 |
| `combat_balance` | 10 行 | 护盾恢复 6.25/秒 | 8.125（1.3 倍） |
| `progression` | 13 行 | 同上 | 同上 |
| `smart_weapon` | 11 行 | 没买天赋就不会自动换弹 | 自动换弹常驻 |
| `ground_spikes` | 43 行 | 碰到地刺会死 | 自动护盾常驻，会挡掉 |
| `laser_gate` | 84 行 | 站着碰激光会死 | 同上 |
| `campaign_modes` | 17 行 | 关卡里只有四种事件 | 多了 `platform`（上层轨道） |
| `horizontal_movement` | 65 行 | 死后 0.36 秒能重试 | 要等死亡动画播完 |
| `gameplay` | 68 行 | 清掉敌人和障碍就进下一阶段 | 还要等金币、补给、轨道离场 |
| `visual` | 37 行 | 跑步图第四列从 941 px 开始 | 实际是 940，测试的取整差 1 px |
| `start_modes` | 98 行 | 标题页有开发者按钮 | Lab B 入口已撤 |
| `lab_b` | 17 行 | 能进 Lab B 模式 | 同上 |

`start_modes` 和 `lab_b` 测的功能已经不存在，可以删。其余先改表里这一处再跑。**每个测试都停在第一个失败的断言，后面的内容没有执行到**，修好这一处之后可能还会露出别的问题。

跑不完的测试会挂住，因为失败的 `assert` 会跳过后面的 `quit()`。用第 1 节的 `run_smoke.py`，它会按超时杀掉。

当天另外做的检查：
- 无尽第 5、10、15、20、25、30 波的 Boss 都能进场、战斗 20 秒、打死、进入选卡，背景按顺序切换。
- 第一关教程八步全部触发，教完前没有敌方火力。
- 网页包在无界面的 Edge 里打开过：能加载，没有控制台报错，选关和构筑树显示正常。
- 五种爆炸都在真实画面里截图看过，图都画出来了（截图在 `tmp/capture/`，不在仓库里）。爆炸不跟着地面走的问题就是对比截图时发现的，当天已修。

**从来没有人验证过的**：所有新音效和音量的听感；音乐淡入淡出的听感；第四、五关由外部玩家试玩；新安装包在浏览器里的流畅度。

---

## 9. 发布和课程提交

**发布**
- itch：https://creedworkshop.itch.io/everfront （旧地址 williamzhuz 会自动跳转，文档里的旧链接不用改）。网页包用 Replace 覆盖，链接不变；勾选在浏览器中运行。
- Duke 的旧部署：`people.duke.edu/~wz204/godotgame/`，见 `docs/DUKE_DEPLOYMENT.md`。README 里还有另一个旧地址 `~wz204/everfront/`。两个都是旧版本。
- 打新包：

```bash
python F:/AI_Shared_Notes/skills/godot-pixel-2d/scripts/package_builds.py . C:/Users/lenovo/Desktop/Godot_v4.7.2-stable_win64.exe EverFront C:/Users/lenovo/Desktop
```

Web 导出用的是 `tmp/web-templates/` 里的模板。`tmp/` 不在仓库里，丢了就运行 `python tools/fetch_web_templates.py`。

**期末作业**（论文和演示文稿截止 11 月 30 日 23:59）
- `marketing/final/`：论文、发布说明（docx + pdf）、演示文稿、itch 的 AI 声明。
- 生成这些文件的脚本在临时目录里，已经没了，以后直接改 docx / pptx。
- 论文里的工作室规模按作者要求写 12 人。QA 冲刺（11 月 5 日）在项目里找不到任何记录，发布说明只写了标题，没有编内容。

发布说明 12 月 12 日更新过，和当前版本一致。再改游戏时记得同步它（docx 改完用 Word 另存 PDF，要保持一页）。

---

## 10. 已知问题和待办

按重要程度排。

1. **自动护盾常驻之后，躲避变得没那么必要。** 实测满盾时站着穿过激光门或地刺都不会死，只扣 18 能量；能量空了才会死。第一关教程教的“跳过地刺”“滑过激光”因此可以直接硬吃。是不是想要的效果，要问作者。
2. 14 个旧测试没跟上规则，见第 8 节的表。要么更新，要么删掉，别让失败的测试一直挂着。
3. 爆炸动画的头几帧有一圈闪光，是 PixelLab 预设自带的。作者不喜欢弹幕上的圆圈，没有对爆炸表过态。
4. 迫击炮的爆炸在暗背景上偏小偏黑（`explosion_fx.gd` 里倍率 0.6）。
5. 素材日志缺 28 个文件；`docs/AI_DISCLOSURE.md` 停在 11 月 1 日，没提 Claude Code 和 PixelLab。itch 用的声明是新的，在 `marketing/final/ITCH_AI_DISCLOSURE.md`。
6. `main.gd` 2420 行。再加 Boss 之前值得把 Boss 分发和无尽流程拆出去，但要先把测试修绿。

**提过、没定的想法**
- 手雷旁边加一两个消耗品格子（临时护盾、空袭、弹药补给），捡起来按一个键用。作者问过“要不要做物品栏”，建议做这种小的，没有答复。
- 按曲风给每关单独做音乐，提示词在附录 A，只做出来一首。

---

## 11. 文档索引

| 文档 | 可信度 |
|---|---|
| `HANDOFF.md` | 当前状态 |
| `AGENTS.md` | 规则流水账。同一件事以靠后的日期、以及本文第 4 节为准 |
| `GDD.md` | 最初的设计意图，玩法基础仍有效 |
| `PROTOTYPE.md`、`telemetry/` | Lab B 实验的原始记录。**历史证据，不要改** |
| `LEVEL_FOUR.md` | 敌人设计思路和美术任务 id 有用；**关卡结构（每段一个 Boss）、落点标记、火箭追踪、重力 900、三根支柱、无尽没有轨道都过时了** |
| `LEVEL_MODES.md` | 前半的关卡表过时（第四关写成 Boss Rush），后半是历史 |
| `BUILD_TREE.md` | 结构对，三个终极效果的说明过时 |
| `MECHA_BOSS.md`、`IRON_BOSS.md`、`KAMIKAZE_DRONE.md`、`AERIAL_RIFLEMAN.md`、`PLAYER_CAPE.md` | 老敌人和披风，基本有效 |
| `MUSIC.md`、`SFX.md` | 只记录了早期文件，不含新曲子和 CC0 音效 |
| `README.md` | 大部分是 10 月的原型说明，键位和内容都过时 |
| `STAGE_LOG.md`、`ASSET_LOG.csv`、`PIPELINE_REPORT.md`、`docs/` | 课程用的过程记录 |
| `marketing/rep4/`、`marketing/final/` | 商店素材、期末提交 |

---

## 12. Git

- 远端 `https://github.com/ForCadia/GenaiForgames.git`，本地分支 `master` 跟踪 `origin/main`。**仓库是公开的**。11 月 29 日和 12 月 12 日的改动都已在 12 月 12 日提交并推送（`git push origin master:main`）。以后每次推送前问作者。
- 唯一没提交的是 `marketing/rep4/media/EverFront_20s_Clip.mp4`：从 5 MB 变成了 55 MB，超过 GitHub 的 50 MB 警告线。等作者决定要不要高清版进仓库；不要就 `git restore` 它，会丢掉高清版，先另存一份。
- `/build/` 整个忽略，安装包不进仓库。
- 用明确路径 `git add`，不用 `git add -A`。这台机器会提示 CRLF 转 LF，正常。

---

## 附录 A：没用完的 Suno 提示词

作者要的感觉来自 DDRKirby(ISQ) 的 *Dawn*：所谓 “9-bit”，方波主旋律加现代电子制作。提示词里不能写艺人名。都勾选纯音乐。

| 用途 | 提示词 |
|---|---|
| 01 | `9-bit modern chiptune, NES square-wave lead over supersaw trance chords, sidechained pads, punchy electronic drums, soaring endless melody, bright heroic dawn energy, 150 bpm, major key, instrumental, seamless loop` |
| 02 | `9-bit chiptune fused with techno, fast pulse-wave arpeggios, glitch stutters, cold digital pads, rolling sidechained bass, driving four-on-the-floor, tense but melodic, 145 bpm, minor key, instrumental, seamless loop` |
| 03 | `9-bit chiptune meets industrial electronica, gritty square lead, distorted saw bass, heavy kick and metallic percussion, marching snare rolls, determined soaring melody over dark chords, 140 bpm, minor key, instrumental, seamless loop` |
| 04 | `9-bit chiptune drum and bass, rapid breakbeats, frantic pulse-wave runs, huge supersaw chords, white-noise thunder sweeps, urgent yet uplifting melody that never stops climbing, 170 bpm, instrumental, seamless loop` |
| 05 | `9-bit chiptune electro house, wobbly acid 303 bass, detuned square leads, bubbly arpeggios, mechanical clanking percussion, sidechained groove, eerie but catchy melody, 128 bpm, minor key, instrumental, seamless loop` |
| Boss | `9-bit chiptune trance, epic boss battle, screaming square-wave lead, massive supersaw build-ups, double-time drums, emotional soaring climax, 160 bpm, instrumental` |
| 无尽 | `9-bit modern chiptune, euphoric uplifting trance-pop, flowing nonstop melody, layered pulse arps and supersaws, sidechained drive, bittersweet hopeful sunrise feeling, 150 bpm, instrumental, seamless loop` |

只有开头一段好的时候：用 Extend，从那个时间点续写。

## 附录 B：时间线

| 日期 | 事情 |
|---|---|
| 09-18 ~ 09-20 | Lab A：概念和设计文档 |
| 10-04 ~ 10-14 | Lab B：灰盒原型，重试点 A/B 测试，7 份数据 |
| 10-30 ~ 11-01 | Lab C：美术、音效、三关、无尽、三个 Boss、构筑树、中英文 |
| 11-12 ~ 11-15 | Rep 4：商店页、宣传素材，默认英文，撤掉 Lab B 入口 |
| 11-29 | 第四、五关，八种新敌人，两个新 Boss，四套背景，上层轨道，新爆炸，新音效和音乐，新手教程，辅助功能常驻，Web 优化，期末作业 |
| 12-12 | 本交接文档；重新跑全部测试和几项专项检查；推送到 GitHub；修构筑树在网页版的缺字和回盾数字、爆炸跟着轨道走，音乐改回只用原曲，更新发布说明；加 Creed Workshop 开场 logo 和游戏图标 |
