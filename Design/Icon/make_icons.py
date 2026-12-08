"""Genera tutte le icone di Scylla dall'illustrazione sorgente.

    python3 Design/Icon/make_icons.py          # dalla radice del repository

Richiede Pillow. Produce:
- AppIcon.png        1024 px, RGB senza alfa (richiesto per l'icona principale);
- AppIcon-Dark.png   1024 px, variante scura (l'illustrazione nasce già su fondo scuro);
- AppIcon-Tinted.png 1024 px, scala di grigi a contrasto esteso per la variante tinted;
- AppMark.png         512 px, marchio mostrato in «Informazioni»;
- Design/Readme/icon.png e icon-variants.png, con gli angoli arrotondati di iOS.
"""
from pathlib import Path

from PIL import Image, ImageChops, ImageDraw, ImageOps

ROOT = Path(__file__).resolve().parents[2]
SOURCE = ROOT / "Design/Icon/Scylla-icon-source.jpg"
APPICON = ROOT / "Scylla/Resources/Assets.xcassets/AppIcon.appiconset"
APPMARK = ROOT / "Scylla/Resources/Assets.xcassets/AppMark.imageset"
README = ROOT / "Design/Readme"


def square(image: Image.Image, size: int) -> Image.Image:
    """Ritaglio centrale quadrato e ridimensionamento Lanczos."""
    side = min(image.size)
    left, top = (image.width - side) // 2, (image.height - side) // 2
    return image.crop((left, top, left + side, top + side)).resize((size, size), Image.Resampling.LANCZOS)


def tinted(image: Image.Image) -> Image.Image:
    """Luminanza con contrasto esteso: drago e fulmine chiari, fondo scuro."""
    gray = ImageOps.autocontrast(image.convert("L"), cutoff=(0.5, 0.2))
    return gray.convert("RGB")


def rounded(image: Image.Image) -> Image.Image:
    """Angoli arrotondati come la maschera di iOS (raggio 22,37 %), con antialiasing."""
    scale = 4
    size = image.width
    mask = Image.new("L", (size * scale, size * scale), 0)
    ImageDraw.Draw(mask).rounded_rectangle(
        (0, 0, size * scale - 1, size * scale - 1), radius=round(size * scale * 0.2237), fill=255
    )
    mask = mask.resize((size, size), Image.Resampling.LANCZOS)
    out = image.convert("RGBA")
    out.putalpha(ImageChops.multiply(out.getchannel("A"), mask))
    return out


def main() -> None:
    source = Image.open(SOURCE).convert("RGB")
    icon = square(source, 1024)

    icon.save(APPICON / "AppIcon.png", optimize=True)
    icon.save(APPICON / "AppIcon-Dark.png", optimize=True)
    tinted(icon).save(APPICON / "AppIcon-Tinted.png", optimize=True)
    square(source, 512).save(APPMARK / "AppMark.png", optimize=True)

    README.mkdir(parents=True, exist_ok=True)
    rounded(square(source, 512)).save(README / "icon.png", optimize=True)

    tile, gap = 300, 48
    sheet = Image.new("RGBA", (tile * 3 + gap * 2, tile), (0, 0, 0, 0))
    for index, variant in enumerate((icon, icon, tinted(icon))):
        sheet.alpha_composite(rounded(variant.resize((tile, tile), Image.Resampling.LANCZOS)), (index * (tile + gap), 0))
    sheet.save(README / "icon-variants.png", optimize=True)


if __name__ == "__main__":
    main()
