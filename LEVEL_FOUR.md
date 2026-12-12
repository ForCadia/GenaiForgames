# Level 04, ground troopers, RAZORWING and mission backdrops (2026-11-29)

> Partly outdated. Current state: [HANDOFF.md](HANDOFF.md). No longer true: a Boss after every stage (now one Boss, RAZORWING, after stage 4), landing markers, homing missiles (they fly straight), gravity 900 (now 450), three pylons per rail (now six), no rails in Endless, 96 px crawler cells (now 128). The enemy design table and the PixelLab job ids are still useful.

## Level 04 — Boss Rush

Level 04 follows the Level 02/03 stage format: four authored stages, each with a title, a hint, key caps, one grenade pickup at the start and a beat every 1.0–1.6 authored seconds. The difference is that every stage ends in a Boss. Clearing the fourth Boss clears the mission.

| Stage | Beats | Threat points / s | Roster | Boss |
|---|---|---|---|---|
| 01 // SHOCK TROOPS | 16 | 24.6 | an upper rail, then charger, crawler pack, shield trooper, sniper and rocket trooper inside the first 8 authored seconds; mixed with light turrets and spikes | RAZORWING gunship |
| 02 // BARRAGE LINE | 21 | 32.2 | ranged pressure: mortars, rocket troopers, snipers, with crawlers, kamikazes, laser gates, two rails | Eye |
| 03 // ARMORED PUSH | 22 | 36.9 | heavy turrets and shield troopers as anchors, chargers, aerial riflemen, mortars, two rails | IRON BASTION |
| 04 // LAST STAND | 25 | 38.0 | every enemy type, two rails | Gunblade mecha |

Design rules taken from Levels 01–03:

- Level 01 teaches one mechanic per stage with sparse events. The user asked for heavy mixing instead, so stage 1 shows each new kind once, in order and spaced apart, before it mixes them.
- Levels 02–03 run 16–24 beats per stage in small groups: an anchor, fillers, air units, then a hazard. Stages 2–4 follow that pattern. Heavy turrets are never adjacent.
- Duration, scroll speed and beat count rise from stage to stage (22→26 s, 225→240, 15→24 beats).
- Everything enters from the right. Ground units scroll with the track; air units enter, orbit, then attack. The shared threat budget (cap 100, 0.6 s gap) delays beats when the field is full; it never drops them.

The new troopers and the new Boss open the mission. An earlier version put them behind the Eye, and the user's first test showed nothing new.

Non-final Boss deaths use a 1-second moving intermission. Checkpoint retry restarts the current stage or the current Boss. Stage data is `BOSS_RUSH_ROUNDS` in `campaign_data.gd` (tokens `C` charger, `M` mortar trooper). Levels 01–03 rosters, Endless rosters and historical LAB are unchanged.

## Difficulty from threat points

Stage difficulty is set with the game's own threat-point system (`threat_budget.gd`), not by simulated play. `tests/pressure_report.gd` adds up the authored events and prints, per stage, total points, points per authored second, the first 8 seconds and the densest 6 seconds. It is arithmetic on the data and steps no frames.

| | Points / s | First 8 s, per s | Densest 6 s, per s |
|---|---|---|---|
| Level 02 stages | 24.4 – 28.0 | 23 – 33 | 35 – 39 |
| Level 03 stages | 32.4 – 35.0 | 39 – 43 | 41 – 45 |
| Level 04 stages | 24.6 / 32.2 / 36.9 / 38.0 | 25 / 34 / 41 / 41 | 34 / 43 / 46 / 47 |

Level 04 starts at Level 02's weight while it introduces five trooper kinds and the rails, then climbs to slightly above Level 03. An earlier draft jumped from 29 to 38.5 between stages 2 and 3 and peaked at 53.5 in stage 4; both were smoothed. A stage may set its own `cap` and `gap` in its data: stage 1 uses cap 85 and gap 0.7 instead of the shared 100 and 0.6, so fewer unfamiliar enemies stack up. A bot playtest was tried and dropped at the user's direction: the bot's own weaknesses decided the results, and it had to step the engine frame by frame.

Costs of the newer kinds, on the existing scale (spikes 25, light turret 25, kamikaze 35, aerial 40, gate 40, heavy turret 75): charger 30, mortar 40, shield 45, sniper 45, rocket 45, crawler 12 each (36 a pack), live missile 10.

## Upper rail

