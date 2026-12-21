# Nurhou Project

A fanmade **Touhou-inspired 2D bullet hell game** made in **Godot 4**, featuring sprites based on my friend group called **NUR**.

> This project is a fanmade created for my Game Development course.

## Game Idea

**Touhou NUR Fanmade** is a 2D bullet hell game inspired by the Touhou Project series. Instead of using the original Touhou characters, the game uses members of my friend group, **NUR**, as the game's sprites and characters. To put its own twist on classic danmaku gameplay, the game also features a **roguelite-style skill system** where players draft and upgrade active **Abilities** and **Passives** between waves, letting them tailor each run around offensive firepower, evasive maneuvering, or defensive survival.

### Genre

* 2D Bullet Hell
* Fanmade / Indie

### Skills (Abilities & Passives)

Players can build their loadout during a run with up to **3 Abilities** and **1 Passive** (with **3 rerolls** available on the skill selection screen), categorized into **Attack**, **Dodge**, and **Defense** roles:

#### Abilities
* **Kill Aura** *(Attack)* — Your shots home in on enemies for a while
* **Weapons For All** *(Attack)* — Summon an extra weapon for a while, but move slower
* **Ghostly Precision** *(Dodge)* — Shrink your hitbox for a while
* **Phantom Dash** *(Dodge)* — Dash a short distance in any movement direction
* **Mini Bomb** *(Defense)* — Pulses that clear nearby bullets

#### Passives
* **Critical Petal** *(Attack)* — Bullets can crit for bonus damage, but you move slower
* **Dodge Hacks** *(Dodge)* — A chance to dodge a hit and clear nearby bullets
* **Bullet Vest** *(Defense)* — Absorbs a few hits per life; big bullets tear through it, and you move slower

## Development

* **Game Engine:** Godot 4
* **Version:** Godot 4.7.2
* **Language:** GDScript
* **Platform:** PC

## Development Progress

### Week 1 — Godot & Git Setup

During the first week, the Godot project structure, initial scene, and Git repository setup were created.

#### Completed

* Created a new Godot project named **Touhou NUR Fanmade**
* Initialized the Git repository and configured version control for the project
* Set up the necessary project files
* Created a `Node2D` as the main scene node
* Added a `Sprite2D` node
* Added a new image asset to the `Sprite2D`

### Week 2 — Gameplay Mechanics & Game Feel

During the second week, core bullet-hell gameplay mechanics and player controls were implemented.

#### Completed

* Implemented player movement, focus mode, shooting (`gun_slot.gd`, `player_orb.gd`), and bombs/spell cards (`spell_card.gd`)
* Added grazing detection, point/power drops (`point_drops.gd`), and difficulty scaling (`difficulty.gd`)
* Built the skill and passive ability system (`skill_manager.gd`, `skill_selection.gd`, `ability_skill.gd`)

### Week 3 — Level Design

During the third week, stage progression and enemy wave layouts were designed and structured.

#### Completed

* Created Stages 1–6 (`scenes/game/stage_1` through `scenes/game/stage_6`) managed by `StageController` (`stage_controller.gd`)
* Set up enemy wave spawners (`enemy_waves.gd`) with curve, random, and vector spawn points
* Configured mini-boss and stage-boss encounters across stages

### Week 4 — Art, Animation & Particles

During the fourth week, custom NUR character art, animations, and visual effects were integrated.

#### Completed

* Added custom character sprites, dialogue expressions, and spell card portraits for the NUR cast (Bembi, Cedrick, Frucious, Itsuki, John Paul, Kurei, Lukas, and Roy)
* Added bullet/laser sprites, stage backgrounds (`background_controller.gd`), and boss aura animations
* Implemented particle and visual effects including death bursts (`death_effects.gd`), graze sparks (`graze_sparks.gd`), and explosion circles (`explosion_circles.gd`)

### Week 5 — UI/UX & Audio

During the fifth week, the user interface, menus, and audio systems were built.

#### Completed

* Created the title/main menu, options menu (`options_menu.gd`), pause menu (`pause_menu.gd`), and ending screen (`ending.gd`)
* Built the in-game HUD (`hud.gd`, `side_bar.gd`), boss health/timer bar (`boss_bar.gd`), dialogue box (`dialogue_box.gd`), stage intro/clear overlays, and death screen (`death_screen.gd`)
* Implemented `AudioManager` (`audio_manager.gd`) with `Music` and `SFX` buses, BGM crossfading, and pooled sound effects

### Week 6 — AI & Enemies

During the sixth week, enemy behaviors, boss phase state machines, and danmaku patterns were developed.

#### Completed

* Implemented `Enemy` (`enemy.gd`) and `Boss` (`boss.gd`) with multi-phase `BossPhase`, `HealthPhase`, and `SCHealthPhase` (spell card) systems
* Added enemy/boss movement behaviors (`point_target.gd`, `rect_target.gd`, `path_target.gd`, `follow_target.gd`)
* Configured bullet/laser pattern spawners (`phase_spawner.gd`) and custom boss specials (`scenes/game/specials/`)

### Week 7 — Juice, Save/Load & Optimization

During the seventh week, game feel polish, persistent data, and performance optimizations were added.

#### Completed

* Added game juice including screen shake, spell card cut-ins, floating pickup popups (`pickup_popups.gd`), and spell card capture/bonus feedback (`boss_bonus.gd`)
* Implemented `SaveManager` (`save_manager.gd`) for high score persistence and `Settings` (`settings.gd`) for saved configuration
* Optimized bullet/audio handling with `BulletFactory2D` and pooled `AudioStreamPlayer` instances

### Week 8 — Multi-Platform Export & Team Git (Windows Devices)

During the eighth week, export configuration and team workflow on Windows were finalized.

#### Completed

* Configured Windows Desktop export presets (`export_presets.cfg`) for building and testing on Windows PCs
* Managed version control and team collaboration across Windows devices using Git

## Credits

* **[BlastBullets2D](https://github.com/nikoladevelops/godot-blast-bullets-2d)** by **nikoladevelops** (MIT License) — 2D bullet hell and laser projectile GDExtension plugin used for bullet/laser spawning and patterns.

## Disclaimer

This is a **fanmade project inspired by Touhou Project** and is not affiliated with or endorsed by the original creators of Touhou Project.

All original Touhou-related concepts and assets belong to their respective owners. Original assets created for the NUR fanmade project belong to their respective creators.
