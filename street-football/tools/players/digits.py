"""The numbers of the shirts: digits.png, ten cells of 128 x 192, white on black.

    python3 tools/players/digits.py <a bold condensed font> <out.png>   (Pillow)

Made with Inter Display Black (SIL Open Font License), drawn narrower, as numbers on football shirts are."""
import sys

from PIL import Image, ImageDraw, ImageFont

WIDE, HIGH, BIG = 128, 192, 4


def main(font, out):
    sheet = Image.new("L", (WIDE * 10, HIGH))
    face = ImageFont.truetype(font, HIGH * BIG)
    for digit in range(10):
        left, top, right, bottom = face.getbbox(str(digit))
        one = Image.new("L", (right - left, bottom - top))
        ImageDraw.Draw(one).text((-left, -top), str(digit), font=face, fill=255)
        # All as tall as each other; the 1 keeps its own width.
        wide = round(min(1, (right - left) / (face.getbbox("8")[2] - face.getbbox("8")[0])) * (WIDE - 22))
        sheet.paste(one.resize((wide, HIGH - 12), Image.LANCZOS), (digit * WIDE + (WIDE - wide) // 2, 6))
    sheet.save(out)


if __name__ == "__main__":
    main(*sys.argv[1:3])
