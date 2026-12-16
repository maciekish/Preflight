"""Render Preflight's original 4x4 wingbeat atlases. Requires CairoSVG and Pillow."""
from io import BytesIO
from math import cos, sin, tau
from pathlib import Path

from cairosvg import svg2png
from PIL import Image


MEDIA = Path(__file__).resolve().parents[1] / "SwicPreflight" / "Media"
INK = "#211b31"


def shape(path, fill, width=0):
    stroke = f' stroke="{INK}" stroke-width="{width}"' if width else ""
    return f'<path d="{path}" fill="{fill}"{stroke}/>'


def wing(phase, far, gryphon):
    # Project the wing around the shoulder. The tips sweep back as they
    # pass the body, then forward on the upstroke. Offset the far wing.
    angle = phase + (.32 if far else 0)
    height = .18 + .82*cos(angle)
    sweep = .27*sin(angle)
    if far:
        transform = f"translate(80 60) skewX({-21+sweep*50}) scale(.72 {.9*height})"
        fill, edge = ("#c28a51", "#edb968") if gryphon else ("#aa4b39", "#ef9251")
    else:
        transform = f"translate(73 63) skewX({10+sweep*50}) scale(1 {height})"
        fill, edge = ("#ffcf79", "#fff2c6") if gryphon else ("#ff8951", "#ffda84")
    if gryphon:
        # The deep notches are visible even at the lowest panel scale.
        plume = shape("M-5 6 Q-28 8 -42 -4 L-26 -5 Q-40 -7 -48 -18 L-28 -14 "
                      "Q-44 -18 -50 -32 L-29 -24 Q-44 -33 -46 -45 "
                      "Q-36 -36 -23 -34 Q-34 -42 -35 -52 "
                      "C-18 -38 5 -41 6 -9 Q8 3 -5 6Z", fill, 3)
        plume += shape("M4 0 Q4 -26 -27 -42 Q-20 -32 -10 -26 L-24 -28 "
                       "Q-18 -21 -8 -17 L-22 -20 Q-17 -11 -8 -10 L-18 -10 Q-8 0 4 0", edge)
    else:
        # Ribs radiate from the wrist through a scalloped membrane.
        plume = shape("M5 3 Q2 -27 -6 -42 L-5 -50 L-13 -45 Q-30 -47 -48 -32 "
                      "Q-34 -30 -49 -10 Q-32 -17 -34 1 Q-21 -9 -12 6 Q-7 0 5 3Z", fill, 3)
        plume += shape("M5 2 Q3 -28 -7 -41 L-6 -47 L-13 -42 Q-25 -45 -43 -34 "
                       "Q-23 -40 -16 -39 Q-34 -30 -43 -16 Q-22 -34 -15 -34 "
                       "Q-24 -24 -30 -6 Q-14 -32 -11 -32 L-13 -2 L-7 -22 Z", edge)
    return f'<g transform="{transform}">{plume}</g>'


def mount(phase, gryphon):
    amber, cream = ("#ffc56d", "#fff1c8") if gryphon else ("#f47b42", "#ffcf75")
    # Lion's tail with a tuft, or a curled scorpion sting.
    tail = ("M46 59 C20 38 29 80 6 61 Q5 75 20 72 C33 71 25 45 45 67Z" if gryphon else
            "M49 59 C25 67 32 32 11 43 Q1 49 10 61 L6 65 L24 67 L16 52 L14 56 "
            "Q9 48 17 48 C25 49 19 77 49 68Z")
    body = shape(tail, amber, 2.5)
    body += wing(phase, True, gryphon)
    body += shape("M34 82 L48 66 L90 61 L96 73 L111 75 L109 82 L87 79 L78 71 "
                  "L58 71 L45 85 L30 89Z", "#c07a46", 2)
    body += shape("M81 49 Q71 54 50 55 Q33 52 31 67 L21 76 L11 77 L7 84 L25 82 "
                  "L44 74 Q51 70 54 74 Q69 82 81 74 L90 88 L106 90 L103 82 L96 81 "
                  "L93 70 Q104 58 97 46Z", amber, 3)
    if gryphon:
        body += shape("M70 60 L80 48 L72 46 L90 41 L83 30 L100 37 Q111 34 116 46 "
                      "L103 51 L99 64 L94 61 L85 72 L83 64 L70 68 L77 59Z", cream, 2.5)
        body += shape("M110 43 Q126 42 122 57 Q118 50 106 52Z", amber, 2)
        body += shape("M98 40 L109 43 L104 47Z", INK)
    else:
        body += shape("M68 59 L82 46 L71 44 L92 39 Q78 31 83 22 Q87 32 103 35 "
                      "L109 39 L120 40 L121 50 L116 55 L108 54 L112 60 L99 62 L91 72 "
                      "L88 63 L76 70 L80 58Z", amber, 2.5)
        body += shape("M82 42 L103 38 L91 47 L101 46 L84 60 L87 50Z "
                      "M107 49 L117 49 L112 60Z", cream)
        body += shape("M98 39 L109 41 L104 45Z M115 41 L121 41 L118 45Z", INK)
    return body + wing(phase, False, gryphon)


def atlas(name):
    tiles = []
    for i in range(16):
        figure = mount(tau*i/16, name == "Gryphon")
        tiles.append(f'<g transform="translate({128*(i%4)} {128*(i//4)})">{figure}</g>')
    svg = ('<svg xmlns="http://www.w3.org/2000/svg" width="512" height="512" '
           'stroke-linejoin="round">' + "".join(tiles) + '</svg>')
    # A transparent margin separates all cells so bilinear filtering
    # cannot pull the adjacent pose into the image during motion.
    with Image.open(BytesIO(svg2png(bytestring=svg.encode()))) as sheet:
        sheet.save(MEDIA / f"{name}.tga")


if __name__ == "__main__":
    atlas("Gryphon")
    atlas("Wyvern")