Stages can scroll in rail segments, carried on support pylons, whose deck is 190 px above the main track (`P` short, one 792 px picture; `Q` long, the picture plus its mirror image butted end to end; letters after it are enemies standing on the rail). The pylons, three per picture, are drawn darker and behind every actor: they are background.

Going up is one ordinary jump: a rail is one-way from below, so a jump from the main track passes up through it and lands on its deck. Going down is a double tap of crouch (S, second press within 0.35 s). A single crouch on a rail is a normal crouch or slide; a jump from the rail lands back on it; riding it to its end also brings the player down.
- No round is stopped by a rail: the player's shots, hostile bullets, missiles, shells and bombs all pass through it. Shells and bombs burst on the main track.
- Enemy fire is level along its own track, so a rail turret or sniper threatens the rail and a main-track one the main track. Chargers, crawlers and spikes stay on the main track.
- Only standing kinds ride a rail: light and heavy turrets, snipers, mortars, rocket troopers.
- Laser gates hang at rail height, so a gate never spawns while a rail is on screen and a rail never spawns while a gate is.
- A stage does not end while a rail is still on screen, and rails are cleared with the rest of the field. Boss fights have no rails. Endless does not use rails yet.

History, all on 2026-11-29 and each replaced after the user played it: a one-way platform dropped by crouch (it took crouch away on the rail); a thin catwalk (the user preferred the thick picture); a solid box boarded by a timed jump that also stopped rounds (too rigid, and a long rail had drawn only half its length); a ramp idea (rejected before it was built in). The current rule is the user's own.

## Scene filter

`ui/scene_filter.gd` draws one full-screen colour grade over the game world, under the hit flash, HUD and menus. It samples the mission's far background layer, takes its hue (average colour with brightness divided out), and pulls dark tones 50% and bright tones 12% toward that hue, with slightly lower saturation, slightly higher contrast and a soft vignette (`assets/vfx/scene_grade.gdshader`). Sprites drawn in neutral colours therefore pick up the scene's light and sit in it. Because bright tones move little, muzzle flashes, hostile rounds and warning lines keep their own colours.

Every backdrop gets its grade automatically: Level 01 from the original night scene, Levels 02–04 from their own far layers, and Endless cross-fades the grade together with the backdrop. The numbers are constants at the top of `scene_filter.gd`. There is no settings toggle yet.

## Ground troopers (`ground_trooper.gd`)

All kinds share the aerial rifleman's actor interface and its list in `main.gd`, so shots, piercing, homing, grenade, shield contact, coins, cleanup and smart-weapon targeting work without separate code paths. Each kind asks for a different answer, which is what makes mixing them worthwhile.

| Kind | Health | Behaviour | Player's answer | Score / coins / threat |
|---|---|---|---|---|
| Charger | 2 | runs at track scroll + 110 px/s, baton strike within 130 px | shoot, jump or shield-bash | 150 / 3 G / 30 |
| Mortar trooper | 3 | kneels on the track, up to 2 marked shells | leave the marker, jump or block | 180 / 4 G / 40 |
| Shield trooper | 3 | walks at scroll + 40 px/s behind a riot shield; rounds from the player's side need penetration 3, and it soaks rifle fire meant for enemies behind it | piercer, grenade, shield-bash or jump over | 220 / 5 G / 45 |
| Sniper | 2 | fires level along its own track, like a turret: a red line at rifle height (63 px) for 0.9 s, bright for 0.35 s, then one round along it at 1500 px/s; blocking it costs 2.5 normal blocks | crouch under it, jump it, change track, or pay to block | 200 / 4 G / 45 |
| Rocket trooper | 3 | launches up to 2 homing missiles | shoot the missiles down | 200 / 5 G / 45 |
| Crawler | 1 | spiked mine robot at scroll + 200 px/s, always a pack of three, bursts on contact | rifle fire, or jump the pack | 60 / 1 G / 12 each |

Piercer deals 2 damage to troopers, rifle 1. A held shield kills any trooper on contact and spends the normal block cost. Without a shield, contact defeats the player, the same as a turret collision. Charger and crawler art faces right, so those sprites are flipped to face the way they run.

Homing missiles (`homing_missile.gd`) are actors, not bullets. They climb for 0.35 s, then turn toward the player at 260 px/s and 2.2 rad/s, and burst after 5 s or on the track. One round of any weapon, a shield-bash or a grenade destroys one for 25 score; that does not count as a kill. A missile that reaches the player is blockable.

