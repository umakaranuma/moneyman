"""Build the Finzo Facebook feed launch post from real app captures.

Run: python marketing/facebook/compose_feed_post.py
"""

import sys
import tempfile
from pathlib import Path

HERE = Path(__file__).resolve().parent
ROOT = HERE.parents[1]
sys.path.insert(0, str(ROOT / "tool" / "store_screenshots"))

from compose import render, shot  # noqa: E402


def feed_post():
    background = (HERE / "post_background.png").as_uri()
    icon = (ROOT / "assets" / "icon" / "appicon.jpg").as_uri()
    return f"""
<style>
body{{width:1440px;height:1800px;background:#0B1220}}
.backdrop{{position:absolute;inset:0;width:100%;height:100%;object-fit:cover}}
.shade{{position:absolute;inset:0;background:linear-gradient(90deg,rgba(7,13,25,.54),transparent 83%)}}
.logo{{position:absolute;left:94px;top:86px;display:flex;align-items:center;gap:25px}}
.logo-icon{{width:88px;height:88px;border-radius:24px;object-fit:cover;box-shadow:0 14px 38px #0008}}
.brand{{font-size:50px;font-weight:800;letter-spacing:-2px}}
.eyebrow{{position:absolute;left:94px;top:238px;color:#FFAD72;font-size:25px;font-weight:700;letter-spacing:4px}}
.headline{{position:absolute;left:86px;top:296px;width:830px;font-size:105px;line-height:1.07;font-weight:800;letter-spacing:-5px}}
.headline span{{color:#FF893B}}
.subhead{{position:absolute;left:95px;top:691px;width:568px;color:#E6EAF0;font-size:31px;line-height:1.46;font-weight:500}}
.features{{position:absolute;left:95px;top:900px;display:flex;flex-direction:column;gap:17px}}
.feature{{width:max-content;max-width:560px;padding:17px 25px;border:1px solid #FFFFFF38;border-radius:18px;background:#152034CF;backdrop-filter:blur(12px);font-size:27px;font-weight:600;box-shadow:0 12px 38px #0004}}
.dot{{display:inline-block;width:13px;height:13px;margin-right:18px;border-radius:50%;background:#FF8736;box-shadow:0 0 17px #FF8736}}
.phone-shadow{{position:absolute;left:718px;top:371px;width:660px;height:1410px;border-radius:62px;box-shadow:0 34px 110px #000A}}
.footer{{position:absolute;left:0;right:0;bottom:0;height:245px;background:linear-gradient(0deg,#080E1A 79%,#080E1A00);display:flex;align-items:flex-end;justify-content:space-between;padding:0 94px 72px}}
.footer-copy{{font-size:34px;font-weight:700;line-height:1.3}}
.footer-copy b{{color:#FF893B}}
.cta{{padding:23px 32px;border-radius:22px;background:#F97316;color:#fff;font-size:29px;font-weight:800;box-shadow:0 12px 35px #F9731659}}
</style>
<img class="backdrop" src="{background}">
<div class="shade"></div>
<div class="logo"><img class="logo-icon" src="{icon}"><div class="brand">Finzo</div></div>
<div class="eyebrow">YOUR MONEY, MADE CLEAR</div>
<div class="headline">Know where<br>your money<br><span>goes.</span></div>
<div class="subhead">Track everyday spending and see the bigger picture in one simple app.</div>
<div class="features">
  <div class="feature"><i class="dot"></i>Income & expenses</div>
  <div class="feature"><i class="dot"></i>Clear spending insights</div>
  <div class="feature"><i class="dot"></i>Subscription reminders</div>
</div>
<div class="phone-shadow"></div>
{shot("analytics_dark.png", 718, 371, 660, border=10)}
<div class="footer"><div class="footer-copy">Track smarter.<br><b>Spend wisely.</b></div><div class="cta">Get Finzo on Google Play</div></div>
"""


if __name__ == "__main__":
    with tempfile.TemporaryDirectory(prefix="finzo_feed_") as work:
        render(Path(work), HERE / "post_01_launch.png", feed_post(), size=(1440, 1800))
