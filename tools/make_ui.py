"""White icons of the interface (assets/ui/*.png), the app icon and the menu pictures out of the concept art."""
import os, math
from PIL import Image, ImageDraw, ImageFilter, ImageFont
os.chdir(os.path.join(os.path.dirname(os.path.abspath(__file__)), "..")); S = 512; W = (255, 246, 236, 255)
def new(): im = Image.new("RGBA", (S, S), (0, 0, 0, 0)); return im, ImageDraw.Draw(im)
def save(im, n, size=128): im.resize((size, size), Image.LANCZOS).save(f"assets/ui/{n}.png")
def line(d, p, w=44, c=W): d.line(p, fill=c, width=w, joint="curve"); [d.ellipse((x - w / 2, y - w / 2, x + w / 2, y + w / 2), fill=c) for x, y in p]
im, d = new(); d.polygon([(256, 40), (440, 150), (470, 330), (300, 470), (90, 420), (40, 230), (120, 90)], fill=(176, 88, 52, 255)); d.polygon([(256, 40), (440, 150), (290, 220), (120, 90)], fill=(255, 176, 110, 255)); d.polygon([(290, 220), (440, 150), (470, 330), (300, 470)], fill=(130, 58, 34, 255)); line(d, [(110, 210), (190, 290), (170, 380)], 26, (255, 150, 50, 255)); save(im, "iron")
im, d = new()
for x, w, t, b in ((150, 60, 170, 440), (370, 66, 130, 450), (256, 90, 30, 480)):
    d.polygon([(x, t), (x + w, t + 110), (x + w * .8, b), (x - w * .8, b), (x - w, t + 110)], fill=(120, 190, 240, 255)); d.polygon([(x, t), (x - w, t + 110), (x - w * .8, b), (x - w * .1, b), (x, t + 130)], fill=(214, 240, 255, 255))
save(im, "ice")
im, d = new(); d.polygon([(300, 20), (90, 290), (230, 290), (190, 492), (420, 200), (280, 200)], fill=(255, 224, 90, 255)); save(im, "energy")
im, d = new()                                                                         # attack-move: crossed swords -> an arrow through a target
d.ellipse((60, 60, 452, 452), outline=W, width=40); [d.line(p, fill=W, width=40) for p in (((256, 10), (256, 130)), ((256, 382), (256, 502)), ((10, 256), (130, 256)), ((382, 256), (502, 256)))]; d.ellipse((216, 216, 296, 296), fill=W); save(im, "attack")
im, d = new(); pts = [(256 + 230 * math.cos(math.pi / 8 + i * math.pi / 4), 256 + 230 * math.sin(math.pi / 8 + i * math.pi / 4)) for i in range(8)]; d.polygon(pts, fill=W); d.rounded_rectangle((165, 165, 347, 347), 20, fill=(0, 0, 0, 0)); save(im, "stop")
def man(d, x, y, k, c=W): d.ellipse((x - 46 * k, y - 150 * k, x + 46 * k, y - 58 * k), fill=c); d.rounded_rectangle((x - 78 * k, y - 44 * k, x + 78 * k, y + 130 * k), int(50 * k), fill=c)
im, d = new(); man(d, 120, 270, .95, (255, 220, 190, 230)); man(d, 392, 270, .95, (255, 220, 190, 230)); d.rounded_rectangle((150, 90, 362, 470), 60, fill=(0, 0, 0, 0)); man(d, 256, 300, 1.25); save(im, "army")
im, d = new(); line(d, [(120, 440), (330, 200)], 54); d.arc((90, 20, 470, 400), 205, 335, fill=W, width=62); d.ellipse((330, 330, 490, 490), fill=(255, 176, 80, 255)); f = ImageFont.truetype("assets/fonts/RussoOne-Regular.ttf", 130); d.text((410, 410), "z", font=f, anchor="mm", fill=(60, 26, 12, 255)); save(im, "worker")
im, d = new(); line(d, [(110, 110), (402, 402)], 70); line(d, [(402, 110), (110, 402)], 70); save(im, "cross")
im, d = new(); line(d, [(80, 270), (210, 400), (440, 120)], 74); save(im, "check")
im, d = new(); d.rounded_rectangle((60, 60, 452, 452), 40, outline=W, width=34); [d.line((x, 40, x, 90), fill=(0, 0, 0, 0), width=70) or d.line((x, 422, x, 472), fill=(0, 0, 0, 0), width=70) or d.line((40, x, 90, x), fill=(0, 0, 0, 0), width=70) or d.line((422, x, 472, x), fill=(0, 0, 0, 0), width=70) for x in (256,)]; line(d, [(160, 160), (352, 352)], 46); line(d, [(352, 160), (160, 352)], 46); save(im, "deselect")
im, d = new(); d.polygon([(256, 40), (480, 230), (420, 230), (420, 460), (92, 460), (92, 230), (32, 230)], fill=W); d.rectangle((226, 250, 286, 400), fill=(0, 0, 0, 0)); d.rectangle((181, 295, 331, 355), fill=(0, 0, 0, 0)); save(im, "build")
im, d = new(); [d.rounded_rectangle((70, y, 442, y + 64), 30, fill=W) for y in (100, 224, 348)]; save(im, "menu")
im, d = new(); d.polygon([(150, 70), (440, 256), (150, 442)], fill=W); save(im, "play")
im, d = new(); [d.polygon([(256 + r * math.cos(a), 256 + r * math.sin(a)) for r, a in ((150, t - .32), (236, t - .16), (236, t + .16), (150, t + .32))], fill=W) for t in [i * math.pi / 4 for i in range(8)]]; d.ellipse((90, 90, 422, 422), fill=W); d.ellipse((186, 186, 326, 326), fill=(0, 0, 0, 0)); save(im, "gear")
im, d = new(); d.rounded_rectangle((70, 60, 300, 452), 30, outline=W, width=44); d.rectangle((260, 190, 330, 322), fill=(0, 0, 0, 0)); line(d, [(210, 256), (450, 256)], 46); line(d, [(370, 176), (450, 256), (370, 336)], 46); save(im, "exit")
im, d = new(); d.ellipse((40, 40, 472, 472), outline=W, width=42); d.text((256, 268), "?", font=ImageFont.truetype("assets/fonts/RussoOne-Regular.ttf", 330), anchor="mm", fill=W); save(im, "help")
c = Image.open("concept/sheets/craters.png").convert("RGB"); c.resize((1440, 960), Image.LANCZOS).save("assets/ui/menu_bg.jpg", quality=86)
ic = c.crop((110, 110, 440, 440)).resize((512, 512), Image.LANCZOS); m = Image.new("L", (2048, 2048), 0); ImageDraw.Draw(m).rounded_rectangle((0, 0, 2047, 2047), 420, fill=255); ic.putalpha(m.resize((512, 512), Image.LANCZOS)); ic.save("assets/ui/icon.png")
c.crop((110, 110, 440, 440)).resize((432, 432), Image.LANCZOS).save("assets/ui/icon_back.png")
q = Image.new("RGB", (128 * 9, 256), (80, 40, 25))
for i, n in enumerate("iron ice energy attack stop army worker cross check deselect build menu play gear exit help icon".split()): a = Image.open(f"assets/ui/{n}.png").resize((128, 128)); q.paste(a, (i % 9 * 128, i // 9 * 128), a)
q.save("renders/ui.png")