Mortar shells land exactly where the player stood at launch; the marker shows the spot. Attack timing never reads an animation frame: strikes, mortar releases, sniper locks, rocket launches and bursts all run on their own timers. Muzzle flashes and the crawler and missile explosions are drawn in code from the user's `assets/retro_shooter/sheet.png`, at the muzzle or body position.

## Marked shells

Mortar shells and gunship bombs are the same world threat: a ballistic round (gravity 900) with a red landing marker on the track for its whole flight. On landing it bursts with a 46 px radius. A direct hit or the burst is blockable. Mortar shells fly for 1.15 s toward the player's position at launch, with up to 24 px of random error. Each weapon has its own projectile art, sized to the barrel that fires it: a dark finned shell for the mortar, a white finned bomb for the gunship, a thin tracer for the gatling, a drawn white-hot streak for the sniper, and the missile from the user's retro sheet. An earlier version used one large flaming shell for three of them, and at the gatling's rate they overlapped into a chain.

## RAZORWING (`gunship_boss.gd`)

- 40 HP, one shared pool. The red belly core accepts any weapon. The hull and thruster pods need piercer (penetration 3); rifle rounds ricochet there. Each hit deals 1 damage. A grenade deals the usual 1 HP, clears its rounds and bombs, and kills deployed chargers on screen.
- It never touches the player. All damage comes from rounds, bombs and deployed chargers.
- The chin gatling is its own turret pod (126×102 px art drawn at the hull's pixel scale) hanging from a gimbal under the nose. It turns on the gimbal (2.6 rad/s, from 12° up to 70° down); the aim solves for the barrel line, which sits below the gimbal, to pass through the target. Every round leaves the muzzle exactly along the barrels. The cannon is not a hit region. When the gunship dies the cannon breaks off and falls as its own piece. The hull flipbook is held still inside its cells, so the mount needs no per-frame offset.
- Attack loop: strafe, bomb run, strafe, deploy.
  - Strafe: for 0.7 s a red aim line runs along the barrels while the cannon tracks the player; for the last 0.25 s it stops tracking and the line turns bright. It then fires two bursts of six tracer rounds, evenly spaced at 0.11 s and 520 px/s with no scatter, re-aiming between bursts. Each round shows a muzzle flash and a short recoil.
  - Bomb run: climbs, flies left over the player and drops three marked bombs around x 300, 190 and 80 (±24 px). Its belly core is directly overhead during the pass.
  - Deploy: descends and drops two chargers, at most two alive at once. They are removed when the Boss dies.
- Preparation waits use the same easy/normal/hard multiplier as the Gunblade. Level 04 and Boss test use normal.
- Boss test has a RAZORWING entry. Endless still rotates only the first three Bosses.

All numbers above are constants at the top of `gunship_boss.gd`, `ground_trooper.gd` and `main.gd` (`SHELL_GRAVITY`, `SHELL_BLAST`, `GUNSHIP_SUPPORT_CAP`).

## Mission backdrops

Each mission has its own three-layer parallax background behind the shared track.

| Mission | Backdrop | Look |
|---|---|---|
| Level 01 | default scene layers | the original blue night industrial scene |
| Level 02 | `signal` | teal sky with aurora, snowy peaks, antenna skyline, power pylons |
| Level 03 | `ashfall` | ash-grey sky and smoke, fortress wall, watch posts and wire |
| Level 04 | `stormfront` | violet storm sky, ruined skyline, gantries |
| Endless | all four in that order | changes after every Boss (five waves) with a 0.8 s cross-fade |

## Endless mix

`endless_data.gd` now draws on all thirteen spawn types. Its four profiles each weight every type, and a fifth profile, INFANTRY RUSH, leans on troopers. Wave size, pacing, threat caps and the Boss rotation are unchanged. Levels 01–03 rosters are unchanged.

Each set is `far.png` (688×384, scroll factor 0.05), `mid.png` (0.2) and `near.png` (0.5) under `assets/backgrounds/<name>/`. Layers are drawn at 2× with nearest filtering and mirrored the same way as the default layers, so they tile without a seam. The default sky and mid layers are hidden while a set is active. Boss test keeps the default scene. The menu demo plays the real Levels 01–03, so it shows their backdrops too.

Palettes stay dark and away from saturated orange and red, because hostile rounds are orange and red and troopers are bone white. Layer data is `BACKDROPS` in `main.gd`; a mission opts in with a `backdrop` key in `campaign_data.gd` `LEVELS`; the Endless order is `ENDLESS_BACKDROPS`.

## Art provenance

All new art was generated with PixelLab (user's Tier 1 subscription) on 2026-11-29, using existing project art as the style reference. Total cost was about 401 generations.

| Asset | Tool | Style reference | PixelLab job |
|---|---|---|---|
| `assets/enemies/pixellab/charger_base.png` | create_image_pro_from_style, candidate 2 of 4 | one aerial rifleman frame scaled to 128 px | ecc7ffe5-3fc4-4bbd-b940-312b44744190 |
| `assets/enemies/pixellab/mortar_base.png` | create_image_pro_from_style, candidate 1 of 4 | same | dfec4f48-ac22-4fad-a4e5-15393c2a380e |
| `assets/boss_gunship/gunship_base.png` | create_image_pro_from_style | one Gunblade ground-fire frame fitted to 256 px | b9e277f9-c265-43ee-9444-9c4f8e1f38a9 |
| `charger_run.png` (8 frames) | animate_image_pixminimax | charger base | d3228f6f-6131-470d-a6f8-bafbc8417207 |
| `charger_strike.png` (frames 3–8 of 8) | animate_image_pixminimax | charger base | ad416ea8-46da-45f5-9d26-a3364d63b767 |
| `charger_death.png` (8 frames) | animate_image_pixminimax | charger base | b3738da3-6118-4413-8494-211560ee99f9 |
| `mortar_idle.png` (4 frames) | animate_image_pixminimax | mortar base | 66724b57-182f-4f0b-947c-a30223bb8ad9 |
| `mortar_fire.png` (8 frames) | animate_image_pixminimax | mortar base | c8fbeb09-5db0-409c-81d9-512c804408b8 |
| `mortar_death.png` (8 frames) | animate_image_pixminimax | mortar base | eba900cc-8752-43c0-a785-10666abc8bfb |
| `shield_base.png`, `sniper_base.png`, `rocket_base.png` | create_image_pro_from_style, candidates 1, 1 and 4 of 4 | same aerial rifleman frame | 1c1591ad-dda7-4ed9-9a4e-74c210586741, 4f54ce37-e98e-46e6-8460-1e1db3597ac5, e0277b00-7154-4fd8-88cc-fcb362c195f8 |
| `crawler_base.png` | create_image_pro_from_style, candidate 16 of 16 | one kamikaze drone frame cropped to 64 px | 0bd24e84-0f1f-46a3-8596-2abae893c367 |
| `shield_walk.png` (8 frames) | animate_image_pixminimax | shield base | 340a7bf7-e8fb-4ba6-a555-70da87ba15d8 |
| `shield_death.png` (8 frames, 192 px cells) | animate_image_pixminimax | shield base padded to 192 px | ec7a25ac-bbbd-4d78-82e4-a3c2536ce703 |
| `sniper_idle.png` (4 frames) | animate_image_pixminimax | sniper base | bbed5794-f1ea-41e0-88f7-e9c77d6819e7 |
| `sniper_death.png` (7 frames, 192 px cells) | animate_image_pixminimax | sniper base padded to 192 px | 5e8644f5-3c35-4cc5-b0c6-bea02d366e68 |
| `rocket_idle.png` (4 frames) | animate_image_pixminimax | rocket base | a975715b-961a-40ca-9ea5-eb97d91492a8 |
| `rocket_death.png` (8 frames, 192 px cells) | animate_image_pixminimax | rocket base padded to 192 px | 86f33f60-596f-4e2c-b959-ffeb3b671d58 |
| `crawler_run.png` (8 frames, 96 px cells) | animate_image_pixminimax | crawler base padded to 96 px | 0c8beec3-04dd-4767-a571-bf300dff6a4b |
| `assets/track/upper_rail.png` (792×72) | create_image_pro, transparent; the hover thrusters under the body were cropped off | a 792×96 strip of the existing track | 4cfe4cb4-2ede-4592-ab6e-3957a758c848 |
| `assets/track/rail_support.png` (69×124) | create_image_pro_from_style, candidate 1 of 4, cropped to content | a 128 px piece of the rail picture | 9e612267-a192-4aad-9c76-b8d03534ff79 |
| `gunship_hover_nogun.png` (8 frames) | animate_image_pixminimax, then the chin gun pixels cleared and each frame shifted so the hull stays still | gunship base | 5c26e60c-3abc-4ac2-9364-7d429f4ada36 |
| `gunship_cannon.png` | create_image_pro_from_style, candidate 2 of 4, cropped to content | a 128 px crop of the gunship nose at native scale | 844df5c7-6adc-4cbd-812d-3456ee147fcc |
| `assets/projectiles/gatling_round.png`, `mortar_shell.png`, `air_bomb.png` | create_image_pro_from_style, one of 16 candidates each, cropped to content | a 64 px image made from the user's retro sheet bullets | be10bbec-3d79-47d9-8b80-3077642cc306, 0c626537-dedd-47cf-b3fa-71849f6db171, 53ed7582-2f51-4532-9111-e87ac2848124 |
| `gunship_death.png` (16 frames, 8×2) | animate_image_pixminimax | gunship base | 37a59593-6442-4229-a76e-f44119769257 |
| `backgrounds/stormfront/far.png`, `mid.png`, `near.png` | create_image_pro | existing far and mid layers at half size (outline, detail, shading only) | 12a9012c-73e0-4c3e-8729-816106fd0b01, a088f92d-92d8-499c-a0b5-e634a38f8d52, 78d1709d-2b9b-4df7-93bc-6ef09a05ae7c |
| `backgrounds/signal/far.png`, `mid.png`, `near.png` | create_image_pro | same | a900e84b-e179-421d-8e6f-80bbb7f298fd, 7e93db82-4353-49d2-a5a2-a4a3644e72b3, 18b2f441-d69e-49c1-8bbe-11f608ab2358 |
| `backgrounds/ashfall/far.png`, `mid.png`, `near.png` | create_image_pro | same | 2b4ce5f1-63be-4868-bb87-0b3e6af10291, 6c80bb2f-cf3d-4657-8569-8809644d6bc6, ffb2c7e7-0040-4577-a339-dab8d0341e08 |

Frames were packed into strips unchanged: no rescaling, recolouring or repainting. Mid and near background layers were cropped to their content. Trooper cells are 128 px (crawler 96 px, three death flipbooks 192 px) and drawn at 1×; gunship cells are 256 px and drawn at 1.25×. Cut edges: a sprite that fills its cell gets cut at the cell border as soon as it moves. Every flipbook frame was scanned for opaque pixels on its border; the crawler run and the shield, sniper and rocket death flipbooks were regenerated on padded cells (one sniper frame that still ran off the cell was left out, two borderline sparks were faded), and no frame now touches its border. An earlier gunship gatling flipbook was removed: its muzzle flash was cut off by the frame edge and the baked gun could not turn. Muzzle flashes and shell sprites come from the user's existing `assets/retro_shooter/sheet.png`.

## Verification

`tests/level_four_smoke.gd` steps the real simulation through all four stages and the gunship fight:

```powershell
godot --headless --audio-driver Dummy --path . --script res://tests/level_four_smoke.gd -- --lab-test
```

It passed on 2026-11-29. It checks stage format and order, that threat points rise stage by stage and stage 1 opens no heavier than Level 03, stage 1's own cap and gap, that stage 1 introduces every new trooper kind within 8 authored seconds, trooper counts of all six kinds (rail riders included) against the authored data, shells and bursts, sniper lock and that its round is blockable at 2.5 times the normal cost and lethal unblocked, missiles and their shoot-down rule, the riot shield's front and rear rules, crawler packs, the upper rail (the deck is as long as its picture for short and long rails, riders stand on it, a single jump under it is an ordinary jump, a double-tap jump lands on it, a jump from it lands back on it, a single crouch only crouches, a double-tap crouch drops, a double tap with no rail in reach changes nothing, hostile rounds, shells and the player's rounds pass through it, the player comes down when it has passed), that the scene filter sits between the world and the HUD and follows the backdrop's hue, that sniper rounds fly level, that Level 04 cannot start with only Level 03 unlocked, that Endless waves include every trooper kind, each stage's Boss, the gunship's three attacks and hit rules, that gatling rounds leave exactly along the barrel after the cannon has turned at least 15°, each mission's backdrop and the Endless order, parallax speeds, victory, the record key, the charger's facing, a lethal unblocked charger, retry, and the Boss-test entry.

`tests/capture_level_four.gd` runs the real renderer in a window with audio muted and saves thirteen screenshots to `tmp/level4_capture/`. They were reviewed on 2026-11-29.

```powershell
godot --audio-driver Dummy --path . --resolution 960x720 --script res://tests/capture_level_four.gd -- --lab-test
```

Neither check judges feel or difficulty; those need a played session.
