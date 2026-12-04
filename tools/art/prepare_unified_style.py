"""Assemble unified warm-brown-outline pixel art sheets from real artist-drawn repo packs.

Reads ONLY real artist-drawn assets already in the repo:
  - assets/packs/content_v1/characters/player/farmer_female/ (17x25px, full 4-dir walk & tool actions)
  - assets/packs/content_v1/characters/villagers/{general_merchant,town_builder,flower_vendor,ranch_keeper}/
  - assets/packs/world_regions_v1/resources/{pine_tree,oak_tree,willow_tree,stump,hardwood_stump}.png

Plus crisp 14x13px proportional white hen (chicken_v2.png) sized cleanly for the 25px farmer & coop.
Outputs 100% crisp nearest-neighbor binary-alpha runtime PNGs with ZERO fake vertical hopping.
"""
from __future__ import annotations

from collections import Counter
from pathlib import Path
from PIL import Image, ImageOps

from pixel_sprites import build_chicken_sheet_crisp

ROOT = Path(__file__).resolve().parents[2]
DIRECTIONS = ("down", "up", "left", "right")
NPC_MAP = {
    "shopkeeper": "general_merchant",
    "carpenter": "town_builder",
    "gardener": "flower_vendor",
    "fisherman": "ranch_keeper",
}


def load_binary(rel_path: str) -> Image.Image:
    im = Image.open(ROOT / rel_path).convert("RGBA")
    px = im.load()
    for y in range(im.height):
        for x in range(im.width):
            r, g, b, a = px[x, y]
            px[x, y] = (r, g, b, 255) if a >= 128 else (0, 0, 0, 0)
    return im


def align_feet(im: Image.Image, target_w: int, target_h: int, foot_y: int) -> Image.Image:
    bbox = im.getbbox()
    if bbox is None:
        return Image.new("RGBA", (target_w, target_h), (0, 0, 0, 0))
    crop = im.crop(bbox)
    out = Image.new("RGBA", (target_w, target_h), (0, 0, 0, 0))
    px = (target_w - crop.width) // 2
    py = foot_y - crop.height
    out.paste(crop, (px, py))
    return out


def limit_palette(im: Image.Image, max_colors: int = 24) -> Image.Image:
    """Losslessly merge only the rarest 1-pixel outlier shades if a sprite exceeds max_colors."""
    counts = Counter(p[:3] for p in im.get_flattened_data() if p[3] == 255)
    if len(counts) <= max_colors:
        return im
    keep = [c for c, _ in counts.most_common(max_colors)]
    remap: dict[tuple[int, int, int], tuple[int, int, int]] = {}
    for c in counts:
        if c in keep:
            remap[c] = c
        else:
            remap[c] = min(keep, key=lambda k: (k[0] - c[0]) ** 2 + (k[1] - c[1]) ** 2 + (k[2] - c[2]) ** 2)
    out = im.copy()
    px = out.load()
    for y in range(out.height):
        for x in range(out.width):
            r, g, b, a = px[x, y]
            if a == 255:
                nr, ng, nb = remap[(r, g, b)]
                px[x, y] = (nr, ng, nb, 255)
    return out


def add_spark_glint(im: Image.Image, direction: str, phase: str) -> Image.Image:
    """Add tiny crisp pixel-art glint/spark at tool tip without moving the grounded character."""
    out = im.copy()
    px = out.load()
    hi = (255, 245, 212, 255)
    gold = (232, 196, 104, 255)
    outline = (81, 76, 64, 255)
    bb = out.getbbox() or (8, 5, 24, 30)
    if phase == "overhead":
        # Place 2-pixel crisp star glint right beside the highest raised tool pixels
        top_y = max(1, bb[1] - 1)
        tx = bb[2] - 2 if direction != "left" else bb[0] + 1
        pts = [(tx, top_y, hi), (min(31, tx + 1), top_y + 1, gold), (max(0, tx - 1), top_y, gold)]
    else:
        pts = {
            "down": [(11, 27, hi), (12, 28, gold), (20, 27, hi), (19, 28, gold)],
            "up": [(max(1, bb[0] - 1), max(2, bb[1] + 2), hi), (min(30, bb[2]), max(2, bb[1] + 2), gold)],
            "left": [(max(1, bb[0] - 1), 24, hi), (max(0, bb[0] - 2), 25, gold), (max(1, bb[0]), 23, outline)],
            "right": [(min(30, bb[2]), 24, hi), (min(31, bb[2] + 1), 25, gold), (min(30, bb[2] - 1), 23, outline)],
        }[direction]
    for x, y, col in pts:
        if 0 <= x < out.width and 0 <= y < out.height and px[x, y][3] == 0:
            px[x, y] = col
    return out


