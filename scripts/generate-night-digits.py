#!/usr/bin/env python3
"""Regenerate dim, native-pixel variants from the original Solar Ring art."""
from pathlib import Path
from PIL import Image, ImageEnhance
import argparse
p=argparse.ArgumentParser()
p.add_argument("--drawables",type=Path,required=True)
a=p.parse_args()
for style in ("Hour","Minute","Second"):
    for i in range(10):
        src=Image.open(a.drawables/f"{style}{i}.png").convert("RGBA")
        # Scale the channels together; alpha, native contours and bevels do not change.
        rgb=ImageEnhance.Brightness(src.convert("RGB")).enhance(0.84)
        rgb.putalpha(src.getchannel("A"))
        rgb.save(a.drawables/f"Night{style}{i}.png",optimize=True)
