"""
Converts AI-generated photorealistic textures into Fears-to-Fathom retro PS1/PS2 textures
(crisp 256x256 / 512x512 albedo + Sobel PBR Normal Maps + Roughness Maps) and generates
authentic Indonesian minimarket & kostan props/signage + worn ceramic floor & wet raincoat PBR sets.
"""
import os
import glob
import numpy as np
from PIL import Image, ImageDraw, ImageFont, ImageFilter, ImageEnhance

BRAIN_DIR = r"C:\Users\wisnu\.gemini\antigravity\brain\e0bb75e1-fdb5-4dd6-ae10-cd9721d3b7eb"
OUT_DIR = r"C:\Users\wisnu\.gemini\antigravity\scratch\shift-terakhir-godot\assets\textures"
os.makedirs(OUT_DIR, exist_ok=True)


def sobel_normal_map(gray: np.ndarray, strength: float = 2.4) -> Image.Image:
    g = gray.astype(np.float32) / 255.0
    # Tileable wrap-around Sobel gradients
    gx = (
        np.roll(np.roll(g, -1, axis=1), -1, axis=0)
        + 2.0 * np.roll(g, -1, axis=1)
        + np.roll(np.roll(g, -1, axis=1), 1, axis=0)
        - np.roll(np.roll(g, 1, axis=1), -1, axis=0)
        - 2.0 * np.roll(g, 1, axis=1)
        - np.roll(np.roll(g, 1, axis=1), 1, axis=0)
    )
    gy = (
        np.roll(np.roll(g, -1, axis=0), -1, axis=1)
        + 2.0 * np.roll(g, -1, axis=0)
        + np.roll(np.roll(g, -1, axis=0), 1, axis=1)
        - np.roll(np.roll(g, 1, axis=0), -1, axis=1)
        - 2.0 * np.roll(g, 1, axis=0)
        - np.roll(np.roll(g, 1, axis=0), 1, axis=1)
    )
    nx = -gx * strength
    ny = -gy * strength
    nz = np.ones_like(nx)
    norm = np.sqrt(nx * nx + ny * ny + nz * nz) + 1e-6
    rgb = np.stack([(nx / norm * 0.5 + 0.5), (ny / norm * 0.5 + 0.5), (nz / norm * 0.5 + 0.5)], axis=-1)
    return Image.fromarray(np.clip(rgb * 255.0, 0, 255).astype(np.uint8), mode="RGB")


def make_roughness_map(gray: np.ndarray, min_r: float, max_r: float, invert: bool = False) -> Image.Image:
    g = gray.astype(np.float32) / 255.0
    if invert:
        g = 1.0 - g
    r = min_r + g * (max_r - min_r)
    return Image.fromarray(np.clip(r * 255.0, 0, 255).astype(np.uint8), mode="L")


def fbm_noise(h: int, w: int, seed: int = 42) -> np.ndarray:
    rng = np.random.default_rng(seed)
    acc = np.zeros((h, w), dtype=np.float32)
    amp = 0.5
    for scale in [4, 8, 16, 32, 64]:
        small = rng.random((scale, scale), dtype=np.float32)
        up = np.array(Image.fromarray((small * 255).astype(np.uint8)).resize((w, h), Image.Resampling.BICUBIC), dtype=np.float32) / 255.0
        acc += up * amp
        amp *= 0.52
    acc = (acc - acc.min()) / (acc.max() - acc.min() + 1e-6)
    return acc


def retro_grade(img: Image.Image, size=(512, 512), contrast=1.08, saturation=0.88) -> Image.Image:
    img = img.convert("RGB").resize(size, Image.Resampling.LANCZOS)
    img = ImageEnhance.Color(img).enhance(saturation)
    img = ImageEnhance.Contrast(img).enhance(contrast)
    # Subtle photographic film grit
    arr = np.array(img, dtype=np.float32)
    rng = np.random.default_rng(77)
    arr += rng.normal(0.0, 3.2, arr.shape)
    return Image.fromarray(np.clip(arr, 0, 255).astype(np.uint8), mode="RGB")


