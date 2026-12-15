"""菜好购 App 图标生成脚本

用途：
    以「品牌绿 + 白色购物袋 + 绿叶」为底图，生成三套图标：
    - pro：底图（无角标）
    - dev：右下角橙色 DEV 角标
    - uat：右下角蓝色 UAT 角标

输出位置：
    1. 1024x1024 母版：assets/icon_src/app_icon_{base,dev,uat}.png
    2. Android：src/main（pro）、src/dev、src/uat 各自 mipmap-*/ic_launcher.png
    3. iOS：Assets.xcassets 下 AppIcon / AppIcon-dev / AppIcon-uat 三个 appiconset

运行方式（需要安装 Pillow）：
    /tmp/iconenv/bin/python tool/generate_app_icons.py
"""

from __future__ import annotations

import json
import math
from pathlib import Path

from PIL import Image, ImageDraw, ImageFilter, ImageFont

# 项目 app 根目录（本脚本位于 app/tool/ 下）
APP_DIR = Path(__file__).resolve().parent.parent
# 母版输出目录
SRC_DIR = APP_DIR / "assets" / "icon_src"
# Android 资源根目录
ANDROID_RES = APP_DIR / "android" / "app" / "src"
# iOS 资源目录
IOS_ASSETS = APP_DIR / "ios" / "Runner" / "Assets.xcassets"
# 鸿蒙 AppScope 与 entry 模块资源目录
OHOS_APP_SCOPE_RES = APP_DIR / "ohos" / "AppScope" / "resources" / "base" / "media"
OHOS_ENTRY_RES = APP_DIR / "ohos" / "entry" / "src" / "main" / "resources" / "base" / "media"

# 设计稿逻辑尺寸（先按此尺寸绘制，再按倍率放大绘制抗锯齿）
CANVAS = 1024
# 超采样倍率：按 2 倍绘制后缩小，边缘更平滑
SCALE = 2

# 品牌主色（与 AppTheme.brandGreen 保持一致）
BRAND_GREEN = (0, 181, 120)
# 背景渐变起点（左上，偏亮）
BG_LIGHT = (26, 205, 146)
# 背景渐变终点（右下，偏深）
BG_DARK = (0, 162, 110)
# 白色
WHITE = (255, 255, 255)
# dev 角标底色（橙色）
DEV_COLOR = (255, 125, 0)
# uat 角标底色（蓝色）
UAT_COLOR = (22, 93, 255)

# 角标文字使用的字体（macOS 系统自带 Arial Bold）
FONT_PATH = "/System/Library/Fonts/Supplemental/Arial Bold.ttf"

# Android 各密度目录与对应图标边长（像素）
# Android 自适应图标前景层尺寸（108dp × 各密度倍率）
ANDROID_FOREGROUND_SIZES = {
    "mipmap-mdpi": 108,
    "mipmap-hdpi": 162,
    "mipmap-xhdpi": 216,
    "mipmap-xxhdpi": 324,
    "mipmap-xxxhdpi": 432,
}

ADAPTIVE_XML = """<?xml version="1.0" encoding="utf-8"?>
<adaptive-icon xmlns:android="http://schemas.android.com/apk/res/android">
    <background android:drawable="@color/ic_launcher_background" />
    <foreground android:drawable="@mipmap/ic_launcher_foreground" />
</adaptive-icon>
"""

BACKGROUND_COLOR_XML = """<?xml version="1.0" encoding="utf-8"?>
<resources>
    <color name="ic_launcher_background">#00B578</color>
</resources>
"""

ANDROID_SIZES = {
    "mipmap-mdpi": 48,
    "mipmap-hdpi": 72,
    "mipmap-xhdpi": 96,
    "mipmap-xxhdpi": 144,
    "mipmap-xxxhdpi": 192,
}


def lerp_color(c1: tuple[int, int, int], c2: tuple[int, int, int], t: float) -> tuple[int, int, int]:
    """按比例 t（0~1）在两个 RGB 颜色之间线性插值。"""
    return (
        round(c1[0] + (c2[0] - c1[0]) * t),
        round(c1[1] + (c2[1] - c1[1]) * t),
        round(c1[2] + (c2[2] - c1[2]) * t),
    )


