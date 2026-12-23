"""Builds the extra screenshot for the Sri Lanka custom store listing.

    python tool/store_screenshots/compose_sri_lanka.py

Reads store_listing/raw/bank_messages_light.png, taken from the build without
SMS permission (FINZO_SMS=false) with invented messages shared into it.
"""

import shutil
import tempfile
from pathlib import Path

from compose import ROOT, render, single

OUT = ROOT / "store_listing" / "sri_lanka"


def main():
    OUT.mkdir(parents=True, exist_ok=True)
    work = Path(tempfile.mkdtemp(prefix="finzo_lk_"))
    try:
        render(
            work,
            OUT / "01_bank_messages.png",
            "<h1>Bank Alerts to<br><em>Transactions</em></h1>"
            "<p>For Sri Lanka. Paste or share, then check.</p>"
            + single("bank_messages_light.png"),
            "orange",
        )
    finally:
        shutil.rmtree(work, ignore_errors=True)


if __name__ == "__main__":
    main()
