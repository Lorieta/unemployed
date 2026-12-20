"""Generate the unique gold-line skill icons used by the Skill Library and HUD.

Each of the 54 talents gets its own 64x64 SVG under assets/ui/icons/skills/
so the quick bar and library never show two different skills with the same
picture. The palette stays close to the older hand-authored icons in
assets/ui/icons (dark ink outlines, muted colour fills, brass highlights).
"""
import math
import pathlib

ROOT = pathlib.Path(__file__).resolve().parent.parent
OUT = ROOT / "assets" / "ui" / "icons" / "skills"

INK = "#241a0f"
GOLD = "#d9b45f"
PALE_GOLD = "#f0d59a"
STEEL = "#cfd8e3"
STEEL_LIGHT = "#e6edf5"
STEEL_BLUE = "#47688f"
LEATHER = "#6b4423"
WOOD = "#a87a3a"
GREEN = "#5b9a5f"
GREEN_LIGHT = "#9fd0a0"
FOREST = "#4f7f46"
RED = "#a83a4a"
ORANGE = "#e06a3a"
AMBER = "#f0a23a"
CREAM = "#fff3c9"
CYAN = "#9fd8e8"
ICE = "#e6f6fb"
INDIGO = "#3c4f8f"
PURPLE = "#8a5fc4"
LAVENDER = "#b58be0"
SHADOW = "#4a3a5c"
SHADOW_LIGHT = "#6a5a7d"
SMOKE = "#7d7688"
TOXIC = "#6fcf5f"


def svg(body: str) -> str:
    return (
        '<svg xmlns="http://www.w3.org/2000/svg" viewBox="0 0 64 64">\n'
        f"  {body.strip()}\n"
        "</svg>\n"
    )


def stroke(d: str, color: str, width: float, extra: str = "") -> str:
    return (
        f'<path d="{d}" fill="none" stroke="{color}" stroke-width="{width}" '
        f'stroke-linecap="round" stroke-linejoin="round"{extra}/>'
    )


def shape(d: str, fill: str, width: float = 2.5, extra: str = "") -> str:
    return (
        f'<path d="{d}" fill="{fill}" stroke="{INK}" stroke-width="{width}" '
        f'stroke-linejoin="round"{extra}/>'
    )


def circle(cx: float, cy: float, r: float, fill: str, stroke_color: str = INK, width: float = 2.5) -> str:
    return (
        f'<circle cx="{cx}" cy="{cy}" r="{r}" fill="{fill}" '
        f'stroke="{stroke_color}" stroke-width="{width}"/>'
    )


def build_nine_tails() -> str:
    parts = []
    for i in range(9):
        angle = math.radians(-80 + i * 20)
        sx, sy = 32.0, 55.0
        cx = sx + math.sin(angle) * 13.0
        cy = sy - math.cos(angle) * 19.0
        ex = sx + math.sin(angle) * 29.0
        ey = sy - math.cos(angle) * 43.0
        d = f"M{sx:.1f} {sy:.1f} Q{cx:.1f} {cy:.1f} {ex:.1f} {ey:.1f}"
        parts.append(stroke(d, INK, 8.0))
        parts.append(stroke(d, ORANGE, 4.8))
        parts.append(circle(ex, ey, 4.2, CREAM, INK, 1.8))
    return "".join(parts)