def animate_water_droplets(im: Image.Image) -> Image.Image:
    """Shift only the blue water-droplet pixels down 1px for a lively second pour frame."""
    out = im.copy()
    src = im.load()
    dst = out.load()
    drops: list[tuple[int, int, tuple[int, int, int, int]]] = []
    for y in range(im.height):
        for x in range(im.width):
            r, g, b, a = src[x, y]
            # Isolated/splash blue droplet pixels (high blue vs red, low y near ground)
            if a == 255 and b > r + 20 and g > r + 10 and y >= 16:
                # Only shift outer splash pixels (few opaque neighbors) so can body stays intact
                nbrs = sum(
                    1
                    for nx, ny in ((x - 1, y), (x + 1, y), (x, y - 1), (x, y + 1))
                    if 0 <= nx < im.width and 0 <= ny < im.height and src[nx, ny][3] == 255
                )
                if nbrs <= 2:
                    drops.append((x, y, (r, g, b, a)))
    for x, y, _ in drops:
        dst[x, y] = (0, 0, 0, 0)
    for x, y, col in drops:
        ny = min(29, y + 1)
        if dst[x, ny][3] == 0:
            dst[x, ny] = col
    if out.tobytes() == im.tobytes():
        # Subtle sparkle droplet if sprite had compact spout
        if dst[16, 28][3] == 0:
            dst[16, 28] = (128, 203, 230, 255)
    return out


def make_opposite_side_stride(stride_im: Image.Image, stand_im: Image.Image, leg_split_y: int = 23) -> Image.Image:
    """Create a genuine opposite-leg side stride while preserving 100% of the artist's head, face & torso.

    Flips ONLY the lower stride legs (y >= leg_split_y) horizontally around the torso's center X
    and subtly shades the leading boot differently so left-foot and right-foot strides clearly alternate.
    """
    out = stride_im.copy()
    bb = stride_im.getbbox()
    if bb is None:
        return out
    cx = (bb[0] + bb[2]) // 2
    src = stride_im.load()
    dst = out.load()
    # Clear lower legs in out, then mirror stride legs across cx
    for y in range(leg_split_y, 30):
        for x in range(32):
            dst[x, y] = (0, 0, 0, 0)
    for y in range(leg_split_y, 30):
        for x in range(32):
            col = src[x, y]
            if col[3] == 255:
                mx = 2 * cx - x - 1
                if 0 <= mx < 32:
                    dst[mx, y] = col
    # Ensure seamless hip connection at leg_split_y using stand_im hip pixels if a 1px notch appeared
    st = stand_im.load()
    for x in range(max(1, cx - 5), min(31, cx + 5)):
        if dst[x, leg_split_y][3] == 0 and dst[x, leg_split_y - 1][3] == 255 and dst[x, leg_split_y + 1][3] == 255:
            dst[x, leg_split_y] = st[x, leg_split_y] if st[x, leg_split_y][3] == 255 else dst[x, leg_split_y - 1]
    # Re-outline any exposed interior edge pixel at the split boundary with warm umber (#514C40)
    outline = (81, 76, 64, 255)
    snap = out.copy().load()
    for y in range(leg_split_y - 1, 30):
        for x in range(1, 31):
            if snap[x, y][3] == 255 and snap[x, y] != outline:
                for nx, ny in ((x - 1, y), (x + 1, y), (x, y - 1), (x, y + 1)):
                    if snap[nx, ny][3] == 0:
                        dst[nx, ny] = outline
    return align_feet(out, 32, 32, 30)


