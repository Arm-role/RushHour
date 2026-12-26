# RushHour — Godot 4 Clean Reboot Plan (Plan A)

Branch: `godot-reboot` (branched from `FixCodeLayer` to retain reference access to `Assets/Art`, `Assets/Audio`, and `Assets/Data/Scriptable`).

## 1. Architecture Shift (Unity 8 Layers → Godot 3 Layers)

Instead of carrying over Unity's 8 `asmdef` layers, custom DI Installers, Addressables, and Object Pooling coupled to NetworkObjects, the Godot 4 reboot uses a flat, testable 3-layer design:

| Layer | Folder | Responsibility |
| :--- | :--- | :--- |
| **Data** | `godot/src/data/` | Godot `Resource` (`.tres`) definitions for `ItemData`, `RecipeData`, and `LevelData` (replacing Unity ScriptableObjects). |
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
  - Food & Menus: `FoodData/FoodItems`, `FoodData/CookItems`, `Menus/1Item`, `Menus/2Item`, `Menus/More 2Item`

## 3. Execution Roadmap

### Phase 1 — Core Kitchen Loop (Offline First)
- [ ] Copy/import needed PNG sprites and 7 MP3 audio files into `godot/assets/`.
- [ ] Implement pure core rules in `godot/src/core/kitchen_state.gd`:
  - Spawn ingredients, Drag & Drop onto `CutBoard` / `Pan` / `Plate` / `TrashBox`
  - Cooking timers & progress states (`raw` -> `cutting`/`frying` -> `cooked`)
  - Plate assembly & recipe matching against active customer orders
  - Score, timer countdown, and level win/loss conditions
- [ ] Build headless unit tests (`godot/tests/`) verifying all tool transitions, plate combinations, and order scoring.
- [ ] Build minimal playable 2D Kitchen scene (`godot/src/scenes/game/kitchen_scene.tscn`) wired to `KitchenState`.

### Phase 2 — Data-Driven Content (`Level1`–`Level7`)
- [ ] Convert `FoodData`, `ToolData`, `Menus`, and `Level1`–`Level7` into `.tres` resources (or a clean JSON table).
- [ ] Add Order Queue spawner, Quest/SpinWheel hooks (if retained), and Mode/Level select UI.

### Phase 3 — Pluggable Multiplayer Layer
- [ ] Drive all gameplay actions exclusively through `CommandProtocol` (`PICK_UP`, `DROP_ON`, `USE_TOOL`, `TRANSFER_ITEM`, `SERVE_ORDER`, `TRASH_ITEM`).
- [ ] Implement `ArrowTransport` (item transfer between players) as an atomic command with host/server validation to avoid item-duplication or disconnect bugs.
- [ ] Plug in target transport:
  - **Web (HTML5)**: Lightweight WebSocket Relay / Authoritative Server (Node.js / Go / Godot Headless).
  - **PC (Steam)**: `GodotSteam` P2P or `ENetMultiplayerPeer`.

### Phase 4 — Polish & CI Web Preview
- [ ] Add Tutorial scene, SFX/BGM manager, VFX (smoke/pop particles), and Disconnect/Reconnect overlay.
- [ ] Add GitHub Actions workflow to run headless tests and publish playable Web Preview builds to GitHub Pages.
