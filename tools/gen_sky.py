import numpy as np, os
from PIL import Image, ImageFilter
ROOT = r"C:\Users\Admin\Downloads\cinderline-17"
W, H = 2048, 1024
rng = np.random.default_rng(1717)
y = np.arange(H)[:, None].astype(np.float32)
x = np.arange(W)[None, :].astype(np.float32)
elev = (0.5 - y / H) * 180.0
az = (x / W) * 360.0
elev2 = np.broadcast_to(elev, (H, W))
az2 = np.broadcast_to(az, (H, W))
t = np.clip(elev2 / 90.0, 0, 1)

hor = np.array([0.205, 0.285, 0.315], np.float32)
mid = np.array([0.050, 0.090, 0.135], np.float32)
zen = np.array([0.010, 0.018, 0.040], np.float32)
c1 = np.clip(t / 0.24, 0, 1)[..., None]
c2 = np.clip((t - 0.24) / 0.76, 0, 1)[..., None]
img = hor * (1 - c1) + mid * c1
img = img * (1 - c2) + zen * c2

# light pollution glow hugging the horizon
for az0, width, col, strength in [(215, 60, [0.50, 0.30, 0.13], 0.85), (40, 46, [0.10, 0.30, 0.34], 0.55), (320, 34, [0.36, 0.20, 0.10], 0.45), (128, 30, [0.20, 0.26, 0.32], 0.35)]:
    d = np.minimum(np.abs(az2 - az0), 360 - np.abs(az2 - az0))
    g = np.exp(-(d / width) ** 2) * np.exp(-np.clip(elev2, 0, 90) / 15.0)
    img += g[..., None] * np.array(col, np.float32) * strength

