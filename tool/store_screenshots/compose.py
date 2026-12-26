"""Builds the Google Play screenshots (1080x1920) and feature graphic (1024x500)
from the raw captures.

    python tool/store_screenshots/compose.py

Reads store_listing/raw/, writes store_listing/phone_screenshots/ and
store_listing/feature_graphic.png.
Needs Pillow, openpyxl and Microsoft Edge.
"""

import html
import shutil
import subprocess
import tempfile
import time
from pathlib import Path

from openpyxl import load_workbook
from PIL import Image

ROOT = Path(__file__).resolve().parents[2]
RAW = ROOT / "store_listing" / "raw"
OUT = ROOT / "store_listing" / "phone_screenshots"
FONTS = Path(__file__).resolve().parent / "fonts"
EDGE = r"C:\Program Files (x86)\Microsoft\Edge\Application\msedge.exe"

WIDTH, HEIGHT = 1080, 1920
SCREEN_W, SCREEN_H = 1080, 2400  # size of a raw capture

CSS = "".join(
    f"@font-face{{font-family:Inter;font-weight:{w};"
    f"src:url('{(FONTS / f'Inter-{w}.ttf').as_uri()}')}}"
    for w in (400, 500, 600, 700, 800)
) + """
*{margin:0;padding:0;box-sizing:border-box}
body{width:1080px;height:1920px;overflow:hidden;position:relative;
  font-family:Inter;color:#fff;-webkit-font-smoothing:antialiased}
.navy{background:radial-gradient(1100px 800px at 50% 0%,#1D2636,#101724 70%)}
.orange{background:radial-gradient(1200px 900px at 50% 0%,#FF8F3D,#FF781F 55%,#F26A12)}
h1{position:absolute;top:92px;left:60px;right:60px;text-align:center;
  font-weight:800;font-size:90px;line-height:1.1;letter-spacing:-2.5px}
.navy h1 em{color:#FF781F}
.orange h1 em{color:#101724}
em{font-style:normal}
p{position:absolute;top:322px;left:50px;right:50px;text-align:center;
  font-weight:500;font-size:38px;letter-spacing:-.3px}
.navy p{color:#FFB477}
.orange p{color:#101724}
.shot{position:absolute;overflow:hidden;border:12px solid #070B13;background:#070B13;
  box-shadow:0 36px 80px rgba(5,8,16,.45),0 0 0 2px rgba(255,255,255,.14)}
.shot div{width:100%;height:100%;overflow:hidden;position:relative}
.shot img{position:absolute;left:0;width:100%}
.card{position:absolute;overflow:hidden;background:#fff;border-radius:32px;
  box-shadow:0 36px 80px rgba(5,8,16,.5)}
"""


def shot(
    name, left, top, width, crop_top=0, crop_bottom=SCREEN_H, border=12,
    screen_w=SCREEN_W, radius=0.085,
):
    """A raw capture in a plain frame, optionally showing only part of it."""
    scale = (width - 2 * border) / screen_w
    height = round((crop_bottom - crop_top) * scale) + 2 * border
    radius = round(width * radius)
    return (
        f'<div class="shot" style="left:{left}px;top:{top}px;width:{width}px;'
        f'height:{height}px;border-radius:{radius}px;border-width:{border}px">'
        f'<div style="border-radius:{radius - border}px">'
        f'<img src="{(RAW / name).as_uri()}" style="top:{-crop_top * scale:.1f}px">'
        "</div></div>"
    )


def single(name):
    """One large screen, running off the bottom edge."""
    return shot(name, 135, 440, 810)


def pdf_card(left, top, width):
    """The report's heading and transaction table, cut from page one."""
    path = RAW / "pdf_report.png"
    # Positions are given for a 1500 px wide rendering of the page.
    scale = width / 1500
    source = path.as_uri()

    def band(y0, y1):
        return (
            f'<div style="height:{round((y1 - y0) * scale)}px;overflow:hidden;position:relative">'
            f'<img src="{source}" style="position:absolute;width:{width}px;'
            f'top:{-y0 * scale:.1f}px"></div>'
        )

    # The summary table between the two bands is left out of the preview.
    return (
        f'<div class="card" style="left:{left}px;top:{top}px;width:{width}px;padding:14px 0">'
        f"{band(50, 248)}{band(785, 1602)}</div>"
    )


