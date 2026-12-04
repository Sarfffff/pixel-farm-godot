"""Hand-authored crisp 1:1 pixel-art character, tool-action, and animal sprites.

All 5 human characters share an identical 23px-tall cozy countryside proportion
rig anchored at y=29 (bounds.end.y == 30) in 32x32 cells, using the project's
exact warm umber (#514C40) outline and content_v1 palette so every character
matches their 64x64 portrait and farmer tool-action animations seamlessly.

Tool action animations (hoe, axe, watering_can, stone_pickaxe) are authored on
the EXACT same farmer rig so there is zero shapeshifting, zero ground-sinking,
and clear anticipation -> strike -> follow-through arcs in all 4 directions.
"""
from __future__ import annotations

from dataclasses import dataclass
from PIL import Image, ImageOps

RGBA = tuple[int, int, int, int]


def hex_rgba(code: str) -> RGBA:
    c = code.lstrip("#")
    return (int(c[0:2], 16), int(c[2:4], 16), int(c[4:6], 16), 255)


# Exact shared content_v1 countryside palette
OUTLINE = hex_rgba("#514C40")
EYE = hex_rgba("#26333D")
SKIN_HI = hex_rgba("#F2E0B6")
SKIN = hex_rgba("#E7C494")
SKIN_SH = hex_rgba("#D8A67A")
BLUSH = hex_rgba("#DE9E88")
BOOT_DK = hex_rgba("#5A4A3D")
BOOT_LT = hex_rgba("#7A6552")
GOLD = hex_rgba("#E5CB84")
GOLD_SH = hex_rgba("#C6A765")
HAT_BAND = hex_rgba("#AC7856")
LEAF_HI = hex_rgba("#A2B87A")
LEAF_DK = hex_rgba("#6E8855")
WOOD_LT = hex_rgba("#C18C65")
WOOD_DK = hex_rgba("#8B5F43")
BOBBER = hex_rgba("#D66853")

# Tool & VFX colors (warm countryside palette)
METAL_HI = hex_rgba("#DCE3E8")
METAL = hex_rgba("#A8B4BC")
METAL_SH = hex_rgba("#7A868E")
CAN_HI = hex_rgba("#92C4B8")
CAN = hex_rgba("#6A9D92")
CAN_SH = hex_rgba("#4E7870")
WATER_HI = hex_rgba("#E2F8FF")
WATER = hex_rgba("#80CBE6")
SPARK_HI = hex_rgba("#FFF5D4")
SPARK = hex_rgba("#E8C468")
DIRT_PUFF = hex_rgba("#A87954")


@dataclass(frozen=True)
class CharacterStyle:
    hair_hi: RGBA
    hair: RGBA
    hair_sh: RGBA
    shirt_hi: RGBA
    shirt: RGBA
    shirt_sh: RGBA
    outfit_hi: RGBA
    outfit: RGBA
    outfit_sh: RGBA
    accent: RGBA
    pants: RGBA
    pants_sh: RGBA
    headgear: str = "tousled"  # "tousled", "straw", "bun", "wavy_leaf", "fisher_hat"
    scarf: bool = False
    apron: bool = False
    skirt: bool = False
    rod: bool = False


STYLES: dict[str, CharacterStyle] = {
    "farmer": CharacterStyle(
        hair_hi=hex_rgba("#B3816E"),
        hair=hex_rgba("#9B6E61"),
        hair_sh=hex_rgba("#70554B"),
        shirt_hi=hex_rgba("#EEE3C2"),
        shirt=hex_rgba("#EEDBA5"),
        shirt_sh=hex_rgba("#D0AD7E"),
        outfit_hi=hex_rgba("#9E886D"),
        outfit=hex_rgba("#8B775E"),
        outfit_sh=hex_rgba("#70634F"),
        accent=hex_rgba("#DFC37E"),
        pants=hex_rgba("#70634F"),
        pants_sh=hex_rgba("#5B5040"),
        headgear="tousled",
    ),
    "shopkeeper": CharacterStyle(
        hair_hi=hex_rgba("#B6A4B8"),
        hair=hex_rgba("#99869B"),
        hair_sh=hex_rgba("#796779"),
        shirt_hi=hex_rgba("#C4A582"),
        shirt=hex_rgba("#A98B68"),
        shirt_sh=hex_rgba("#8B775E"),
        outfit_hi=hex_rgba("#B89874"),
        outfit=hex_rgba("#A98B68"),
        outfit_sh=hex_rgba("#8B775E"),
        accent=hex_rgba("#EEE3C2"),
        pants=hex_rgba("#796779"),
        pants_sh=hex_rgba("#5E5060"),
        headgear="bun",
        apron=True,
        skirt=True,
    ),
    "carpenter": CharacterStyle(
        hair_hi=hex_rgba("#8B775E"),
        hair=hex_rgba("#70634F"),
        hair_sh=hex_rgba("#594E3E"),
        shirt_hi=hex_rgba("#EEE3C2"),
        shirt=hex_rgba("#EEDBA5"),
        shirt_sh=hex_rgba("#D0AD7E"),
        outfit_hi=hex_rgba("#8B775E"),
        outfit=hex_rgba("#70634F"),
        outfit_sh=hex_rgba("#5A4E40"),
        accent=hex_rgba("#AC7856"),
        pants=hex_rgba("#5E5245"),
        pants_sh=hex_rgba("#4E443A"),
        headgear="straw",
    ),
    "gardener": CharacterStyle(
        hair_hi=hex_rgba("#8C725A"),
        hair=hex_rgba("#6E5A47"),
        hair_sh=hex_rgba("#564638"),
        shirt_hi=hex_rgba("#EEE3C2"),
        shirt=hex_rgba("#EEDBA5"),
        shirt_sh=hex_rgba("#D0AD7E"),
        outfit_hi=hex_rgba("#8E7B8E"),
        outfit=hex_rgba("#796779"),
        outfit_sh=hex_rgba("#605261"),
        accent=hex_rgba("#DFC37E"),
        pants=hex_rgba("#605261"),
        pants_sh=hex_rgba("#4D424F"),
        headgear="wavy_leaf",
        scarf=True,
    ),
    "fisherman": CharacterStyle(
        hair_hi=hex_rgba("#CFA67B"),
        hair=hex_rgba("#BB9269"),
        hair_sh=hex_rgba("#9B6E61"),
        shirt_hi=hex_rgba("#EEE3C2"),
        shirt=hex_rgba("#EEDBA5"),
        shirt_sh=hex_rgba("#D0AD7E"),
        outfit_hi=hex_rgba("#849B7F"),
        outfit=hex_rgba("#70876B"),
        outfit_sh=hex_rgba("#586B55"),
        accent=hex_rgba("#D0AD7E"),
        pants=hex_rgba("#70634F"),
        pants_sh=hex_rgba("#5B5040"),
        headgear="fisher_hat",
        rod=True,
    ),
}


