"""Generate crisp pixel-art props & landmarks for rural, market, harbor, forest, and highland maps.

Outputs 1x pixel-art PNGs with binary alpha into assets/packs/world_regions_v1/props/.
Matches the warm earthy pixel palette (#514c40 outline, #806858 wood, #f0dfb5 cream).
"""
from __future__ import annotations

from pathlib import Path
from PIL import Image, ImageDraw

ROOT = Path(__file__).resolve().parents[2]
OUT = ROOT / "assets" / "packs" / "world_regions_v1" / "props"

OUTLINE = (81, 76, 64, 255)      # #514c40
WOOD_DARK = (104, 76, 56, 255)
WOOD_MID = (146, 110, 80, 255)
WOOD_LIGHT = (184, 146, 108, 255)
CREAM = (240, 223, 181, 255)     # #f0dfb5
CREAM_SHADE = (212, 192, 148, 255)
RED_AWN = (186, 74, 58, 255)
RED_SHADE = (146, 52, 42, 255)
BLUE_AWN = (64, 112, 168, 255)
BLUE_SHADE = (46, 84, 132, 255)
GREEN_AWN = (78, 136, 76, 255)
GREEN_SHADE = (56, 102, 56, 255)
HAY_LIGHT = (234, 198, 98, 255)
HAY_MID = (204, 162, 68, 255)
HAY_DARK = (164, 124, 46, 255)
STONE_LIGHT = (176, 170, 158, 255)
STONE_MID = (136, 130, 120, 255)
STONE_DARK = (98, 92, 84, 255)
WATER_LIGHT = (124, 188, 206, 255)
WATER_MID = (78, 142, 168, 255)
WATER_DARK = (52, 98, 124, 255)
MOSS_GREEN = (98, 138, 68, 255)
MOSS_DARK = (70, 102, 48, 255)
ROOF_BROWN = (132, 84, 62, 255)
ROOF_LIGHT = (162, 106, 78, 255)
ROPE = (198, 170, 118, 255)
IRON_DARK = (66, 70, 76, 255)
IRON_LIGHT = (118, 124, 134, 255)
FIRE_ORANGE = (234, 132, 44, 255)
FIRE_YELLOW = (250, 214, 92, 255)
PINK_FLOWER = (224, 116, 144, 255)
YELLOW_FLOWER = (242, 206, 78, 255)
COPPER = (196, 118, 68, 255)


def new_img(w: int, h: int) -> tuple[Image.Image, ImageDraw.ImageDraw]:
    img = Image.new("RGBA", (w, h), (0, 0, 0, 0))
    return img, ImageDraw.Draw(img)


def make_market_stall(awning_main: tuple[int, ...], awning_shade: tuple[int, ...], path: Path) -> None:
    img, d = new_img(48, 40)
    d.rectangle([4, 14, 7, 37], fill=WOOD_DARK, outline=OUTLINE)
    d.rectangle([40, 14, 43, 37], fill=WOOD_DARK, outline=OUTLINE)
    d.rectangle([3, 25, 44, 37], fill=WOOD_MID, outline=OUTLINE)
    d.rectangle([4, 25, 43, 27], fill=WOOD_LIGHT)
    for x in range(10, 42, 8):
        d.line([(x, 28), (x, 36)], fill=WOOD_DARK)
    d.rectangle([8, 20, 16, 25], fill=HAY_MID, outline=OUTLINE)
    d.rectangle([10, 21, 14, 23], fill=RED_AWN)
    d.rectangle([20, 21, 27, 25], fill=CREAM, outline=OUTLINE)
    d.rectangle([31, 20, 39, 25], fill=WOOD_LIGHT, outline=OUTLINE)
    d.rectangle([33, 21, 37, 23], fill=MOSS_GREEN)
    d.rectangle([2, 3, 45, 16], fill=CREAM, outline=OUTLINE)
    for sx in range(3, 45, 6):
        d.rectangle([sx, 4, min(sx + 2, 44), 15], fill=awning_main)
        d.rectangle([sx, 13, min(sx + 2, 44), 15], fill=awning_shade)
    d.line([(3, 14), (44, 14)], fill=OUTLINE)
    img.save(path)


