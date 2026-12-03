"""TechPulse uygulama simgesi: "P-nabız" işareti (arayüz prototipindeki logo, birebir).

Prussian lacivert degrade zemin üzerinde, nabız çizgisinden oluşan "P" harfi ve pudra tonunda hareli bir nokta.
SVG çizimi uygulamadaki `PulseMark` (app/lib/ui/widgets/common.dart) ile aynıdır; PNG'ler Chrome ile çizilir:

    python3 tools/brand/logo.py app/assets/icon app/android-config/res

Üretilenler: icon.png (iOS ve eski Android), icon_foreground.png ve icon_background.png (uyarlanabilir simge);
ikinci klasör verilirse açılış ekranı görselleri (drawable-*/splash_mark.png ve splash_icon.png).
"""
import asyncio
import sys
from pathlib import Path

from playwright.async_api import async_playwright

MARK = """<svg xmlns="http://www.w3.org/2000/svg" viewBox="0 0 36 36" fill="none" width="{size}" height="{size}">
<defs><radialGradient id="h" cx="50%" cy="50%" r="50%">
<stop offset="0%" stop-color="#F2E1D7" stop-opacity="0.95"/><stop offset="45%" stop-color="#8C766B" stop-opacity="0.65"/>
<stop offset="75%" stop-color="#4A68B8" stop-opacity="0.28"/><stop offset="100%" stop-color="#4A68B8" stop-opacity="0"/>
</radialGradient></defs>
<circle cx="26.5" cy="23.8" r="7.2" fill="url(#h)"/><circle cx="26.5" cy="23.8" r="4.3" fill="#8C766B" fill-opacity="0.45"/>
<circle cx="26.5" cy="23.8" r="2.2" fill="#F2E1D7"/>
<path d="M5.5 17H11.5L15.2 8.2L18.2 23.5V31.5" stroke="#F8F3F0" stroke-width="2.5" stroke-linecap="round" stroke-linejoin="round"/>
<path d="M18.2 24.5L22 17H30.5" stroke="#F8F3F0" stroke-width="2.5" stroke-linecap="round" stroke-linejoin="round"/></svg>"""

BACKGROUND = "linear-gradient(to bottom, #0D1326, #050811)"


def page(size: int, mark: int | None, background: str | None) -> str:
    bg = f"background:{background};" if background else "background:transparent;"
    svg = MARK.format(size=mark) if mark else ""
    return (
        "<!doctype html><html><body style='margin:0'>"
        f"<div id='c' style='width:{size}px;height:{size}px;{bg}display:flex;align-items:center;justify-content:center'>"
        f"{svg}</div></body></html>"
    )


# Açılış ekranı: işaret 200 dp'lik kutuda çizilir (uygulamadaki SplashScreen ile aynı boyut ve konum).
# Android 12+ açılış simgesi 288 dp tuvalin ortasındaki 192 dp çaplı daireye sığmalıdır; işaretin en uç
# pikseli kutu kenarının 0,47 katı uzaklıkta olduğundan 200 dp kutu bu daireye sığar.
SPLASH_BOX_DP = 200
SPLASH_CANVAS_DP = 288
DENSITIES = {"mdpi": 1, "hdpi": 1.5, "xhdpi": 2, "xxhdpi": 3, "xxxhdpi": 4}


async def render(out: Path, splash_res: Path | None = None) -> None:
    out.mkdir(parents=True, exist_ok=True)
    async with async_playwright() as p:
        browser = await p.chromium.launch()
        tab = await browser.new_page(viewport={"width": 1152, "height": 1152})
        jobs = [
            # Tam simge (iOS ve Android 7): işaret tuvalin %80'i (eskiden %67,5).
            (out / "icon.png", page(1024, 820, BACKGROUND), False),
            # Uyarlanabilir simge: 108 dp tuvalde maskeler ortadaki 72 dp'yi gösterir. İşaretin belirgin çizgileri
            # 66 dp'lik güvenli dairede kalacak kadar büyük (eskiden 461 px, şimdi 700 px: yaklaşık 1,5 kat).
            (out / "icon_foreground.png", page(1024, 700, None), True),
            (out / "icon_background.png", page(1024, None, BACKGROUND), False),
        ]
        if splash_res is not None:
            for folder, factor in DENSITIES.items():
                box = round(SPLASH_BOX_DP * factor)
                canvas = round(SPLASH_CANVAS_DP * factor)
                target = splash_res / f"drawable-{folder}"
                target.mkdir(parents=True, exist_ok=True)
                jobs.append((target / "splash_mark.png", page(box, box, None), True))
                jobs.append((target / "splash_icon.png", page(canvas, box, None), True))
        for path, html, transparent in jobs:
            await tab.set_content(html)
            await tab.locator("#c").screenshot(path=str(path), omit_background=transparent)
            print("yazıldı:", path)
        await browser.close()


if __name__ == "__main__":
    icon_dir = Path(sys.argv[1] if len(sys.argv) > 1 else "app/assets/icon")
    res_dir = Path(sys.argv[2]) if len(sys.argv) > 2 else None
    asyncio.run(render(icon_dir, res_dir))