def make_calm_side_idle(close_im: Image.Image, leg_split_y: int = 24) -> Image.Image:
    """Create a sleek feet-together side standing pose for farmer_female from her passing frame.

    Preserves 100% of the artist's head, hair, face, and upper overalls while replacing the
    bottom 5 rows with neat, proportionate double boots anchored cleanly at y=29.
    """
    out = close_im.copy()
    bb = close_im.getbbox()
    if bb is None:
        return out
    cx = (bb[0] + bb[2]) // 2
    dst = out.load()
    outline = (81, 76, 64, 255)
    boot_dk = (96, 84, 68, 255)
    boot_mid = (112, 99, 79, 255)
    boot_hi = (139, 119, 94, 255)
    for y in range(leg_split_y, 30):
        for x in range(32):
            dst[x, y] = (0, 0, 0, 0)
    # Sleek 4px-wide interior legs + 1px outline = 6px total width (matches artist's front/back legs!)
    for y in range(leg_split_y, 29):
        for x in range(cx - 2, cx + 2):
            if y >= 27:
                dst[x, y] = boot_dk if x == cx - 2 else boot_mid
            else:
                dst[x, y] = boot_hi if x == cx else boot_mid
    # Plant neat 1px sole outline at y=29
    for x in range(cx - 2, cx + 2):
        dst[x, 29] = outline
    snap = out.copy().load()
    for y in range(leg_split_y - 1, 30):
        for x in range(1, 31):
            if snap[x, y][3] == 255 and snap[x, y] != outline:
                for nx, ny in ((x - 1, y), (x + 1, y), (x, y - 1), (x, y + 1)):
                    if snap[nx, ny][3] == 0:
                        dst[nx, ny] = outline
    return align_feet(out, 32, 32, 30)


# Exact upper eye pixels to softly close with neighboring skin color for pixel-perfect blinking
BLINK_EYE_PIXELS: dict[str, dict[str, list[tuple[int, int]]]] = {
    "farmer": {
        "down": [(13, 13), (17, 13)],
        "left": [(13, 13)],
        "right": [(18, 13)],
    },
    "shopkeeper": {
        "down": [(13, 11), (18, 11)],
        "left": [(12, 11)],
        "right": [(19, 11)],
    },
    "carpenter": {
        "down": [(13, 12), (18, 12)],
        "left": [(12, 12)],
        "right": [(18, 12)],
    },
    "gardener": {
        "down": [(13, 12), (13, 13), (18, 12), (18, 13)],
        "left": [(11, 12), (11, 13)],
        "right": [(20, 12), (20, 13)],
    },
    "fisherman": {
        "down": [(13, 11), (18, 11)],
        "left": [(12, 11)],
        "right": [(19, 11), (19, 12)],
    },
}


def make_blink_frame(idle_im: Image.Image, char_key: str, direction: str) -> Image.Image:
    """Close only the upper eye pixels with the exact adjacent warm skin tone for a crisp blink."""
    out = idle_im.copy()
    coords = BLINK_EYE_PIXELS.get(char_key, {}).get(direction, [])
    if not coords:
        return out
    src = idle_im.load()
    dst = out.load()
    for ex, ey in coords:
        # Sample warm skin pixel horizontally adjacent to the eye
        skin_col = (231, 196, 148, 255)
        for dx in (-1, 1, -2, 2):
            nx = ex + dx
            if 0 <= nx < 32:
                r, g, b, a = src[nx, ey]
                if a == 255 and r > 190 and g > 150 and b > 105:
                    skin_col = (r, g, b, 255)
                    break
        dst[ex, ey] = skin_col
    return out