def _set_px(px, x: int, y: int, color: RGBA) -> None:
    if 0 <= x < 32 and 0 <= y < 32:
        px[x, y] = color


def _paint_grid(im: Image.Image, x0: int, y0: int, rows: list[str], palette: dict[str, RGBA]) -> None:
    px = im.load()
    for dy, row in enumerate(rows):
        for dx, ch in enumerate(row):
            if ch in palette:
                _set_px(px, x0 + dx, y0 + dy, palette[ch])


def _apply_auto_outline(im: Image.Image, outline_color: RGBA = OUTLINE) -> Image.Image:
    """Wrap any opaque sprite silhouette with a clean 4-connected 1px warm outline."""
    src = im.load()
    out = im.copy()
    dst = out.load()
    w, h = im.size
    for y in range(h):
        for x in range(w):
            if src[x, y][3] == 0:
                for nx, ny in ((x - 1, y), (x + 1, y), (x, y - 1), (x, y + 1)):
                    if 0 <= nx < w and 0 <= ny < h and src[nx, ny][3] == 255:
                        dst[x, y] = outline_color
                        break
    return out


def _char_palette(s: CharacterStyle) -> dict[str, RGBA]:
    return {
        "O": OUTLINE,
        "E": EYE,
        "S": SKIN,
        "s": SKIN_SH,
        "k": SKIN_HI,
        "B": BLUSH,
        "H": s.hair,
        "h": s.hair_hi,
        "d": s.hair_sh,
        "W": s.shirt,
        "w": s.shirt_hi,
        "q": s.shirt_sh,
        "C": s.outfit,
        "c": s.outfit_hi,
        "x": s.outfit_sh,
        "A": s.accent,
        "P": s.pants,
        "p": s.pants_sh,
        "T": BOOT_DK,
        "t": BOOT_LT,
        "G": GOLD,
        "g": GOLD_SH,
        "b": HAT_BAND,
        "L": LEAF_HI,
        "l": LEAF_DK,
        "R": WOOD_LT,
        "r": WOOD_DK,
        "M": hex_rgba("#EEE3C2"),
        "m": hex_rgba("#D8C7A6"),
        "F": s.outfit_hi,
        "f": s.outfit_sh,
        # Tool & effect glyphs
        "I": METAL_HI,
        "i": METAL,
        "j": METAL_SH,
        "N": CAN_HI,
        "n": CAN,
        "v": CAN_SH,
        "U": WATER_HI,
        "u": WATER,
        "K": SPARK_HI,
        "y": SPARK,
        "D": DIRT_PUFF,
    }


def _draw_head_down(im: Image.Image, s: CharacterStyle, ox: int, oy: int) -> None:
    pal = _char_palette(s)
    if s.headgear == "straw":
        rows = [
            "   gGGGGg   ",
            "  GGGGGGGG  ",
            "gGbbbbbbbbGg",
            " gHSSSSSSHg ",
            " dHSSSSSSHd ",
            " HkESSSSEkH ",
            " HSESSSSEBH ",
            "  sSSSSSSs  ",
            "   sSSSSs   ",
        ]
        _paint_grid(im, 10 + ox, 7 + oy, rows, pal)
    elif s.headgear == "fisher_hat":
        rows = [
            "   fFFFFf   ",
            "  FFFFFFFF  ",
            "fFggggggggFf",
            " dHHhHHhHHd ",
            " HhdSSSSdhH ",
            " HkESSSSEkH ",
            " HBESSSSEBH ",
            "  sSSSSSSs  ",
            "   sSSSSs   ",
        ]
        _paint_grid(im, 10 + ox, 7 + oy, rows, pal)
    elif s.headgear == "bun":
        rows = [
            "   hHHHHh   ",
            "  hHHMMHHh  ",
            " HHhHhhHhHH ",
            " HHdSSSSdHH ",
            " HkESSSSEkH ",
            " HBESSSSEBH ",
            " d sSSSSs d ",
            "   sSSSSs   ",
        ]
        _paint_grid(im, 10 + ox, 8 + oy, rows, pal)
    elif s.headgear == "wavy_leaf":
        rows = [
            "  hHHHHHHh  ",
            " hHHHHHHlLh ",
            "HHhHHhhHLlHH",
            "HHdSSSSSSdHH",
            "HHkESSSSEkHH",
            "HdBESSSSEBdH",
            " d sSSSSs d ",
            " d sSSSSs d ",
        ]
        _paint_grid(im, 10 + ox, 8 + oy, rows, pal)
    else:
        rows = [
            "  hHHHHHHh  ",
            " hHHHHHHHHh ",
            "HHhHHhhHHhHH",
            "HddHSSSSdHdH",
            " HkESSSSEkH ",
            " HBESSSSEBH ",
            "  sSSSSSSs  ",
            "   sSSSSs   ",
        ]
        _paint_grid(im, 10 + ox, 8 + oy, rows, pal)


