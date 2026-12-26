"""Builds the eight 7-inch tablet screenshots (1440x2560, 9:16).

    python tool/store_screenshots/compose_tablet.py

Reads store_listing/raw/tablet7/, writes store_listing/tablet7_screenshots/.
The captures come from a 1200x1920, 320 dpi emulator running demo_main.dart.
Headlines and colours are the ones used for the phone set in compose.py.
"""

import shutil
import tempfile
from pathlib import Path

from compose import PAGES, ROOT, excel_card, format_chip, pdf_card, render, shot

OUT = ROOT / "store_listing" / "tablet7_screenshots"

SCREEN_W, SCREEN_H = 1200, 1920  # size of a raw tablet capture


def tablet(name, left, top, width, crop_bottom=SCREEN_H):
    """A tablet capture in a frame with squarer corners than the phone's."""
    return shot(
        f"tablet7/{name}", left, top, width,
        crop_bottom=crop_bottom, border=14, screen_w=SCREEN_W, radius=0.05,
    )


def single(name, crop_bottom=SCREEN_H):
    """One large tablet screen."""
    return tablet(name, 95, 430, 890, crop_bottom)


CONTENT = {
    "01_take_control": single("daily_light.png"),
    "02_never_miss_a_renewal": single("subscriptions_dark.png"),
    "03_free_trials": single("free_trial_dark.png"),
    "04_where_money_goes": single("analytics_dark.png"),
    # Cut above the system gesture bar, which would cross out the last figure.
    "05_financial_progress": single("total_stats_dark.png", crop_bottom=1745),
    # The exported files look the same whichever device made them.
    "06_your_reports": format_chip("PDF report", "#E4572E", 75, 440)
    + format_chip("Excel report", "#107C41", 555, 440)
    + pdf_card(60, 600, 840)
    + excel_card(210, 1265, 810),
    "07_more_than_money": tablet("notes_dark.png", 40, 440, 620)
    + tablet("todos_dark.png", 420, 880, 620),
    # The dark tablet covers only the empty lower part of the light one.
    "08_your_privacy": tablet("accounts_light.png", 50, 430, 570)
    + tablet("accounts_dark.png", 460, 1010, 570),
}


def main():
    OUT.mkdir(parents=True, exist_ok=True)
    work = Path(tempfile.mkdtemp(prefix="finzo_tab_"))
    try:
        for name, background, headline, subtitle, _ in PAGES:
            render(
                work,
                OUT / f"{name}.png",
                f"<h1>{headline}</h1><p>{subtitle}</p>{CONTENT[name]}",
                background,
                scale=4 / 3,
            )
    finally:
        shutil.rmtree(work, ignore_errors=True)


if __name__ == "__main__":
    main()
