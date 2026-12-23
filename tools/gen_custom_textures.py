
import math, random
from pathlib import Path
import numpy as np
from PIL import Image, ImageDraw, ImageFont, ImageFilter, ImageOps

ROOT = Path(__file__).resolve().parent.parent
TEX = ROOT / "assets" / "textures"
UI = ROOT / "assets" / "ui"
FONTS = ROOT / "assets" / "fonts"
SS = 2

def font_path(name):
    p = FONTS / name
    return str(p) if p.exists() else None

F_VN_BOLD = font_path("BeVietnamPro-Bold.ttf")
F_VN_REG = font_path("BeVietnamPro-Regular.ttf")
F_BARLOW_B = font_path("BarlowCondensed-Bold.ttf")
F_BARLOW_M = font_path("BarlowCondensed-Medium.ttf")
F_OSWALD = font_path("Oswald[wght].ttf")
F_MONO = font_path("ShareTechMono-Regular.ttf")

def get_font(path, size):
    if path:
        try:
            return ImageFont.truetype(path, int(size))
        except Exception:
            pass
    return ImageFont.load_default()

def fit_font(path, text, max_w, start_size, min_size=10):
    size = start_size
    while size > min_size:
        f = get_font(path, size)
        try:
            w = f.getlength(text)
        except Exception:
            w = size * len(text) * 0.6
        if w <= max_w:
            return f, size
        size -= 2
    return get_font(path, min_size), min_size

def text_w(draw, text, font):
    try:
        return draw.textlength(text, font=font)
    except Exception:
        return font.size * len(text) * 0.6

def draw_center(draw, cx, y, text, font, fill, stroke_width=0, stroke_fill=None, spacing=0):
    if spacing and spacing > 0:
        # draw char by char centered
        widths = [draw.textlength(ch, font=font) for ch in text]
        total = sum(widths) + spacing * (len(text)-1)
        x = cx - total/2
        for ch, w in zip(text, widths):
            draw.text((x, y), ch, font=font, fill=fill, stroke_width=stroke_width, stroke_fill=stroke_fill)
            x += w + spacing
        return total
    w = text_w(draw, text, font)
    draw.text((cx - w/2, y), text, font=font, fill=fill, stroke_width=stroke_width, stroke_fill=stroke_fill)
    return w

def v_gradient(w, h, top, bottom):
    arr = np.zeros((h, w, 3), dtype=np.float64)
    t = np.linspace(0, 1, h)[:, None, None]
    top_a = np.array(top, dtype=np.float64)[None, None, :]
    bot_a = np.array(bottom, dtype=np.float64)[None, None, :]
    arr[:] = top_a * (1-t) + bot_a * t
    return Image.fromarray(np.clip(arr,0,255).astype(np.uint8), "RGB")

def add_noise(img, amount=10, seed=1):
    arr = np.asarray(img).astype(np.float64)
    rng = np.random.default_rng(seed)
    noise = rng.standard_normal(arr.shape[:2]) * amount
    if arr.ndim == 3:
        arr += noise[:,:,None]
    else:
        arr += noise
    return Image.fromarray(np.clip(arr,0,255).astype(np.uint8), img.mode)

def add_vignette_rgb(img, strength=0.55):
    w,h = img.size
    y,x = np.mgrid[0:h,0:w]
    cx,cy = w/2,h/2
    d = np.sqrt(((x-cx)/(w/2))**2 + ((y-cy)/(h/2))**2)
    factor = 1 - strength*np.clip(d-0.45,0,1)**1.5
    arr = np.asarray(img).astype(np.float64)*factor[:,:,None]
    return Image.fromarray(np.clip(arr,0,255).astype(np.uint8), "RGB")

def grunge_overlay(size, seed=7, dirt=90, scratch=26):
    w,h = size
    rng = random.Random(seed)
    ov = Image.new("RGBA", size, (0,0,0,0))
    d = ImageDraw.Draw(ov)
    for _ in range(dirt):
        x=rng.uniform(0,w); y=rng.uniform(0,h); r=rng.uniform(8,90)
        col = (10,10,12, rng.randint(18,70)) if rng.random()<0.6 else (170,160,140, rng.randint(10,42))
        d.ellipse([x-r,y-r*0.6,x+r,y+r*0.6], fill=col)
    ov = ov.filter(ImageFilter.GaussianBlur(6))
    d = ImageDraw.Draw(ov)
    for _ in range(scratch):
        x=rng.uniform(0,w); y=rng.uniform(0,h); ln=rng.uniform(20,180); a=rng.uniform(0,6.28)
        x2=x+math.cos(a)*ln; y2=y+math.sin(a)*ln
        d.line([x,y,x2,y2], fill=(210,200,180,rng.randint(25,80)), width=rng.randint(1,3))
    for _ in range(500):
        x=rng.uniform(0,w); y=rng.uniform(0,h); r=rng.uniform(0.6,2.6)
        d.ellipse([x-r,y-r,x+r,y+r], fill=(15,15,18,rng.randint(30,110)))
    # streaks downward
    for _ in range(26):
        x=rng.uniform(0,w); y=rng.uniform(0,h*0.4); ln=rng.uniform(40,260)
        d.rectangle([x,y,x+rng.uniform(2,9),y+ln], fill=(8,8,10,rng.randint(20,60)))
    return ov