def make_gradient(size: int) -> Image.Image:
    """生成对角线方向的品牌绿渐变背景图。"""
    # 先用 256x256 小图生成渐变，再放大，避免逐像素循环过慢
    small = Image.new("RGB", (256, 256))
    px = small.load()
    for y in range(256):
        for x in range(256):
            # 左上到右下：x、y 各占一半权重
            t = (x + y) / 510
            px[x, y] = lerp_color(BG_LIGHT, BG_DARK, t)
    return small.resize((size, size), Image.Resampling.BICUBIC)


def leaf_polygon(cx: float, cy: float, half_len: float, half_wid: float, angle_deg: float) -> list[tuple[float, float]]:
    """计算尖头树叶的多边形顶点。

    树叶由两个上下排列、等半径的圆相交而成：两圆交点构成左右两个尖端，
    圆弧分别构成上下两条叶缘，再绕中心旋转 angle_deg 度。
    """
    a = half_len
    b = half_wid
    # 圆心到中心线的距离与圆半径（由交点几何关系推导）
    e = (a * a - b * b) / (2 * b)
    r = e + b
    # 右尖端 / 左尖端相对圆心的张角
    tip = math.atan2(e, a)
    steps = 48
    pts: list[tuple[float, float]] = []

    # 上叶缘：圆心在下方的圆 (0, -e)，从左上尖端顺时针到右上尖端
    for i in range(steps + 1):
        ang = (math.pi - tip) + (tip - (math.pi - tip)) * i / steps
        pts.append((r * math.cos(ang), -e + r * math.sin(ang)))
    # 下叶缘：圆心在上方的圆 (0, +e)，从右下尖端顺时针到左下尖端
    for i in range(steps + 1):
        ang = -tip + (-(math.pi - tip) - (-tip)) * i / steps
        pts.append((r * math.cos(ang), e + r * math.sin(ang)))

    # 旋转并平移到目标位置，同时放大到绘制坐标系
    rad = math.radians(angle_deg)
    cos_a, sin_a = math.cos(rad), math.sin(rad)
    out: list[tuple[float, float]] = []
    for x, y in pts:
        rx = x * cos_a - y * sin_a
        ry = x * sin_a + y * cos_a
        out.append(((cx + rx) * SCALE, (cy + ry) * SCALE))
    return out


def draw_bag(draw: ImageDraw.ImageDraw, s) -> None:
    """在当前画布上绘制白色购物袋、提手、绿叶与叶脉（设计稿坐标）。"""
    # 1. 购物袋提手：白色粗圆弧，两端落在袋身内部（y=420 > 袋身顶边 396）
    handle_box = [s(512 - 132), s(420 - 132), s(512 + 132), s(420 + 132)]
    draw.arc(handle_box, start=180, end=360, fill=WHITE, width=int(s(56)))

    # 2. 购物袋袋身：白色大圆角矩形
    bag_box = [s(256), s(396), s(768), s(836)]
    draw.rounded_rectangle(bag_box, radius=s(100), fill=WHITE)

    # 3. 袋身上的绿叶：品牌绿梭形叶 + 白色叶脉
    leaf_pts = leaf_polygon(cx=512, cy=618, half_len=178, half_wid=68, angle_deg=-42)
    draw.polygon(leaf_pts, fill=BRAND_GREEN)

    # 叶脉：沿叶片长轴方向的白色细线（略偏下，模拟自然叶脉）
    rad = math.radians(-42)
    vx, vy = math.cos(rad), math.sin(rad)
    vein_start = (512 - vx * 104, 618 - vy * 104)
    vein_end = (512 + vx * 92, 618 + vy * 92)
    draw.line(
        [s(vein_start[0]), s(vein_start[1]), s(vein_end[0]), s(vein_end[1])],
        fill=WHITE,
        width=int(s(12)),
    )
    # 叶脉两端圆头
    r = s(6)
    for p in (vein_start, vein_end):
        draw.ellipse([s(p[0]) - r, s(p[1]) - r, s(p[0]) + r, s(p[1]) + r], fill=WHITE)



