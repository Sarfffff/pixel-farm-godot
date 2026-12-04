"""Generate compact artist-matched handheld tool & seed pouch sprite sheet.

Outputs:
  assets/textures/characters/held_tools_v1.png (144x16, 9 frames of 16x16)
Frame indices:
  0: hoe
  1: axe
  2: stone_pickaxe
  3: watering_can
  4: copper_watering_can
  5: carrot_seeds
  6: turnip_seeds
  7: wheat_seeds
  8: tomato_seeds
"""
from pathlib import Path
from PIL import Image

ROOT = Path(__file__).resolve().parents[2]
OUT_PATH = ROOT / "assets" / "textures" / "characters" / "held_tools_v1.png"

# Exact warm palette sampled from content_v1 farmer_female action frames
PAL = {
    ".": (0, 0, 0, 0),
    "O": (0x51, 0x4C, 0x40, 255),  # warm dark brown outline
    "W": (0xC1, 0x8C, 0x65, 255),  # wooden handle light
    "w": (0x9B, 0x6E, 0x52, 255),  # wooden handle shadow
    "1": (0xD8, 0xC8, 0xD0, 255),  # steel highlight
    "2": (0xB5, 0xA2, 0xB1, 255),  # steel mid
    "3": (0x8C, 0x7A, 0x8F, 255),  # steel shadow
    "t": (0x8C, 0xC0, 0xB8, 255),  # watering can teal highlight
    "T": (0x6E, 0x9B, 0x94, 255),  # watering can teal mid
    "d": (0x52, 0x77, 0x74, 255),  # watering can teal shadow
    "c": (0xF0, 0xB4, 0x70, 255),  # copper can highlight
    "C": (0xD1, 0x84, 0x46, 255),  # copper can mid
    "k": (0x9B, 0x5A, 0x2C, 255),  # copper can shadow
    "b": (0xF2, 0xE2, 0xC0, 255),  # seed pouch light
    "B": (0xD6, 0xBC, 0x92, 255),  # seed pouch shadow
    "r": (0xD9, 0x6F, 0x32, 255),  # carrot orange
    "p": (0xA8, 0x67, 0x9C, 255),  # turnip purple
    "y": (0xE6, 0xB9, 0x4C, 255),  # wheat gold
    "m": (0xD6, 0x4B, 0x42, 255),  # tomato red
    "g": (0x63, 0x99, 0x4A, 255),  # leaf green
    "H": (0xEE, 0xDB, 0xA5, 255),  # farmer hand highlight
    "h": (0xD8, 0xA6, 0x7A, 255),  # farmer hand shadow
}


def draw_frame(rows: list[str]) -> Image.Image:
    im = Image.new("RGBA", (16, 16), (0, 0, 0, 0))
    for y, row in enumerate(rows):
        for x, ch in enumerate(row):
            if ch != ".":
                im.putpixel((x, y), PAL[ch])
    return im


def seed_rows(emblem: str) -> list[str]:
    return [
        "................",
        "................",
        "................",
        "................",
        ".....OO.........",
        "....OHhO........",
        "...ObbbbO.......",
        "...ObgbBO.......",
        f"...Ob{emblem}bBO.......",
        "...ObBBBO.......",
        "....OOOO........",
        "................",
        "................",
        "................",
        "................",
        "................",
    ]


FRAMES = [
    # 0: hoe (natural low forward-down carry, 90-deg L-shaped blade)
    [
        "................",
        "................",
        "................",
        "..OO............",
        ".OHhO...........",
        "..OWWO..........",
        "...OwwO.........",
        "....OwwOO.......",
        ".....Ow12O......",
        ".....O123O......",
        "....O23OO.......",
        "....OOO.........",
        "................",
        "................",
        "................",
        "................",
    ],
    # 1: axe (natural low forward-down carry, curved steel chopping head)
    [
        "................",
        "................",
        "................",
        "..OO............",
        ".OHhO...........",
        "..OWWO..........",
        "...OwwO.OO......",
        "....OwwO12O.....",
        ".....Ow122O.....",
        "......O123O.....",
        ".....OO23O......",
        ".....OOOO.......",
        "................",
        "................",
        "................",
        "................",
    ],
    # 2: stone_pickaxe (natural low forward-down carry, curved double-prong head)
    [
        "................",
        "................",
        "................",
        "..OO............",
        ".OHhO...........",
        "..OWWO..........",
        "...OwwO.OO......",
        "....OwOO1O......",
        "....O122O.......",
        "...O23OO........",
        "...OO...........",
        "................",
        "................",
        "................",
        "................",
        "................",
    ],
    # 3: watering_can (compact artist-matched teal can held by top loop)
    [
        "................",
        "................",
        "................",
        "....OOO.........",
        "...OHhOO........",
        "...O..tOO..OO...",
        "..OOtTTdO.OtO...",
        "..OtTTddOOtO....",
        "..OTTTddTdO.....",
        "..OddddddO......",
        "...OOOOOO.......",
        "................",
        "................",
        "................",
        "................",
        "................",
    ],
    # 4: copper_watering_can (upgraded copper finish)
    [
        "................",
        "................",
        "................",
        "....OOO.........",
        "...OHhOO........",
        "...O..cOO..OO...",
        "..OOcCCkO.OcO...",
        "..OcCCkkOOcO....",
        "..OCCCkkCkO.....",
        "..OkkkkkkO......",
        "...OOOOOO.......",
        "................",
        "................",
        "................",
        "................",
        "................",
    ],
    # 5..8: compact seed pouches (carrot, turnip, wheat, tomato)
    seed_rows("r"),
    seed_rows("p"),
    seed_rows("y"),
    seed_rows("m"),
]


def main() -> None:
    sheet = Image.new("RGBA", (16 * len(FRAMES), 16), (0, 0, 0, 0))
    for i, rows in enumerate(FRAMES):
        sheet.paste(draw_frame(rows), (i * 16, 0))
    OUT_PATH.parent.mkdir(parents=True, exist_ok=True)
    sheet.save(OUT_PATH)
    print(f"Wrote {OUT_PATH} ({sheet.size[0]}x{sheet.size[1]}, {len(FRAMES)} frames)")


if __name__ == "__main__":
    main()
