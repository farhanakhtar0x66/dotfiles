# Pre-render every bar icon as a PNG the exact size of its badge, with the glyph's real
# ink centred to 1/8 px (font metrics are unreliable; sketchybar snaps text to whole points).
#   uv run --with pillow --with fonttools python render_icons.py ICON_DIR APP_DIR
import os, sys
from PIL import Image, ImageDraw, ImageFont
from fontTools.ttLib import TTFont

FONTS = os.path.expanduser("~/Library/Fonts")
NERD, BOLD = f"{FONTS}/JetBrainsMonoNerdFont-Regular.ttf", f"{FONTS}/JetBrainsMonoNerdFont-ExtraBold.ttf"
APPF = f"{FONTS}/sketchybar-app-font.ttf"
H, S = 60, 8                     # badge height (30pt @2x), supersampling
STATUS = {
    "cpu": 0xF4BC, "ram": 0xEFC5, "clock": 0xF00F0, "music": 0xF0386, "pause": 0xF03E4,
    "wifi": 0xF0928, "wifi_off": 0xF092D, "vol_high": 0xF057E, "vol_med": 0xF0580,
    "vol_low": 0xF057F, "vol_mute": 0xF075F, "bat_100": 0xF0079, "bat_80": 0xF0080,
    "bat_60": 0xF007E, "bat_40": 0xF007C, "bat_20": 0xF007A, "bat_low": 0xF0083,
    "bat_charging": 0xF0084,
}

def render(font, cp, out, box, width, colour=(0, 0, 0)):
    size = 1280
    canvas = Image.new("L", (size * 3, size * 3))
    ImageDraw.Draw(canvas).text((size, size), chr(cp), font=ImageFont.truetype(font, size), fill=255)
    bbox = canvas.getbbox()
    if not bbox:
        return
    ink = canvas.crop(bbox)
    k = min(box[0] * S / ink.width, box[1] * S / ink.height)
    ink = ink.resize((max(1, round(ink.width * k)), max(1, round(ink.height * k))), Image.LANCZOS)
    big = Image.new("L", (width * S, H * S))
    big.paste(ink, ((width * S - ink.width) // 2, (H * S - ink.height) // 2))
    img = Image.new("RGBA", (width, H), colour + (0,))
    img.putalpha(big.resize((width, H), Image.LANCZOS))
    img.save(out)

def app_glyphs(dst):
    """Map each ':name:' ligature of the app font to a codepoint so PIL can draw it."""
    font = TTFont(APPF)
    rev = {g: c for c, g in font.getBestCmap().items()}
    names = {}
    for lookup in font["GSUB"].table.LookupList.Lookup:
        for sub in lookup.SubTable:
            for first, ligs in getattr(getattr(sub, "ExtSubTable", sub), "ligatures", {}).items():
                for lig in ligs:
                    s = "".join(chr(rev[g]) for g in [first, *lig.Component] if g in rev)
                    if len(s) > 2 and s[0] == s[-1] == ":":
                        names[s[1:-1]] = lig.LigGlyph
    cmap = {0xE000 + i: g for i, g in enumerate(names.values())}
    for t in font["cmap"].tables:
        if t.isUnicode():
            t.cmap.update(cmap)
    font.save(dst)
    return dict(zip(names, cmap))

icons, apps = sys.argv[1], sys.argv[2]
os.makedirs(icons, exist_ok=True); os.makedirs(f"{apps}/small", exist_ok=True)
for name, cp in STATUS.items():                       # 34x30pt status badges
    render(NERD, cp, f"{icons}/{name}.png", (34, 30), 68)
for d in range(1, 10):                                 # 30x30pt workspace numbers
    for tag, col in (("dark", (0, 0, 0)), ("light", (255, 255, 255))):
        render(BOLD, ord(str(d)), f"{icons}/ws_{d}_{tag}.png", (30, 22), 60, col)
tmp = f"{apps}/.appfont.ttf"
for name, cp in app_glyphs(tmp).items():
    render(tmp, cp, f"{apps}/{name}.png", (36, 32), 68)                       # front-app badge
    render(tmp, cp, f"{apps}/small/{name}.png", (32, 32), 52, (255, 255, 255))  # workspace row
os.remove(tmp)