def draw_base_master() -> Image.Image:
    """绘制 1024x1024 的 pro 底图（无角标）。"""
    size = CANVAS * SCALE
    img = make_gradient(size).convert("RGBA")
    draw = ImageDraw.Draw(img)

    def s(v: float) -> float:
        """设计稿坐标转换为实际绘制坐标。"""
        return v * SCALE

    draw_bag(draw, s)

    # 缩小到 1024 母版尺寸
    return img.resize((CANVAS, CANVAS), Image.Resampling.LANCZOS)


def draw_badge_master(base: Image.Image, text: str, color: tuple[int, int, int]) -> Image.Image:
    """在底图右下角叠加带文字的圆角胶囊角标，返回 1024x1024 母版。"""
    # 在 2 倍画布上绘制，保证角标文字与小尺寸缩放前足够清晰
    size = CANVAS * SCALE
    img = base.resize((size, size), Image.Resampling.LANCZOS).convert("RGBA")

    # 角标几何参数（设计稿坐标）：整体位于 iOS 圆角遮罩安全区内
    left, top, right, bottom = 498, 742, 954, 918
    radius = 88

    def s(v: float) -> float:
        """设计稿坐标转换为实际绘制坐标。"""
        return v * SCALE

    # 先画一层柔和投影，让角标在浅色背景上也能分清边界
    shadow = Image.new("RGBA", (size, size), (0, 0, 0, 0))
    shadow_draw = ImageDraw.Draw(shadow)
    shadow_draw.rounded_rectangle(
        [s(left), s(top + 8), s(right), s(bottom + 8)],
        radius=s(radius),
        fill=(0, 0, 0, 90),
    )
    shadow = shadow.filter(ImageFilter.GaussianBlur(s(10)))
    img = Image.alpha_composite(img, shadow)

    draw = ImageDraw.Draw(img)
    # 白色描边的外层胶囊
    draw.rounded_rectangle(
        [s(left), s(top), s(right), s(bottom)],
        radius=s(radius),
        fill=WHITE,
    )
    # 内层彩色胶囊（四周留出 16 设计像素白边）
    border = 16
    draw.rounded_rectangle(
        [s(left + border), s(top + border), s(right - border), s(bottom - border)],
        radius=s(radius - border),
        fill=color,
    )

    # 居中绘制 DEV / UAT 文字
    font = ImageFont.truetype(FONT_PATH, int(s(94)))
    text_box = draw.textbbox((0, 0), text, font=font)
    text_w = text_box[2] - text_box[0]
    text_h = text_box[3] - text_box[1]
    center_x = s((left + right) / 2)
    center_y = s((top + bottom) / 2)
    # textbbox 的 top 偏移需要一起扣除，才能真正垂直居中
    draw.text(
        (center_x - text_w / 2 - text_box[0], center_y - text_h / 2 - text_box[1]),
        text,
        font=font,
        fill=WHITE,
    )
    return img.resize((CANVAS, CANVAS), Image.Resampling.LANCZOS)