def make_notice_board(path: Path) -> None:
    img, d = new_img(32, 32)
    d.rectangle([6, 20, 9, 30], fill=WOOD_DARK, outline=OUTLINE)
    d.rectangle([22, 20, 25, 30], fill=WOOD_DARK, outline=OUTLINE)
    d.rectangle([3, 5, 28, 22], fill=WOOD_MID, outline=OUTLINE)
    d.rectangle([5, 7, 26, 20], fill=WOOD_LIGHT, outline=WOOD_DARK)
    d.rectangle([7, 9, 13, 15], fill=CREAM, outline=OUTLINE)
    d.line([(8, 11), (12, 11)], fill=WOOD_DARK)
    d.line([(8, 13), (11, 13)], fill=WOOD_DARK)
    d.rectangle([16, 8, 23, 14], fill=CREAM_SHADE, outline=OUTLINE)
    d.line([(17, 10), (21, 10)], fill=RED_AWN)
    d.rectangle([13, 14, 19, 19], fill=CREAM, outline=OUTLINE)
    d.rectangle([2, 3, 29, 5], fill=ROOF_BROWN, outline=OUTLINE)
    img.save(path)


def make_well(path: Path) -> None:
    img, d = new_img(32, 36)
    d.rectangle([6, 12, 8, 25], fill=WOOD_DARK, outline=OUTLINE)
    d.rectangle([23, 12, 25, 25], fill=WOOD_DARK, outline=OUTLINE)
    d.rectangle([5, 22, 26, 34], fill=STONE_MID, outline=OUTLINE)
    d.rectangle([7, 24, 24, 28], fill=STONE_LIGHT)
    d.rectangle([8, 23, 23, 25], fill=WATER_DARK)
    for x in range(8, 25, 5):
        d.line([(x, 27), (x, 33)], fill=STONE_DARK)
    d.polygon([(3, 13), (15, 3), (28, 13)], fill=ROOF_BROWN, outline=OUTLINE)
    d.line([(5, 12), (26, 12)], fill=WOOD_DARK)
    d.line([(16, 13), (16, 21)], fill=ROPE)
    d.rectangle([14, 19, 18, 22], fill=WOOD_LIGHT, outline=OUTLINE)
    img.save(path)


def make_fountain(path: Path) -> None:
    img, d = new_img(48, 48)
    # Outer stone basin
    d.ellipse([3, 18, 44, 44], fill=STONE_MID, outline=OUTLINE)
    d.ellipse([6, 21, 41, 40], fill=STONE_LIGHT, outline=STONE_DARK)
    d.ellipse([8, 23, 39, 38], fill=WATER_MID, outline=WATER_DARK)
    d.ellipse([11, 25, 36, 35], fill=WATER_LIGHT)
    # Center pillar & bowl
    d.rectangle([20, 14, 27, 32], fill=STONE_MID, outline=OUTLINE)
    d.ellipse([14, 10, 33, 18], fill=STONE_LIGHT, outline=OUTLINE)
    d.ellipse([16, 12, 31, 16], fill=WATER_LIGHT)
    # Water jet & droplets
    d.rectangle([22, 4, 25, 13], fill=WATER_LIGHT)
    d.point([(19, 7), (28, 7), (15, 19), (32, 19), (20, 29), (29, 30)], fill=CREAM)
    img.save(path)


def make_lamp_post(path: Path) -> None:
    img, d = new_img(16, 36)
    d.rectangle([5, 31, 10, 34], fill=STONE_MID, outline=OUTLINE)
    d.rectangle([7, 11, 8, 31], fill=IRON_DARK, outline=OUTLINE)
    d.rectangle([4, 4, 11, 12], fill=IRON_DARK, outline=OUTLINE)
    d.rectangle([5, 5, 10, 11], fill=FIRE_YELLOW)
    d.rectangle([6, 6, 9, 9], fill=CREAM)
    d.rectangle([3, 2, 12, 4], fill=IRON_LIGHT, outline=OUTLINE)
    img.save(path)


def make_bench(path: Path) -> None:
    img, d = new_img(32, 20)
    d.rectangle([4, 12, 6, 18], fill=IRON_DARK, outline=OUTLINE)
    d.rectangle([25, 12, 27, 18], fill=IRON_DARK, outline=OUTLINE)
    d.rectangle([2, 9, 29, 13], fill=WOOD_LIGHT, outline=OUTLINE)
    d.rectangle([3, 4, 28, 8], fill=WOOD_MID, outline=OUTLINE)
    d.line([(4, 6), (27, 6)], fill=WOOD_DARK)
    img.save(path)


