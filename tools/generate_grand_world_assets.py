#!/usr/bin/env python3
"""Generate Milestone 3 Town NPCs (Blacksmith, Guild Receptionist, Villagers) and Forge/Board props."""

from __future__ import annotations

from pathlib import Path
from PIL import Image, ImageDraw
import sys

sys.path.insert(0, str(Path(__file__).resolve().parent))
from generate_chapter1_characters import build_1dir_strip, hex_rgba, add_outline

ROOT = Path(__file__).resolve().parent.parent
SPR_PROPS = ROOT / "assets" / "sprites" / "props"
SPR_PROPS.mkdir(parents=True, exist_ok=True)


def gen_town_npcs() -> None:
    # Blacksmith (burly warm apron, ember-orange scarf, dark hair)
    blacksmith = {
        "kind": "friend_a",
        "skin": (hex_rgba("#f0bea0"), hex_rgba("#d9a080"), hex_rgba("#ad785a")),
        "hair": (hex_rgba("#4a3a36"), hex_rgba("#2e2320"), hex_rgba("#1c1513")),
        "top": (hex_rgba("#6e4c3a"), hex_rgba("#4f3325"), hex_rgba("#362117")),
        "bottom": (hex_rgba("#403a38"), hex_rgba("#2c2726"), hex_rgba("#1c1818")),
        "boots": (hex_rgba("#543828"), hex_rgba("#332016")),
        "accent": (hex_rgba("#ff8c38"), hex_rgba("#b84b18")),
        "eye": hex_rgba("#ffba42"),
        "outline": hex_rgba("#1a1412"),
        "scarf": True,
    }
    build_1dir_strip("idle.png", 0, "S", "npc_blacksmith.png", blacksmith)

    # Guild Receptionist (navy-gold Delver Guild uniform)
    guild = {
        "kind": "apothecary",
        "skin": (hex_rgba("#ffe4cf"), hex_rgba("#f2c8ad"), hex_rgba("#cf9e80")),
        "hair": (hex_rgba("#e8b85a"), hex_rgba("#c28e34"), hex_rgba("#8a611e")),
        "top": (hex_rgba("#38588a"), hex_rgba("#243b61"), hex_rgba("#172640")),
        "bottom": (hex_rgba("#2e3852"), hex_rgba("#1f2638"), hex_rgba("#141926")),
        "boots": (hex_rgba("#6b442b"), hex_rgba("#422818")),
        "accent": (hex_rgba("#f0cc6e"), hex_rgba("#ad8a39")),
        "eye": hex_rgba("#52b8ff"),
        "outline": hex_rgba("#161a26"),
        "scarf": True,
    }
    build_1dir_strip("idle.png", 0, "S", "npc_guild.png", guild)

    # Villager A (teal tunic explorer)
    villager = {
        "kind": "friend_b",
        "skin": (hex_rgba("#ffe0c4"), hex_rgba("#edc09d"), hex_rgba("#c79775")),
        "hair": (hex_rgba("#7a5540"), hex_rgba("#573a2b"), hex_rgba("#3b261b")),
        "top": (hex_rgba("#5a8f7b"), hex_rgba("#3d6b5b"), hex_rgba("#27473c")),
        "bottom": (hex_rgba("#5c4c3d"), hex_rgba("#403429"), hex_rgba("#2b231c")),
        "boots": (hex_rgba("#6e482e"), hex_rgba("#452b1a")),
        "accent": (hex_rgba("#d9b462"), hex_rgba("#997834")),
        "eye": hex_rgba("#4fc4a5"),
        "outline": hex_rgba("#1c1917"),
    }
    build_1dir_strip("idle.png", 0, "S", "npc_villager.png", villager)


def gen_forge_and_board_props() -> None:
    # Blacksmith Forge & Anvil (64x64)
    forge = Image.new("RGBA", (64, 64), (0, 0, 0, 0))
    d = ImageDraw.Draw(forge)
    # Stone hearth base
    d.rectangle([12, 34, 52, 58], fill=hex_rgba("#3b414f"))
    d.rectangle([14, 36, 50, 56], fill=hex_rgba("#545d70"))
    # Glowing coal bed
    d.rectangle([18, 28, 46, 38], fill=hex_rgba("#c93818"))
    d.rectangle([21, 30, 43, 36], fill=hex_rgba("#ff8826"))
    d.rectangle([25, 31, 39, 34], fill=hex_rgba("#ffe066"))
    # Anvil in front
    d.rectangle([22, 46, 42, 51], fill=hex_rgba("#282d38"))
    d.rectangle([24, 47, 40, 49], fill=hex_rgba("#646f85"))
    d.rectangle([27, 51, 37, 57], fill=hex_rgba("#1f232c"))
    forge = add_outline(forge, hex_rgba("#14151c"))
    forge.save(SPR_PROPS / "forge_anvil.png")

    # Guild Bounty Notice Board (64x64)
    board = Image.new("RGBA", (64, 64), (0, 0, 0, 0))
    db = ImageDraw.Draw(board)
    db.rectangle([14, 24, 19, 58], fill=hex_rgba("#4a2d1b"))
    db.rectangle([45, 24, 50, 58], fill=hex_rgba("#4a2d1b"))
    db.rectangle([10, 14, 54, 42], fill=hex_rgba("#5c3822"))
    db.rectangle([12, 16, 52, 40], fill=hex_rgba("#825334"))
    db.rectangle([10, 12, 54, 16], fill=hex_rgba("#7a3e33"))
    # Pinned bounty parchments
    for px, py, pw, ph in [(15, 19, 10, 12), (28, 18, 11, 14), (41, 20, 9, 11), (20, 32, 12, 7)]:
        db.rectangle([px, py, px + pw, py + ph], fill=hex_rgba("#f2e3c2"))
        db.rectangle([px + 2, py + 2, px + pw - 2, py + 3], fill=hex_rgba("#c93828"))
        db.rectangle([px + 2, py + 5, px + pw - 2, py + 6], fill=hex_rgba("#5c4a38"))
    board = add_outline(board, hex_rgba("#1c1512"))
    board.save(SPR_PROPS / "bounty_board.png")


def main() -> None:
    gen_town_npcs()
    gen_forge_and_board_props()
    print("Generated Milestone 3 Town NPCs and Forge/Board props successfully.")


if __name__ == "__main__":
    main()