def excel_card(left, top, width, rows=8):
    """The Transactions sheet of the exported workbook."""
    sheet = load_workbook(RAW / "excel_report.xlsx")["Transactions"]
    values = list(sheet.iter_rows(values_only=True))
    wanted = ["Date", "Title", "Category", "Amount"]
    columns = [values[0].index(c) for c in wanted]
    cell = "padding:0 16px;height:50px;border-right:1px solid #D9DEE5;border-bottom:1px solid #D9DEE5;white-space:nowrap"
    body = ""
    for i, row in enumerate(values[: rows + 1]):
        style = "background:#E8F3EC;font-weight:700;" if i == 0 else ""
        body += f'<tr style="{style}">' + "".join(
            f'<td style="{cell}">{html.escape(str(row[c] or ""))}</td>' for c in columns
        ) + "</tr>"
    tabs = "".join(
        f'<span style="padding:12px 26px;{extra}">{tab}</span>'
        for tab, extra in (
            ("Summary", ""),
            ("Transactions", "color:#107C41;font-weight:700;border-bottom:5px solid #107C41"),
            ("Transfers", ""),
        )
    )
    return (
        f'<div class="card" style="left:{left}px;top:{top}px;width:{width}px;color:#101724">'
        '<div style="background:#107C41;color:#fff;padding:20px 28px;font-size:28px;font-weight:700">'
        "december-analysis-finzo.xlsx</div>"
        f'<table style="border-collapse:collapse;width:100%;font-size:24px">{body}</table>'
        f'<div style="font-size:22px;color:#64748B;display:flex;padding:0 16px">{tabs}</div></div>'
    )


def format_chip(text, colour, left, top):
    return (
        f'<div class="card" style="left:{left}px;top:{top}px;width:450px;height:120px;'
        "display:flex;align-items:center;justify-content:center;font-size:40px;"
        f'font-weight:800;color:#fff;background:{colour}">{text}</div>'
    )


PAGES = [
    ("01_take_control", "orange", "Take Control of<br><em>Your Money</em>",
     "Your everyday personal money manager.",
     single("daily_light.png")),
    ("02_never_miss_a_renewal", "navy", "Never Miss<br>a <em>Renewal</em>",
     "Manage subscriptions in one place.",
     single("subscriptions_dark.png")),
    ("03_free_trials", "orange", "Never Forget<br>a <em>Free Trial</em>",
     "Know when your trial expires.",
     single("free_trial_dark.png")),
    ("04_where_money_goes", "navy", "Know Where Your<br><em>Money Goes</em>",
     "Understand every spending category.",
     single("analytics_dark.png")),
    ("05_financial_progress", "orange", "See Your<br><em>Financial Progress</em>",
     "Monthly and yearly financial insights.",
     single("total_stats_dark.png")),
    ("06_your_reports", "navy", "Your Reports.<br><em>Your Way.</em>",
     "Export financial records in PDF and Excel.",
     format_chip("PDF report", "#E4572E", 75, 440)
     + format_chip("Excel report", "#107C41", 555, 440)
     + pdf_card(60, 600, 840)
     + excel_card(210, 1265, 810)),
    ("07_more_than_money", "orange", "More Than a<br><em>Money Manager</em>",
     "Notes, tasks and personal reminders.",
     shot("notes_dark.png", 36, 450, 600)
     + shot("todos_dark.png", 444, 700, 600)),
    ("08_your_privacy", "navy", "Your Money.<br><em>Your Privacy.</em>",
     "Offline access. No account required.",
     # Cut above the navigation bar so both themes fit side by side.
     shot("accounts_light.png", 30, 590, 500, crop_bottom=2170)
     + shot("accounts_dark.png", 550, 590, 500, crop_bottom=2170)
     + '<div style="position:absolute;top:1620px;left:30px;width:500px;text-align:center;'
       'font-size:34px;font-weight:700">Light</div>'
       '<div style="position:absolute;top:1620px;left:550px;width:500px;text-align:center;'
       'font-size:34px;font-weight:700">Dark</div>'),
]


