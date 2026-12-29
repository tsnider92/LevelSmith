"""Draws media/whats-new.png for the CurseForge page from media/whats-new.txt. Needs Pillow."""
from pathlib import Path

from PIL import Image, ImageDraw, ImageFont

HERE = Path(__file__).parent
MEDIA = HERE.parent.parent / "media"
SHOWN, WIDTH, TOP, ROW, PAD = 6, 1600, 190, 104, 70
LONGEST = 60
BACK, LINE, WHITE, SOFT, OLDER, NEWEST = "#17191c", "#33373c", "#f4f1ea", "#a3a39c", "#d9d4c7", "#ffb52e"


def font(weight, size):
    return ImageFont.truetype(str(HERE / f"FiraSans-{weight}.ttf"), size)


def rows():
    out = []
    for line in (MEDIA / "whats-new.txt").read_text(encoding="utf-8").splitlines():
        if line.strip() and not line.startswith("#"):
            version, date, text = (part.strip() for part in line.split("|"))
            if len(text) > LONGEST:
                raise SystemExit(f"{version}: {len(text)} characters, at most {LONGEST}")
            out.append((version, date, text))
    if out != sorted(out, key=lambda r: [int(n) for n in r[0].split(".")], reverse=True):
        raise SystemExit("the newest version goes first")
    return out[:SHOWN]


def main():
    lines = rows()
    img = Image.new("RGB", (WIDTH, TOP + ROW * len(lines) + 40), BACK)
    d = ImageDraw.Draw(img)
    d.rectangle((0, 0, 11, img.height), fill=NEWEST)
    d.text((PAD, 52), "What's new", font=font(800, 76), fill=WHITE)
    d.text((WIDTH - PAD, 92), "Free updates for WoW Forever", font=font(600, 36), fill=SOFT, anchor="ra")
    for i, (version, date, text) in enumerate(lines):
        y = TOP + i * ROW
        mid = y + ROW // 2
        d.line((PAD, y, WIDTH - PAD, y), fill=LINE, width=3)
        d.text((PAD, mid), version, font=font(800, 42), fill=NEWEST if i == 0 else OLDER, anchor="lm")
        d.text((PAD + 165, mid), date, font=font(600, 34), fill=SOFT, anchor="lm")
        d.text((PAD + 315, mid), text, font=font(600, 41), fill=WHITE, anchor="lm")
    img.save(MEDIA / "whats-new.png")


if __name__ == "__main__":
    main()
