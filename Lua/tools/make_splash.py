#!/usr/bin/env python3
"""Logo de apertura (assets/splash/splash.png) con el retrato de Lua. Determinista."""
import os, random
from PIL import Image, ImageDraw, ImageFont, ImageFilter, ImageChops
ROOT = os.path.join(os.path.dirname(os.path.abspath(__file__)), "..")
os.chdir(ROOT)
random.seed(7)
W, H = 1920, 1080
bg = Image.new("RGB", (W, H), (11, 13, 25))
d = ImageDraw.Draw(bg)
for y in range(H):
    k = y / H
    d.line([(0, y), (W, y)], fill=(int(11 + 10 * (1 - k)), int(13 + 10 * (1 - k)), int(25 + 18 * (1 - k))))
for _ in range(260):
    x, y = random.randrange(W), random.randrange(int(H * 0.7))
    a = random.randint(70, 200)
    d.point((x, y), fill=(a, a, min(255, a + 30)))
glow = Image.new("RGB", (W, H), (0, 0, 0))
ImageDraw.Draw(glow).ellipse([W / 2 - 420, H / 2 - 300, W / 2 + 420, H / 2 + 260], fill=(120, 80, 30))
bg = ImageChops.add(bg, glow.filter(ImageFilter.GaussianBlur(160)))
d = ImageDraw.Draw(bg)
for _ in range(36):
    x = random.randrange(-40, W + 40); h = random.randint(120, 300); w = random.randint(50, 110)
    d.polygon([(x, H), (x + w // 2, H - h), (x + w, H)], fill=(7, 9, 18))
lua = Image.open("assets/sprites/portrait_lua.png").convert("RGBA").resize((320, 320), Image.NEAREST)
bg.paste(lua, (int(W / 2 - 160), int(H * 0.20)), lua)
font = ImageFont.truetype("assets/fonts/PressStart2P-Regular.ttf", 150)
sub = ImageFont.truetype("assets/fonts/Silkscreen-Bold.ttf", 64)
tiny = ImageFont.truetype("assets/fonts/Silkscreen-Regular.ttf", 40)
def center(text, f, y, fill):
    w = d.textbbox((0, 0), text, font=f)[2]
    d.text((W / 2 - w / 2 + 6, y + 6), text, font=f, fill=(40, 25, 10))
    d.text((W / 2 - w / 2, y), text, font=f, fill=fill)
center("LUA", font, 640, (255, 205, 120))
center("Y LA ÚLTIMA CHISPA", sub, 835, (220, 226, 246))
center("UN CUENTO DE CENIZA Y LUZ", tiny, 925, (143, 155, 192))
os.makedirs("assets/splash", exist_ok=True)
bg.save("assets/splash/splash.png")
print("splash ok")