def process_ai_textures():
    mapping = [
        ("tex_wall_minimarket_*.jpg", "wall_minimarket", (512, 512), 2.2, 0.72, 0.96, False),
        ("tex_wet_asphalt_*.jpg", "wet_asphalt", (512, 512), 3.4, 0.14, 0.72, True),
        ("tex_backroom_wall_*.jpg", "backroom_wall", (512, 512), 3.0, 0.76, 0.98, False),
        ("tex_face_intruder_*.jpg", "face_intruder", (256, 256), 1.4, 0.62, 0.85, False),
        ("tex_face_hendra_*.jpg", "face_hendra", (256, 256), 1.2, 0.65, 0.86, False),
        ("tex_face_sari_*.jpg", "face_sari", (256, 256), 1.1, 0.64, 0.85, False),
        ("tex_shelf_products_*.jpg", "shelf_products", (512, 512), 2.6, 0.35, 0.82, False),
        ("tex_fridge_drinks_*.jpg", "fridge_drinks", (512, 512), 2.0, 0.16, 0.55, False),
        ("tex_kost_wall_*.jpg", "kost_wall", (512, 512), 2.4, 0.75, 0.96, False),
        ("tex_kost_wood_door_*.jpg", "kost_wood_door", (512, 512), 2.8, 0.42, 0.84, False),
    ]
    for pattern, out_name, size, n_str, r_min, r_max, r_inv in mapping:
        matches = glob.glob(os.path.join(BRAIN_DIR, pattern))
        if not matches:
            print(f"WARNING: missing {pattern}")
            continue
        src = Image.open(matches[0])
        albedo = retro_grade(src, size=size)
        albedo.save(os.path.join(OUT_DIR, f"{out_name}.png"))
        gray = np.array(albedo.convert("L"))
        sobel_normal_map(gray, strength=n_str).save(os.path.join(OUT_DIR, f"{out_name}_normal.png"))
        make_roughness_map(gray, r_min, r_max, invert=r_inv).save(os.path.join(OUT_DIR, f"{out_name}_roughness.png"))
        print(f"Processed AI PBR set: {out_name}")


def gen_floor_tile_pbr():
    """Realistic worn 40x40cm Indonesian minimarket ceramic tile with dirty grout & wet scuffs."""
    s = 512
    noise = fbm_noise(s, s, seed=11)
    fine = fbm_noise(s, s, seed=12)
    base = np.zeros((s, s, 3), dtype=np.float32)
    base[:, :, 0] = 178 + (noise - 0.5) * 26 + (fine - 0.5) * 14
    base[:, :, 1] = 183 + (noise - 0.5) * 25 + (fine - 0.5) * 14
    base[:, :, 2] = 174 + (noise - 0.5) * 24 + (fine - 0.5) * 14

    # 2x2 ceramic tiles with subtle tone variation & recessed dirty grout lines
    tile = s // 2
    grout = 6
    rough = np.full((s, s), 0.36, dtype=np.float32) + (noise - 0.5) * 0.18
    height = np.full((s, s), 220.0, dtype=np.float32) + (fine - 0.5) * 18.0
    for ty in range(2):
        for tx in range(2):
            tint = 6.0 if (tx + ty) % 2 == 0 else -5.0
            y0, y1 = ty * tile, (ty + 1) * tile
            x0, x1 = tx * tile, (tx + 1) * tile
            base[y0:y1, x0:x1] += tint
            # Grout border
            for g_slice in [
                (slice(y0, y0 + grout), slice(x0, x1)),
                (slice(y1 - grout, y1), slice(x0, x1)),
                (slice(y0, y1), slice(x0, x0 + grout)),
                (slice(y0, y1), slice(x1 - grout, x1)),
            ]:
                base[g_slice] = [74, 78, 72]
                rough[g_slice] = 0.94
                height[g_slice] = 45.0
    # Subtle muddy shoe scuffs near corners
    scuff = np.clip((fbm_noise(s, s, seed=13) - 0.62) * 2.8, 0.0, 1.0)
    base *= (1.0 - scuff[:, :, None] * 0.28)
    rough = np.clip(rough + scuff * 0.25, 0.15, 0.98)

    Image.fromarray(np.clip(base, 0, 255).astype(np.uint8)).save(os.path.join(OUT_DIR, "floor_tile.png"))
    sobel_normal_map(np.clip(height, 0, 255).astype(np.uint8), strength=3.0).save(os.path.join(OUT_DIR, "floor_tile_normal.png"))
    Image.fromarray(np.clip(rough * 255, 0, 255).astype(np.uint8), mode="L").save(os.path.join(OUT_DIR, "floor_tile_roughness.png"))
    print("Generated PBR set: floor_tile")