def draw_foreground_master(text: str | None, color: tuple[int, int, int] | None) -> Image.Image:
    """绘制 Android 自适应图标前景层母版（1024x1024，透明背景）。

    背景交给 adaptive-icon 的 background 层（品牌绿），这里只画购物袋、绿叶；
    dev / uat 再把角标往中心收一些，避免被启动器的圆形/圆角遮罩裁掉。
    袋子和角标会在临时画布画好后整体缩放并上移，使图案在圆形图标里视觉居中。
    """
    size = CANVAS * SCALE
    # 先画到临时透明画布，再统一做缩放/平移
    art = Image.new("RGBA", (size, size), (0, 0, 0, 0))
    draw = ImageDraw.Draw(art)

    def s(v: float) -> float:
        """设计稿坐标转换为实际绘制坐标。"""
        return v * SCALE

    draw_bag(draw, s)

    # dev / uat 角标：收在袋身右下角，整体居中前先保持相对位置
    if text is not None and color is not None:
        left, top, right, bottom = 430, 670, 840, 830
        radius = 86
        draw.rounded_rectangle(
            [s(left), s(top), s(right), s(bottom)],
            radius=s(radius),
            fill=WHITE,
        )
        border = 15
        draw.rounded_rectangle(
            [s(left + border), s(top + border), s(right - border), s(bottom - border)],
            radius=s(radius - border),
            fill=color,
        )
        font = ImageFont.truetype(FONT_PATH, int(s(78)))
        text_box = draw.textbbox((0, 0), text, font=font)
        text_w = text_box[2] - text_box[0]
        text_h = text_box[3] - text_box[1]
        center_x = s((left + right) / 2)
        center_y = s((top + bottom) / 2)
        draw.text(
            (center_x - text_w / 2 - text_box[0], center_y - text_h / 2 - text_box[1]),
            text,
            font=font,
            fill=WHITE,
        )

    # 整体缩到 72%，并上移 36 设计像素，留出更多上下边距
    scale = 0.72
    scaled_size = int(size * scale)
    art_scaled = art.resize((scaled_size, scaled_size), Image.Resampling.LANCZOS)
    offset_x = (size - scaled_size) // 2
    offset_y = (size - scaled_size) // 2 - int(36 * SCALE)
    img = Image.new("RGBA", (size, size), (0, 0, 0, 0))
    img.alpha_composite(art_scaled, (offset_x, offset_y))
    return img.resize((CANVAS, CANVAS), Image.Resampling.LANCZOS)


def write_android_icons(master: Image.Image, res_dir: Path) -> None:
    """把母版按 Android 各密度尺寸输出为传统 ic_launcher.png（兼容旧系统）。"""
    for folder, px in ANDROID_SIZES.items():
        target_dir = res_dir / folder
        target_dir.mkdir(parents=True, exist_ok=True)
        resized = master.resize((px, px), Image.Resampling.LANCZOS)
        # 转为 RGB 再保存，去掉无用的透明通道并避免色板图
        resized.convert("RGB").save(target_dir / "ic_launcher.png", format="PNG")


def write_android_adaptive_icons(master: Image.Image, res_dir: Path) -> None:
    """把前景层母版按 108dp 规则输出到 Android 自适应图标目录。"""
    for folder, px in ANDROID_FOREGROUND_SIZES.items():
        target_dir = res_dir / folder
        target_dir.mkdir(parents=True, exist_ok=True)
        resized = master.resize((px, px), Image.Resampling.LANCZOS)
        resized.save(target_dir / "ic_launcher_foreground.png", format="PNG")


def write_ohos_icons(master: Image.Image, target_dir: Path, name: str) -> None:
    """把母版输出为鸿蒙 144x144 的 app_icon.png / icon.png。"""
    target_dir.mkdir(parents=True, exist_ok=True)
    resized = master.resize((144, 144), Image.Resampling.LANCZOS)
    # 鸿蒙资源不支持透明通道，统一存为 RGB PNG
    resized.convert("RGB").save(target_dir / name, format="PNG")


def write_ios_iconset(master: Image.Image, dir_name: str) -> None:
    """把母版按 iOS Contents.json 声明的全部尺寸输出到指定 appiconset。"""
    target_dir = IOS_ASSETS / dir_name
    target_dir.mkdir(parents=True, exist_ok=True)
    # 母版 Contents.json 以主 AppIcon.appiconset 为模板
    template = IOS_ASSETS / "AppIcon.appiconset" / "Contents.json"
    contents = json.loads(template.read_text(encoding="utf-8"))
    (target_dir / "Contents.json").write_text(
        json.dumps(contents, ensure_ascii=False, indent=2) + "\n",
        encoding="utf-8",
    )
    for item in contents["images"]:
        filename = item.get("filename")
        if not filename:
            continue
        # size 形如 "20x20"，scale 形如 "2x"
        side = float(item["size"].split("x")[0])
        scale = int(item["scale"].rstrip("x"))
        px = round(side * scale)
        icon = master.resize((px, px), Image.Resampling.LANCZOS)
        # iOS 图标不允许带透明通道，统一存为 RGB PNG
        icon.convert("RGB").save(target_dir / filename, format="PNG")


