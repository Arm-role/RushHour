#!/usr/bin/env python3
"""Syncs Unity PNG sprites and MP3 audio from Assets/ into godot/assets/
with clean lowercase snake_case filenames for Linux/WebGL safety.
"""

from pathlib import Path
import shutil
import sys

REPO_ROOT = Path(__file__).resolve().parents[2]
GODOT_ASSETS = REPO_ROOT / "godot" / "assets"

SPRITE_MAP = {
    # Raw ingredients (7)
    "bread.png": "Assets/Art/Sprite/Item_Food/Bread.PNG",
    "egg.png": "Assets/Art/Sprite/Item_Food/Egg.PNG",
    "mushroom.png": "Assets/Art/Sprite/Item_Food/Mushroom.PNG",
    "rice.png": "Assets/Art/Sprite/Item_Food/Rice.PNG",
    "salmon.png": "Assets/Art/Sprite/Item_Food/Selmon.png",
    "shrimp.png": "Assets/Art/Sprite/Item_Food/Shrimp.png",
    "tomato.png": "Assets/Art/Sprite/Item_Food/Tomato.PNG",
    # Cut items (3)
    "mushroom_slide.png": "Assets/Art/Sprite/CookedFoods/Cut/MushroomSlice.PNG",
    "salmon_slide.png": "Assets/Art/Sprite/CookedFoods/Cut/SelmonSlide.png",
    "tomato_slide.png": "Assets/Art/Sprite/CookedFoods/Cut/TomatoCut.png",
    # Fried items (5)
    "bread_cook.png": "Assets/Art/Sprite/CookedFoods/Fried/FryBread.PNG",
    "egg_star.png": "Assets/Art/Sprite/CookedFoods/Fried/FriedEgg.PNG",
    "fried_rice.png": "Assets/Art/Sprite/CookedFoods/Fried/Fried rice.png",
    "fried_salmon.png": "Assets/Art/Sprite/CookedFoods/Cut/SelmonFried.png",
    "fried_shrimp.png": "Assets/Art/Sprite/CookedFoods/Fried/FryShrimp.PNG",
    # Tools & Ware (3)
    "cut_board.png": "Assets/Art/Sprite/Item_Tool/Cutboard.png",
    "pan.png": "Assets/Art/Sprite/Item_Tool/Pan.PNG",
    "plate.png": "Assets/Art/Sprite/Item_Ware/Plate.PNG",
}

AUDIO_MAP = {
    "cooked_finish.mp3": "Assets/Audio/cooked finish.mp3",
    "cutting.mp3": "Assets/Audio/cutting.mp3",
    "frying.mp3": "Assets/Audio/frying.mp3",
    "pop.mp3": "Assets/Audio/pop.mp3",
    "game_scene.mp3": "Assets/Audio/gameScene.mp3",
    "start_scene.mp3": "Assets/Audio/startScene.mp3",
    "end_game.mp3": "Assets/Audio/endGame.mp3",
}


def sync_group(mapping: dict[str, str], target_dir: Path) -> int:
    target_dir.mkdir(parents=True, exist_ok=True)
    missing = 0
    for dst_name, rel_src in mapping.items():
        src = REPO_ROOT / rel_src
        dst = target_dir / dst_name
        if not src.exists():
            print(f"MISSING: {rel_src}", file=sys.stderr)
            missing += 1
            continue
        shutil.copy2(src, dst)
    return missing


def main() -> int:
    missing = 0
    missing += sync_group(SPRITE_MAP, GODOT_ASSETS / "sprites")
    missing += sync_group(AUDIO_MAP, GODOT_ASSETS / "audio")
    total = len(SPRITE_MAP) + len(AUDIO_MAP)
    print(f"Synced {total - missing}/{total} assets into {GODOT_ASSETS}")
    return 1 if missing else 0


if __name__ == "__main__":
    raise SystemExit(main())