# smooth periodic cloud field from random Fourier modes (wraps in azimuth, no speckle)
def fbm(seed, modes, kmin, kmax, expo):
    r = np.random.default_rng(seed)
    out = np.zeros((H, W), np.float32)
    lon = np.arange(W, dtype=np.float32) / W * 2 * np.pi
    lat = np.arange(H, dtype=np.float32)[:, None]
    lat_mask = np.abs(np.arange(H)[:, None] - H * 0.5) / (H * 0.5)
    for _ in range(modes):
        kx = r.integers(kmin, kmax + 1) * (1 if r.random() < 0.5 else -1)
        ky = r.integers(1, max(2, kmax // 2 + 2))
        ph = r.random() * 2 * np.pi
        amp = 1.0 / (max(abs(kx), ky) ** expo)
        out += amp * np.cos(kx * lon[None, :] + ky * (lat / H) * 2 * np.pi + ph)
    out -= out.mean()
    out /= max(float(np.abs(out).max()), 1e-6)
    return out
n1 = fbm(5, 26, 2, 7, 1.25)
n2 = fbm(9, 40, 5, 18, 1.2)
n3 = fbm(13, 50, 12, 40, 1.1)
cloud = 0.55 * n1 + 0.30 * n2 + 0.15 * n3
cloud = (cloud + 0.55) / 1.35
cmask = np.clip((cloud - 0.42) * 2.6, 0, 1) * np.clip(elev2 / 10.0, 0, 1) * np.clip((88.0 - elev2) / 18.0 + 0.35, 0, 1)
# density fade right at the zenith to keep the top readable
cmask *= 0.72 + 0.28 * np.cos(np.radians(np.clip(elev2, 0, 90)))
low = np.clip(1.0 - elev2 / 34.0, 0, 1)[..., None]
thin = np.clip(1.0 - elev2 / 8.0, 0, 1)[..., None]
ccol = np.array([0.115, 0.145, 0.190], np.float32) * (1 - 0.35 * t[..., None]) + np.array([0.44, 0.30, 0.18], np.float32) * low * 0.55
img = img * (1 - cmask[..., None] * 0.62) + ccol * cmask[..., None] * 0.62
# warm horizon haze band under the clouds
haze = np.exp(-(np.clip(elev2, 0, 90) / 7.5) ** 2)[..., None]
img = img * (1 - haze * 0.30) + np.array([0.32, 0.31, 0.28], np.float32) * haze * 0.30

# moon with soft halo (azimuth 248, elevation 36)
moon_az, moon_el = 248.0, 36.0
daz = np.minimum(np.abs(az2 - moon_az), 360 - np.abs(az2 - moon_az)) * np.cos(np.radians(np.clip(elev2, -90, 90)))
mdist = np.sqrt((np.radians(daz)) ** 2 + (np.radians(elev2 - moon_el)) ** 2)
halo = np.exp(-(mdist / 0.26) ** 2) * 0.22 + np.exp(-(mdist / 0.085) ** 2) * 0.42
img += halo[..., None] * np.array([0.52, 0.68, 0.74], np.float32)
disk = np.clip(1 - mdist / 0.034, 0, 1) ** 0.5
img = img * (1 - disk[..., None] * 0.9) + np.array([0.84, 0.90, 0.88], np.float32) * disk[..., None] * 0.9

# sparse stars, only high in the sky and away from cloud
stars = rng.random((H, W)).astype(np.float32) ** 14
sprob = rng.random((H, W))
star_mask = (sprob > 0.9975) & (elev2 > 16) & (cmask < 0.35)
img += (np.where(star_mask, stars, 0) * (0.6 + 0.4 * rng.random((H, W)).astype(np.float32)))[..., None] * np.array([0.75, 0.86, 1.0], np.float32) * 1.5

# far skyline silhouette baked along the horizon, three depth layers
horizon_row = H // 2
skyline = np.zeros((H, W), np.float32)
for seed, hmax, base, alpha, col in [(11, 66, 2, 0.55, [0.070, 0.092, 0.105]), (23, 40, 1, 0.78, [0.040, 0.055, 0.066]), (37, 20, 0, 0.94, [0.020, 0.030, 0.038])]:
    r3 = np.random.default_rng(seed)
    n = W // 4
    blocks = np.cumsum(r3.normal(size=n)); blocks -= blocks.min(); blocks /= max(blocks.max(), 1e-6)
    heights = (0.28 + 0.72 * r3.random(n) ** 1.9) * hmax + base
    heights *= (0.45 + 0.55 * blocks)
    col_h = np.repeat(heights, 4)[:W]
    rows = np.arange(H, dtype=np.float32)[:, None]
    top = horizon_row - col_h[None, :]
    mask = np.clip(rows - top + 0.5, 0, 1) * (rows <= horizon_row)
    layercol = np.array(col, np.float32)
    # blend this darker layer over whatever silhouette already exists
    img = img * (1 - mask[..., None] * alpha) + layercol * mask[..., None] * alpha
    skyline = np.maximum(skyline, mask * alpha)
# sparse warm windows in the silhouette band
wr = np.random.default_rng(99)
win = (wr.random((H, W)) > 0.9925) & (skyline > 0.6) & (elev2 < 4.0) & (elev2 > 0.05)
base_img = img.copy()
tone = np.array([1.0, 0.63, 0.28], np.float32)
img[win] = base_img[win] * 0.35 + tone * (0.45 + 0.35 * wr.random(int(win.sum()))[:, None])

# below horizon: dark water/ground
below = np.clip(-elev2 / 10.0, 0, 1)[..., None]
img = img * (1 - below) + np.array([0.018, 0.030, 0.040], np.float32) * below
img = np.clip(img, 0, 1)
img = np.power(img, 1.0 / 1.08)
out = (img * 255).astype(np.uint8)
os.makedirs(os.path.join(ROOT, "assets", "textures"), exist_ok=True)
Image.fromarray(out, "RGB").save(os.path.join(ROOT, "assets", "textures", "sky_panorama.png"), optimize=True)
print("sky generated", out.shape)