def make_flower_box(path: Path) -> None:
    img, d = new_img(32, 20)
    d.rectangle([2, 10, 29, 18], fill=WOOD_MID, outline=OUTLINE)
    d.rectangle([3, 11, 28, 13], fill=WOOD_LIGHT)
    d.rectangle([4, 7, 27, 11], fill=MOSS_GREEN, outline=OUTLINE)
    for fx, col in [(7, PINK_FLOWER), (13, YELLOW_FLOWER), (19, PINK_FLOWER), (24, YELLOW_FLOWER)]:
        d.rectangle([fx, 5, fx + 2, 8], fill=col, outline=OUTLINE)
    img.save(path)


def make_barrel_cluster(path: Path) -> None:
    img, d = new_img(28, 24)
    # Left barrel
    d.rectangle([2, 8, 13, 22], fill=WOOD_MID, outline=OUTLINE)
    d.line([(3, 12), (12, 12)], fill=IRON_DARK)
    d.line([(3, 18), (12, 18)], fill=IRON_DARK)
    d.rectangle([3, 9, 12, 10], fill=WOOD_LIGHT)
    # Right sack & crate
    d.rectangle([14, 11, 25, 22], fill=CREAM_SHADE, outline=OUTLINE)
    d.rectangle([16, 8, 23, 12], fill=CREAM, outline=OUTLINE)
    d.line([(16, 11), (23, 11)], fill=ROPE)
    img.save(path)


def make_banner_post(path: Path) -> None:
    img, d = new_img(20, 40)
    d.rectangle([8, 4, 11, 38], fill=WOOD_DARK, outline=OUTLINE)
    d.rectangle([7, 35, 12, 38], fill=STONE_MID, outline=OUTLINE)
    d.polygon([(11, 6), (18, 10), (11, 15)], fill=RED_AWN, outline=OUTLINE)
    d.polygon([(11, 15), (17, 19), (11, 23)], fill=BLUE_AWN, outline=OUTLINE)
    img.save(path)


def make_shipping_bin(path: Path) -> None:
    img, d = new_img(32, 28)
    d.rectangle([3, 9, 28, 26], fill=WOOD_MID, outline=OUTLINE)
    d.rectangle([2, 5, 29, 10], fill=WOOD_LIGHT, outline=OUTLINE)
    for x in range(8, 26, 6):
        d.line([(x, 11), (x, 25)], fill=WOOD_DARK)
    d.rectangle([13, 10, 18, 14], fill=HAY_LIGHT, outline=OUTLINE)
    d.rectangle([4, 22, 27, 25], fill=IRON_DARK)
    img.save(path)


def make_windmill(path: Path) -> None:
    img, d = new_img(64, 80)
    # Stone base & tower
    d.polygon([(18, 76), (23, 28), (40, 28), (45, 76)], fill=CREAM, outline=OUTLINE)
    d.polygon([(19, 75), (21, 56), (42, 56), (44, 75)], fill=STONE_LIGHT, outline=OUTLINE)
    d.rectangle([28, 62, 35, 75], fill=WOOD_DARK, outline=OUTLINE)
    d.rectangle([29, 40, 34, 46], fill=WATER_DARK, outline=OUTLINE)
    # Roof dome
    d.polygon([(20, 30), (31, 16), (43, 30)], fill=ROOF_BROWN, outline=OUTLINE)
    # Blades (X cross)
    cx, cy = 31, 28
    for dx, dy in [(-24, -20), (24, 20), (-20, 24), (20, -24)]:
        d.line([(cx, cy), (cx + dx, cy + dy)], fill=WOOD_DARK, width=3)
        d.line([(cx, cy), (cx + dx, cy + dy)], fill=WOOD_LIGHT, width=1)
    # Sail cloth rectangles
    d.polygon([(cx - 6, cy - 5), (cx - 22, cy - 18), (cx - 17, cy - 23), (cx - 4, cy - 10)], fill=CREAM_SHADE, outline=OUTLINE)
    d.polygon([(cx + 6, cy + 5), (cx + 22, cy + 18), (cx + 17, cy + 23), (cx + 4, cy + 10)], fill=CREAM_SHADE, outline=OUTLINE)
    d.polygon([(cx + 5, cy - 6), (cx + 18, cy - 22), (cx + 23, cy - 17), (cx + 10, cy - 4)], fill=CREAM, outline=OUTLINE)
    d.polygon([(cx - 5, cy + 6), (cx - 18, cy + 22), (cx - 23, cy + 17), (cx - 10, cy + 4)], fill=CREAM, outline=OUTLINE)
    d.ellipse([cx - 3, cy - 3, cx + 3, cy + 3], fill=WOOD_DARK, outline=OUTLINE)
    img.save(path)


