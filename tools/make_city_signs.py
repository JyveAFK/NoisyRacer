"""Draws the writing on the city's signs, white on black: game/roads/city_signs.png, which CityLook knows the cells of.
Also the names over the shops of a British city: game/roads/shop_signs.png. Everyday words and made-up names only, no real
brands. Run it again to change a word:

    npm pack @fontsource/noto-sans-jp   (Noto Sans JP, SIL Open Font License 1.1), unpacked in FOLDER
    pip install pillow fonttools brotli
    python tools/make_city_signs.py FOLDER/package

    npm pack @fontsource/libre-baskerville   (Libre Baskerville, SIL Open Font License 1.1), and for the shops
    python tools/make_city_signs.py --shops FOLDER/package
"""

import io
import re
import sys
from pathlib import Path

from fontTools.ttLib import TTFont
from PIL import Image, ImageDraw, ImageFont

WIDE = 2048
# 32 upright signs, 16 in a row, 128 x 512 each. The last one is painted on roads.
UPRIGHT = """ラーメン 居酒屋 カラオケ 寿司処 薬局 喫茶店 焼肉 ホテル
珈琲 天ぷら 牛丼 歯科 カメラ 食堂 焼き鳥 麻雀
弁当 酒場 うどん 眼鏡 家具 占い 写真館 学習塾
ソラナミ ネオン坂 ツキカゲ カモメ軒 ハナビ屋 タヌキ湯 クジラ堂 止まれ""".split()
# 32 lying ones, 4 in a row, 512 x 128 each. The last three rows are place names, for the road signs.
LYING = """トビウオ電器|ソラナミ|ネオン坂劇場|ミナト交通
カモメ珈琲|アオゾラ薬局|ハナビ食品|ホシゾラ写真館
ヨルノ書店|マンボウ寿司|ヒカリ通信|クジラ生命
ウミネコ旅行|サンゴ化粧品|ユウヤケ酒造|スズメ文具
ゲームセンター|喫茶店|焼肉ホール|24 OPEN
表参道 Omotesando|原宿 Harajuku|恵比寿 Ebisu|代官山 Daikanyama
台場 Daiba|有明 Ariake|豊洲 Toyosu|晴海 Harumi
東雲 Shinonome|海浜公園 Park|市場前 Market|渋谷 Shibuya""".replace("\n", "|").split("|")

# The shops: 32 names, 4 in a row, 512 x 128 each.
SHOPS = """Thimble & Thistle|Larkspur Books|The Dented Kettle|Finch & Fennel
Ottermole Teas|Puddle Lane Toys|Quill & Blotter|Marrow & Daughters
The Dry Brolly|The Paper Owl|Hobnail Shoes|Tuppence Café
Wigglesby Hats|Tick & Tock Clocks|Bramble Bakery|Fiddlestick Music
Plumduff Puddings|Gasket & Spoke|Moth & Lantern|Saffron Stair
The Tin Drummer|Haddock & Pea|Velveteen Tailors|Magpie Antiques
Nettlebed Chemist|The Map Drawer|Crumpet Corner|Umber & Ash
Fern & Fable|Penny Plain Prints|Sixpenny Sweets|The Daily Crust""".replace("\n", "|").split("|")