def feature_graphic():
    """The banner shown at the top of the store listing."""
    # The launcher icon, trimmed so the wallet reads at a small size.
    logo = (
        '<div style="position:absolute;left:56px;top:62px;width:78px;height:78px;'
        'border-radius:20px;overflow:hidden">'
        f'<img src="{(ROOT / "assets" / "icon" / "appicon.jpg").as_uri()}" '
        'style="position:absolute;width:128px;left:-25px;top:-25px"></div>'
    )
    text = (
        '<style>body{width:1024px;height:500px;background:'
        'radial-gradient(560px 420px at 78% 55%,rgba(255,120,31,.30),transparent 70%),'
        'linear-gradient(120deg,#101724 45%,#202C40)}'
        '.f{position:absolute;left:56px;white-space:nowrap}</style>'
        '<div class="f" style="left:152px;top:73px;font-size:46px;font-weight:800;'
        'letter-spacing:-1px">Finzo</div>'
        '<div class="f" style="top:174px;font-size:56px;font-weight:800;line-height:1.14;'
        'letter-spacing:-2px">Track Smarter.<br>'
        '<span style="color:#FF781F">Spend Wisely.</span></div>'
        '<div class="f" style="top:332px;font-size:22px;font-weight:500;color:#D1D6DF">'
        'Your everyday personal money manager.</div>'
        '<div class="f" style="top:402px;font-size:19px;font-weight:600;padding:11px 20px;'
        'border-radius:30px;border:1.5px solid rgba(255,120,31,.55);'
        'background:rgba(255,120,31,.10)">'
        'Expenses &nbsp;·&nbsp; Subscriptions &nbsp;·&nbsp; Reminders</div>'
    )
    # Subscriptions sits behind and smaller; the dashboard is in front.
    phones = shot("subscriptions_dark.png", 534, 92, 214, border=6) + shot(
        "daily_light.png", 740, 42, 232, border=6
    )
    return text + logo + phones


def _wait_for(image, seconds=60):
    """Waits until the screenshot exists and has stopped growing."""
    last = -1
    for _ in range(seconds * 2):
        size = image.stat().st_size if image.exists() else -1
        if size > 0 and size == last:
            return
        last = size
        time.sleep(0.5)
    raise RuntimeError(f"Edge did not write {image.name}")


def render(work, image, body, background="", size=(WIDTH, HEIGHT), scale=1):
    """Draws one page in headless Edge and saves it as a PNG, [scale] times
    larger than its layout size."""
    page = work / f"{image.stem}.html"
    page.write_text(
        f'<!doctype html><meta charset="utf-8"><style>{CSS}</style>'
        f'<body class="{background}">{body}',
        encoding="utf-8",
    )
    image.unlink(missing_ok=True)
    subprocess.run(
        [
            EDGE, "--headless", "--disable-gpu", "--hide-scrollbars",
            "--no-first-run", "--allow-file-access-from-files",
            f"--force-device-scale-factor={scale}", "--virtual-time-budget=3000",
            f"--user-data-dir={work / 'profile'}",
            f"--window-size={size[0]},{size[1]}",
            f"--screenshot={image}", page.as_uri(),
        ],
        check=True,
        capture_output=True,
        timeout=120,
    )
    # Edge can hand the work to a child process and return early.
    _wait_for(image)
    # Google Play asks for 24-bit PNG without transparency.
    Image.open(image).convert("RGB").save(image, optimize=True)
    drawn = Image.open(image).size
    assert drawn == (round(size[0] * scale), round(size[1] * scale)), f"{image.name} is {drawn}"
    print(f"{image.name}  {drawn[0]}x{drawn[1]}  {image.stat().st_size // 1024} KB")


def main():
    OUT.mkdir(parents=True, exist_ok=True)
    work = Path(tempfile.mkdtemp(prefix="finzo_shots_"))
    try:
        for name, background, headline, subtitle, content in PAGES:
            render(
                work,
                OUT / f"{name}.png",
                f"<h1>{headline}</h1><p>{subtitle}</p>{content}",
                background,
            )
        render(work, OUT.parent / "feature_graphic.png", feature_graphic(), size=(1024, 500))
    finally:
        shutil.rmtree(work, ignore_errors=True)


if __name__ == "__main__":
    main()
