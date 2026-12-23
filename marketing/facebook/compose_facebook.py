"""Builds the Facebook profile picture, cover photo and post images for Finzo.

    python marketing/facebook/compose_facebook.py

Reuses the fonts, phone frames and renderer of the Play Store screenshots.
"""

import shutil
import sys
import tempfile
from pathlib import Path

HERE = Path(__file__).resolve().parent
ROOT = HERE.parents[1]
sys.path.insert(0, str(ROOT / "tool" / "store_screenshots"))

from compose import render, shot  # noqa: E402
from compose_feed_post import feed_post  # noqa: E402

ICON = (ROOT / "assets" / "icon" / "appicon.jpg").as_uri()

# A black store badge with the four-colour play triangle, drawn here.
def play_badge(left, top):
    return (
    f'<div style="position:absolute;left:{left}px;top:{top}px;white-space:nowrap;color:#fff;'
    'width:342px;height:104px;border-radius:18px;background:#000;border:2px solid #A6A6A6">'
    '<svg viewBox="0 0 100 110" width="56" height="62" '
    'style="position:absolute;left:28px;top:19px">'
    '<path fill="#00C3FF" d="M0 0L52 55L0 110Z"/>'
    '<path fill="#00F076" d="M0 0L74 40.7L52 55Z"/>'
    '<path fill="#FF3A44" d="M0 110L52 55L74 69.3Z"/>'
    '<path fill="#FFC900" d="M52 55L74 40.7L100 55L74 69.3Z"/></svg>'
    '<div style="position:absolute;left:108px;top:16px;font-size:19px;font-weight:500;'
    'letter-spacing:1px">GET IT ON</div>'
    '<div style="position:absolute;left:106px;top:41px;font-size:39px;font-weight:600;'
    'letter-spacing:-1px">Google Play</div></div>'
    )


def profile_picture():
    """The launcher icon, cropped so the wallet survives Facebook's round mask."""
    return (
        "<style>body{width:1080px;height:1080px}</style>"
        f'<img src="{ICON}" style="position:absolute;width:1800px;left:-354px;top:-363px">'
    )


def cover():
    """1640x624. Phones crop the sides, so everything that matters is in 275-1365."""
    style = (
        "<style>body{width:1640px;height:624px;background:"
        "radial-gradient(760px 560px at 72% 55%,rgba(255,120,31,.32),transparent 70%),"
        "linear-gradient(120deg,#101724 45%,#202C40)}"
        ".f{position:absolute;left:290px;white-space:nowrap}</style>"
    )
    logo = (
        '<div class="f" style="top:72px;width:92px;height:92px;border-radius:24px;overflow:hidden">'
        f'<img src="{ICON}" style="position:absolute;width:151px;left:-29px;top:-30px"></div>'
        '<div class="f" style="left:404px;top:86px;font-size:52px;font-weight:800;'
        'letter-spacing:-1px">Finzo</div>'
    )
    text = (
        '<div class="f" style="top:204px;font-size:78px;font-weight:800;line-height:1.12;'
        'letter-spacing:-3px">Track Smarter.<br>'
        '<span style="color:#FF781F">Spend Wisely.</span></div>'
        '<div class="f" style="top:404px;font-size:29px;font-weight:500;color:#D1D6DF">'
        "Expenses &nbsp;·&nbsp; Subscriptions &nbsp;·&nbsp; Reminders</div>"
        + play_badge(290, 458)
    )
    phones = shot("subscriptions_dark.png", 912, 104, 250, border=7) + shot(
        "daily_light.png", 1094, 46, 274, border=7
    )
    return style + logo + text + phones


def launch_post():
    """1080x1350, the tallest shape the Facebook feed shows without cropping."""
    style = (
        "<style>body{width:1080px;height:1350px;background:"
        "radial-gradient(1200px 900px at 50% 0%,#FF8F3D,#FF781F 55%,#F26A12)}</style>"
    )
    logo = (
        '<div style="position:absolute;left:430px;top:52px;width:80px;height:80px;border:3px solid #fff;'
        'border-radius:21px;overflow:hidden;box-shadow:0 8px 22px rgba(90,30,0,.35)">'
        f'<img src="{ICON}" style="position:absolute;width:132px;left:-26px;top:-26px"></div>'
        '<div style="position:absolute;left:531px;top:65px;font-size:46px;font-weight:800;'
        'letter-spacing:-1px">Finzo</div>'
    )
    text = (
        '<h1 style="top:172px;font-size:96px;letter-spacing:-3px">Where did your<br>'
        '<span style="color:#101724">salary go?</span></h1>'
        '<p style="top:412px;color:#101724;font-size:38px;font-weight:600">'
        "See every expense in one simple app.</p>"
    )
    band = (
        '<div style="position:absolute;left:0;top:1130px;width:1080px;height:220px;'
        'background:#101724;box-shadow:0 -18px 50px rgba(5,8,16,.35)"></div>'
        '<div style="position:absolute;left:64px;top:1179px;font-size:40px;font-weight:800;'
        'line-height:1.5">Free to download<br>'
        '<span style="color:#FF781F">No sign-up needed</span></div>'
    )
    return (
        style + logo + text + shot("analytics_dark.png", 210, 500, 660, crop_top=130)
        + band + play_badge(674, 1188)
    )


def main():
    work = Path(tempfile.mkdtemp(prefix="finzo_fb_"))
    try:
        render(work, HERE / "profile_picture.png", profile_picture(), size=(1080, 1080))
        render(work, HERE / "cover_photo.png", cover(), size=(1640, 624))
        render(work, HERE / "post_01_launch.png", feed_post(), size=(1440, 1800))
    finally:
        shutil.rmtree(work, ignore_errors=True)


if __name__ == "__main__":
    main()
