# RushHour — Godot 4 Clean Reboot Plan (Plan A)

Branch: `godot-reboot` (branched from `FixCodeLayer` to retain reference access to `Assets/Art`, `Assets/Audio`, and `Assets/Data/Scriptable`).

## 1. Architecture Shift (Unity 8 Layers → Godot 3 Layers)

Instead of carrying over Unity's 8 `asmdef` layers, custom DI Installers, Addressables, and Object Pooling coupled to NetworkObjects, the Godot 4 reboot uses a flat, testable 3-layer design:

| Layer | Folder | Responsibility |
| :--- | :--- | :--- |
| **Data** | `godot/src/data/` | Central catalog & Godot `Resource` definitions for `ItemData`, `RecipeData`, and `LevelData` (replacing Unity ScriptableObjects). |
| **Core Simulation** | `godot/src/core/` | Pure GDScript state & command reducer (`kitchen_state.gd`, `command_protocol.gd`). Zero Node/UI/Network dependencies — runnable via `godot --headless` unit tests. |
| **Presentation & Transport** | `godot/src/scenes/`, `godot/src/audio/`, `godot/src/network/` | 2D Nodes/Sprites/Audio reacting to Core signals; pluggable Network Transport (Local Offline, WebSocket Relay for Web, or GodotSteam for PC). |

## 2. Asset Inventory to Port from `FixCodeLayer`

Synced automatically via `python3 godot/tools/sync_unity_assets.py` (18 PNGs + 7 MP3s normalized to lowercase `snake_case`):
- **Sprites (`godot/assets/sprites/`)**: 7 Raw Ingredients, 3 Cut items, 5 Fried items, 3 Tools/Ware (`cut_board`, `pan`, `plate`).
- **Audio (`godot/assets/audio/`)**: `cooked_finish.mp3`, `cutting.mp3`, `frying.mp3`, `pop.mp3`, `game_scene.mp3`, `start_scene.mp3`, `end_game.mp3`.

## 3. Execution Roadmap

### Phase 1 — Core Kitchen Loop (Offline First)
- [x] Port food, tool, recipe (16 menus), and level (`Level1`–`Level7`) data into `godot/src/data/game_catalog.gd`.
- [x] Implement pure core rules in `godot/src/core/kitchen_state.gd` (spawn, CutBoard/Pan timers, multi-tool Salmon branching, Plate stacking, Order serving + speed tip bonus, TrashBox, atomic Transfer).
- [x] Build headless unit test suite (`godot/tests/kitchen_state_test.gd` — 10 test cases).
- [x] Build playable Offline 2D Kitchen scene (`godot/src/scenes/game/kitchen_scene.tscn` + `.gd`).
- [x] Sync PNG sprites from `Assets/Art/Sprite/` & 7 MP3s from `Assets/Audio/` via `godot/tools/sync_unity_assets.py` + wire Sprite rendering & Drag-and-Drop (`drag_slot.gd`).

### Phase 2 — Data-Driven Content & Audio / UI Polish
- [x] Add `AudioManager` (`godot/src/audio/audio_manager.gd`) wired to BGM + cutting/frying/cooked_finish/pop/end_game SFX and HUD mute toggle.
- [x] Add Level Selector (`Level 1`–`Level 7`) directly in HUD.
- [ ] Add dedicated Title/Start screen (`start_scene.mp3`), animated kitchen counter background, and Quest/SpinWheel hooks if retained.

### Phase 3 — Pluggable Multiplayer Layer
- [ ] Drive all gameplay actions exclusively through `CommandProtocol` (`PICK_UP`, `DROP_ON`, `TRANSFER_ITEM`, `SERVE_ORDER`, `TRASH_ITEM`).
- [ ] Plug in target transport:
  - **Web (HTML5)**: Lightweight WebSocket Relay / Authoritative Server (Node.js / Go / Godot Headless).
  - **PC (Steam)**: `GodotSteam` P2P or `ENetMultiplayerPeer`.

### Phase 4 — Polish & CI Web Preview
- [x] Add Web export preset (`godot/export_presets.cfg`) and CI workflow template (`godot/tools/godot-reboot-ci.yml` -> copy to `.github/workflows/godot-reboot-ci.yml`).
- [ ] Add Tutorial scene, VFX (smoke/pop particles), and Disconnect/Reconnect overlay.