def make_scarecrow(path: Path) -> None:
    img, d = new_img(24, 36)
    d.rectangle([11, 12, 12, 34], fill=WOOD_DARK, outline=OUTLINE)
    d.rectangle([3, 16, 20, 18], fill=WOOD_MID, outline=OUTLINE)
    # Shirt
    d.rectangle([7, 15, 16, 25], fill=BLUE_AWN, outline=OUTLINE)
    d.rectangle([8, 25, 15, 27], fill=HAY_LIGHT)
    # Head & straw hat
    d.ellipse([8, 7, 15, 14], fill=CREAM, outline=OUTLINE)
    d.point([(10, 10), (13, 10)], fill=OUTLINE)
    d.rectangle([5, 6, 18, 8], fill=HAY_MID, outline=OUTLINE)
    d.polygon([(7, 6), (11, 1), (16, 6)], fill=HAY_LIGHT, outline=OUTLINE)
    img.save(path)


def make_water_trough(path: Path) -> None:
    img, d = new_img(32, 20)
    d.rectangle([2, 6, 29, 17], fill=WOOD_MID, outline=OUTLINE)
    d.rectangle([4, 8, 27, 13], fill=WATER_MID, outline=WOOD_DARK)
    d.line([(6, 10), (24, 10)], fill=WATER_LIGHT)
    d.rectangle([4, 16, 7, 19], fill=WOOD_DARK, outline=OUTLINE)
    d.rectangle([24, 16, 27, 19], fill=WOOD_DARK, outline=OUTLINE)
    img.save(path)


def make_wood_pile(path: Path) -> None:
    img, d = new_img(32, 24)
    d.rectangle([3, 6, 28, 22], fill=WOOD_DARK, outline=OUTLINE)
    for y in [18, 14, 10]:
        for x in range(5, 26, 4):
            d.ellipse([x, y, x + 3, y + 3], fill=WOOD_LIGHT, outline=OUTLINE)
    d.rectangle([1, 4, 30, 8], fill=ROOF_BROWN, outline=OUTLINE)
    img.save(path)


def make_wagon(path: Path) -> None:
    img, d = new_img(48, 32)
    # Cart bed
    d.rectangle([8, 10, 42, 23], fill=WOOD_MID, outline=OUTLINE)
    d.rectangle([10, 6, 40, 12], fill=HAY_LIGHT, outline=OUTLINE)
    d.rectangle([12, 8, 38, 11], fill=HAY_MID)
    # Handles
    d.rectangle([1, 15, 8, 17], fill=WOOD_DARK, outline=OUTLINE)
    # Wheels
    for wx in [14, 34]:
        d.ellipse([wx - 5, 19, wx + 5, 29], fill=WOOD_DARK, outline=OUTLINE)
        d.ellipse([wx - 2, 22, wx + 2, 26], fill=WOOD_LIGHT)
    img.save(path)


def make_beehive(path: Path) -> None:
    img, d = new_img(24, 28)
    d.rectangle([5, 22, 7, 26], fill=WOOD_DARK, outline=OUTLINE)
    d.rectangle([16, 22, 18, 26], fill=WOOD_DARK, outline=OUTLINE)
    d.rectangle([4, 9, 19, 22], fill=HAY_MID, outline=OUTLINE)
    d.rectangle([5, 12, 18, 14], fill=HAY_LIGHT)
    d.rectangle([5, 17, 18, 19], fill=HAY_LIGHT)
    d.rectangle([10, 18, 13, 21], fill=OUTLINE)
    d.polygon([(2, 10), (11, 3), (21, 10)], fill=ROOF_LIGHT, outline=OUTLINE)
    img.save(path)