def _draw_head_up(im: Image.Image, s: CharacterStyle, ox: int, oy: int) -> None:
    pal = _char_palette(s)
    if s.headgear == "straw":
        rows = [
            "   gGGGGg   ",
            "  GGGGGGGG  ",
            "gGbbbbbbbbGg",
            " gdHHHHHHdg ",
            " dHHHHHHHHd ",
            " dHHddddHHd ",
            "  dddddddd  ",
            "   dddddd   ",
        ]
        _paint_grid(im, 10 + ox, 7 + oy, rows, pal)
    elif s.headgear == "fisher_hat":
        rows = [
            "   fFFFFf   ",
            "  FFFFFFFF  ",
            "fFggggggggFf",
            " dHHHHHHHHd ",
            " dHHHHHHHHd ",
            "  HHddddHH  ",
            "   dddddd   ",
            "    ssss    ",
        ]
        _paint_grid(im, 10 + ox, 7 + oy, rows, pal)
    elif s.headgear == "bun":
        rows = [
            "   hHHHHh   ",
            "  hHHMMHHh  ",
            " HHHHHHHHHH ",
            " HHHhHHhHHH ",
            " HHdHHHHdHH ",
            "  dHHddHHd  ",
            "   dddddd   ",
            "    ssss    ",
        ]
        _paint_grid(im, 10 + ox, 8 + oy, rows, pal)
    elif s.headgear == "wavy_leaf":
        rows = [
            "  hHHHHHHh  ",
            " hHHHHHHlLh ",
            "HHHHHHHHLLHH",
            "HHHHHHHHHHHH",
            "HHddddddddHH",
            "HHddddddddHH",
            " Hd dddd dH ",
            " d  dddd  d ",
        ]
        _paint_grid(im, 10 + ox, 8 + oy, rows, pal)
    else:
        rows = [
            "  hHHHHHHh  ",
            " hHHHHHHHHh ",
            "HHHHHHHHHHHH",
            "HHHHHHHHHHHH",
            " HHddddddHH ",
            "  dddddddd  ",
            "   dddddd   ",
            "    ssss    ",
        ]
        _paint_grid(im, 10 + ox, 8 + oy, rows, pal)


def _draw_head_right(im: Image.Image, s: CharacterStyle, ox: int, oy: int) -> None:
    """Rounded, adorable, upright side-profile head facing RIGHT."""
    pal = _char_palette(s)
    if s.headgear == "straw":
        rows = [
            "   gGGGGg   ",
            "  GGGGGGGG  ",
            "gGbbbbbbbbGg",
            " dHHHHHHHd  ",
            " dHHHSSSSS  ",
            " dHHSSSSEk  ",
            "  dHSSSSEB  ",
            "  dSSSSSSs  ",
            "    sSSSs   ",
        ]
        _paint_grid(im, 10 + ox, 7 + oy, rows, pal)
    elif s.headgear == "fisher_hat":
        rows = [
            "   fFFFFf   ",
            "  FFFFFFFF  ",
            "fFggggggggFf",
            " dHHHHHHHd  ",
            " dHHHSSSSS  ",
            " dHHSSSSEk  ",
            "  dHSSSSEB  ",
            "   sSSSSSs  ",
            "    sSSSs   ",
        ]
        _paint_grid(im, 10 + ox, 7 + oy, rows, pal)
    elif s.headgear == "bun":
        rows = [
            "   hHHHHh   ",
            "  hHHMMHHh  ",
            " dHHHHhhHH  ",
            "hHdHHSSSSS  ",
            "HddHSSSSEk  ",
            " dHHSSSSEB  ",
            "   sSSSSSs  ",
            "    sSSSs   ",
        ]
        _paint_grid(im, 10 + ox, 8 + oy, rows, pal)
    elif s.headgear == "wavy_leaf":
        rows = [
            "  hHHHHHHh  ",
            " hHHHHlLHHh ",
            " HHHHhLLHHH ",
            " HHHHSSSSSS ",
            " HHdHSSSSEk ",
            " HHdHSSSSEB ",
            " Hd sSSSSSs ",
            " d   sSSSs  ",
        ]
        _paint_grid(im, 10 + ox, 8 + oy, rows, pal)
    else:
        rows = [
            "  hHHHHHHh  ",
            " hHHHHHHHHh ",
            " HHHhHhhHHH ",
            " HHHHSSSSSS ",
            " HHdHSSSSEk ",
            "  dHHSSSSEB ",
            "   sSSSSSs  ",
            "    sSSSs   ",
        ]
        _paint_grid(im, 10 + ox, 8 + oy, rows, pal)