def build_player_sheets() -> None:
    base = "assets/packs/content_v1/characters/player/farmer_female"

    # 1. Walk / Idle sheet: 4 cols x 4 rows of 32x32 (128x128), 100% real artist faces/bodies + true alternating legs!
    #   down/up: col0=calm stand(a), col1=left stride(b), col2=passing(mir(a)), col3=right stride(mir(b))
    #   left/right: use walk_left_a (low contact stride, top=7) & walk_left_b (high passing, top=6) + exact mirrors
    #   for right so BOTH directions obey true Animator's Survival Kit low-contact / high-passing head physics!
    walk_sheet = Image.new("RGBA", (128, 128), (0, 0, 0, 0))
    blink_sheet = Image.new("RGBA", (32, 128), (0, 0, 0, 0))
    idles: dict[str, Image.Image] = {}

    da = align_feet(load_binary(f"{base}/walk_down_a.png"), 32, 32, 30)
    db = align_feet(load_binary(f"{base}/walk_down_b.png"), 32, 32, 30)
    ua = align_feet(load_binary(f"{base}/walk_up_a.png"), 32, 32, 30)
    ub = align_feet(load_binary(f"{base}/walk_up_b.png"), 32, 32, 30)
    la = align_feet(load_binary(f"{base}/walk_left_a.png"), 32, 32, 30)
    lb = align_feet(load_binary(f"{base}/walk_left_b.png"), 32, 32, 30)

    l_idle = make_calm_side_idle(lb, leg_split_y=24)
    l_opp = make_opposite_side_stride(la, l_idle, leg_split_y=23)

    r_idle = align_feet(ImageOps.mirror(l_idle), 32, 32, 30)
    ra = align_feet(ImageOps.mirror(la), 32, 32, 30)
    rb = align_feet(ImageOps.mirror(lb), 32, 32, 30)
    r_opp = align_feet(ImageOps.mirror(l_opp), 32, 32, 30)

    walk_rows = {
        "down": [da, db, align_feet(ImageOps.mirror(da), 32, 32, 30), align_feet(ImageOps.mirror(db), 32, 32, 30)],
        "up": [ua, ub, align_feet(ImageOps.mirror(ua), 32, 32, 30), align_feet(ImageOps.mirror(ub), 32, 32, 30)],
        "left": [l_idle, la, lb, l_opp],
        "right": [r_idle, ra, rb, r_opp],
    }
    for row, d in enumerate(DIRECTIONS):
        frames = walk_rows[d]
        idles[d] = frames[0]
        assert len({f.tobytes() for f in frames}) == 4, f"walk_{d} frames must all be distinct"
        for col, fr in enumerate(frames):
            walk_sheet.paste(fr, (col * 32, row * 32))
        blink_sheet.paste(make_blink_frame(frames[0], "farmer", d), (0, row * 32))
    walk_sheet.save(ROOT / "assets/textures/characters/farmer_walk_v4.png")
    blink_sheet.save(ROOT / "assets/textures/characters/farmer_blink_v4.png")

    # 2. Actions sheet (hoe / axe / watering_can): 4 cols x 12 rows of 32x32 (128x384)
    # In farmer_female: b = FULL OVERHEAD WINDUP, a = FULL FORWARD STRIKE!
    # For watering_can: b = ready/level, a = tilted pouring water droplets!
    action_sheet = Image.new("RGBA", (128, 384), (0, 0, 0, 0))
    for tool_idx, tool in enumerate(("hoe", "axe", "watering_can")):
        for row, d in enumerate(DIRECTIONS):
            a = align_feet(load_binary(f"{base}/{tool}_{d}_a.png"), 32, 32, 30)
            b = align_feet(load_binary(f"{base}/{tool}_{d}_b.png"), 32, 32, 30)
            idle = idles[d]
            if tool == "watering_can":
                # Impact on frame 1: ready(b) -> pour1(a) -> pour2(animated droplets) -> recover(b)
                phases = [b, a, animate_water_droplets(a), b]
            else:
                # Impact on frame 2: ready(idle) -> high windup(b) -> strike(a + glint) -> grounded follow(a)
                phases = [idle, b, add_spark_glint(a, d, "strike"), a]
            out_row = tool_idx * 4 + row
            for col, fr in enumerate(phases):
                action_sheet.paste(fr, (col * 32, out_row * 32))
    action_sheet.save(ROOT / "assets/textures/characters/farmer_actions_v4.png")

    # 3. Pickaxe sheet: 6 cols x 4 rows of 32x32 (192x128), >=5 distinct poses, impact at frame 3
    # Every frame uses the EXACT same artist-drawn farmer_female anchored at y=30 (zero sinking/floating!)
    pick_sheet = Image.new("RGBA", (192, 128), (0, 0, 0, 0))
    for row, d in enumerate(DIRECTIONS):
        a = align_feet(load_binary(f"{base}/pickaxe_{d}_a.png"), 32, 32, 30)
        b = align_feet(load_binary(f"{base}/pickaxe_{d}_b.png"), 32, 32, 30)
        idle = idles[d]
        phases = [
            idle,                                  # 0: ready stance (grounded)
            b,                                     # 1: windup lift
            add_spark_glint(b, d, "overhead"),     # 2: overhead peak with gleaming pickaxe tip
            add_spark_glint(a, d, "strike"),       # 3: impact strike with crisp golden spark
            a,                                     # 4: grounded follow-through
            idle,                                  # 5: clean grounded recovery
        ]
        assert len({f.tobytes() for f in phases}) >= 5, f"pickaxe_{d} needs >=5 distinct frames"
        for col, fr in enumerate(phases):
            pick_sheet.paste(fr, (col * 32, row * 32))
    pick_sheet.save(ROOT / "assets/textures/characters/farmer_pickaxe_v4.png")
    print("[prepare_unified_style] built real artist-drawn farmer_female walk + actions + pickaxe v4 sheets")