def gen_raincoat_pbr():
    """Realistic dark matte-wet waterproof nylon raincoat fabric (no artificial stripes)."""
    s = 256
    n1 = fbm_noise(s, s, seed=21)
    n2 = fbm_noise(s, s, seed=22)
    folds = n1 * 0.65 + n2 * 0.35
    base = np.zeros((s, s, 3), dtype=np.float32)
    base[:, :, 0] = 18 + folds * 18
    base[:, :, 1] = 22 + folds * 20
    base[:, :, 2] = 25 + folds * 22
    # Vertical zipper flap down center
    base[:, s // 2 - 2:s // 2 + 2] = [10, 12, 14]
    rough = np.clip(0.32 + (1.0 - folds) * 0.32, 0.24, 0.72)

    Image.fromarray(np.clip(base, 0, 255).astype(np.uint8)).save(os.path.join(OUT_DIR, "raincoat_dark.png"))
    sobel_normal_map((folds * 255).astype(np.uint8), strength=1.8).save(os.path.join(OUT_DIR, "raincoat_dark_normal.png"))
    Image.fromarray((rough * 255).astype(np.uint8), mode="L").save(os.path.join(OUT_DIR, "raincoat_dark_roughness.png"))
    print("Generated PBR set: raincoat_dark")


def gen_kost_floor_wood_pbr():
    """Clean dark Indonesian teak parquet floorboards with straight subtle grain."""
    s = 512
    n1 = fbm_noise(s, s, seed=31)
    n_fine = fbm_noise(s, s, seed=32)
    # Straight vertical wood fibers (stretched along Y, subtle variation along X)
    fiber = np.array(
        Image.fromarray((n_fine * 255).astype(np.uint8)).resize((64, 512), Image.Resampling.BILINEAR).resize((s, s), Image.Resampling.BICUBIC),
        dtype=np.float32,
    ) / 255.0
    plank_w = s // 4
    base = np.zeros((s, s, 3), dtype=np.float32)
    base[:, :, 0] = 74 + fiber * 24 + (n1 - 0.5) * 12
    base[:, :, 1] = 52 + fiber * 18 + (n1 - 0.5) * 9
    base[:, :, 2] = 36 + fiber * 12 + (n1 - 0.5) * 7
    height = 195 + fiber * 28
    for i, px in enumerate(range(0, s, plank_w)):
        tint = 7.0 if i % 2 == 0 else -5.0
        base[:, px:px + plank_w] += tint
        base[:, px:px + 3] *= 0.35
        height[:, px:px + 3] = 50
        joint_y = (s // 2) if i % 2 == 0 else (s // 4)
        base[joint_y:joint_y + 3, px:px + plank_w] *= 0.42
        height[joint_y:joint_y + 3, px:px + plank_w] = 55
    Image.fromarray(np.clip(base, 0, 255).astype(np.uint8)).save(os.path.join(OUT_DIR, "kost_floor_wood.png"))
    sobel_normal_map(np.clip(height, 0, 255).astype(np.uint8), strength=1.8).save(os.path.join(OUT_DIR, "kost_floor_wood_normal.png"))
    rough = np.clip(0.42 + (1.0 - fiber) * 0.26, 0.30, 0.78)
    Image.fromarray((rough * 255).astype(np.uint8), mode="L").save(os.path.join(OUT_DIR, "kost_floor_wood_roughness.png"))
    print("Generated PBR set: kost_floor_wood")


def get_font(size: int):
    for p in [r"C:\Windows\Fonts\consolab.ttf", r"C:\Windows\Fonts\arialbd.ttf", r"C:\Windows\Fonts\segoeui.ttf"]:
        if os.path.exists(p):
            return ImageFont.truetype(p, size)
    return ImageFont.load_default()


def gen_indonesian_props():
    # 1. Papan Neon JAYA MART 24 JAM
    img = Image.new("RGB", (512, 128), (20, 38, 66))
    d = ImageDraw.Draw(img)
    d.rectangle([0, 0, 512, 20], fill=(204, 38, 42))
    d.rectangle([0, 20, 512, 30], fill=(232, 178, 42))
    d.rectangle([0, 110, 512, 128], fill=(204, 38, 42))
    d.text((28, 42), "JAYA MART", fill=(248, 248, 240), font=get_font(54))
    d.text((370, 52), "24 JAM", fill=(255, 214, 72), font=get_font(30))
    retro_grade(img, (512, 128), contrast=1.12, saturation=0.95).save(os.path.join(OUT_DIR, "jaya_mart_sign.png"))

    # 2. Acoustic Ceiling Grid
    c = Image.new("RGB", (256, 256), (118, 124, 118))
    cd = ImageDraw.Draw(c)
    for gy in range(2):
        for gx in range(2):
            cd.rectangle([gx * 128 + 5, gy * 128 + 5, (gx + 1) * 128 - 5, (gy + 1) * 128 - 5], fill=(154, 160, 152))
    retro_grade(c, (256, 256)).save(os.path.join(OUT_DIR, "ceiling_grid.png"))

    # 3. Locker Metal with ventilation slats
    lk = Image.new("RGB", (256, 512), (68, 78, 84))
    ld = ImageDraw.Draw(lk)
    ld.rectangle([6, 6, 250, 506], outline=(34, 40, 44), width=8)
    for i in range(6):
        ld.rectangle([42, 48 + i * 26, 214, 60 + i * 26], fill=(18, 22, 24))
    ld.rectangle([196, 236, 216, 294], fill=(138, 150, 158))
    lk_g = retro_grade(lk, (256, 512))
    lk_g.save(os.path.join(OUT_DIR, "locker_metal.png"))
    sobel_normal_map(np.array(lk_g.convert("L")), 2.6).save(os.path.join(OUT_DIR, "locker_metal_normal.png"))

    # 4. Electrical Breaker Panel (MCB)
    br = Image.new("RGB", (256, 256), (86, 92, 90))
    bd = ImageDraw.Draw(br)
    bd.rectangle([8, 8, 248, 248], outline=(36, 40, 38), width=8)
    bd.polygon([(128, 38), (190, 148), (66, 148)], fill=(218, 178, 36), outline=(28, 24, 14))
    bd.text((114, 78), "!", fill=(20, 20, 20), font=get_font(58))
    bd.text((64, 176), "PANEL MCB", fill=(212, 54, 54), font=get_font(26))
    retro_grade(br, (256, 256)).save(os.path.join(OUT_DIR, "breaker_panel.png"))

    # 5. Cardboard Restock Box
    cb = Image.new("RGB", (256, 256), (138, 102, 66))
    cbd = ImageDraw.Draw(cb)
    cbd.rectangle([0, 118, 256, 138], fill=(104, 74, 44))
    cbd.text((34, 52), "AIR MINERAL", fill=(42, 34, 24), font=get_font(28))
    cbd.text((76, 170), "ISI 24", fill=(42, 34, 24), font=get_font(28))
    retro_grade(cb, (256, 256)).save(os.path.join(OUT_DIR, "cardboard_box.png"))

    # 6. Promo Poster & CCTV Warning Sign
    p1 = Image.new("RGB", (256, 384), (178, 36, 36))
    p1d = ImageDraw.Draw(p1)
    p1d.rectangle([12, 12, 244, 372], outline=(244, 204, 52), width=6)
    p1d.text((42, 38), "PROMO", fill=(255, 224, 68), font=get_font(48))
    p1d.text((38, 104), "Tengah Malam", fill=(255, 255, 255), font=get_font(28))
    p1d.text((36, 195), "KOPI + MIE", fill=(255, 242, 178), font=get_font(32))
    p1d.text((54, 255), "Rp 12.000", fill=(255, 224, 68), font=get_font(32))
    retro_grade(p1, (256, 384)).save(os.path.join(OUT_DIR, "promo_poster.png"))

    cw = Image.new("RGB", (256, 128), (225, 222, 208))
    cwd = ImageDraw.Draw(cw)
    cwd.rectangle([6, 6, 250, 122], outline=(190, 32, 32), width=6)
    cwd.text((28, 22), "AREA DIPANTAU", fill=(180, 26, 26), font=get_font(26))
    cwd.text((46, 62), "CCTV 24 JAM", fill=(24, 24, 24), font=get_font(28))
    retro_grade(cw, (256, 128)).save(os.path.join(OUT_DIR, "cctv_warning.png"))

    # 7. Counter Front Wood/Laminate (Indomaret/Alfamart style)
    ct = Image.new("RGB", (256, 256), (38, 62, 82))
    ctd = ImageDraw.Draw(ct)
    ctd.rectangle([0, 26, 256, 48], fill=(184, 42, 46))
    ctd.rectangle([0, 48, 256, 58], fill=(224, 172, 44))
    retro_grade(ct, (256, 256)).save(os.path.join(OUT_DIR, "counter_front.png"))

    # 8. Soft radial contact shadow decal texture (alpha gradient for grounded AO!)
    yy, xx = np.mgrid[-1:1:128j, -1:1:128j]
    dist = np.sqrt(xx * xx + yy * yy)
    alpha = (np.clip(1.0 - dist, 0.0, 1.0) ** 1.7) * 185.0
    ao = np.zeros((128, 128, 4), dtype=np.uint8)
    ao[:, :, 3] = alpha.astype(np.uint8)
    Image.fromarray(ao, mode="RGBA").save(os.path.join(OUT_DIR, "contact_shadow.png"))

    print("Generated all Indonesian signage & AO textures!")


if __name__ == "__main__":
    process_ai_textures()
    gen_floor_tile_pbr()
    gen_raincoat_pbr()
    gen_kost_floor_wood_pbr()
    gen_indonesian_props()
    print("All textures & PBR maps ready!")
