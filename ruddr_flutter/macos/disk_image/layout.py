"""How Finder shows the Mac's download, Ruddr.dmg (A408; platform.md, How
people get it; design page 104, On a Mac): Ruddr beside a link to
Applications, with an arrow from one to the other.

Finder keeps a folder's look in its .DS_Store, and only Finder writes one,
from a window you arrange by hand. So this writes it, and make.sh puts
what it wrote in each image it makes, with no window and no Finder:

  DS_Store     the window: its size, the icons' and where each stands;
  arrow.tiff   the arrow behind them, for both densities of screen.

Run it again only when the window changes, here in this folder:

  pip install ds_store==1.3.1 mac_alias==2.2.2 pillow==12.3.0
  python3 layout.py
"""

import datetime

from ds_store import DSStore
from mac_alias import (
    ALIAS_FIXED_DISK,
    ALIAS_KIND_FILE,
    Alias,
    TargetInfo,
    VolumeInfo,
)
from PIL import Image, ImageDraw
from PIL.TiffImagePlugin import AppendingTiffWriter

# The image's name, as make.sh makes it, and where it keeps the arrow.
VOLUME = "Ruddr"
FOLDER, ARROW = ".background", "arrow.tiff"

# The window, in points, and the middle of each icon in it.
WIDTH, HEIGHT = 500, 300
ICON, TEXT = 100, 13
ROW = 118
APP, APPLICATIONS = (121, ROW), (379, ROW)

# The arrow's ink, on the white that has Finder write the icons' names in
# black, in its dark look too.
INK, GROUND = "#6b6b6b", "#ffffff"


def arrow(scale):
    """The arrow of the drawing, 60 points wide, between the two icons."""
    # Drawn four times as big, then brought down, for smooth edges.
    by = scale * 4
    image = Image.new("RGB", (WIDTH * by, HEIGHT * by), GROUND)
    draw = ImageDraw.Draw(image)

    def at(x, y):
        # The drawing's own box is 40 by 20.
        return (
            (WIDTH / 2 + (x - 20) * 1.5) * by,
            (ROW + (y - 10) * 1.5) * by,
        )

    wide = 2.4 * 1.5 * by
    for line in ([(3, 10), (34, 10)], [(27, 4), (34, 10), (27, 16)]):
        points = [at(*point) for point in line]
        draw.line(points, fill=INK, width=round(wide), joint="curve")
        for x, y in points:
            draw.ellipse(
                (x - wide / 2, y - wide / 2, x + wide / 2, y + wide / 2),
                fill=INK,
            )
    return image.resize((WIDTH * scale, HEIGHT * scale), Image.LANCZOS)


def background():
    """What names the arrow to Finder: an alias to it, by its path."""
    day = datetime.datetime(2026, 1, 1, tzinfo=datetime.timezone.utc)
    volume = VolumeInfo(VOLUME, day, b"H+", ALIAS_FIXED_DISK, 0, b"\0\0")
    volume.posix_path = f"/Volumes/{VOLUME}"
    target = TargetInfo(
        ALIAS_KIND_FILE, ARROW, 0, 0, day, b"\0\0\0\0", b"\0\0\0\0"
    )
    target.folder_name = FOLDER
    target.posix_path = f"/{FOLDER}/{ARROW}"
    target.carbon_path = f"{VOLUME}:{FOLDER}:\0{ARROW}"
    alias = Alias()
    alias.volume, alias.target = volume, target
    return alias.to_bytes()


with AppendingTiffWriter(ARROW, True) as tiff:
    for scale in (1, 2):
        arrow(scale).save(
            tiff, format="TIFF", compression="tiff_lzw", dpi=(72 * scale,) * 2
        )
        tiff.newFrame()

with DSStore.open("DS_Store", "w+") as store:
    store["."]["vSrn"] = ("long", 1)
    store["."]["bwsp"] = {
        "ShowStatusBar": False,
        "ShowTabView": False,
        "ShowToolbar": False,
        "ShowPathbar": False,
        "ShowSidebar": False,
        "ContainerShowSidebar": False,
        "PreviewPaneVisibility": False,
        "SidebarWidth": 180,
        "WindowBounds": f"{{{{200, 160}}, {{{WIDTH}, {HEIGHT}}}}}",
    }
    store["."]["icvp"] = {
        "viewOptionsVersion": 1,
        "backgroundType": 2,
        "backgroundColorRed": 1.0,
        "backgroundColorGreen": 1.0,
        "backgroundColorBlue": 1.0,
        "backgroundImageAlias": background(),
        "gridOffsetX": 0.0,
        "gridOffsetY": 0.0,
        "gridSpacing": 100.0,
        "arrangeBy": "none",
        "showIconPreview": False,
        "showItemInfo": False,
        "labelOnBottom": True,
        "textSize": float(TEXT),
        "iconSize": float(ICON),
        "scrollPositionX": 0.0,
        "scrollPositionY": 0.0,
    }
    store["Ruddr.app"]["Iloc"] = APP
    store["Applications"]["Iloc"] = APPLICATIONS