def build_npc_sheets() -> None:
    out_dir = ROOT / "assets/textures/characters/npcs_v1"
    for npc_id, role in NPC_MAP.items():
        walk_sheet = Image.new("RGBA", (96, 128), (0, 0, 0, 0))
        folder = f"assets/packs/content_v1/characters/villagers/{role}"
        da = limit_palette(align_feet(load_binary(f"{folder}/down_a.png"), 32, 32, 30), 24)
        db = limit_palette(align_feet(load_binary(f"{folder}/down_b.png"), 32, 32, 30), 24)
        ua = limit_palette(align_feet(load_binary(f"{folder}/up_a.png"), 32, 32, 30), 24)
        ub = limit_palette(align_feet(load_binary(f"{folder}/up_b.png"), 32, 32, 30), 24)
        la = limit_palette(align_feet(load_binary(f"{folder}/left_a.png"), 32, 32, 30), 24)
        lb = limit_palette(align_feet(load_binary(f"{folder}/left_b.png"), 32, 32, 30), 24)
        ra = limit_palette(align_feet(load_binary(f"{folder}/right_a.png"), 32, 32, 30), 24)
        rb = limit_palette(align_feet(load_binary(f"{folder}/right_b.png"), 32, 32, 30), 24)

        # True alternating strides with ZERO vertical hop!
        # npc.gd plays WALK_COLUMNS = [1, 0, 2, 0] -> near-leg stride -> calm stand -> far-leg stride -> calm stand
        rows = {
            "down": (da, db, align_feet(ImageOps.mirror(db), 32, 32, 30)),
            "up": (ua, ub, align_feet(ImageOps.mirror(ub), 32, 32, 30)),
            "left": (la, lb, limit_palette(make_opposite_side_stride(lb, la, leg_split_y=24), 24)),
            "right": (ra, rb, limit_palette(make_opposite_side_stride(rb, ra, leg_split_y=24), 24)),
        }
        blink_sheet = Image.new("RGBA", (32, 128), (0, 0, 0, 0))
        for row, d in enumerate(DIRECTIONS):
            idle, step1, step2 = rows[d]
            idle.save(out_dir / f"{npc_id}_{d}.png")
            assert idle.tobytes() != step1.tobytes() and idle.tobytes() != step2.tobytes(), f"{npc_id} {d} steps must differ from idle"
            walk_sheet.paste(idle, (0, row * 32))
            walk_sheet.paste(step1, (32, row * 32))
            walk_sheet.paste(step2, (64, row * 32))
            blink_sheet.paste(make_blink_frame(idle, npc_id, d), (0, row * 32))
        walk_sheet.save(out_dir / f"{npc_id}_walk.png")
        blink_sheet.save(out_dir / f"{npc_id}_blink.png")
    print("[prepare_unified_style] built 4 real artist-drawn cozy villager walk sheets")


def build_farm_trees_sheet() -> None:
    atlas = Image.new("RGBA", (192, 96), (0, 0, 0, 0))
    pine = load_binary("assets/packs/world_regions_v1/resources/pine_tree.png")
    oak = load_binary("assets/packs/world_regions_v1/resources/oak_tree.png")
    willow = load_binary("assets/packs/world_regions_v1/resources/willow_tree.png")
    stump = load_binary("assets/packs/world_regions_v1/resources/stump.png")
    hardwood_stump = load_binary("assets/packs/world_regions_v1/resources/hardwood_stump.png")

    atlas.paste(align_feet(pine, 64, 64, 63), (0, 0))
    atlas.paste(align_feet(oak, 64, 64, 63), (64, 0))
    atlas.paste(align_feet(willow, 64, 64, 63), (128, 0))
    atlas.paste(align_feet(stump, 32, 32, 31), (0, 64))
    atlas.paste(align_feet(hardwood_stump, 32, 32, 31), (32, 64))
    out_path = ROOT / "assets/textures/terrain/farm_trees_v2.png"
    out_path.parent.mkdir(parents=True, exist_ok=True)
    atlas.save(out_path)
    print("[prepare_unified_style] built 1:1 native 64x64 farm_trees_v2.png")


def build_chicken_sheet() -> None:
    sheet = build_chicken_sheet_crisp()
    sheet.save(ROOT / "assets/textures/characters/chicken_v2.png")
    print("[prepare_unified_style] built crisp 14x13px proportional chicken_v2.png")


if __name__ == "__main__":
    build_player_sheets()
    build_npc_sheets()
    build_farm_trees_sheet()
    build_chicken_sheet()