def hazard(draw, box, color=(255,170,40,255), stripe_w=18, bg=(18,20,24,255)):
    x0,y0,x1,y1 = box
    draw.rectangle(box, fill=bg)
    # diagonal stripes clipped manually by drawing polygons and masking via rectangle region approximation
    offset = - (y1-y0)
    x = x0 + offset
    while x < x1:
        draw.polygon([(x,y1),(x+stripe_w,y1),(x+stripe_w+(y1-y0),y0),(x+(y1-y0),y0)], fill=color)
        x += stripe_w*2
    draw.rectangle(box, outline=(0,0,0,110), width=2)

def barcode(draw, x, y, w, h, seed=3, color=(225,225,215,255)):
    rng = random.Random(seed)
    cx = x
    while cx < x+w:
        bw = rng.choice([2,3,4,6,9])
        if rng.random() < 0.82:
            draw.rectangle([cx,y,cx+bw,y+h], fill=color)
        cx += bw + rng.choice([2,3,4])

def wear_alpha(img, seed=9, erase_prob=0.035):
    arr = np.asarray(img).astype(np.float64)
    if arr.shape[2] < 4:
        return img
    rng = np.random.default_rng(seed)
    mask = rng.random(arr.shape[:2]) > erase_prob
    # blotches: low-res random upscaled
    small = rng.random((img.size[1]//16+2, img.size[0]//16+2))
    blotch = np.asarray(Image.fromarray((small*255).astype(np.uint8)).resize(img.size, Image.BILINEAR)).astype(np.float64)/255.0
    arr[:,:,3] *= mask * np.clip(blotch*1.6, 0.25, 1.0)
    return Image.fromarray(np.clip(arr,0,255).astype(np.uint8), "RGBA")

def glow_composite(base, layer, blur=8, alpha_scale=1.0):
    glow = layer.filter(ImageFilter.GaussianBlur(blur))
    if alpha_scale != 1.0:
        a = glow.split()[3].point(lambda v: int(v*alpha_scale))
        glow.putalpha(a)
    out = base.copy()
    out.alpha_composite(glow)
    out.alpha_composite(layer)
    return out

def save_final(img_ss, final_size, path, mode_png=True):
    out = img_ss.resize(final_size, Image.LANCZOS)
    path.parent.mkdir(parents=True, exist_ok=True)
    if path.suffix.lower() == ".png":
        out.save(path, optimize=True)
    else:
        out.convert("RGB").save(path, quality=90)
    print("tex %-28s %s size=%d" % (path.name, str(out.size), path.stat().st_size), flush=True)
    return out

# ---------- EMBLEMS (drawn at SS 1024) ----------
def emblem_directorate():
    S = 512*SS
    img = Image.new("RGBA",(S,S),(0,0,0,0))
    glow = Image.new("RGBA",(S,S),(0,0,0,0))
    d = ImageDraw.Draw(img); g = ImageDraw.Draw(glow)
    amber=(255,176,64,255); off=(238,232,216,255); dim=(200,190,165,255)
    cx=cy=S//2; R=S*0.40
    # outer broken ring
    for (st,en) in [( -30,120),(140,250),(270,320)]:
        d.arc([cx-R,cy-R,cx+R,cy+R], start=st, end=en, fill=off, width=10*SS)
        g.arc([cx-R,cy-R,cx+R,cy+R], start=st, end=en, fill=amber, width=10*SS)
    d.arc([cx-R*0.82,cy-R*0.82,cx+R*0.82,cy+R*0.82], start=20, end=330, fill=dim, width=3*SS)
    # triangle
    tri=[(cx,cy-R*0.78),(cx-R*0.72,cy+R*0.62),(cx+R*0.72,cy+R*0.62)]
    d.line(tri+[tri[0]], fill=off, width=9*SS, joint="curve")
    # eye shape (vesica) using two arcs
    ew=R*0.62; eh=R*0.30
    d.arc([cx-ew,cy-eh,cx+ew,cy+eh], start=180, end=360, fill=amber, width=10*SS)
    d.arc([cx-ew,cy-eh,cx+ew,cy+eh], start=0, end=180, fill=amber, width=10*SS)
    # iris
    ir=R*0.24
    d.ellipse([cx-ir,cy-ir,cx+ir,cy+ir], fill=amber)
    g.ellipse([cx-ir,cy-ir,cx+ir,cy+ir], fill=amber)
    # pupil cut (dark)
    pr=R*0.10
    d.ellipse([cx-pr,cy-pr,cx+pr,cy+pr], fill=(12,14,20,255))
    # vertical sight line + ticks
    d.line([cx,cy-R*0.78,cx,cy-ir-10*SS], fill=off, width=5*SS)
    d.line([cx,cy+ir+10*SS,cx,cy+R*0.62], fill=off, width=5*SS)
    for ang in [0,90,180,270]:
        a=math.radians(ang); x1=cx+math.cos(a)*R*0.88; y1=cy+math.sin(a)*R*0.88
        x2=cx+math.cos(a)*R*0.98; y2=cy+math.sin(a)*R*0.98
        d.line([x1,y1,x2,y2], fill=amber, width=7*SS)
    img = glow_composite(img, glow, blur=10*SS, alpha_scale=0.55)
    img = wear_alpha(img, seed=21, erase_prob=0.025)
    return img

def emblem_relay():
    S = 512*SS
    img = Image.new("RGBA",(S,S),(0,0,0,0))
    glow = Image.new("RGBA",(S,S),(0,0,0,0))
    d = ImageDraw.Draw(img); g = ImageDraw.Draw(glow)
    teal=(64,224,208,255); amber=(255,176,64,255); off=(238,232,216,255)
    cx=cy=S//2
    # broken ring bottom
    d.arc([cx-S*0.40,cy-S*0.40,cx+S*0.40,cy+S*0.40], start=35, end=305, fill=teal, width=8*SS)
    # phoenix wings: sweeping arcs
    for sgn in (-1,1):
        for k in range(3):
            r=S*(0.20+k*0.085)
            start = 200 if sgn<0 else -20
            # draw arc segment on wing side
            d.arc([cx-r*sgn*0.2-r, cy-r*0.55, cx-r*sgn*0.2+r, cy+r*0.55], start=180 if sgn<0 else 0, end=300 if sgn<0 else 120, fill=amber if k==1 else teal, width=(9-k*2)*SS)
        # wing polygon feathers
        pts=[]
        for k in range(5):
            x=cx+sgn*S*(0.10+k*0.055); y=cy+S*(0.16-k*0.045)
            pts.append((x,y))
        d.line(pts, fill=off, width=6*SS)
    # tower: broken vertical mast with zigzag
    top_y=cy-S*0.30; bot_y=cy+S*0.34
    d.line([cx,top_y,cx,cy-S*0.02], fill=off, width=12*SS)
    d.line([cx,cy+S*0.03,cx-S*0.07,cy+S*0.15], fill=off, width=9*SS)
    d.line([cx-S*0.07,cy+S*0.15,cx+S*0.05,cy+S*0.23], fill=off, width=9*SS)
    d.line([cx+S*0.05,cy+S*0.23,cx,bot_y], fill=off, width=9*SS)
    # cross braces
    for yy in [cy-S*0.10, cy+S*0.08, cy+S*0.24]:
        d.line([cx-S*0.07,yy+S*0.04,cx+S*0.07,yy-S*0.04], fill=teal, width=5*SS)
    # beacon
    br=S*0.055
    d.ellipse([cx-br,top_y-br,cx+br,top_y+br], fill=amber)
    g.ellipse([cx-br,top_y-br,cx+br,top_y+br], fill=amber)
    # broadcast arcs
    for k,r in enumerate([S*0.10,S*0.17,S*0.24]):
        d.arc([cx-r,top_y-r,cx+r,top_y+r], start=300, end=60, fill=teal, width=8*SS)
        d.arc([cx-r,top_y-r,cx+r,top_y+r], start=120, end=240, fill=teal, width=8*SS)
    img = glow_composite(img, glow, blur=12*SS, alpha_scale=0.7)
    img = wear_alpha(img, seed=31, erase_prob=0.02)
    return img

def draw_emblem_into(base, emblem_ss, cx, cy, size):
    em = emblem_ss.resize((size,size), Image.LANCZOS)
    base.alpha_composite(em, (int(cx-size/2), int(cy-size/2)))

# ---------- POSTERS ----------
def poster_base(w,h,seed,top=(18,26,34),bottom=(8,10,14)):
    img = v_gradient(w,h,top,bottom).convert("RGBA")
    img = add_noise(img.convert("RGB"), amount=9, seed=seed).convert("RGBA")
    img = add_vignette_rgb(img.convert("RGB"), 0.5).convert("RGBA")
    return img

def poster_silence1():
    Wd,Ht=512,768; W,H=Wd*SS,Ht*SS
    img = poster_base(W,H,seed=101)
    d = ImageDraw.Draw(img)
    off=(238,232,216,255); amber=(255,176,64,255); teal=(120,180,190,255)
    d.rectangle([18*SS,18*SS,W-18*SS,H-18*SS], outline=off, width=3*SS)
    d.rectangle([28*SS,28*SS,W-28*SS,H-28*SS], outline=(255,176,64,160), width=1*SS)
    # header stripe
    d.rectangle([28*SS,34*SS,W-28*SS,62*SS], fill=amber)
    f,sz = fit_font(F_MONO,"MERIDIAN-17 // DIRECTORATE", W-80*SS, 23*SS)
    draw_center(d, W//2, 39*SS, "MERIDIAN-17 // DIRECTORATE", f, (12,14,18,255))
    # emblem
    em = emblem_directorate()
    draw_emblem_into(img, em, W//2, 210*SS, 300*SS)
    d = ImageDraw.Draw(img)
    f1,_ = fit_font(F_VN_BOLD,"IM LẶNG", W-70*SS, 118*SS)
    draw_center(d, W//2, 385*SS, "IM LẶNG", f1, off, stroke_width=2*SS, stroke_fill=(0,0,0,255))
    f2,_ = fit_font(F_VN_BOLD,"LÀ AN TOÀN", W-70*SS, 92*SS)
    draw_center(d, W//2, 500*SS, "LÀ AN TOÀN", f2, amber, stroke_width=2*SS, stroke_fill=(0,0,0,255))
    d.line([90*SS,625*SS,W-90*SS,625*SS], fill=off, width=3*SS)
    f3,_ = fit_font(F_BARLOW_B,"SILENCE IS SAFETY", W-90*SS, 34*SS)
    draw_center(d, W//2, 638*SS, "SILENCE IS SAFETY", f3, off)
    f4,_ = fit_font(F_VN_REG,"ĐỒNG HÀNH CÙNG TỔNG CỤC MERIDIAN-17", W-70*SS, 24*SS)
    # may need two lines if too long: fit_font already reduces
    draw_center(d, W//2, 682*SS, "ĐỒNG HÀNH CÙNG TỔNG CỤC MERIDIAN-17", f4, teal)
    barcode(d, W//2-90*SS, 706*SS, 180*SS, 20*SS, seed=5, color=(220,215,200,220))
    f5 = get_font(F_MONO, 14*SS)
    draw_center(d, W//2, 730*SS, "FORM 17-S  -  REPORT NOISE", f5, (170,165,150,255))
    img = img.resize((Wd,Ht), Image.LANCZOS).convert("RGBA")
    img.alpha_composite(grunge_overlay((Wd,Ht), seed=102, dirt=110, scratch=34))
    img = add_noise(img.convert("RGB"), amount=7, seed=103).convert("RGBA")
    return img

def poster_silence2():
    Wd,Ht=512,768; W,H=Wd*SS,Ht*SS
    img = poster_base(W,H,seed=201,top=(30,24,16),bottom=(9,10,13))
    d = ImageDraw.Draw(img)
    off=(238,232,216,255); amber=(255,150,50,255)
    d.rectangle([16*SS,16*SS,W-16*SS,H-16*SS], outline=amber, width=4*SS)
    # big eye emblem variant horizontal bar (closed eye)
    em = emblem_directorate()
    draw_emblem_into(img, em, W//2, 200*SS, 330*SS)
    d = ImageDraw.Draw(img)
    d.rectangle([60*SS,188*SS,W-60*SS,214*SS], fill=(10,12,16,235))
    d.rectangle([60*SS,188*SS,W-60*SS,192*SS], fill=amber)
    f1,_ = fit_font(F_BARLOW_B,"SILENCE", W-60*SS, 130*SS)
    draw_center(d, W//2, 400*SS, "SILENCE", f1, off, stroke_width=2*SS, stroke_fill=(0,0,0,255))
    f2,_ = fit_font(F_VN_BOLD,"IS SAFETY", W-60*SS, 96*SS)
    draw_center(d, W//2, 530*SS, "IS SAFETY", f2, amber, stroke_width=2*SS, stroke_fill=(0,0,0,255))
    f3,_ = fit_font(F_VN_BOLD,"IM LẶNG LÀ AN TOÀN", W-70*SS, 40*SS)
    draw_center(d, W//2, 640*SS, "IM LẶNG LÀ AN TOÀN", f3, off)
    f4,_ = fit_font(F_VN_REG,"TỔNG CỤC MERIDIAN-17", W-90*SS, 26*SS)
    draw_center(d, W//2, 690*SS, "TỔNG CỤC MERIDIAN-17", f4, (190,180,160,255))
    barcode(d, 60*SS, 716*SS, 150*SS, 24*SS, seed=9)
    f5=get_font(F_MONO,15*SS)
    d.text((230*SS,720*SS), "EYES DOWN", font=f5, fill=(170,160,140,255))
    img = img.resize((Wd,Ht), Image.LANCZOS).convert("RGBA")
    img.alpha_composite(grunge_overlay((Wd,Ht), seed=202, dirt=130, scratch=40))
    # tear bottom corner
    td=ImageDraw.Draw(img)
    td.polygon([(Wd, Ht-70),(Wd-80,Ht),(Wd,Ht)], fill=(32,30,28,255))
    td.line([(Wd,Ht-70),(Wd-80,Ht)], fill=(210,200,180,200), width=2)
    img = add_noise(img.convert("RGB"), amount=7, seed=203).convert("RGBA")
    return img

def paint_drips(img, y, xs, color, seed=1, max_len=90):
    rng=random.Random(seed); d=ImageDraw.Draw(img)
    for x in xs:
        ln=rng.randint(18,max_len); wdt=rng.randint(3,7)
        d.rectangle([x,y,x+wdt,y+ln], fill=color)
        d.ellipse([x-wdt//2,y+ln,x+wdt+wdt//2,y+ln+wdt], fill=color)

def poster_resist1():
    Wd,Ht=512,768; W,H=Wd*SS,Ht*SS
    img = poster_base(W,H,seed=301,top=(22,30,34),bottom=(10,12,16))
    d=ImageDraw.Draw(img)
    teal=(56,230,205,255); amber=(255,176,64,255); off=(240,235,220,255)
    d.rectangle([14*SS,14*SS,W-14*SS,H-14*SS], outline=(56,230,205,180), width=3*SS)
    em=emblem_relay()
    draw_emblem_into(img, em, W//2, 205*SS, 320*SS)
    d=ImageDraw.Draw(img)
    f1,_=fit_font(F_VN_BOLD,"HÃY NGHE", W-50*SS, 125*SS)
    draw_center(d, W//2, 390*SS, "HÃY NGHE", f1, teal, stroke_width=3*SS, stroke_fill=(0,0,0,255))
    f2,_=fit_font(F_BARLOW_B,"FREQUENCY 17", W-80*SS, 44*SS)
    draw_center(d, W//2, 525*SS, "FREQUENCY 17", f2, off)
    f3,_=fit_font(F_VN_BOLD,"TẦN SỐ 17", W-70*SS, 84*SS)
    draw_center(d, W//2, 575*SS, "TẦN SỐ 17", f3, amber, stroke_width=2*SS, stroke_fill=(0,0,0,255))
    f4=get_font(F_MONO,18*SS)
    draw_center(d, W//2, 690*SS, "// BROKEN SILENCE //", f4, (160,220,215,255))
    img = img.resize((Wd,Ht), Image.LANCZOS).convert("RGBA")
    paint_drips(img, 500, [70,120,210,300,390,430], (56,230,205,210), seed=8, max_len=110)
    paint_drips(img, 635, [110,260,360], (255,176,64,200), seed=9, max_len=70)
    img.alpha_composite(grunge_overlay((Wd,Ht), seed=302, dirt=80, scratch=22))
    # spray dots
    rng=random.Random(303); sd=ImageDraw.Draw(img)
    for _ in range(700):
        x=rng.uniform(0,Wd); y=rng.uniform(0,Ht); r=rng.uniform(0.5,2.2)
        col=(56,230,205,90) if rng.random()<0.5 else (255,176,64,80)
        sd.ellipse([x-r,y-r,x+r,y+r], fill=col)
    img = add_noise(img.convert("RGB"), amount=6, seed=304).convert("RGBA")
    return img

def poster_resist2():
    Wd,Ht=512,768; W,H=Wd*SS,Ht*SS
    img = poster_base(W,H,seed=401,top=(16,20,28),bottom=(12,10,10))
    d=ImageDraw.Draw(img)
    teal=(56,230,205,255); amber=(255,176,64,255); off=(240,235,220,255)
    # diagonal slash
    d.polygon([(0,120*SS),(130*SS,0),(170*SS,0),(0,170*SS)], fill=(255,176,64,235))
    d.polygon([(W-130*SS,H),(W,H-170*SS),(W,H),(W-170*SS,H)], fill=(56,230,205,220))
    em=emblem_relay()
    draw_emblem_into(img, em, W//2, 230*SS, 340*SS)
    d=ImageDraw.Draw(img)
    f1,_=fit_font(F_BARLOW_B,"LISTEN", W-60*SS, 120*SS)
    draw_center(d, W//2, 435*SS, "LISTEN", f1, off, stroke_width=2*SS, stroke_fill=(0,0,0,255))
    f2,_=fit_font(F_VN_BOLD,"HÃY NGHE", W-80*SS, 72*SS)
    draw_center(d, W//2, 565*SS, "HÃY NGHE", f2, teal, stroke_width=2*SS, stroke_fill=(0,0,0,255))
    f3,_=fit_font(F_VN_BOLD,"TẦN SỐ 17", W-70*SS, 56*SS)
    draw_center(d, W//2, 645*SS, "TẦN SỐ 17", f3, amber)
    f4=get_font(F_MONO,16*SS)
    draw_center(d, W//2, 715*SS, "17 YEARS OF SILENCE — ENOUGH", f4, (180,190,185,255))
    img = img.resize((Wd,Ht), Image.LANCZOS).convert("RGBA")
    paint_drips(img, 620, [90,180,330,420], (56,230,205,190), seed=12, max_len=80)
    img.alpha_composite(grunge_overlay((Wd,Ht), seed=402, dirt=100, scratch=30))
    td=ImageDraw.Draw(img)
    td.polygon([(0,Ht-90),(70,Ht),(0,Ht)], fill=(28,26,24,255))
    img = add_noise(img.convert("RGB"), amount=7, seed=403).convert("RGBA")
    return img

# ---------- SIGNS ----------
def neon_sign(main_text, sub_text, main_color, path, main_font_path=None):
    Wd,Ht=512,128; W,H=Wd*SS,Ht*SS
    base=Image.new("RGBA",(W,H),(0,0,0,0))
    glow=Image.new("RGBA",(W,H),(0,0,0,0))
    d=ImageDraw.Draw(base); g=ImageDraw.Draw(glow)
    # thin border + corner ticks
    d.rectangle([6*SS,6*SS,W-6*SS,H-6*SS], outline=main_color+(200,), width=2*SS)
    g.rectangle([6*SS,6*SS,W-6*SS,H-6*SS], outline=main_color, width=3*SS)
    for (x,y,x2,y2) in [(6*SS,6*SS,34*SS,6*SS),(6*SS,6*SS,6*SS,30*SS),(W-6*SS,6*SS,W-34*SS,6*SS),(W-6*SS,6*SS,W-6*SS,30*SS),(6*SS,H-6*SS,34*SS,H-6*SS),(6*SS,H-6*SS,6*SS,H-30*SS),(W-6*SS,H-6*SS,W-34*SS,H-6*SS),(W-6*SS,H-6*SS,W-6*SS,H-30*SS)]:
        d.line([x,y,x2,y2], fill=main_color, width=4*SS)
    fp = main_font_path or F_VN_BOLD
    f,_=fit_font(fp, main_text, W-70*SS, 52*SS)
    draw_center(g, W//2, 18*SS, main_text, f, main_color)
    # recolor main text core: draw colored then white center smaller effect via two draws
    draw_center(d, W//2, 18*SS, main_text, f, main_color+(255,), stroke_width=1*SS, stroke_fill=(255,255,255,180))
    if sub_text:
        fs=get_font(F_MONO, 19*SS)
        draw_center(d, W//2, 88*SS, sub_text, fs, (235,238,240,235), spacing=3*SS)
        draw_center(g, W//2, 88*SS, sub_text, fs, main_color, spacing=3*SS)
    # small left/right dots
    d.ellipse([16*SS,H//2-4*SS,24*SS,H//2+4*SS], fill=main_color)
    d.ellipse([W-24*SS,H//2-4*SS,W-16*SS,H//2+4*SS], fill=main_color)
    out = glow_composite(base, glow, blur=5*SS, alpha_scale=0.55)
    out = wear_alpha(out, seed=(sum(main_text.encode())%997), erase_prob=0.004)
    save_final(out, (Wd,Ht), path)
    return out

# ---------- UI ----------
def radial_glow(size, inner_alpha=255, power=2.2):
    y,x=np.mgrid[0:size,0:size]
    cx=cy=size/2
    d=np.sqrt(((x-cx)/(size/2))**2+((y-cy)/(size/2))**2)
    a=np.clip(1-d,0,1)**power*inner_alpha
    arr=np.zeros((size,size,4),dtype=np.uint8)
    arr[:,:,0]=255; arr[:,:,1]=255; arr[:,:,2]=255; arr[:,:,3]=a.astype(np.uint8)
    return Image.fromarray(arr,"RGBA")

def make_crosshair(clamp=False):
    S=128*SS
    img=Image.new("RGBA",(S,S),(0,0,0,0))
    d=ImageDraw.Draw(img)
    white=(255,255,255,255); cx=cy=S//2
    wdt=4*SS
    # ticks: from r1 to r2 along 4 dirs, gap in middle
    r1=16*SS; r2=42*SS
    for (dx,dy) in [(1,0),(-1,0),(0,1),(0,-1)]:
        d.line([cx+dx*r1,cy+dy*r1,cx+dx*r2,cy+dy*r2], fill=white, width=wdt)
        # small end tick perpendicular
        px,py = (dy,-dx)
        ex=cx+dx*r2; ey=cy+dy*r2
        d.line([ex+px*5*SS,ey+py*5*SS,ex-px*5*SS,ey-py*5*SS], fill=white, width=wdt)
    d.ellipse([cx-3*SS,cy-3*SS,cx+3*SS,cy+3*SS], fill=white)
    if clamp:
        R=52*SS; teal=(140,255,240,255)
        # outer broken ring arcs
        for (st,en,col) in [(30,150,white),(210,330,teal)]:
            d.arc([cx-R,cy-R,cx+R,cy+R], start=st, end=en, fill=col, width=4*SS)
        for ang in [0,90,180,270]:
            a=math.radians(ang); x=cx+math.cos(a)*R; y=cy+math.sin(a)*R
            d.ellipse([x-4*SS,y-4*SS,x+4*SS,y+4*SS], fill=white)
        # arrowhead inward top
        d.polygon([(cx,cy-58*SS),(cx-7*SS,cy-48*SS),(cx+7*SS,cy-48*SS)], fill=teal)
    save_final(img, (128,128), UI/("crosshair_clamp.png" if clamp else "crosshair.png"))

def make_logo():
    Wd,Ht=1536,512; W,H=Wd*SS,Ht*SS
    # render at half SS for logo to save memory but still supersampled relative? Use SS=1 internal then upscale logic: we already have W=3072x1024 fine
    base=Image.new("RGBA",(W,H),(0,0,0,0))
    # gradient text mask
    mask=Image.new("L",(W,H),0)
    md=ImageDraw.Draw(mask)
    f_main,_=fit_font(F_BARLOW_B,"CINDERLINE 17", W-220*SS, 240*SS)
    # measure to center
    # draw at y 150*SS
    tw=md.textlength("CINDERLINE 17", font=f_main)
    x0=(W-tw)/2; y0=140*SS
    md.text((x0,y0),"CINDERLINE 17", font=f_main, fill=255)
    # gradient fill teal -> offwhite -> amber horizontal
    grad=np.zeros((H,W,4),dtype=np.uint8)
    xs=np.linspace(0,1,W)
    for xi in range(W):
        t=xs[xi]
        if t<0.5:
            c1=np.array([straight for straight in (64,230,205)],dtype=np.float64); c2=np.array([240,238,225],dtype=np.float64); tt=t*2
        else:
            c1=np.array([240,238,225],dtype=np.float64); c2=np.array([255,165,55],dtype=np.float64); tt=(t-0.5)*2
        col=c1*(1-tt)+c2*tt
        grad[:,xi,0]=col[0]; grad[:,xi,1]=col[1]; grad[:,xi,2]=col[2]; grad[:,xi,3]=255
    grad_img=Image.fromarray(grad,"RGBA")
    grad_img.putalpha(mask)
    base.alpha_composite(grad_img)
    d=ImageDraw.Draw(base)
    amber=(255,176,64,255); teal=(64,224,208,255); off=(238,232,216,255)
    # thin lines above/below main text
    d.rectangle([x0, y0-28*SS, x0+tw, y0-22*SS], fill=teal)
    d.rectangle([x0, y0+255*SS, x0+tw*0.42, y0+261*SS], fill=amber)
    d.rectangle([x0+tw*0.58, y0+255*SS, x0+tw, y0+261*SS], fill=amber)
    f_sub=get_font(F_MONO, 34*SS)
    draw_center(d, W//2, y0+285*SS, "MERIDIAN-17 // TAN SO 17", f_sub, (220,225,225,255), spacing=4*SS)
    # correct Vietnamese subtitle drawn with VN font over mono version position
    f_vn=get_font(F_VN_BOLD, 34*SS)
    # erase mono subtitle area then draw proper text
    # (transparent base: paint transparent rect via mask)
    arr=np.asarray(base).copy(); arr[int(y0+280*SS):int(y0+330*SS), :, 3]=0; base=Image.fromarray(arr,"RGBA"); d=ImageDraw.Draw(base)
    draw_center(d, W//2, y0+288*SS, "MERIDIAN-17  //  TẦN SỐ 17", f_vn, (220,228,228,255), spacing=2*SS)
    # small eye emblem left of subtitle? draw simple eye above main
    cx=W//2; cy=70*SS
    d.arc([cx-90*SS,cy-34*SS,cx+90*SS,cy+34*SS], start=180, end=360, fill=amber, width=5*SS)
    d.arc([cx-90*SS,cy-34*SS,cx+90*SS,cy+34*SS], start=0, end=180, fill=amber, width=5*SS)
    d.ellipse([cx-14*SS,cy-14*SS,cx+14*SS,cy+14*SS], fill=amber)
    d.line([x0-30*SS,cy,x0-90*SS,cy], fill=teal, width=4*SS)
    d.line([x0+tw+30*SS,cy,x0+tw+90*SS,cy], fill=teal, width=4*SS)
    # stencil cuts: horizontal thin transparent slices across main text band
    arr=np.array(base)
    for yy in [y0+70*SS, y0+150*SS]:
        arr[int(yy):int(yy+4*SS), int(x0):int(x0+tw), 3]=0
    base=Image.fromarray(arr,"RGBA")
    # glow copy
    glow=base.filter(ImageFilter.GaussianBlur(8*SS))
    out=Image.new("RGBA",base.size,(0,0,0,0)); out.alpha_composite(glow); out.alpha_composite(base)
    save_final(out,(Wd,Ht), UI/"logo.png")

def main():
    TEX.mkdir(parents=True, exist_ok=True); UI.mkdir(parents=True, exist_ok=True)
    em_d = emblem_directorate()
    save_final(em_d,(512,512), TEX/"emblem_directorate.png")
    em_r = emblem_relay()
    save_final(em_r,(512,512), TEX/"emblem_relay.png")
    # posters (JPG)
    p1=poster_silence1(); TEX.mkdir(parents=True,exist_ok=True); p1.convert("RGB").save(TEX/"poster_silence_1.jpg",quality=90); print("tex poster_silence_1.jpg size=%d"%(TEX/"poster_silence_1.jpg").stat().st_size)
    p2=poster_silence2(); p2.convert("RGB").save(TEX/"poster_silence_2.jpg",quality=90); print("tex poster_silence_2.jpg size=%d"%(TEX/"poster_silence_2.jpg").stat().st_size)
    p3=poster_resist1(); p3.convert("RGB").save(TEX/"poster_resist_1.jpg",quality=90); print("tex poster_resist_1.jpg size=%d"%(TEX/"poster_resist_1.jpg").stat().st_size)
    p4=poster_resist2(); p4.convert("RGB").save(TEX/"poster_resist_2.jpg",quality=90); print("tex poster_resist_2.jpg size=%d"%(TEX/"poster_resist_2.jpg").stat().st_size)
    # signs
    neon_sign("KHU TRO TÀN","ASHEN QUARTER",(255,176,64), TEX/"sign_q1.png")
    neon_sign("KÊNH KHÔ","DRY CANAL",(64,224,208), TEX/"sign_q2.png")
    neon_sign("DÂY CHUYỀN LÒ","FOUNDRY LINE",(255,150,50), TEX/"sign_q3.png")
    neon_sign("THÁP TRUYỀN PHÁT","RELAY SPIRE",(120,230,255), TEX/"sign_q4.png")
    neon_sign("CẤM VƯỢT RÀO","RESTRICTED — DO NOT CROSS",(255,90,60), TEX/"sign_danger.png")
    neon_sign("TỔNG CỤC IM LẶNG","DIRECTORATE OF SILENCE",(255,176,64), TEX/"sign_directorate.png")
    neon_sign("TẦN SỐ 17","FREQUENCY 17",(64,224,208), TEX/"sign_17.png")
    # sky stars
    Wd,Ht=1024,512
    stars=Image.new("RGBA",(Wd,Ht),(0,0,0,0))
    rng=random.Random(777); d=ImageDraw.Draw(stars)
    for _ in range(900):
        x=rng.uniform(0,Wd); y=rng.uniform(0,Ht)
        # milky band density boost diagonally
        if rng.random()<0.45:
            y = x*0.35 + rng.gauss(0,55) + 120
            if y<0 or y>=Ht: continue
        r=rng.choice([0.6,0.8,1.0,1.0,1.4,2.0]); a=rng.randint(60,255)
        col=(255,255,255,a) if rng.random()>0.12 else ((140,255,240,a) if rng.random()<0.5 else (255,200,130,a))
        d.ellipse([x-r,y-r,x+r,y+r], fill=col)
    for _ in range(28):
        x=rng.uniform(0,Wd); y=rng.uniform(0,Ht)
        d.ellipse([x-2,y-2,x+2,y+2], fill=(255,255,255,255))
        d.line([x-7,y,x+7,y], fill=(255,255,255,110), width=1)
        d.line([x,y-7,x,y+7], fill=(255,255,255,110), width=1)
    glow=stars.filter(ImageFilter.GaussianBlur(2))
    out=Image.new("RGBA",stars.size,(0,0,0,0)); out.alpha_composite(glow); out.alpha_composite(stars)
    out.save(TEX/"sky_stars.png",optimize=True); print("tex sky_stars.png size=%d"%((TEX/"sky_stars.png").stat().st_size))
    # UI
    radial_glow(256,255,2.0).save(UI/"glow.png",optimize=True); print("ui glow.png size=%d"%((UI/"glow.png").stat().st_size))
    # spark harder core
    sp=radial_glow(64,255,3.2); sp.save(UI/"spark.png",optimize=True); print("ui spark.png size=%d"%((UI/"spark.png").stat().st_size))
    # rain streak 16x64
    rain=Image.new("RGBA",(16,64),(0,0,0,0)); rd=ImageDraw.Draw(rain)
    for yy in range(64):
        t=yy/63; a=int(200*math.sin(math.pi*t))
        rd.line([7,yy,8,yy], fill=(200,230,255,a), width=2)
    rain=rain.filter(ImageFilter.GaussianBlur(0.6))
    rarr=np.array(rain); rarr[:,:,3]=np.clip(rarr[:,:,3].astype(int)+np.random.default_rng(4).integers(0,9,size=(64,16)),0,255); rain=Image.fromarray(rarr,"RGBA")
    rain.save(UI/"rain.png",optimize=False); print("ui rain.png size=%d"%((UI/"rain.png").stat().st_size))
    make_crosshair(False); make_crosshair(True)
    make_logo()
    # vignette 512
    size=512; y,x=np.mgrid[0:size,0:size]; cx=cy=size/2
    dist=np.sqrt(((x-cx)/(size/2))**2+((y-cy)/(size/2))**2)
    alpha=np.clip((dist-0.55)*180,0,215).astype(np.uint8)
    arr=np.zeros((size,size,4),dtype=np.uint8); arr[:,:,3]=alpha
    Image.fromarray(arr,"RGBA").save(UI/"vignette.png",optimize=True); print("ui vignette.png size=%d"%((UI/"vignette.png").stat().st_size))
    # grain 512
    rngn=np.random.default_rng(55); g=rngn.integers(0,256,size=(512,512),dtype=np.uint8)
    grain=Image.fromarray(g,"L").convert("RGBA"); grain.putalpha(70)
    # make rgb grayish noise alpha varying: keep simple grayscale semi-transparent
    ga=np.array(grain); q=(g//16*16); ga[:,:,0]=q; ga[:,:,1]=q; ga[:,:,2]=q; ga[:,:,3]=(q.astype(np.float64)*0.35).astype(np.uint8); grain=Image.fromarray(ga,"RGBA")
    grain.save(UI/"grain.png",optimize=True); print("ui grain.png size=%d"%((UI/"grain.png").stat().st_size))
    # scanline 128x128
    sc=Image.new("RGBA",(128,128),(0,0,0,0)); sdr=ImageDraw.Draw(sc)
    for yy in range(0,128,4):
        sdr.line([0,yy,127,yy], fill=(0,0,0,95), width=1)
    sarr=np.array(sc); sarr[:,:,3]=np.clip(sarr[:,:,3].astype(int)+np.random.default_rng(6).integers(0,4,size=(128,128))*(sarr[:,:,3]>0),0,255); sc=Image.fromarray(sarr,"RGBA")
    sc.save(UI/"scanline.png",optimize=False); print("ui scanline.png size=%d"%((UI/"scanline.png").stat().st_size))
    # bar_bg 256x24
    bar=Image.new("RGBA",(256,24),(8,13,20,215)); bd=ImageDraw.Draw(bar)
    bd.rectangle([0,0,255,23], outline=(64,224,208,200), width=1)
    bd.line([0,22,255,22], fill=(255,176,64,220), width=2)
    barr=np.array(bar).astype(int); barr[:,:,0:3]+=np.random.default_rng(7).integers(-6,7,size=(24,256,1)); barr=np.clip(barr,0,255).astype(np.uint8); bar=Image.fromarray(barr,"RGBA")
    bar.save(UI/"bar_bg.png",optimize=False); print("ui bar_bg.png size=%d"%((UI/"bar_bg.png").stat().st_size))
    print("TEXTURES_DONE")

if __name__=="__main__":
    main()