ICONS = {
    # ------------------------------------------------------------- Sword
    "windstep": (
        shape("M30 10 H42 V30 L53 39 C56 42 55 47 50 47 H26 C23 47 22 44 24 41 L30 34 Z", "#c98f4a")
        + '<path d="M22 40 H54 V49 H22 Z" fill="#5a3a1e" stroke="#241a0f" stroke-width="2.5" stroke-linejoin="round"/>'
        + stroke("M28 18 H41 M28 27 H41", PALE_GOLD, 2.2)
        + stroke("M5 18 H19 M3 28 H17", CYAN, 3.2)
        + stroke("M7 39 C11 34 15 40 20 35", CYAN, 2.8)
    ),
    "bulwark": (
        shape("M32 5 L52 11 V28 C52 42 43 51 32 57 C21 51 12 42 12 28 V11 Z", "#3f6a8f")
        + stroke("M32 12 L46 16 V28 C46 38 40 45 32 50 C24 45 18 38 18 28 V16 Z", GOLD, 2.5)
        + stroke("M32 20 V41 M24 28 H40", PALE_GOLD, 3.6)
        + stroke("M5 14 L12 19 M59 14 L52 19 M5 35 L11 33 M59 35 L53 33", PALE_GOLD, 2.6)
    ),
    "vanguard_arc": (
        stroke("M48 6 C25 8 8 25 10 50", GOLD, 4.5)
        + stroke("M52 12 C33 15 21 28 22 46", PALE_GOLD, 2.0, ' opacity=".6"')
        + stroke("M15 52 L37 26", STEEL, 5.5)
        + stroke("M34 22 L41 28 M27 29 L34 35", GOLD, 3.2)
        + stroke("M15 52 L9 58", LEATHER, 4.5)
    ),
    "whirlwind_slash": (
        stroke("M32 7 A25 25 0 0 1 56 28", GOLD, 3.2)
        + stroke("M56 34 A25 25 0 0 1 32 57", GOLD, 3.2)
        + stroke("M26 56 A25 25 0 0 1 7 34", GOLD, 3.2)
        + stroke("M7 24 A25 25 0 0 1 26 8", GOLD, 3.2)
        + shape("M32 17 L51 32 L32 47 L13 32 Z", STEEL_BLUE, 2.2)
        + stroke("M32 23 V41", STEEL_LIGHT, 4.0)
        + shape("M32 32 L40 27 L38 32 L40 37 Z", PALE_GOLD, 1.4)
    ),
    "dash_strike": (
        stroke("M5 40 H24 M3 49 H20 M8 58 H22", CYAN, 3.0)
        + stroke("M16 50 L52 14", STEEL, 5.0)
        + stroke("M52 14 L60 6 L56 16 Z", STEEL_LIGHT, 1.6)
        + stroke("M38 26 L46 34", GOLD, 3.4)
        + stroke("M38 46 L48 36 M44 50 L52 42", PALE_GOLD, 2.6)
        + circle(54, 26, 2.6, PALE_GOLD)
    ),
    "sword_wave": (
        shape("M14 52 V16 L19 8 L24 16 V52 Z", STEEL, 2.2)
        + stroke("M8 38 H30", GOLD, 4.0)
        + stroke("M19 52 V58", LEATHER, 4.5)
        + shape("M34 8 C54 20 54 46 34 56 C46 43 46 21 34 8 Z", "#7fb2d9", 2.2)
        + stroke("M44 17 C56 26 56 38 44 47", CYAN, 3.0)
        + stroke("M52 14 C60 24 60 40 52 50", ICE, 1.6, ' opacity=".6"')
    ),
    "earth_splitter": (
        stroke("M32 4 V36", STEEL, 6.0)
        + stroke("M21 22 H43", GOLD, 4.2)
        + shape("M27 36 H37 L32 46 Z", STEEL, 1.8)
        + stroke("M32 46 L22 52 L40 54 L27 61", WOOD, 3.8)
        + stroke("M10 46 L21 50 M54 46 L43 50 M6 58 C14 53 20 60 30 58 M58 58 C50 53 44 60 34 58", LEATHER, 2.8)
        + stroke("M14 38 L8 34 M50 38 L56 34", GOLD, 2.6)
    ),
    "sovereign_verdict": (
        circle(32, 25, 15, "none", PALE_GOLD, 2.0)
        + stroke("M32 3 V14 M13 11 L20 19 M51 11 L44 19 M5 25 H13 M59 25 H51", PALE_GOLD, 2.6)
        + shape("M24 21 H40 V40 L32 52 L24 40 Z", "#e6c15f", 2.4)
        + stroke("M32 23 V45", CREAM, 2.6)
        + stroke("M17 33 H47", "#c98f2b", 4.4)
        + stroke("M32 52 V58", LEATHER, 4.4)
        + circle(32, 57, 2.8, GOLD)
        + '<ellipse cx="32" cy="57" rx="24" ry="4" fill="none" stroke="#f0d59a" stroke-width="2"/>'
    ),
    # --------------------------------------------------------------- Bow
    "trueshot": (
        circle(29, 35, 23, "#f0e6d2", INK, 2.6)
        + circle(29, 35, 15, "#b4453a", INK, 2.0)
        + circle(29, 35, 7, GOLD, INK, 1.6)
        + stroke("M56 8 L32 32", LEATHER, 3.4)
        + shape("M56 8 L49 9 L53 14 Z", STEEL, 1.6)
        + stroke("M52 5 L58 11 M48 9 L52 5", GREEN, 2.4)
        + stroke("M22 20 L26 16 M38 50 L42 46", PALE_GOLD, 2.2)
    ),
    "steady_aim": (
        circle(32, 32, 23, "none", GOLD, 3.0)
        + circle(32, 32, 13, "none", "#7fa05f", 3.0)
        + circle(32, 32, 4.5, RED, INK, 1.6)
        + stroke("M32 3 V17 M32 47 V61 M3 32 H17 M47 32 H61", CREAM, 3.0)
        + stroke("M14 14 L20 20 M50 14 L44 20 M14 50 L20 44 M50 50 L44 44", "#7fa05f", 2.2)
    ),
    "rain_of_arrows": (
        shape("M11 22 C7 12 17 5 25 10 C29 4 41 6 43 14 C54 12 58 24 50 27 H16 C12 27 9 25 11 22 Z", "#6a7c8f", 2.4)
        + stroke("M18 33 L11 55 M28 33 L21 57 M38 33 L31 57 M48 33 L41 55", LEATHER, 2.8)
        + "".join(
            f'<path d="M{x} {y} l-4 -6 l6 2 Z" fill="{GOLD}" stroke="{INK}" stroke-width="1"/>'
            for x, y in ((11, 55), (21, 57), (31, 57), (41, 55))
        )
        + stroke("M8 34 L14 40 M24 30 L28 38 M54 34 L48 40", CYAN, 2.0, ' opacity=".55"')
    ),
    "multishot": (
        stroke("M10 55 C4 34 16 15 38 11", WOOD, 4.2)
        + stroke("M34 12 L11 51", "#8a5a2b", 1.6)
        + stroke("M20 46 L52 20 M22 48 L57 36 M18 44 L40 7", LEATHER, 3.2)
        + "".join(
            f'<path d="M{x} {y} l-8 2 l4 6 Z" fill="{GOLD}" stroke="{INK}" stroke-width="1"/>'
            for x, y in ((52, 20), (57, 36), (40, 7))
        )
        + stroke("M14 34 L18 30 M28 18 L32 14", GREEN, 2.2)
    ),
    "piercing_arrow": (
        shape("M21 7 H43 V32 C43 45 35 52 32 55 C29 52 21 45 21 32 Z", "#6a7c8f", 2.5)
        + circle(32, 27, 6.5, INK, INK, 1.5)
        + stroke("M3 28 H61", LEATHER, 3.6)
        + shape("M61 28 L54 22 V34 Z", STEEL_LIGHT, 1.6)
        + stroke("M8 21 L3 28 L8 35", CREAM, 2.6)
        + stroke("M23 44 L19 52 M41 44 L45 52", STEEL, 2.2)
        + stroke("M28 12 H36", CYAN, 2.0, ' opacity=".7"')
    ),
    "explosive_arrow": (
        shape("M46 12 L51 22 L60 19 L55 29 L62 37 L51 37 L49 48 L40 39 L31 46 L33 35 L24 30 L35 26 Z", AMBER, 2.2)
        + circle(44, 32, 5.5, CREAM)
        + stroke("M8 55 L31 33", LEATHER, 3.6)
        + shape("M31 33 L25 35 L29 39 Z", STEEL, 1.4)
        + stroke("M10 48 L5 58 M15 52 L8 60", CREAM, 2.2)
        + stroke("M14 44 L10 38 M20 48 L24 54", "#f0d54a", 2.2)
    ),
    "starfall": (
        shape("M32 5 L37 19 L52 19 L40 28 L44 44 L32 35 L20 44 L24 28 L12 19 L27 19 Z", PALE_GOLD, 2.4)
        + stroke("M8 9 L20 15 M4 21 L16 25 M57 9 L46 15", "#7fa05f", 3.0)
        + stroke("M8 48 L22 48 L18 57 M30 48 L40 48 L36 57 L46 48 L56 48", "#7fa05f", 2.6)
        + circle(52, 55, 3.0, GOLD)
        + circle(59, 45, 2.2, PALE_GOLD)
    ),
    # ------------------------------------------------------------- Staff
    "spirit_slam": (
        stroke("M28 10 H36 V46 H28 Z", WOOD, 2.0)
        + circle(32, 10, 7.5, CYAN, INK, 2.2)
        + circle(32, 9, 3.0, CREAM, INK, 1.0)
        + stroke("M11 50 C19 42 45 42 53 50", GOLD, 3.6)
        + stroke("M5 57 C20 46 44 46 59 57", CYAN, 3.0)
        + stroke("M20 59 C26 55 38 55 44 59", PURPLE, 2.6)
        + stroke("M15 39 L7 33 M49 39 L57 33", PALE_GOLD, 2.6)
    ),
    "mend": (
        shape("M32 7 C48 15 55 34 44 48 C40 56 24 56 20 48 C9 34 16 15 32 7 Z", GREEN, 2.5)
        + stroke("M32 17 V42 M21 29 H43", CREAM, 5.2)
        + stroke("M32 7 C28 20 28 37 32 51", GREEN_LIGHT, 2.2, ' opacity=".7"')
        + stroke("M8 16 L13 19 M56 16 L51 19 M8 45 L13 43 M56 45 L51 43", PALE_GOLD, 2.2)
    ),
    "aegis": (
        circle(32, 32, 24, "#2f3d7a", INK, 2.8)
        + circle(32, 32, 16, "none", CYAN, 2.4)
        + shape("M32 13 L43 32 L32 51 L21 32 Z", CYAN, 2.0, ' opacity=".9"')
        + stroke("M32 21 V43 M25 32 H39", CREAM, 2.6)
        + stroke("M6 19 L13 23 M58 19 L51 23 M6 46 L13 43 M58 46 L51 43", PALE_GOLD, 2.6)
    ),
    "fireball": (
        shape("M33 35 C21 38 19 47 8 54 C19 54 23 47 27 50 C24 56 16 57 11 61 C27 61 35 51 38 42 Z", ORANGE, 2.0)
        + circle(41, 25, 13, AMBER, INK, 2.6)
        + circle(43, 24, 6.5, CREAM, INK, 1.5)
        + circle(27, 21, 4.0, "#f0d54a", INK, 1.4)
        + stroke("M48 8 L52 15 L58 11 L56 20", AMBER, 2.4)
    ),
    "ice_lance": (
        shape("M59 5 L45 11 L11 50 L17 56 L54 22 L60 7 Z", CYAN, 2.4)
        + stroke("M15 49 L53 16", ICE, 2.6)
        + shape("M11 50 L6 61 L17 56 Z", "#7fb2d9", 1.8)
        + stroke("M6 38 L15 35 M7 51 L15 48 M43 59 L48 50 M53 56 L55 48", "#7fb2d9", 2.4)
        + circle(50, 30, 3.0, ICE, INK, 1.4)
    ),
    "lightning_strike": (
        shape("M10 22 C6 12 16 5 24 10 C28 4 40 6 42 14 C53 12 57 24 48 27 H14 C10 27 8 25 10 22 Z", "#4a5568", 2.4)
        + shape("M35 29 L24 42 H32 L26 58 L45 38 H36 L43 29 Z", "#f0d54a", 2.0)
        + stroke("M9 48 L16 50 M57 46 L50 49 M10 59 H22 M53 59 H43", CYAN, 2.6)
        + stroke("M18 35 L13 39 M48 35 L53 39", PALE_GOLD, 2.2)
    ),
    "arcane_explosion": (
        circle(32, 32, 21, "none", LAVENDER, 2.4)
        + shape("M32 5 L38 24 L59 22 L42 34 L55 53 L36 42 L23 59 L28 40 L5 36 L24 28 Z", PURPLE, 2.2)
        + circle(32, 32, 6.5, PALE_GOLD, INK, 1.6)
        + stroke("M32 12 V17 M12 32 H17 M52 32 H47 M32 52 V47", LAVENDER, 2.2)
    ),
    "arcane_cataclysm": (
        circle(32, 32, 25, "#3a2b6b", INK, 2.8)
        + stroke("M32 32 C36 25 45 26 47 34 C49 45 36 53 26 48 C13 43 12 27 21 17 C30 7 48 10 56 21", LAVENDER, 3.2)
        + stroke("M32 32 C30 28 24 29 23 34 C21 41 30 46 36 42 C43 38 42 28 36 23", CYAN, 2.0, ' opacity=".65"')
        + shape("M32 26 L36 32 L32 38 L28 32 Z", PALE_GOLD, 1.6)
        + stroke("M32 3 V9 M6 32 H12 M52 32 H58 M32 55 V61", GOLD, 2.6)
    ),
    # ------------------------------------------------------------ Dagger
    "shadowstep": (
        shape("M28 11 H42 V33 L52 41 C56 45 54 51 49 51 H24 C21 51 20 47 22 44 L28 38 Z", SHADOW, 2.4)
        + '<path d="M21 45 H53 V52 H21 Z" fill="#241a0f"/>'
        + stroke("M6 21 C12 15 17 23 23 17 M4 32 C10 27 15 34 21 29 M6 43 C12 38 16 45 21 40", SHADOW_LIGHT, 2.6)
        + circle(11, 13, 2.6, LAVENDER)
        + circle(6, 52, 2.0, SHADOW_LIGHT)
    ),
    "thistle_flurry": (
        stroke("M7 13 L57 51 M7 51 L57 13", STEEL_LIGHT, 3.6)
        + stroke("M11 31 H55 M20 9 L42 55", RED, 3.0, ' opacity=".85"')
        + shape("M32 20 C39 20 43 26 41 34 C39 42 32 49 32 49 C32 49 25 42 23 34 C21 26 25 20 32 20 Z", "#8a5fc4", 2.2)
        + stroke("M32 27 V40", CREAM, 2.2)
        + stroke("M21 27 L14 23 M43 27 L50 23 M24 38 L17 43 M40 38 L47 43", GREEN, 2.6)
    ),
    "smoke_veil": (
        circle(21, 39, 11, "#6a6370", INK, 2.4)
        + circle(38, 30, 14, SMOKE, INK, 2.4)
        + circle(50, 43, 10, "#6a6370", INK, 2.4)
        + circle(30, 47, 9, "#55505c", INK, 2.0)
        + '<path d="M27 30 L34 26 L32 34 Z M41 26 L48 24 L46 32 Z" fill="#f0d59a"/>'
        + stroke("M10 18 C14 13 19 18 23 13 M39 11 C43 6 48 11 52 6", "#b8b2c0", 2.6)
    ),
    "shadow_dash": (
        stroke("M4 22 H20 M2 32 H17 M4 42 H20", CYAN, 2.8)
        + shape("M24 32 L40 20 L38 30 L58 32 L38 34 L40 44 Z", SHADOW_LIGHT, 2.2, ' opacity=".55" transform="translate(4 -10)"')
        + shape("M24 32 L40 20 L38 30 L58 32 L38 34 L40 44 Z", SHADOW_LIGHT, 2.2, ' opacity=".55" transform="translate(3 11)"')
        + shape("M22 32 L40 20 L37 30 L58 32 L37 34 L40 44 Z", SHADOW, 2.4)
        + stroke("M42 27 L54 32 L42 37", RED, 2.2)
        + circle(30, 32, 2.6, LAVENDER)
    ),
    "twin_strike": (
        stroke("M9 55 L55 9", STEEL, 5.2)
        + stroke("M15 49 L49 15", STEEL_LIGHT, 1.6)
        + stroke("M18 37 L27 46", GOLD, 4.0)
        + stroke("M9 55 L5 59", LEATHER, 5.0)
        + stroke("M55 55 L9 9", STEEL, 5.2)
        + stroke("M49 49 L15 15", STEEL_LIGHT, 1.6)
        + stroke("M46 37 L37 46", GOLD, 4.0)
        + stroke("M55 55 L59 59", LEATHER, 5.0)
        + circle(32, 32, 3.2, RED)
    ),
    "fan_of_knives": (
        "".join(
            stroke(d, STEEL, 4.2)
            for d in ("M32 52 L32 9", "M32 52 L49 13", "M32 52 L15 13", "M32 52 L57 26", "M32 52 L7 26")
        )
        + "".join(
            stroke(d, GOLD, 3.4)
            for d in (
                "M26 41 L38 41",
                "M41 45 L49 36",
                "M23 45 L15 36",
                "M46 49 L52 44",
                "M18 49 L12 44",
            )
        )
        + circle(32, 52, 5.5, RED, INK, 2.2)
        + circle(32, 52, 2.0, PALE_GOLD, INK, 1.0)
    ),
    "poison_blade": (
        shape("M32 5 L38 19 V36 H26 V19 Z", STEEL, 2.2)
        + stroke("M19 37 H45", GOLD, 4.6)
        + stroke("M32 39 V55", LEATHER, 5.0)
        + circle(32, 56, 4.0, GOLD)
        + shape("M14 22 C18 28 18 35 14 37 C10 35 10 28 14 22 Z", TOXIC, 1.8)
        + shape("M49 13 C54 21 54 28 49 31 C44 28 44 21 49 13 Z", TOXIC, 1.8)
        + circle(50, 47, 5.0, TOXIC, INK, 1.8)
        + stroke("M40 24 C46 26 48 28 49 31", TOXIC, 2.0)
    ),
    "thousand_shadows": (
        "".join(
            stroke(d, "#3a3340", 4.2)
            for d in (
                "M32 3 V15", "M10 9 L18 19", "M54 9 L46 19", "M3 32 H15", "M61 32 H49",
                "M10 55 L18 45", "M54 55 L46 45", "M24 59 L28 49", "M40 59 L36 49",
            )
        )
        + shape("M13 32 C14 21 24 21 32 21 C40 21 50 21 51 32 C50 43 40 43 32 43 C24 43 14 43 13 32 Z", RED, 2.4)
        + circle(32, 32, 6.0, PALE_GOLD, INK, 1.8)
        + stroke("M32 32 V35", INK, 2.0)
    ),
    # ----------------------------------------------------------- Kitsune
    "foxfire": (
        shape("M32 5 C40 15 51 22 48 37 C46 50 39 58 32 58 C25 58 18 50 16 37 C13 22 24 15 32 5 Z", AMBER, 2.5)
        + shape("M32 19 C38 25 42 29 40 39 C39 47 35 51 32 51 C29 51 25 47 24 39 C22 29 26 25 32 19 Z", CREAM, 1.6)
        + stroke("M25 35 L29 37 M39 35 L35 37", INK, 2.4)
        + '<path d="M32 42 L29 46 H35 Z" fill="#e06a3a"/>'
        + stroke("M10 20 L14 24 M54 20 L50 24", PALE_GOLD, 2.2)
    ),
    "spirit_mend": (
        shape("M32 7 C42 19 51 27 47 42 C44 52 38 57 32 57 C26 57 19 51 16 41 C13 27 23 19 32 7 Z", ORANGE, 2.4)
        + stroke("M32 24 V46 M21 35 H43", CREAM, 5.2)
        + stroke("M52 11 L57 16 L52 21", GOLD, 2.6)
        + stroke("M10 15 C15 12 18 17 13 22", GOLD, 2.6)
        + circle(51, 47, 2.6, PALE_GOLD)
    ),
    "fox_recall": (
        stroke("M10 16 H54 M14 9 H50", ORANGE, 5.2)
        + stroke("M18 16 V55 M46 16 V55", ORANGE, 5.2)
        + stroke("M22 25 H42", RED, 3.2)
        + stroke("M12 44 C10 57 53 59 54 43", GOLD, 3.4)
        + shape("M55 36 L60 46 L48 45 Z", GOLD, 1.6)
        + stroke("M28 36 C32 32 36 32 40 36", CREAM, 2.2)
    ),
    "foxfire_bolt": (
        shape("M37 28 C28 34 21 36 7 53 C22 48 28 47 34 41 C32 49 24 53 15 59 C34 59 46 45 48 31 Z", ORANGE, 2.2)
        + circle(47, 21, 11.5, AMBER, INK, 2.4)
        + circle(49, 20, 5.8, CREAM, INK, 1.5)
        + stroke("M52 6 L57 10 M58 20 H62 M53 33 L57 31", GOLD, 2.6)
        + stroke("M20 26 L28 30 M14 34 L20 36", CYAN, 2.4)
    ),
    "fox_dash": (
        shape("M57 12 C44 8 35 15 33 26 C31 36 23 40 12 39 C18 48 31 49 40 42 C49 35 55 27 57 12 Z", ORANGE, 2.4)
        + stroke("M54 15 C46 15 40 19 37 27", CREAM, 3.2)
        + stroke("M4 50 H33 M8 59 H27 M20 31 H32", CYAN, 3.0)
        + circle(44, 34, 2.4, CREAM, INK, 1.0)
    ),
    "illusion_clone": (
        '<g opacity=".4" transform="translate(11 7)">'
        + shape("M18 24 L14 12 L26 18 C31 16 37 16 42 18 L54 12 L50 25 L52 37 L44 51 L32 55 L20 51 L12 37 Z", PALE_GOLD, 2.4)
        + "</g>"
        + shape("M20 23 L15 10 L28 17 C32 15 36 15 40 17 L53 10 L48 24 L50 37 L42 50 L30 54 L18 50 L10 37 Z", CREAM, 2.4)
        + stroke("M21 33 L28 35 M45 33 L38 35", INK, 2.4)
        + shape("M33 41 L29 46 H37 Z", ORANGE, 1.2)
        + stroke("M24 25 L29 32 M41 25 L36 32", ORANGE, 2.2)
    ),
    "spirit_orbs": (
        circle(32, 32, 11, "#3a2b6b", INK, 2.2)
        + circle(32, 32, 4.5, LAVENDER, INK, 1.4)
        + '<path d="M15 43 C9 31 16 15 32 12" fill="none" stroke="#f0d59a" stroke-width="2" stroke-dasharray="3 4"/>'
        + '<path d="M49 21 C55 33 48 49 32 52" fill="none" stroke="#f0d59a" stroke-width="2" stroke-dasharray="3 4"/>'
        + circle(13, 43, 7.5, CYAN, INK, 2.2)
        + circle(51, 21, 7.5, ORANGE, INK, 2.2)
        + circle(32, 55, 6.5, GOLD, INK, 2.2)
        + circle(11, 41, 2.4, CREAM, INK, 0.8)
        + circle(49, 19, 2.4, CREAM, INK, 0.8)
        + circle(30, 53, 2.2, CREAM, INK, 0.8)
    ),
    "nine_tail_requiem": (
        build_nine_tails()
        + shape("M21 29 L17 18 L28 24 C31 23 33 23 36 24 L47 18 L43 29 L45 42 L32 51 L19 42 Z", CREAM, 2.5)
        + stroke("M24 33 L29 35 M40 33 L35 35", INK, 2.4)
        + shape("M32 41 L29 46 H35 Z", RED, 1.2)
        + stroke("M23 26 L28 32 M41 26 L36 32", ORANGE, 2.2)
    ),
    # ------------------------------------------------------------- Sword (expanded)
    "rampart_bash": (
        stroke("M6 18 L13 23 M4 32 L12 32 M7 46 L14 41 M58 18 L51 23 M60 32 L52 32 M57 46 L50 41", GOLD, 3.4)
        + shape("M22 9 L42 14 V29 C42 42 34 51 32 53 C30 51 22 42 22 29 Z", STEEL_BLUE, 2.6)
        + stroke("M23 16 L41 20 V29 C41 39 35 46 32 49", PALE_GOLD, 2.2)
        + stroke("M32 19 V40", PALE_GOLD, 4.0)
        + shape("M22 26 L15 31 L21 36 L22 33 Z", CREAM, 1.8)
        + stroke("M44 50 L52 55 M20 50 L12 55", STEEL_LIGHT, 3.0)
    ),
    "skewer_lunge": (
        stroke("M4 22 H20 M2 32 H18 M5 42 H21", PALE_GOLD, 2.6)
        + shape("M8 32 L24 27 L52 29 L61 32 L52 35 L24 37 Z", STEEL, 2.4)
        + stroke("M10 32 H58", STEEL_LIGHT, 2.0)
        + shape("M24 27 L18 32 L24 37 L28 32 Z", GOLD, 2.0)
        + circle(43, 22, 4.6, RED, INK, 1.8)
        + stroke("M46 20 C52 17 57 19 60 24 M43 18 C45 13 51 11 57 13", ORANGE, 2.4)
    ),
    "sunforged_crescent": (
        circle(18, 44, 9, AMBER, INK, 2.2)
        + stroke("M18 29 V25 M18 59 V63 M3 44 H-1 M33 44 H37 M7 33 L4 30 M29 55 L32 58", PALE_GOLD, 2.4)
        + stroke("M24 40 C34 10 56 10 60 30", GOLD, 5.0)
        + stroke("M28 46 C40 22 56 22 60 38", AMBER, 4.2)
        + stroke("M34 52 C44 34 54 34 58 46", ORANGE, 3.4)
        + stroke("M24 40 C34 10 56 10 60 30", CREAM, 1.8)
    ),
    # ------------------------------------------------------------- Bow (expanded)
    "hamstring_shot": (
        stroke("M6 12 C22 10 36 20 41 36", WOOD, 4.2)
        + stroke("M6 12 L44 38", STEEL_LIGHT, 1.8)
        + shape("M40 33 L61 46 L44 41 L38 40 Z", STEEL, 2.0)
        + stroke("M47 43 L58 49", GOLD, 2.6)
        + stroke("M16 50 C22 42 34 44 36 53 C37 58 32 60 28 57 C24 54 28 49 33 50", GREEN, 3.6)
        + circle(18, 52, 4.0, FOREST, INK, 1.8)
        + stroke("M24 59 L28 62 M38 57 L43 60", GREEN_LIGHT, 2.2)
    ),
    "ricochet_shot": (
        circle(12, 46, 5.5, STEEL_BLUE, INK, 2.2)
        + circle(33, 20, 5.5, FOREST, INK, 2.2)
        + circle(52, 45, 5.5, RED, INK, 2.2)
        + stroke("M15 42 L30 24 L36 24 L49 41", CREAM, 3.0, ' stroke-dasharray="4 3"')
        + shape("M46 38 L60 48 L50 47 L45 44 Z", STEEL, 2.0)
        + stroke("M8 40 L4 34 M36 14 L40 8 M56 39 L61 34", GOLD, 2.6)
    ),
    "hawks_dive": (
        stroke("M8 52 C20 44 30 46 38 52", CYAN, 2.8, ' stroke-dasharray="3 4"')
        + shape("M32 10 L38 24 L52 16 L45 34 L57 40 L40 41 L33 55 L29 41 L13 42 L24 33 L17 20 L29 25 Z", AMBER, 2.6)
        + shape("M32 22 L37 30 L32 42 L27 30 Z", CREAM, 1.8)
        + shape("M32 42 L37 45 L32 52 L27 45 Z", GOLD, 1.6)
        + stroke("M26 27 L30 29 M38 27 L34 29", INK, 2.2)
        + stroke("M42 47 L50 52 M22 47 L14 52", PALE_GOLD, 2.4)
    ),
    # ------------------------------------------------------------- Staff (expanded)
    "rime_nova": (
        stroke("M32 22 L38 34 L32 46 L26 34 Z", ICE, 2.2)
        + stroke("M32 27 V41 M28 34 H36", CYAN, 1.8)
        + shape("M11 32 L17 14 L23 32 Z", CYAN, 2.0)
        + shape("M25 30 L32 6 L39 30 Z", ICE, 2.0)
        + shape("M41 32 L47 14 L53 32 Z", CYAN, 2.0)
        + shape("M4 44 L12 30 L18 44 Z", STEEL_BLUE, 2.0)
        + shape("M46 44 L52 30 L60 44 Z", STEEL_BLUE, 2.0)
        + stroke("M8 52 C16 57 48 57 56 52", PALE_GOLD, 3.0)
        + stroke("M14 50 L10 46 M50 50 L54 46", ICE, 2.2)
    ),
    "cinder_wall": (
        stroke("M6 56 H58", LEATHER, 4.0)
        + shape("M15 54 C7 42 15 36 16 26 C21 32 21 36 22 40 C24 32 28 30 28 20 C34 28 34 38 29 46 C34 42 38 42 40 36 C42 46 35 52 34 54 Z", ORANGE, 2.2)
        + shape("M19 54 C16 47 20 43 22 38 C26 44 28 48 26 54 Z", CREAM, 1.6)
        + shape("M39 54 C35 46 41 40 43 31 C47 37 46 42 46 45 C49 40 52 38 52 30 C58 39 55 48 50 54 Z", AMBER, 2.2)
        + shape("M44 54 C42 48 46 45 47 41 C51 46 51 51 49 54 Z", CREAM, 1.5)
        + stroke("M9 44 C5 38 10 34 11 28", RED, 2.6)
        + stroke("M56 46 C61 41 57 36 58 31", RED, 2.6)
    ),
    "chain_tempest": (
        shape("M26 4 L40 4 L32 22 L44 22 L24 58 L29 32 L17 32 Z", ICE, 2.6)
        + stroke("M32 8 L28 22 M37 22 L29 44", CYAN, 1.8)
        + circle(12, 20, 5.0, STEEL_BLUE, INK, 2.0)
        + circle(52, 44, 5.0, STEEL_BLUE, INK, 2.0)
        + circle(14, 50, 4.2, INDIGO, INK, 2.0)
        + stroke("M17 22 L24 26 M46 40 L40 36 M18 48 L25 42", PALE_GOLD, 2.8, ' stroke-dasharray="3 3"')
        + stroke("M7 16 L4 12 M57 48 L60 52", CYAN, 2.2)
    ),
    # ------------------------------------------------------------- Dagger (expanded)
    "venom_mist": (
        shape("M26 10 H38 V18 C38 21 43 22 46 28 L51 42 C53 52 44 58 32 58 C20 58 11 52 13 42 L18 28 C21 22 26 21 26 18 Z", TOXIC, 2.6)
        + shape("M27 10 H37 V16 H27 Z", WOOD, 2.0)
        + shape("M20 38 C24 34 28 40 32 36 C36 32 40 38 45 35 C46 46 42 52 32 53 C22 52 18 47 20 38 Z", GREEN, 2.0)
        + circle(25, 43, 3.0, CREAM, INK, 1.2)
        + circle(36, 39, 2.4, CREAM, INK, 1.2)
        + circle(38, 48, 2.8, CREAM, INK, 1.2)
        + circle(54, 24, 3.4, GREEN_LIGHT, INK, 1.6)
        + circle(8, 32, 2.6, GREEN_LIGHT, INK, 1.4)
    ),
    "eviscerate": (
        stroke("M8 10 L56 54", INK, 8.0)
        + stroke("M8 10 L56 54", RED, 4.6)
        + stroke("M10 12 L44 40", CREAM, 1.6)
        + stroke("M56 10 L8 54", INK, 8.0)
        + stroke("M56 10 L8 54", RED, 4.6)
        + stroke("M54 12 L20 40", CREAM, 1.6)
        + shape("M30 30 L38 28 L40 36 L32 38 Z", STEEL_LIGHT, 1.8)
        + circle(14, 26, 2.6, RED, INK, 1.2)
        + circle(51, 26, 2.2, RED, INK, 1.2)
        + circle(32, 58, 2.8, RED, INK, 1.2)
    ),
    "coup_de_grace": (
        circle(32, 34, 22, "none", SHADOW_LIGHT, 2.4)
        + stroke("M32 6 V14 M32 54 V62 M4 34 H12 M52 34 H60", SHADOW_LIGHT, 2.2)
        + shape("M32 8 L38 22 L35 24 V36 L32 40 L29 36 V24 L26 22 Z", STEEL_LIGHT, 2.2)
        + shape("M22 36 H42 V40 H22 Z", RED, 2.0)
        + shape("M29 40 H35 V50 H29 Z", RED, 2.0)
        + shape("M32 50 L36 57 L32 62 L28 57 Z", RED, 2.0)
        + shape("M9 26 L16 20 L18 30 L12 34 Z", SHADOW, 2.0)
        + shape("M55 26 L48 20 L46 30 L52 34 Z", SHADOW, 2.0)
    ),
    # ------------------------------------------------------------- Kitsune (expanded)
    "fox_ward": (
        '<circle cx="32" cy="32" r="24" fill="none" stroke="#241a0f" stroke-width="6"/>'
        + '<circle cx="32" cy="32" r="24" fill="none" stroke="#9fd0a0" stroke-width="3"/>'
        + shape("M32 16 L44 28 L38 46 H26 L20 28 Z", CREAM, 2.2)
        + shape("M32 22 L38 29 L32 40 L26 29 Z", GOLD, 1.8)
        + shape("M8 22 C4 28 6 34 10 38 C10 32 14 28 14 22 Z", ORANGE, 1.8)
        + shape("M56 22 C60 28 58 34 54 38 C54 32 50 28 50 22 Z", ORANGE, 1.8)
        + shape("M32 4 C28 9 29 14 32 17 C35 14 36 9 32 4 Z", ORANGE, 1.8)
        + circle(32, 30, 2.6, CYAN, INK, 1.0)
        + stroke("M14 46 C22 54 42 54 50 46", GREEN, 2.8)
    ),
    "soul_lantern": (
        stroke("M32 3 V10", WOOD, 3.0)
        + stroke("M20 12 H44", WOOD, 4.0)
        + shape("M22 14 H42 C48 22 48 36 42 44 H22 C16 36 16 22 22 14 Z", "#f08a5c", 2.4)
        + stroke("M26 15 C23 24 23 36 26 43 M32 15 V43 M38 15 C41 24 41 36 38 43", AMBER, 2.0)
        + shape("M32 22 C27 28 28 35 32 39 C36 35 37 28 32 22 Z", CREAM, 1.6)
        + stroke("M21 45 H43", WOOD, 4.0)
        + stroke("M32 46 V56 M29 56 H35 M30 59 L32 62 L34 59", RED, 3.0)
        + stroke("M8 22 L4 18 M8 36 H3 M56 22 L60 18 M56 36 H61", PALE_GOLD, 2.4)
    ),
    "kitsune_hex": (
        shape("M22 8 H42 V50 L32 56 L22 50 Z", CREAM, 2.4)
        + stroke("M26 14 H38 M26 20 H38", RED, 2.4)
        + shape("M25 26 L30 24 L28 28 L38 26 L35 31 L39 35 L31 34 L29 40 L27 35 L21 33 L25 30 Z", PURPLE, 1.8)
        + stroke("M26 43 H38 M32 41 V48", RED, 2.2)
        + shape("M32 56 C27 51 29 47 32 44 C35 47 37 51 32 56 Z", LAVENDER, 1.6)
        + shape("M9 16 C5 22 8 28 12 32 C12 26 15 22 15 16 Z", LAVENDER, 1.8)
        + shape("M55 16 C59 22 56 28 52 32 C52 26 49 22 49 16 Z", LAVENDER, 1.8)
        + circle(32, 34, 2.2, LAVENDER, INK, 1.0)
        + circle(10, 46, 3.0, PURPLE, INK, 1.4)
        + circle(54, 46, 3.0, PURPLE, INK, 1.4)
    ),
}


def main() -> None:
    OUT.mkdir(parents=True, exist_ok=True)
    for skill_id, body in ICONS.items():
        path = OUT / f"{skill_id}.svg"
        path.write_text(svg(body), encoding="utf-8")
    print(f"wrote {len(ICONS)} skill icons to {OUT}")


if __name__ == "__main__":
    main()