def _draw_body_front_or_back(im: Image.Image, s: CharacterStyle, facing_up: bool, phase: str, draw_arms: bool = True, ox: int = 0, oy_override: int | None = None) -> None:
    """Continuous hip-to-leg body for down/up views (ZERO gaps!). Feet interior y=28 -> outline y=29."""
    pal = _char_palette(s)
    oy = (-1 if phase == "pass" else 0) if oy_override is None else oy_override
    px = im.load()

    if phase == "idle" or phase == "action_wide":
        legs = [
            " PPPPPP ",
            " PPPPPP ",
            " PP  PP ",
            " pp  pp ",
            " tT  Tt ",
            " TT  TT ",
            " TT  TT ",
        ] if phase == "idle" else [
            " PPPPPP ",
            "PPPPPPPP",
            "PP    PP",
            "pp    pp",
            "tT    Tt",
            "TT    TT",
            "TT    TT",
        ]
        _paint_grid(im, 12 + ox, 22, legs, pal)
    elif phase == "pass":
        legs = [
            " PPPPPP ",
            " PPPPPP ",
            "  PPPP  ",
            "  PppP  ",
            "  p  p  ",
            "  t  t  ",
            "  T  T  ",
        ]
        _paint_grid(im, 12 + ox, 22, legs, pal)
    elif phase == "step_l":
        legs = [
            " PPPPPP ",
            " PPPPPP ",
            " PPP PP ",
            " PPP pp ",
            " PP  tT ",
            " tT  TT ",
            " TT     ",
        ]
        _paint_grid(im, 12 + ox, 22, legs, pal)
    elif phase == "step_r":
        legs = [
            " PPPPPP ",
            " PPPPPP ",
            " PP PPP ",
            " pp PPP ",
            " Tt  PP ",
            " TT  Tt ",
            "     TT ",
        ]
        _paint_grid(im, 12 + ox, 22, legs, pal)

    if facing_up:
        torso = [
            "  wWWWWw  ",
            " wWCCCCWw ",
            " WCCCCCCW ",
            " WCCCCCCW ",
            " qCCCCCCq ",
            "  xCCCCx  ",
            "  PPPPPP  ",
        ]
    elif s.apron:
        torso = [
            "  wWWWWw  ",
            " wWCMMCWw ",
            " WCMMMMCW ",
            " WCMMMMCW ",
            " qCMmMMCq ",
            "  xMMMMx  ",
            "  PMMMMP  ",
        ]
    else:
        torso = [
            "  wWWWWw  ",
            " wWCAWCWw ",
            " WCCCCCCW ",
            " WCCCCCCW ",
            " qCCCCCCq ",
            "  xCCCCx  ",
            "  PPPPPP  ",
        ]
    _paint_grid(im, 11 + ox, 16 + oy, torso, pal)

    if s.scarf:
        scarf_rows = ["  GGGGGG  ", "  gGGGGg  "] if not facing_up else ["  gGGGGg  "]
        _paint_grid(im, 11 + ox, 16 + oy, scarf_rows, pal)

    if s.skirt:
        skirt_rows = ["xCCCCCCx", "xCCCCCCx"] if facing_up else ["xCMMMMCx", "xCMmMMCx"]
        _paint_grid(im, 12 + ox, 22 + oy, skirt_rows, pal)

    if draw_arms:
        if phase in ("idle", "pass"):
            for x in (11, 20):
                _set_px(px, x + ox, 17 + oy, s.shirt_hi)
                _set_px(px, x + ox, 18 + oy, s.shirt)
                _set_px(px, x + ox, 19 + oy, s.shirt_sh)
                _set_px(px, x + ox, 20 + oy, SKIN)
        elif phase == "step_l":
            _set_px(px, 11 + ox, 17 + oy, s.shirt)
            _set_px(px, 11 + ox, 18 + oy, SKIN_SH)
            _set_px(px, 20 + ox, 17 + oy, s.shirt_hi)
            _set_px(px, 20 + ox, 18 + oy, s.shirt)
            _set_px(px, 20 + ox, 19 + oy, s.shirt_sh)
            _set_px(px, 20 + ox, 20 + oy, SKIN)
            _set_px(px, 20 + ox, 21 + oy, SKIN_SH)
        elif phase == "step_r":
            _set_px(px, 20 + ox, 17 + oy, s.shirt)
            _set_px(px, 20 + ox, 18 + oy, SKIN_SH)
            _set_px(px, 11 + ox, 17 + oy, s.shirt_hi)
            _set_px(px, 11 + ox, 18 + oy, s.shirt)
            _set_px(px, 11 + ox, 19 + oy, s.shirt_sh)
            _set_px(px, 11 + ox, 20 + oy, SKIN)
            _set_px(px, 11 + ox, 21 + oy, SKIN_SH)

    if s.rod:
        for i in range(7):
            _set_px(px, 21 + (i // 2), 17 + oy - i, WOOD_LT if i % 2 == 0 else WOOD_DK)
        _set_px(px, 24, 12 + oy, BOBBER)


def _draw_body_right(im: Image.Image, s: CharacterStyle, phase: str, draw_arms: bool = True, ox: int = 0, oy_override: int | None = None) -> None:
    """Cozy, fuller upright side-view torso, swinging arms, and alternating legs facing RIGHT."""
    pal = _char_palette(s)
    oy = (-1 if phase == "pass" else 0) if oy_override is None else oy_override
    px = im.load()

    # Far arm peeking forward on step_l
    if draw_arms and phase == "step_l":
        _set_px(px, 20 + ox, 18 + oy, s.shirt_sh)
        _set_px(px, 21 + ox, 19 + oy, SKIN_SH)

    # 1. Legs from y=22..28 (solid hip band at y=22..23 guarantees ZERO detachment)
    if phase == "idle":
        legs = [
            "  PPPPPP  ",
            "  PPPPPP  ",
            "  PPppPP  ",
            "  ppPPpp  ",
            "  tTTTTt  ",
            "  TTTTTT  ",
            "  TT  TT  ",
        ]
        _paint_grid(im, 11 + ox, 22, legs, pal)
    elif phase == "pass":
        legs = [
            "  PPPPPP  ",
            "  PPPPPP  ",
            "   pPPP   ",
            "   ppPP   ",
            "   tTTt   ",
            "   TTTT   ",
            "   TTTT   ",
        ]
        _paint_grid(im, 11 + ox, 22, legs, pal)
    elif phase == "step_l":
        # Near leg forward (right), far leg trailing behind (left)
        legs = [
            "  PPPPPP  ",
            " PPPPPPPP ",
            " pp   PPP ",
            " p    PP  ",
            "tT    tT  ",
            "TT    TT  ",
            "      TT  ",
        ]
        _paint_grid(im, 11 + ox, 22, legs, pal)
    elif phase == "step_r":
        # Far leg forward (right, slightly shaded), near leg trailing behind (left)
        legs = [
            "  PPPPPP  ",
            " PPPPPPPP ",
            " PPP   pp ",
            " PP    p  ",
            " tT    tT ",
            " TT    TT ",
            " TT       ",
        ]
        _paint_grid(im, 11 + ox, 22, legs, pal)
    elif phase == "action_brace":
        # Planted athletic brace stance for swinging tools
        legs = [
            "  PPPPPP  ",
            " PPPPPPPP ",
            " PP    PP ",
            " pp    PP ",
            " tT    tT ",
            " TT    TT ",
            " TT    TT ",
        ]
        _paint_grid(im, 11 + ox, 22, legs, pal)

    # 2. Fuller cozy torso (8px wide x=12..19, matches front view weight!)
    if s.apron:
        torso = [
            " wWWWWMM ",
            " WCCCCMM ",
            " WCCCCMM ",
            " WCCCmMM ",
            " xCCCMMM ",
            " xPPPMMM ",
            "  PPPPPP ",
        ]
    else:
        torso = [
            " wWWWWWW ",
            " WCCCCWW ",
            " WCCCCCC ",
            " WCCCCCC ",
            " xCCCCCC ",
            " xPPPPPP ",
            "  PPPPPP ",
        ]
    _paint_grid(im, 11 + ox, 16 + oy, torso, pal)

    if s.scarf:
        _paint_grid(im, 11 + ox, 16 + oy, [" GGGGGGG ", " gGGGg   "], pal)
    if s.skirt:
        _paint_grid(im, 12 + ox, 22 + oy, ["xCCMMMx", "xCCmMMx"] if s.apron else ["xCCCCCx", "xCCCCCx"], pal)

    # 3. Near arm swinging naturally opposite near leg
    if draw_arms:
        if phase == "idle":
            _paint_grid(im, 14 + ox, 18 + oy, ["wW", "Wq", "Ss"], pal)
        elif phase == "pass":
            _paint_grid(im, 14 + ox, 18 + oy, ["wW", "Wq", " S"], pal)
        elif phase == "step_l":
            _paint_grid(im, 12 + ox, 18 + oy, [" wW", "Wq ", "S  "], pal)
        elif phase == "step_r":
            _paint_grid(im, 15 + ox, 18 + oy, ["wW ", " Wq", "  S"], pal)

    if s.rod:
        for i in range(6):
            _set_px(px, 10 - (i // 2), 17 + oy - i, WOOD_LT if i % 2 == 0 else WOOD_DK)
        _set_px(px, 8, 13 + oy, BOBBER)


def _anchor_feet(im: Image.Image, target_end_y: int = 30) -> Image.Image:
    bbox = im.getbbox()
    assert bbox is not None
    if bbox[3] != target_end_y:
        shifted = Image.new("RGBA", (32, 32), (0, 0, 0, 0))
        shifted.paste(im, (0, target_end_y - bbox[3]))
        return shifted
    return im


def render_character_frame(char_id: str, direction: str, phase: str) -> Image.Image:
    """Render one crisp 32x32 binary-alpha character frame anchored with bottom outline at y=29."""
    s = STYLES[char_id]
    im = Image.new("RGBA", (32, 32), (0, 0, 0, 0))
    oy = -1 if phase == "pass" else 0
    if direction == "down":
        _draw_body_front_or_back(im, s, facing_up=False, phase=phase)
        _draw_head_down(im, s, 0, oy)
    elif direction == "up":
        _draw_body_front_or_back(im, s, facing_up=True, phase=phase)
        _draw_head_up(im, s, 0, oy)
    elif direction == "right":
        _draw_body_right(im, s, phase)
        _draw_head_right(im, s, 0, oy)
    elif direction == "left":
        _draw_body_right(im, s, phase)
        _draw_head_right(im, s, 0, oy)
        im = ImageOps.mirror(im)
    else:
        raise ValueError(f"Unknown direction: {direction}")

    return _anchor_feet(_apply_auto_outline(im, OUTLINE), 30)


def _draw_tool_overlay_right(im: Image.Image, tool: str, pose: str, pal: dict[str, RGBA]) -> None:
    """Draw farmer's arms + tool cleanly for RIGHT-facing tool poses (LEFT mirrors this!)."""
    if tool == "hoe":
        if pose == "ready":
            # Holding hoe tilted slightly forward
            _paint_grid(im, 15, 18, ["wW ", " Wq", "  S"], pal)
            _paint_grid(im, 17, 13, [
                "    iI ",
                "   iII ",
                "   rR  ",
                "  rR   ",
                " rR    ",
                "rS     ",
                "r      ",
            ], pal)
        elif pose == "windup":
            # Raised high behind/over shoulder!
            _paint_grid(im, 13, 14, [" S ", "Wq ", "wW "], pal)
            _paint_grid(im, 8, 5, [
                " Iii   ",
                "  IIr  ",
                "   rR  ",
                "    rR ",
                "     rR",
                "      S",
            ], pal)
        elif pose == "strike":
            # Swung firmly DOWN into the soil in front (x=22..29, y=24..28)!
            _paint_grid(im, 17, 18, ["wW  ", " Wq ", "  SS"], pal)
            _paint_grid(im, 18, 19, [
                "rR         ",
                " SrR       ",
                "   rR      ",
                "    rR     ",
                "     rR i  ",
                "      rRIi ",
                "       iI D",
                "       j D ",
            ], pal)
        elif pose == "follow":
            # Low settle with small dirt puff fading
            _paint_grid(im, 17, 19, ["wW ", " Wq", "  S"], pal)
            _paint_grid(im, 18, 20, [
                "rR        ",
                " SrR      ",
                "   rR     ",
                "    rR  i ",
                "     rRIi ",
                "      iI  ",
                "      j   ",
            ], pal)

    elif tool == "axe":
        if pose == "ready":
            _paint_grid(im, 15, 18, ["wW ", " Wq", "  S"], pal)
            _paint_grid(im, 17, 13, [
                "   iII ",
                "   jII ",
                "   rR  ",
                "  rR   ",
                " rR    ",
                "rS     ",
            ], pal)
        elif pose == "windup":
            # Broad steel axe cocked high behind shoulder
            _paint_grid(im, 13, 14, [" S ", "Wq ", "wW "], pal)
            _paint_grid(im, 7, 5, [
                " IIi   ",
                " IIj   ",
                "  IrR  ",
                "    rR ",
                "     rR",
                "      S",
            ], pal)
        elif pose == "strike":
            # Powerful horizontal forward chop + gleam streak!
            _paint_grid(im, 17, 18, ["wW  ", " Wq ", "  SS"], pal)
            _paint_grid(im, 19, 14, [
                "       K   ",
                "        K  ",
                "      iIIK ",
                "     iIIIK ",
                " rRRRRjII  ",
                "S     jI   ",
            ], pal)
        elif pose == "follow":
            # Follow-through downward chop
            _paint_grid(im, 17, 19, ["wW ", " Wq", "  S"], pal)
            _paint_grid(im, 18, 19, [
                "rR        ",
                " SrR      ",
                "   rR     ",
                "    rR iI ",
                "     rRII ",
                "      jII ",
            ], pal)

    elif tool == "watering_can":
        if pose == "ready":
            # Cozy sage-teal watering can held level in front
            _paint_grid(im, 16, 18, ["wW ", " Wq", "  S"], pal)
            _paint_grid(im, 18, 17, [
                "  nNN   ",
                " n   n G",
                " nNNNNG ",
                " nnnnN  ",
                " vvvvn  ",
            ], pal)
        elif pose == "pour1":
            # Tilted forward pouring bright droplets (phase 1)
            _paint_grid(im, 17, 18, ["wW ", " Wq", "  S"], pal)
            _paint_grid(im, 18, 17, [
                " nNN      ",
                "nNNNn     ",
                "nnnnnG U  ",
                " vvvvGG u ",
                "       u U",
                "        u ",
            ], pal)
        elif pose == "pour2":
            # Pouring phase 2: droplets splash lower!
            _paint_grid(im, 17, 18, ["wW ", " Wq", "  S"], pal)
            _paint_grid(im, 18, 17, [
                " nNN      ",
                "nNNNn     ",
                "nnnnnG  u ",
                " vvvvGG   ",
                "      U  u",
                "       u U",
                "      u u ",
            ], pal)
        elif pose == "recover":
            # Lifting can back level
            _paint_grid(im, 16, 18, ["wW ", " Wq", "  S"], pal)
            _paint_grid(im, 18, 16, [
                "  nNN   ",
                " n   n G",
                " nNNNNG ",
                " nnnnN  ",
                " vvvvn  ",
            ], pal)

    elif tool == "stone_pickaxe":
        if pose == "ready":
            _paint_grid(im, 15, 18, ["wW ", " Wq", "  S"], pal)
            _paint_grid(im, 17, 14, [
                "  iIIi ",
                " j rR j",
                "  rR   ",
                " rR    ",
                "rS     ",
            ], pal)
        elif pose == "draw":
            # Pull clearly back behind shoulder so pickaxe silhouette pops cleanly!
            _paint_grid(im, 12, 16, [" S ", "Wq ", "wW "], pal)
            _paint_grid(im, 6, 9, [
                " iIIi  ",
                "j rR j ",
                "   rR  ",
                "    rR ",
                "     rS",
            ], pal)
        elif pose == "overhead":
            # Hoisted HIGH overhead behind crown (drawn behind head so face stays 100% clear!)
            _paint_grid(im, 12, 13, [" S ", "wW ", "Wq "], pal)
            _paint_grid(im, 8, 2, [
                "  jIIi   ",
                " j  rRI  ",
                "    rR j ",
                "    rR   ",
                "    rR   ",
                "    rR   ",
                "    rR   ",
                "    rS   ",
            ], pal)
        elif pose == "strike":
            # Impact slam with golden-white spark!
            _paint_grid(im, 17, 18, ["wW  ", " Wq ", "  SS"], pal)
            _paint_grid(im, 18, 18, [
                "rR          ",
                " SrR        ",
                "   rR   K   ",
                "    rR iIK  ",
                "     rRII y ",
                "      jIIK  ",
                "     j  y   ",
            ], pal)
        elif pose == "follow":
            # Grounded follow-through
            _paint_grid(im, 17, 19, ["wW ", " Wq", "  S"], pal)
            _paint_grid(im, 18, 19, [
                "rR         ",
                " SrR       ",
                "   rR      ",
                "    rR iI  ",
                "     rRII  ",
                "      jII  ",
                "     j     ",
            ], pal)
        elif pose == "recover":
            # Lifting back smoothly toward ready
            _paint_grid(im, 16, 17, ["wW ", " Wq", "  S"], pal)
            _paint_grid(im, 18, 15, [
                "   iIIi ",
                "  j rR j",
                "   rR   ",
                "  rR    ",
                " rS     ",
            ], pal)


def _draw_tool_overlay_down(im: Image.Image, tool: str, pose: str, pal: dict[str, RGBA]) -> None:
    """Draw farmer's arms + tool for DOWN-facing (front) poses."""
    if tool in ("hoe", "axe", "stone_pickaxe"):
        if pose == "ready":
            _paint_grid(im, 11, 17, ["w        w", "W        W", "q       Sq"], pal)
            if tool == "hoe":
                _paint_grid(im, 18, 14, [" iII", "  rR", " rR ", "rS  ", "r   "], pal)
            elif tool == "axe":
                _paint_grid(im, 18, 13, [" iII", " jII", "  rR", " rR ", "rS  "], pal)
            else:
                _paint_grid(im, 17, 13, [" iIIi", "j rRj", "  rR ", " rS  "], pal)
        elif pose in ("windup", "draw", "overhead"):
            # Arms & tool raised cleanly HIGH overhead / right shoulder!
            lift = 0 if pose != "overhead" else -2
            _paint_grid(im, 11, 16, ["w        w", "S        S"], pal)
            if tool == "hoe":
                _paint_grid(im, 16, 3 + lift, [" iIIi ", "  rR  ", "  rR  ", "  rR  ", "  rS  "], pal)
            elif tool == "axe":
                _paint_grid(im, 16, 3 + lift, [" iII  ", " jII  ", "  rR  ", "  rR  ", "  rS  "], pal)
            else:
                _paint_grid(im, 12, 2 + lift, [" jIIIIj ", "j  rR  j", "   rR   ", "   rR   ", "   rR   ", "   SS   "], pal)
        elif pose == "strike":
            # Forward downswing right in front of feet with gleam/spark!
            _paint_grid(im, 12, 18, ["w      w", "Wq    qW", "  S  S  "], pal)
            if tool == "hoe":
                _paint_grid(im, 13, 20, [
                    "  rR  ",
                    "  rR  ",
                    "  rR  ",
                    "  rR  ",
                    " iIIi ",
                    "DjIIjD",
                ], pal)
            elif tool == "axe":
                _paint_grid(im, 11, 20, [
                    "   rR    ",
                    "   rR    ",
                    "  iIIK   ",
                    "  jIIIK  ",
                    "   jII   ",
                ], pal)
            else:
                _paint_grid(im, 11, 20, [
                    "   rR    ",
                    "   rR  K ",
                    "  rR  y  ",
                    " jIIIIj  ",
                    "K  II  K ",
                    "   y     ",
                ], pal)
        elif pose == "follow":
            _paint_grid(im, 12, 19, ["w      w", "Wq    qW", "  S  S  "], pal)
            if tool == "hoe":
                _paint_grid(im, 13, 21, ["  rR  ", "  rR  ", "  rR  ", " iIIi ", " jIIj "], pal)
            elif tool == "axe":
                _paint_grid(im, 12, 21, ["  rR  ", "  rR  ", " iII  ", " jII  "], pal)
            else:
                _paint_grid(im, 12, 21, ["  rR  ", "  rR  ", " jIIj ", "  II  "], pal)
        elif pose == "recover":
            _paint_grid(im, 11, 17, ["w        w", "W        W", "q       Sq"], pal)
            _paint_grid(im, 16, 15, [" iIIi", "j rRj", "  rR ", " rS  "], pal)
    elif tool == "watering_can":
        if pose == "ready":
            _paint_grid(im, 11, 17, ["w        w", "W        W", " qS    Sq "], pal)
            _paint_grid(im, 13, 19, [" nNNN ", " nnnN ", " vvvG "], pal)
        elif pose == "pour1":
            _paint_grid(im, 11, 18, ["w        w", " qS    Sq "], pal)
            _paint_grid(im, 12, 20, [
                "  nNNN  ",
                "  nnnN  ",
                "  vvGG  ",
                "  U u U ",
                "   u U  ",
            ], pal)
        elif pose == "pour2":
            _paint_grid(im, 11, 18, ["w        w", " qS    Sq "], pal)
            _paint_grid(im, 12, 20, [
                "  nNNN  ",
                "  nnnN  ",
                "  vvGG  ",
                "   u  u ",
                " U  u  U",
                "  u   u ",
            ], pal)
        elif pose == "recover":
            _paint_grid(im, 11, 17, ["w        w", "W        W", " qS    Sq "], pal)
            _paint_grid(im, 13, 18, [" nNNN ", " nnnN ", " vvvG "], pal)


def _draw_tool_overlay_up(im: Image.Image, tool: str, pose: str, pal: dict[str, RGBA]) -> None:
    """Draw farmer's arms + tool for UP-facing (back) poses."""
    if tool in ("hoe", "axe", "stone_pickaxe"):
        if pose == "ready":
            _paint_grid(im, 11, 17, ["w        w", "W        W", "q       Sq"], pal)
            if tool == "hoe":
                _paint_grid(im, 20, 12, ["iII", "rR ", "rR ", "rR ", "rS "], pal)
            elif tool == "axe":
                _paint_grid(im, 20, 11, ["iII", "jII", "rR ", "rR ", "rS "], pal)
            else:
                _paint_grid(im, 19, 11, ["iIIi", "jrRj", " rR ", " rS "], pal)
        elif pose in ("windup", "draw", "overhead"):
            lift = 0 if pose != "overhead" else -2
            _paint_grid(im, 11, 15, ["S        S", "W        W"], pal)
            if tool == "hoe":
                _paint_grid(im, 17, 3 + lift, [" iII ", "  rR ", "  rR ", "  rR ", "  rS "], pal)
            elif tool == "axe":
                _paint_grid(im, 17, 3 + lift, [" iII ", " jII ", "  rR ", "  rR ", "  rS "], pal)
            else:
                _paint_grid(im, 12, 2 + lift, [" jIIIIj ", "j  rR  j", "   rR   ", "   rR   ", "   SS   "], pal)
        elif pose == "strike":
            # Forward upward swing connected cleanly behind head/shoulders!
            _paint_grid(im, 11, 16, ["w        w", "W        W"], pal)
            if tool == "hoe":
                _paint_grid(im, 13, 2, [" D iII ", "  jII  ", "   rR  ", "   rR  ", "   rR  ", "   rR  ", "   rR  "], pal)
            elif tool == "axe":
                _paint_grid(im, 13, 2, [" K iII ", " K jII ", "   rR  ", "   rR  ", "   rR  ", "   rR  ", "   rR  "], pal)
            else:
                _paint_grid(im, 11, 2, [" K jIIj K", "  y rR y ", "    rR   ", "    rR   ", "    rR   ", "    rR   ", "    rR   "], pal)
        elif pose == "follow":
            _paint_grid(im, 11, 17, ["w        w", "W        W"], pal)
            if tool == "hoe":
                _paint_grid(im, 14, 4, [" iII ", " jII ", "  rR ", "  rR ", "  rR ", "  rR "], pal)
            elif tool == "axe":
                _paint_grid(im, 14, 4, [" iII ", " jII ", "  rR ", "  rR ", "  rR ", "  rR "], pal)
            else:
                _paint_grid(im, 12, 4, [" jIIj ", "  rR  ", "  rR  ", "  rR  ", "  rR  ", "  rR  "], pal)
        elif pose == "recover":
            _paint_grid(im, 11, 17, ["w        w", "W        W", "q       Sq"], pal)
            _paint_grid(im, 19, 13, ["iIIi", "jrRj", " rR ", " rS "], pal)
    elif tool == "watering_can":
        if pose == "ready":
            _paint_grid(im, 11, 17, ["w        w", "W        W"], pal)
            _paint_grid(im, 19, 15, [" nNN", " nnn", " vGG"], pal)
        elif pose == "pour1":
            _paint_grid(im, 11, 16, ["w        w", "W        W"], pal)
            _paint_grid(im, 18, 10, ["  U u", " u U ", " nGG ", " nNN ", " vvv "], pal)
        elif pose == "pour2":
            _paint_grid(im, 11, 16, ["w        w", "W        W"], pal)
            _paint_grid(im, 18, 9, [" U  u", "  u  ", "u   U", " nGG ", " nNN ", " vvv "], pal)
        elif pose == "recover":
            _paint_grid(im, 11, 17, ["w        w", "W        W"], pal)
            _paint_grid(im, 19, 14, [" nNN", " nnn", " vGG"], pal)


def render_farmer_action_frame(tool: str, direction: str, pose: str) -> Image.Image:
    """Render one crisp 32x32 farmer tool-action frame on the EXACT same 23px farmer rig."""
    s = STYLES["farmer"]
    pal = _char_palette(s)
    im = Image.new("RGBA", (32, 32), (0, 0, 0, 0))

    # Subtle body lean & weight transfer while KEEPING FEET GROUNDED at y=29!
    ox = 0
    oy = 0
    body_phase = "idle"
    if pose in ("windup", "draw"):
        ox = -1 if direction in ("right", "left") else 0
        oy = 0
        body_phase = "action_brace" if direction in ("right", "left") else "action_wide"
    elif pose == "overhead":
        ox = -1 if direction in ("right", "left") else 0
        oy = -1
        body_phase = "action_brace" if direction in ("right", "left") else "action_wide"
    elif pose in ("strike", "pour1"):
        ox = 1 if direction in ("right", "left") else 0
        oy = 1 if tool != "watering_can" else 0
        body_phase = "action_brace" if direction in ("right", "left") else "action_wide"
    elif pose in ("follow", "pour2"):
        ox = 1 if direction in ("right", "left") else 0
        oy = 1 if tool != "watering_can" else 0
        body_phase = "action_brace" if direction in ("right", "left") else "action_wide"

    # For UP-facing strike/follow/pour, draw tool BEHIND farmer first so depth reads naturally!
    if direction == "up":
        _draw_tool_overlay_up(im, tool, pose, pal)
        _draw_body_front_or_back(im, s, facing_up=True, phase=body_phase, draw_arms=False, ox=0, oy_override=oy)
        _draw_head_up(im, s, 0, oy)
    elif direction == "down":
        _draw_body_front_or_back(im, s, facing_up=False, phase=body_phase, draw_arms=False, ox=0, oy_override=oy)
        _draw_head_down(im, s, 0, oy)
        _draw_tool_overlay_down(im, tool, pose, pal)
    elif direction == "right":
        if pose in ("windup", "draw", "overhead"):
            _draw_tool_overlay_right(im, tool, pose, pal)
            _draw_body_right(im, s, phase=body_phase, draw_arms=False, ox=ox, oy_override=oy)
            _draw_head_right(im, s, ox, oy)
        else:
            _draw_body_right(im, s, phase=body_phase, draw_arms=False, ox=ox, oy_override=oy)
            _draw_head_right(im, s, ox, oy)
            _draw_tool_overlay_right(im, tool, pose, pal)
    elif direction == "left":
        if pose in ("windup", "draw", "overhead"):
            _draw_tool_overlay_right(im, tool, pose, pal)
            _draw_body_right(im, s, phase=body_phase, draw_arms=False, ox=ox, oy_override=oy)
            _draw_head_right(im, s, ox, oy)
        else:
            _draw_body_right(im, s, phase=body_phase, draw_arms=False, ox=ox, oy_override=oy)
            _draw_head_right(im, s, ox, oy)
            _draw_tool_overlay_right(im, tool, pose, pal)
        im = ImageOps.mirror(im)
    else:
        raise ValueError(f"Unknown direction: {direction}")

    outlined = _apply_auto_outline(im, OUTLINE)
    # Guarantee exact grounded feet at y=29 (never sink into ground or levitate!)
    return _anchor_feet(outlined, 30)


def build_chicken_sheet_crisp() -> Image.Image:
    """Author a crisp, plump 14x13px warm-outline white hen in 4x2 32x32 cells (128x64)."""
    pal = {
        "W": hex_rgba("#FAF2E4"),
        "w": hex_rgba("#EBD9BE"),
        "s": hex_rgba("#D6BE9B"),
        "R": hex_rgba("#C94A38"),
        "r": hex_rgba("#9E3528"),
        "E": EYE,
        "B": hex_rgba("#E59838"),
        "b": hex_rgba("#B87022"),
    }

    def make_hen(phase: str) -> Image.Image:
        im = Image.new("RGBA", (32, 32), (0, 0, 0, 0))
        if phase == "idle":
            body = [
                "        Rr   ",
                "       RR    ",
                "      WWWR   ",
                " W   WWWEWBB ",
                "WW  WWWWWWb  ",
                "WWWwWWWWwR   ",
                " WWWsWWsWW   ",
                "  WWssssW    ",
                "   wwwww     ",
                "    B  B     ",
                "   BB  BB    ",
            ]
            _paint_grid(im, 10, 18, body, pal)
        elif phase == "blink":
            body = [
                "        Rr   ",
                "       RR    ",
                "      WWWR   ",
                " W   WWWsWBB ",
                "WW  WWWWWWb  ",
                "WWWwWWWWwR   ",
                " WWWsWWsWW   ",
                "  WWssssW    ",
                "   wwwww     ",
                "    B  B     ",
                "   BB  BB    ",
            ]
            _paint_grid(im, 10, 18, body, pal)
        elif phase == "walk0":
            body = [
                "        Rr   ",
                "       RR    ",
                "      WWWR   ",
                " W   WWWEWBB ",
                "WW  WWWWWWb  ",
                "WWWwWWWWwR   ",
                " WWWsWWsWW   ",
                "  WWssssW    ",
                "   wwwww     ",
                "   b    B    ",
                "  bb    BB   ",
            ]
            _paint_grid(im, 10, 18, body, pal)
        elif phase == "walk1":
            body = [
                "        Rr   ",
                "       RR    ",
                "      WWWR   ",
                " W   WWWEWBB ",
                "WW  WWWWWWb  ",
                "WWWwWWWWwR   ",
                " WWWsWWsWW   ",
                "  WWssssW    ",
                "   wwwww     ",
                "     bB      ",
                "     BB      ",
            ]
            _paint_grid(im, 10, 17, body, pal)
            _paint_grid(im, 15, 28, ["BB"], pal)
        elif phase == "walk2":
            body = [
                "         Rr  ",
                "        RR   ",
                "       WWWR  ",
                " W    WWWEWBB",
                "WW   WWWWWWb ",
                "WWWwWWWWwR   ",
                " WWWsWWsWW   ",
                "  WWssssW    ",
                "   wwwww     ",
                "    B  b     ",
                "   BB  bb    ",
            ]
            _paint_grid(im, 10, 18, body, pal)
        elif phase == "walk3":
            body = [
                "        Rr   ",
                "       RR    ",
                "      WWWR   ",
                " W   WWWEWBB ",
                "WW  WWWWWWb  ",
                "WWWwWWWWwR   ",
                " WWWsWWsWW   ",
                "  WWssssW    ",
                "   wwwww     ",
                "     Bb      ",
                "     BB      ",
            ]
            _paint_grid(im, 10, 18, body, pal)
        return _anchor_feet(_apply_auto_outline(im, OUTLINE), 30)

    sheet = Image.new("RGBA", (128, 64), (0, 0, 0, 0))
    sheet.paste(make_hen("idle"), (0, 0))
    sheet.paste(make_hen("blink"), (32, 0))
    sheet.paste(make_hen("walk0"), (0, 32))
    sheet.paste(make_hen("walk1"), (32, 32))
    sheet.paste(make_hen("walk2"), (64, 32))
    sheet.paste(make_hen("walk3"), (96, 32))
    return sheet