def main() -> None:
    """生成母版并写入 Android / iOS 各端图标资源。"""
    SRC_DIR.mkdir(parents=True, exist_ok=True)

    # 生成三套 1024 母版
    base = draw_base_master()
    dev = draw_badge_master(base, "DEV", DEV_COLOR)
    uat = draw_badge_master(base, "UAT", UAT_COLOR)

    base.save(SRC_DIR / "app_icon_base.png", format="PNG")
    dev.save(SRC_DIR / "app_icon_dev.png", format="PNG")
    uat.save(SRC_DIR / "app_icon_uat.png", format="PNG")

    # Android 自适应图标前景层（透明背景；背景层由 @color/ic_launcher_background 提供）
    fg_base = draw_foreground_master(None, None)
    fg_dev = draw_foreground_master("DEV", DEV_COLOR)
    fg_uat = draw_foreground_master("UAT", UAT_COLOR)
    fg_base.save(SRC_DIR / "app_icon_foreground_base.png", format="PNG")
    fg_dev.save(SRC_DIR / "app_icon_foreground_dev.png", format="PNG")
    fg_uat.save(SRC_DIR / "app_icon_foreground_uat.png", format="PNG")

    # Android：main 放 pro，flavor 目录放 dev / uat（Gradle 会按 flavor 覆盖合并）
    write_android_icons(base, ANDROID_RES / "main" / "res")
    write_android_icons(dev, ANDROID_RES / "dev" / "res")
    write_android_icons(uat, ANDROID_RES / "uat" / "res")
    write_android_adaptive_icons(fg_base, ANDROID_RES / "main" / "res")
    write_android_adaptive_icons(fg_dev, ANDROID_RES / "dev" / "res")
    write_android_adaptive_icons(fg_uat, ANDROID_RES / "uat" / "res")

    # 自适应图标描述文件与背景色（main 一份即可被三个 flavor 共享）
    v26_dir = ANDROID_RES / "main" / "res" / "mipmap-anydpi-v26"
    v26_dir.mkdir(parents=True, exist_ok=True)
    (v26_dir / "ic_launcher.xml").write_text(ADAPTIVE_XML, encoding="utf-8")
    values_dir = ANDROID_RES / "main" / "res" / "values"
    values_dir.mkdir(parents=True, exist_ok=True)
    (values_dir / "ic_launcher_background.xml").write_text(BACKGROUND_COLOR_XML, encoding="utf-8")

    # 鸿蒙：按 flavor 输出应用与模块图标（应用设置里与桌面图标都要区分）
    for name, master in (("pro", base), ("dev", dev), ("uat", uat)):
        write_ohos_icons(master, OHOS_APP_SCOPE_RES, f"app_icon_{name}.png")
        write_ohos_icons(master, OHOS_ENTRY_RES, f"icon_{name}.png")

    # iOS：主图标集放 pro，另外生成 dev / uat 图标集备用
    write_ios_iconset(base, "AppIcon.appiconset")
    write_ios_iconset(dev, "AppIcon-dev.appiconset")
    write_ios_iconset(uat, "AppIcon-uat.appiconset")

    print("图标生成完成：")
    print(f"  母版目录：{SRC_DIR}")
    print("  Android：src/main、src/dev、src/uat 的 mipmap-*（含自适应前景层）")
    print("  iOS：AppIcon、AppIcon-dev、AppIcon-uat.appiconset")
    print("  鸿蒙：AppScope 与 entry 的 app_icon_{pro,dev,uat}.png")


if __name__ == "__main__":
    main()
