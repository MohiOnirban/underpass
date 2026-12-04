"""Typeset the two original, weathered Orrel Transit prints at their actual print aspect."""
from pathlib import Path
import random
from PIL import Image, ImageDraw, ImageFont
import numpy as np

ROOT = Path(__file__).resolve().parents[1] / "core" / "printwork"
FONTS = Path("/System/Library/Fonts/Supplemental")
W, H = 664, 868
PAPER, INK, BLUE, RUST = "#ddd0a6", "#242f31", "#416264", "#94513a"


def typeface(name, size):
    return ImageFont.truetype(str(FONTS / name), size)


def text(draw, xy, title, size, font="DIN Condensed Bold.ttf", color=INK):
    draw.text(xy, title, font=typeface(font, size), fill=color, anchor="lt")


def weather(image, seed):
    rng = np.random.default_rng(seed)
    coarse = Image.fromarray(rng.integers(30,205,(26,21), dtype=np.uint8)).resize((W,H),Image.Resampling.BICUBIC)
    fine = rng.normal(0,3.4,(H,W))
    y,x = np.mgrid[0:H,0:W]
    edge = np.minimum(np.minimum(x,W-1-x), np.minimum(y,H-1-y))
    wear = np.clip((20-edge)*0.7,0,13)
    plate = np.asarray(image,dtype=float)
    texture = (np.asarray(coarse,dtype=float)-112)*0.16 + fine - wear
    plate += texture[:,:,None]
    # Two fold lines, faded ink pinholes and darker damp along the bottom edge.
    plate += (2.8*np.exp(-abs(y-435)/3.0)-4.8*np.exp(-abs(x-333)/3.5))[:,:,None]
    plate -= (11*(y/H)**7)[:,:,None]
    dots = rng.uniform(size=(H,W)) < 0.012
    plate[dots] = plate[dots]*0.60 + np.array([178,162,129])*0.40
    return Image.fromarray(np.clip(plate,0,255).astype(np.uint8))


def ferry():
    im = Image.new("RGB",(W,H),PAPER)
    d = ImageDraw.Draw(im)
    d.rectangle((21,21,W-22,H-22),outline=INK,width=3)
    text(d,(42,42),"O R R E L    /    R I V E R    S E R V I C E",18,"Arial Narrow Bold.ttf")
    d.line((42,83,622,83),fill=INK,width=3)
    text(d,(40,104),"NORTH FERRY",105)
    text(d,(45,222),"Lower streets to the river",30,"Georgia Italic.ttf")
    d.rectangle((42,287,621,667),fill=BLUE)
    d.ellipse((371,309,498,437),fill="#cda66f")
    for x,y,w in [(47,444,31),(75,420,16),(94,437,25),(118,408,28),(147,425,31),(177,416,22),(202,430,65),(282,406,20),(300,419,47),(342,429,33),(376,419,24),(400,440,23),(538,425,42),(577,406,26),(604,424,17)]:
        d.rectangle((x,y,x+w,506),fill="#748078")
    d.polygon([(42,492),(136,465),(231,481),(345,474),(424,492),(621,450),(621,667),(42,667)],fill=INK)
    rng=random.Random(14)
    for y in range(502,656,5):
        for _ in range(5):
            x=rng.randrange(44,596)
            d.line((x,y,min(616,x+rng.randrange(6,53)),y-2),fill=BLUE,width=1)
    d.polygon([(109,524),(525,511),(476,562),(195,576),(145,562)],fill="#d3bf93")
    d.polygon([(114,528),(521,515),(484,539),(159,552)],fill=RUST)
    d.rectangle((196,476,418,511),fill=PAPER)
    d.polygon([(180,478),(425,478),(414,469),(208,469)],fill=INK)
    for x in range(211,408,25): d.rectangle((x,484,x+14,500),fill=BLUE)
    d.rectangle((309,437,327,469),fill=RUST)
    d.line((277,424,277,476),fill=PAPER,width=3)
    d.line((277,429,205,472),fill=PAPER,width=2)
    text(d,(42,693),"NORTH STAIR    /    QUAYSIDE",34)
    text(d,(44,749),"Foot passengers and bicycles",23,"Georgia.ttf")
    d.line((42,797,621,797),fill=INK,width=2)
    text(d,(45,808),"ORREL MUNICIPAL TRANSIT                                 OMT · R04",16,"Courier New Bold.ttf")
    return weather(im,14)


def route():
    im=Image.new("RGB",(W,H),PAPER)
    d=ImageDraw.Draw(im)
    d.rectangle((0,0,W,154),fill=BLUE)
    text(d,(40,31),"PASSAGE  14",74,color=PAPER)
    text(d,(42,116),"PEDESTRIAN CONNECTIONS",19,"Arial Narrow Bold.ttf",PAPER)
    d.line((150,225,150,371,244,464,244,635),fill=RUST,width=22)
    d.line((116,608,155,582,330,582,437,474,549,474),fill=BLUE,width=13)
    for x,y,t in [(150,221,"South stair"),(150,341,"Meter works"),(244,467,"Passage 14"),(244,582,"North stair"),(244,649,"Ferry landing")]:
        d.ellipse((x-14,y-14,x+14,y+14),fill=PAPER,outline=INK,width=5)
        text(d,(x+33,y-13),t,28,"DIN Alternate Bold.ttf")
    d.arc((156,736,514,1050),185,338,fill=BLUE,width=5)
    text(d,(42,733),"To the river",26,"Georgia Italic.ttf")
    d.line((42,798,621,798),fill=INK,width=2)
    text(d,(44,811),"ORREL MUNICIPAL TRANSIT                           PUBLIC WORKS 14",16,"Courier New Bold.ttf")
    return weather(im,24)


if __name__ == "__main__":
    ROOT.mkdir(parents=True, exist_ok=True)
    ferry().save(ROOT / "north_ferry.webp",quality=90)
    route().save(ROOT / "passage_map.webp",quality=90)
