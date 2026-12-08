"""TechPulse logosu: siyah zeminde fildişi nabız çizgisi ve taupe hareli pudra nokta.

Logo ekibin verdiği tasarımla birebir çizilir (renkler: zemin #000000, nabız çizgisi #F8F3F0, nokta #D9BFA9 kenarlı
açık pudra, hare #8C766B). Çizim 36 birimlik bir koordinat sisteminde tanımlıdır; uygulamadaki SVG'ler
(app/lib/ui/widgets/common.dart) ve paylaşım sayfasındaki logo (pipeline/src/share.ts) aynı çizimi kullanır.

    python3 tools/brand/logo.py app/assets/icon app/android-config/res [logo-klasörü]

Üretilenler:
- icon.png (iOS ve eski Android): siyah zeminde logo; işaret, tasarımdaki karo oranında (genişliğin %58'i).
- icon_foreground.png ve icon_background.png (uyarlanabilir simge): siyah zemin ve büyük işaret (önceki sürümdeki
  boyutla aynı: işaretin çizgileri 66 dp'lik güvenli dairede kalır).
- ikinci klasör verilirse açılış ekranı görselleri (drawable-*/splash_mark.png ve splash_icon.png).
- üçüncü klasör verilirse yüksek çözünürlüklü logo dosyaları (SVG ve 1024/2048 piksel PNG).
"""
import asyncio
import sys
from pathlib import Path

from playwright.async_api import async_playwright

IVORY = "#F8F3F0"
BACKGROUND = "#000000"

# Nabız noktasının çevresindeki hare: tasarımdaki ışığın renk ve yarıçap profili (önce taupe, dışa doğru gece mavisi).
# Değerler tasarım görselinden ölçüldü; her durak siyah zemin üzerinde ölçülen rengi verir (renk × saydamlık).
GLOW_STOPS = [
    (0.000, "#FFCEB4", 0.510),
    (0.270, "#FFCFB7", 0.459),
    (0.324, "#FFD8CB", 0.384),
    (0.378, "#FFDFDB", 0.310),
    (0.432, "#FFE7F7", 0.247),
    (0.486, "#ECDEFF", 0.212),
    (0.540, "#BDBDFF", 0.196),
    (0.595, "#96A6FF", 0.180),
    (0.649, "#769BFF", 0.161),
    (0.703, "#7C99FF", 0.137),
    (0.757, "#7B95FF", 0.114),
    (0.811, "#7497FF", 0.086),
    (0.865, "#809FFF", 0.063),
    (0.919, "#8BA2FF", 0.043),
    (0.973, "#6060FF", 0.031),
    (1.000, "#2A3552", 0.000),
]
# Nokta: açık pudra, kenarı #D9BFA9.
DOT_STOPS = [(0.00, "#F3E2D6", 1), (0.80, "#F1DED0", 1), (1.00, "#D9BFA9", 1)]

DOT = (26.5, 23.8)
DOT_R = 2.3
GLOW_R = 9.4
PATHS = ("M5.5 17H11.5L15.2 8.2L18.2 23.5V31.5", "M18.2 24.5L22 17H30.5")

# Tasarımdaki karo: işaretin çizim sınırları (4.25–31.75 × 6.95–32.75) karoda hafifçe sola ve aşağıya oturur.
TILE_CENTER = (18.44, 19.54)
TILE_SIZE = 47.1
TILE_RADIUS = 10.38
RING = "#252733"
RING_HIGHLIGHT = "#3B3E49"


def stops(items) -> str:
    return "".join(f'<stop offset="{o:g}" stop-color="{c}" stop-opacity="{a:g}"/>' for o, c, a in items)


def mark(prefix: str = "tp") -> str:
    """İşaret (36 birimlik koordinatlarda): hare, nokta ve nabız çizgisi."""
    x, y = DOT
    lines = "".join(
        f'<path d="{d}" fill="none" stroke="{IVORY}" stroke-width="2.5" stroke-linecap="round" stroke-linejoin="round"/>'
        for d in PATHS
    )
    return (
        f'<defs><radialGradient id="{prefix}g" cx="50%" cy="50%" r="50%">{stops(GLOW_STOPS)}</radialGradient>'
        f'<radialGradient id="{prefix}d" cx="50%" cy="50%" r="50%">{stops(DOT_STOPS)}</radialGradient></defs>'
        f'<circle cx="{x}" cy="{y}" r="{GLOW_R}" fill="url(#{prefix}g)"/>'
        f'<circle cx="{x}" cy="{y}" r="{DOT_R}" fill="url(#{prefix}d)"/>'
        f"{lines}"
    )


def tile_box() -> tuple[float, float, float]:
    cx, cy = TILE_CENTER
    return cx - TILE_SIZE / 2, cy - TILE_SIZE / 2, TILE_SIZE


def mark_svg(size: int, *, tile_view: bool = False) -> str:
    """Yalnızca işaret, saydam zemin. tile_view: karodaki konum ve oranla (aksi halde 36 birimlik kutu)."""
    if tile_view:
        x0, y0, s = tile_box()
        view = f"{x0:.2f} {y0:.2f} {s:.2f} {s:.2f}"
    else:
        view = "0 0 36 36"
    return f'<svg xmlns="http://www.w3.org/2000/svg" viewBox="{view}" width="{size}" height="{size}" fill="none">{mark()}</svg>'


