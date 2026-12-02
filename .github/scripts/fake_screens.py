#!/usr/bin/env python3
"""Draws stand-in app screens (1320x2868) so the screenshot layout can be checked
on a pull request without a Mac. Usage: fake_screens.py OUT_DIR"""
import os
import sys

from PIL import Image, ImageDraw

out = os.path.join(sys.argv[1], "en")
os.makedirs(out, exist_ok=True)
for n, scene in enumerate(["remote", "touchpad", "apps", "more", "devices"], 1):
    im = Image.new("RGB", (1320, 2868), (8, 10, 18))
    d = ImageDraw.Draw(im)
    d.ellipse((360, 1000, 960, 1600), outline=(0, 229, 255), width=14)   # a circle shows any stretching
    d.rounded_rectangle((90, 2560, 1230, 2760), 60, fill=(36, 22, 56))
    im.save(os.path.join(out, f"{n}_{scene}.png"))
