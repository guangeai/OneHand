"""生成 OneHand 托盘图标
浅色任务栏用深色图标，深色任务栏用浅色图标；另有暂停态（灰 + 橙色角标）
"""
from PIL import Image, ImageDraw

S = 1024
SIZES = [(16, 16), (24, 24), (32, 32), (48, 48), (64, 64), (128, 128), (256, 256)]


def build(main, detail):
    """主图标：胶囊鼠标 + 三道声波弧 + 滚轮挖空"""
    img = Image.new("RGBA", (S, S), (0, 0, 0, 0))
    d = ImageDraw.Draw(img)

    cx, cy = 334, 430
    for r in (330, 420, 510):
        d.arc([cx - r, cy - r, cx + r, cy + r], start=-52, end=52, fill=main, width=52)

    d.rounded_rectangle([124, 96, 544, 928], radius=210, fill=main)
    d.rounded_rectangle([284, 210, 384, 396], radius=50, fill=detail)

    return img.resize((256, 256), Image.LANCZOS)


def with_pause_badge(icon, outline):
    """在右下角加橙色圆点，表示已暂停"""
    img = icon.copy()
    d = ImageDraw.Draw(img)
    cx, cy, r = 198, 198, 40
    d.ellipse([cx - r - 7, cy - r - 7, cx + r + 7, cy + r + 7], fill=outline)
    d.ellipse([cx - r, cy - r, cx + r, cy + r], fill=(239, 159, 39, 255))
    return img


ACCENT_OUTLINE_LIGHT = (250, 250, 250, 255)
ACCENT_OUTLINE_DARK = (26, 26, 26, 255)

# 正常态
light = build((24, 95, 165, 255), (235, 245, 252, 255))          # 浅色任务栏 -> 深蓝
dark = build((255, 255, 255, 255), (26, 26, 26, 255))            # 深色任务栏 -> 纯白

# 暂停态：整体转灰 + 橙色角标
light_paused = build((122, 127, 135, 255), (232, 234, 237, 255))
dark_paused = build((154, 160, 166, 255), (26, 26, 26, 255))
light_paused = with_pause_badge(light_paused, ACCENT_OUTLINE_LIGHT)
dark_paused = with_pause_badge(dark_paused, ACCENT_OUTLINE_DARK)

for img, name in (
    (light, "icon-light.ico"),
    (dark, "icon-dark.ico"),
    (light_paused, "icon-light-paused.ico"),
    (dark_paused, "icon-dark-paused.ico"),
):
    img.save(name, sizes=SIZES)

light.save("icon.ico", sizes=SIZES)  # 兼容旧路径

# 对比预览：上排正常、下排暂停；左浅右深
W, H = 640, 560
pv = Image.new("RGBA", (W, H), (255, 255, 255, 255))
d = ImageDraw.Draw(pv)
d.rectangle([0, 0, W // 2, H], fill=(245, 246, 248, 255))
d.rectangle([W // 2, 0, W, H], fill=(32, 32, 32, 255))


def paste_row(canvas, icon, x0, y0):
    big = icon.resize((160, 160), Image.LANCZOS)
    canvas.paste(big, (x0, y0), big)
    s32 = icon.resize((32, 32), Image.LANCZOS)
    canvas.paste(s32, (x0 + 172, y0 + 64), s32)
    s16 = icon.resize((16, 16), Image.LANCZOS)
    canvas.paste(s16, (x0 + 214, y0 + 72), s16)


paste_row(pv, light, 20, 30)
paste_row(pv, light_paused, 20, 300)
paste_row(pv, dark, W // 2 + 20, 30)
paste_row(pv, dark_paused, W // 2 + 20, 300)
pv.save("icon-preview.png")
print("ok")