class Letters:
    """The font comes in pieces of a hundred letters or so: finds the one that has a letter."""

    def __init__(self, folder: Path):
        self.folder = folder
        self.pieces = []
        for block in re.findall(r"@font-face \{(.*?)\}", (folder / "700.css").read_text(), re.S):
            have = set()
            for part in re.search(r"unicode-range: ([^;]+);", block).group(1).split(","):
                first, _, last = part.strip()[2:].partition("-")
                have |= set(range(int(first, 16), int(last or first, 16) + 1))
            self.pieces.append((re.search(r"files/(\S+?\.woff2)", block).group(1), have))
        self.data = {}

    def font(self, letter: str, size: int) -> ImageFont.FreeTypeFont:
        name = next(name for name, have in self.pieces if ord(letter) in have)
        if name not in self.data:
            font = TTFont(self.folder / "files" / name)
            font.flavor = None
            out = io.BytesIO()
            font.save(out)
            self.data[name] = out.getvalue()
        return ImageFont.truetype(io.BytesIO(self.data[name]), size)

    def draw(self, letter: str, upright: bool) -> Image.Image:
        """One letter, cut out. Some are turned in upright writing."""
        size = 200
        picture = Image.new("L", (size * 2, size * 2))
        ImageDraw.Draw(picture).text((size // 2, size // 4), letter, 255, self.font(letter, size))
        if upright and letter == "ー":
            picture = picture.transpose(Image.Transpose.ROTATE_270)
        return picture.crop(picture.getbbox())


def sign(letters: Letters, text: str, wide: int, high: int, upright: bool) -> Image.Image:
    """Fills a cell with the text, up to a small margin."""
    small = {"ァ", "ィ", "ゥ", "ェ", "ォ", "ッ", "ャ", "ュ", "ョ", "っ", "ゃ", "ゅ", "ょ"}
    full = 200
    boxes = []
    for letter in text:
        if letter == " ":
            boxes.append(Image.new("L", (70, full)))
            continue
        cut = letters.draw(letter, upright)
        latin = ord(letter) < 0x2000
        box = Image.new("L", (cut.width + 14 if latin and not upright else full, full))
        # (Latin letters stand on one line, small kana low.)
        down = full - 20 - cut.height + (45 if letter in "y" else 0) if latin or letter in small else (full - cut.height) // 2
        box.paste(cut, ((box.width - cut.width) // 2, max(down, 0)))
        boxes.append(box)
    if upright:
        strip = Image.new("L", (full, full * len(boxes)))
        for number, box in enumerate(boxes):
            strip.paste(box, (0, number * full))
    else:
        strip = Image.new("L", (sum(box.width for box in boxes), full))
        at = 0
        for box in boxes:
            strip.paste(box, (at, 0))
            at += box.width
    # As big as it goes, but never pulled more than a third out of shape.
    room = (wide - 16, high - 16)
    scale = (room[0] / strip.width, room[1] / strip.height)
    least = min(scale)
    size = (round(strip.width * min(scale[0], least * 1.33)), round(strip.height * min(scale[1], least * 1.33)))
    cell = Image.new("L", (wide, high))
    cell.paste(strip.resize(size, Image.Resampling.LANCZOS), ((wide - size[0]) // 2, (high - size[1]) // 2))
    return cell


def shops(folder: Path) -> None:
    font = TTFont(folder / "files" / "libre-baskerville-latin-700-normal.woff2")
    font.flavor = None
    data = io.BytesIO()
    font.save(data)
    assert len(SHOPS) == 32
    out = Image.new("L", (WIDE, 1024))
    for number, text in enumerate(SHOPS):
        size = 80
        while ImageFont.truetype(io.BytesIO(data.getvalue()), size).getlength(text) > 480:
            size -= 1
        letters = ImageFont.truetype(io.BytesIO(data.getvalue()), size)
        ImageDraw.Draw(out).text((number % 4 * 512 + 256, number // 4 * 128 + 64), text, 255, letters, "mm")
    out.quantize(16).convert("L").save(Path(__file__).parent.parent / "game" / "roads" / "shop_signs.png", optimize=True)


def main() -> None:
    if sys.argv[1] == "--shops":
        shops(Path(sys.argv[2]))
        return
    letters = Letters(Path(sys.argv[1]))
    out = Image.new("L", (WIDE, WIDE))
    assert len(UPRIGHT) == 32 and len(LYING) == 32
    for number, text in enumerate(UPRIGHT):
        out.paste(sign(letters, text, 128, 512, True), (number % 16 * 128, number // 16 * 512))
    for number, text in enumerate(LYING):
        out.paste(sign(letters, text, 512, 128, False), (number % 4 * 512, 1024 + number // 4 * 128))
    out.quantize(16).convert("L").save(Path(__file__).parent.parent / "game" / "roads" / "city_signs.png", optimize=True)


if __name__ == "__main__":
    main()
