# RushHour — Godot 4 Clean Reboot Plan (Plan A)

Branch: `godot-reboot` (branched from `FixCodeLayer` to retain reference access to `Assets/Art`, `Assets/Audio`, and `Assets/Data/Scriptable`).

## 1. Architecture Shift (Unity 8 Layers → Godot 3 Layers)

Instead of carrying over Unity's 8 `asmdef` layers, custom DI Installers, Addressables, and Object Pooling coupled to NetworkObjects, the Godot 4 reboot uses a flat, testable 3-layer design:

| Layer | Folder | Responsibility |
| :--- | :--- | :--- |
| **Data** | `godot/src/data/` | Central catalog & Godot `Resource` definitions for `ItemData`, `RecipeData`, and `LevelData` (replacing Unity ScriptableObjects). |
| **Core Simulation** | `godot/src/core/` | Pure GDScript state & command reducer (`kitchen_state.gd`, `command_protocol.gd`). Zero Node/UI/Network dependencies — runnable via `godot --headless` unit tests. |
| **Presentation & Transport** | `godot/src/scenes/`, `godot/src/network/` | 2D Nodes/Sprites/Audio reacting to Core signals; pluggable Network Transport (Local Offline, WebSocket Relay for Web, or GodotSteam for PC). |

## 2. Asset Inventory to Port from `FixCodeLayer`

- **Sprites (`Assets/Art/Sprite/`)**:
  - `CookedFoods/`, `Item_Food/`, `Item_Order/`, `Item_Tool/`, `Item_Ware/`, `Environments/`, `Props/`
  - UI assets: `Assets/Art/Button/`, `Assets/Art/UI/`, `Assets/Art/Popup/`, `Assets/Art/Lobby/`, `Assets/Art/ModeScene/`, `Assets/Art/CJScene/`
- **Audio (`Assets/Audio/` — 7 MP3s)**:
  - `cooked finish.mp3`, `cutting.mp3`, `frying.mp3`, `pop.mp3`, `gameScene.mp3`, `startScene.mp3`, `endGame.mp3`
- **Game Data (`Assets/Data/Scriptable/`)**:
  - Tools (3): `CutBoard`, `Pan`, `Plate`
  - Levels (7 + Test): `Level1` – `Level7`, `LevelTest`
  - Raw Ingredients (7): `Bread`, `Egg`, `Mushroom`, `Rice`, `Salmon`, `Shrimp`, `Tomato`
  - Processed Items (8): Cut (`MushroomSlide`, `SalmonSlide`, `TomatoSlide`) & Fried (`BreadCook`, `EggStar`, `FriedRice`, `FriedSalmon`, `FriedShrimp`)
  - Menus (16 base dishes across `1Item`, `2Item`, `More 2Item`)

## 3. Execution Roadmap

### Phase 1 — Core Kitchen Loop (Offline First)
- [x] Port food, tool, recipe (16 menus), and level (`Level1`–`Level7`) data into `godot/src/data/game_catalog.gd`.
- [x] Implement pure core rules in `godot/src/core/kitchen_state.gd` (spawn, CutBoard/Pan timers, multi-tool Salmon branching, Plate stacking, Order serving + speed tip bonus, TrashBox, atomic Transfer).
- [x] Build headless unit test suite (`godot/tests/kitchen_state_test.gd` — 10 test cases).
- [x] Build minimal playable Offline 2D Kitchen scene (`godot/src/scenes/game/kitchen_scene.tscn` + `.gd`).
- [ ] Copy/import PNG sprites from `Assets/Art/Sprite/` and 7 MP3s from `Assets/Audio/` into `godot/assets/` and replace placeholder UI cards with 2D sprites + drag-and-drop.

### Phase 2 — Data-Driven Content & UI Polish
- [ ] Add Mode/Level Select screen, audio manager (BGM + cutting/frying/cooked finish/pop SFX), and sprite-based Drag & Drop visuals.
- [ ] Add Quest / SpinWheel hooks if retained from Unity `FixCodeLayer`.

### Phase 3 — Pluggable Multiplayer Layer
- [ ] Drive all gameplay actions exclusively through `CommandProtocol` (`PICK_UP`, `DROP_ON`, `TRANSFER_ITEM`, `SERVE_ORDER`, `TRASH_ITEM`).
- [ ] Plug in target transport:
  - **Web (HTML5)**: Lightweight WebSocket Relay / Authoritative Server (Node.js / Go / Godot Headless).
  - **PC (Steam)**: `GodotSteam` P2P or `ENetMultiplayerPeer`.

### Phase 4 — Polish & CI Web Preview
- [ ] Add Tutorial scene, VFX (smoke/pop particles), and Disconnect/Reconnect overlay.
- [ ] Add GitHub Actions workflow to run `godot/tests/kitchen_state_test.gd` and publish playable Web Preview builds to GitHub Pages.