def logo_svg(size: int, *, ring: bool = True, rounded: bool = True) -> str:
    """Tam logo: siyah karo (isteğe bağlı ince çerçeveyle) ve işaret."""
    x0, y0, s = tile_box()
    r = TILE_RADIUS if rounded else 0
    parts = [f'<rect x="{x0:.2f}" y="{y0:.2f}" width="{s:.2f}" height="{s:.2f}" rx="{r:.2f}" fill="{BACKGROUND}"/>']
    if ring:
        outer, inner = 0.42, 0.17
        o = outer / 2
        parts.append(
            f'<rect x="{x0 + o:.3f}" y="{y0 + o:.3f}" width="{s - 2 * o:.3f}" height="{s - 2 * o:.3f}" rx="{r - o:.3f}" '
            f'fill="none" stroke="{RING}" stroke-width="{outer}"/>'
        )
        i = outer + inner / 2
        parts.append(
            f'<rect x="{x0 + i:.3f}" y="{y0 + i:.3f}" width="{s - 2 * i:.3f}" height="{s - 2 * i:.3f}" rx="{r - i:.3f}" '
            f'fill="none" stroke="{RING_HIGHLIGHT}" stroke-width="{inner}"/>'
        )
    return (
        f'<svg xmlns="http://www.w3.org/2000/svg" viewBox="{x0:.2f} {y0:.2f} {s:.2f} {s:.2f}" width="{size}" height="{size}" fill="none">'
        f'{"".join(parts)}{mark()}</svg>'
    )


def page(size: int, svg: str, background: str | None) -> str:
    bg = f"background:{background};" if background else "background:transparent;"
    return (
        "<!doctype html><html><body style='margin:0'>"
        f"<div id='c' style='width:{size}px;height:{size}px;{bg}display:flex;align-items:center;justify-content:center'>"
        f"{svg}</div></body></html>"
    )


# Açılış ekranı: işaret 200 dp'lik kutuda çizilir (uygulamadaki SplashScreen ile aynı boyut ve konum).
# Android 12+ açılış simgesi 288 dp tuvalin ortasındaki 192 dp çaplı daireye sığmalıdır.
SPLASH_BOX_DP = 200
SPLASH_CANVAS_DP = 288
DENSITIES = {"mdpi": 1, "hdpi": 1.5, "xhdpi": 2, "xxhdpi": 3, "xxxhdpi": 4}


async def render(out: Path, splash_res: Path | None = None, logo_dir: Path | None = None) -> None:
    out.mkdir(parents=True, exist_ok=True)
    async with async_playwright() as p:
        browser = await p.chromium.launch()
        tab = await browser.new_page(viewport={"width": 2048, "height": 2048})
        jobs = [
            # Tam simge (iOS ve eski Android): işletim sistemi köşeleri kendi yuvarlatır.
            (out / "icon.png", page(1024, logo_svg(1024, ring=False, rounded=False), BACKGROUND), False),
            # Uyarlanabilir simge: 108 dp tuvalde maskeler ortadaki 72 dp'yi gösterir. İşaret önceki sürümdeki boyutta
            # (36 birim = 700 px); karodaki konumuna göre ortalanır.
            (out / "icon_foreground.png", page(1024, mark_svg(int(700 * TILE_SIZE / 36), tile_view=True), None), True),
            (out / "icon_background.png", page(1024, "", BACKGROUND), False),
        ]
        if splash_res is not None:
            for folder, factor in DENSITIES.items():
                box = round(SPLASH_BOX_DP * factor)
                canvas = round(SPLASH_CANVAS_DP * factor)
                target = splash_res / f"drawable-{folder}"
                target.mkdir(parents=True, exist_ok=True)
                jobs.append((target / "splash_mark.png", page(box, mark_svg(box), None), True))
                jobs.append((target / "splash_icon.png", page(canvas, mark_svg(box), None), True))
        if logo_dir is not None:
            logo_dir.mkdir(parents=True, exist_ok=True)
            (logo_dir / "TechPulse-logo.svg").write_text(logo_svg(1024), encoding="utf-8")
            (logo_dir / "TechPulse-isaret.svg").write_text(mark_svg(1024, tile_view=True), encoding="utf-8")
            for size in (1024, 2048):
                jobs.append((logo_dir / f"TechPulse-logo-{size}.png", page(size, logo_svg(size), None), True))
            jobs.append((logo_dir / "TechPulse-isaret-2048.png", page(2048, mark_svg(2048, tile_view=True), None), True))
        for path, html, transparent in jobs:
            await tab.set_content(html)
            await tab.locator("#c").screenshot(path=str(path), omit_background=transparent)
            print("yazıldı:", path)
        await browser.close()


if __name__ == "__main__":
    icon_dir = Path(sys.argv[1] if len(sys.argv) > 1 else "app/assets/icon")
    res_dir = Path(sys.argv[2]) if len(sys.argv) > 2 else None
    logo_dir = Path(sys.argv[3]) if len(sys.argv) > 3 else None
    asyncio.run(render(icon_dir, res_dir, logo_dir))