def make_picnic_blanket(path: Path) -> None:
    img, d = new_img(48, 32)
    d.rectangle([2, 4, 45, 29], fill=CREAM, outline=OUTLINE)
    for y in range(6, 28, 6):
        for x in range(4, 44, 8):
            if ((x // 8) + (y // 6)) % 2 == 0:
                d.rectangle([x, y, min(x + 5, 43), min(y + 4, 27)], fill=RED_AWN)
    # Basket on blanket
    d.rectangle([28, 8, 38, 17], fill=WOOD_LIGHT, outline=OUTLINE)
    d.line([(29, 11), (37, 11)], fill=WOOD_DARK)
    d.arc([30, 4, 36, 10], 180, 0, fill=OUTLINE)
    img.save(path)


def make_lighthouse(path: Path) -> None:
    img, d = new_img(48, 84)
    # Base & striped tower
    d.polygon([(12, 80), (16, 24), (31, 24), (35, 80)], fill=CREAM, outline=OUTLINE)
    for y in [34, 52, 68]:
        d.rectangle([15, y, 32, y + 8], fill=RED_AWN)
    d.polygon([(12, 80), (16, 24), (31, 24), (35, 80)], outline=OUTLINE)
    d.rectangle([21, 68, 26, 79], fill=WOOD_DARK, outline=OUTLINE)
    # Gallery & lantern room
    d.rectangle([13, 22, 34, 25], fill=IRON_DARK, outline=OUTLINE)
    d.rectangle([17, 11, 30, 22], fill=FIRE_YELLOW, outline=OUTLINE)
    d.rectangle([19, 13, 28, 20], fill=CREAM)
    # Dome
    d.polygon([(15, 11), (23, 3), (32, 11)], fill=RED_SHADE, outline=OUTLINE)
    img.save(path)


def make_fishing_boat(path: Path) -> None:
    img, d = new_img(48, 32)
    d.polygon([(4, 18), (12, 27), (36, 27), (44, 18), (38, 12), (10, 12)], fill=WOOD_MID, outline=OUTLINE)
    d.polygon([(10, 15), (38, 15), (34, 22), (14, 22)], fill=WOOD_DARK, outline=OUTLINE)
    d.rectangle([18, 14, 22, 23], fill=WOOD_LIGHT, outline=OUTLINE)
    d.rectangle([28, 14, 32, 23], fill=WOOD_LIGHT, outline=OUTLINE)
    # Oar & ripple
    d.line([(16, 12), (34, 8)], fill=CREAM_SHADE, width=2)
    d.line([(8, 29), (40, 29)], fill=WATER_LIGHT)
    img.save(path)


def make_net_rack(path: Path) -> None:
    img, d = new_img(36, 32)
    d.rectangle([4, 6, 7, 30], fill=WOOD_DARK, outline=OUTLINE)
    d.rectangle([28, 6, 31, 30], fill=WOOD_DARK, outline=OUTLINE)
    d.rectangle([3, 5, 32, 8], fill=WOOD_LIGHT, outline=OUTLINE)
    for x in range(8, 28, 4):
        d.line([(x, 8), (x, 25)], fill=CREAM_SHADE)
    for y in range(10, 25, 4):
        d.line([(8, y), (27, y)], fill=ROPE)
    img.save(path)


def make_campfire(path: Path) -> None:
    img, d = new_img(28, 28)
    for sx, sy in [(5, 18), (10, 21), (16, 21), (21, 18), (19, 13), (7, 13)]:
        d.ellipse([sx - 3, sy - 2, sx + 3, sy + 2], fill=STONE_MID, outline=OUTLINE)
    d.line([(8, 19), (20, 15)], fill=WOOD_DARK, width=3)
    d.line([(8, 15), (20, 19)], fill=WOOD_MID, width=3)
    d.polygon([(10, 17), (14, 5), (19, 17)], fill=FIRE_ORANGE, outline=OUTLINE)
    d.polygon([(12, 16), (14, 9), (16, 16)], fill=FIRE_YELLOW)
    img.save(path)


def make_forest_shrine(path: Path) -> None:
    img, d = new_img(40, 48)
    # Stone pedestal
    d.rectangle([6, 34, 33, 44], fill=STONE_MID, outline=OUTLINE)
    d.rectangle([10, 18, 29, 35], fill=STONE_LIGHT, outline=OUTLINE)
    # Glowing carved alcove
    d.rectangle([15, 22, 24, 32], fill=WATER_DARK, outline=OUTLINE)
    d.ellipse([17, 24, 22, 29], fill=WATER_LIGHT)
    # Mossy stone roof
    d.polygon([(3, 20), (19, 6), (36, 20)], fill=STONE_MID, outline=OUTLINE)
    d.rectangle([8, 14, 16, 18], fill=MOSS_GREEN)
    d.rectangle([23, 15, 31, 19], fill=MOSS_DARK)
    d.rectangle([10, 35, 16, 38], fill=MOSS_GREEN)
    img.save(path)


def make_mine_cart(path: Path) -> None:
    img, d = new_img(36, 28)
    d.line([(2, 25), (34, 25)], fill=IRON_DARK, width=2)
    d.polygon([(5, 10), (30, 10), (27, 21), (8, 21)], fill=IRON_DARK, outline=OUTLINE)
    d.rectangle([8, 12, 27, 15], fill=IRON_LIGHT)
    # Ore heap inside
    for ox, oy, col in [(11, 8, COPPER), (16, 7, IRON_LIGHT), (21, 8, COPPER), (14, 9, STONE_LIGHT)]:
        d.ellipse([ox, oy, ox + 4, oy + 4], fill=col, outline=OUTLINE)
    for wx in [11, 24]:
        d.ellipse([wx - 3, 20, wx + 3, 26], fill=STONE_DARK, outline=OUTLINE)
    img.save(path)


def make_ore_furnace(path: Path) -> None:
    img, d = new_img(32, 40)
    # Chimney
    d.rectangle([11, 4, 20, 16], fill=STONE_MID, outline=OUTLINE)
    d.rectangle([12, 5, 19, 7], fill=STONE_DARK)
    # Furnace body
    d.polygon([(5, 37), (8, 15), (23, 15), (26, 37)], fill=STONE_MID, outline=OUTLINE)
    d.rectangle([9, 17, 22, 23], fill=STONE_LIGHT)
    # Glowing fire mouth
    d.rectangle([11, 26, 20, 36], fill=FIRE_ORANGE, outline=OUTLINE)
    d.rectangle([13, 29, 18, 35], fill=FIRE_YELLOW)
    img.save(path)


def make_fishing_sign(path: Path) -> None:
    img, d = new_img(24, 28)
    d.rectangle([10, 14, 13, 26], fill=WOOD_DARK, outline=OUTLINE)
    d.rectangle([3, 4, 20, 16], fill=WOOD_LIGHT, outline=OUTLINE)
    # Little blue fish icon
    d.ellipse([6, 7, 15, 13], fill=WATER_MID, outline=OUTLINE)
    d.polygon([(14, 10), (18, 7), (18, 13)], fill=WATER_MID, outline=OUTLINE)
    d.point([(9, 9)], fill=CREAM)
    img.save(path)


def make_hay_bale(path: Path) -> None:
    img, d = new_img(24, 24)
    d.rectangle([2, 7, 21, 21], fill=HAY_MID, outline=OUTLINE)
    d.rectangle([3, 8, 20, 12], fill=HAY_LIGHT)
    d.rectangle([3, 17, 20, 20], fill=HAY_DARK)
    d.line([(7, 8), (7, 20)], fill=WOOD_DARK)
    d.line([(16, 8), (16, 20)], fill=WOOD_DARK)
    img.save(path)


def make_fence_h(path: Path) -> None:
    img, d = new_img(16, 16)
    d.rectangle([0, 6, 15, 8], fill=WOOD_LIGHT, outline=OUTLINE)
    d.rectangle([0, 11, 15, 13], fill=WOOD_MID, outline=OUTLINE)
    d.rectangle([2, 2, 5, 15], fill=WOOD_MID, outline=OUTLINE)
    d.rectangle([10, 2, 13, 15], fill=WOOD_MID, outline=OUTLINE)
    img.save(path)


def make_fence_v(path: Path) -> None:
    img, d = new_img(16, 16)
    d.rectangle([6, 0, 9, 15], fill=WOOD_MID, outline=OUTLINE)
    d.rectangle([5, 2, 10, 5], fill=WOOD_LIGHT, outline=OUTLINE)
    d.rectangle([5, 10, 10, 13], fill=WOOD_LIGHT, outline=OUTLINE)
    img.save(path)


def make_wooden_dock(path: Path) -> None:
    img, d = new_img(16, 16)
    d.rectangle([0, 0, 15, 15], fill=WOOD_MID)
    for y in range(0, 16, 4):
        d.line([(0, y), (15, y)], fill=OUTLINE)
        d.line([(0, y + 1), (15, y + 1)], fill=WOOD_LIGHT)
    d.line([(2, 0), (2, 15)], fill=WOOD_DARK)
    d.line([(13, 0), (13, 15)], fill=WOOD_DARK)
    img.save(path)


def make_dock_post(path: Path) -> None:
    img, d = new_img(16, 24)
    d.rectangle([5, 6, 10, 22], fill=WOOD_MID, outline=OUTLINE)
    d.rectangle([4, 4, 11, 7], fill=WOOD_LIGHT, outline=OUTLINE)
    d.rectangle([4, 12, 11, 15], fill=ROPE, outline=OUTLINE)
    img.save(path)


def make_tide_rock(path: Path) -> None:
    img, d = new_img(32, 32)
    d.polygon([(5, 26), (7, 15), (14, 10), (23, 12), (27, 22), (24, 28), (8, 28)], fill=STONE_MID, outline=OUTLINE)
    d.polygon([(9, 16), (14, 12), (21, 14), (20, 19), (11, 19)], fill=STONE_LIGHT)
    d.rectangle([8, 22, 23, 27], fill=STONE_DARK)
    d.rectangle([10, 13, 14, 16], fill=MOSS_GREEN)
    d.rectangle([18, 20, 22, 23], fill=MOSS_DARK)
    img.save(path)


def main() -> None:
    OUT.mkdir(parents=True, exist_ok=True)
    make_market_stall(RED_AWN, RED_SHADE, OUT / "market_stall_red.png")
    make_market_stall(BLUE_AWN, BLUE_SHADE, OUT / "market_stall_blue.png")
    make_market_stall(GREEN_AWN, GREEN_SHADE, OUT / "market_stall_green.png")
    make_notice_board(OUT / "notice_board.png")
    make_well(OUT / "well.png")
    make_fountain(OUT / "fountain.png")
    make_lamp_post(OUT / "lamp_post.png")
    make_bench(OUT / "bench.png")
    make_flower_box(OUT / "flower_box.png")
    make_barrel_cluster(OUT / "barrel_cluster.png")
    make_banner_post(OUT / "banner_post.png")
    make_shipping_bin(OUT / "shipping_bin.png")
    make_windmill(OUT / "windmill.png")
    make_scarecrow(OUT / "scarecrow.png")
    make_water_trough(OUT / "water_trough.png")
    make_wood_pile(OUT / "wood_pile.png")
    make_wagon(OUT / "wagon.png")
    make_beehive(OUT / "beehive.png")
    make_picnic_blanket(OUT / "picnic_blanket.png")
    make_lighthouse(OUT / "lighthouse.png")
    make_fishing_boat(OUT / "fishing_boat.png")
    make_net_rack(OUT / "net_rack.png")
    make_campfire(OUT / "campfire.png")
    make_forest_shrine(OUT / "forest_shrine.png")
    make_mine_cart(OUT / "mine_cart.png")
    make_ore_furnace(OUT / "ore_furnace.png")
    make_fishing_sign(OUT / "fishing_sign.png")
    make_hay_bale(OUT / "hay_bale.png")
    make_fence_h(OUT / "wood_fence_h.png")
    make_fence_v(OUT / "wood_fence_v.png")
    make_wooden_dock(OUT / "wooden_dock.png")
    make_dock_post(OUT / "dock_post.png")
    make_tide_rock(OUT / "tide_rock.png")
    print(f"[props] generated 33 pixel-art props in {OUT}")


if __name__ == "__main__":
    main()
