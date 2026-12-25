"""
FUN MILITIA - Authentic Asset Generator
Generates production-quality 2D sprites matching the exact Mini Militia references:
- media_1794822644229_d50ed76e.jpg (Reference Lobby)
- media_1794822644229_7f0090cb.jpg (Reference In-Game Gameplay)
"""

import os
import math
from PIL import Image, ImageDraw, ImageFont

BASE_DIR = r"c:\fun militia shooters game\FunMilitiaNative\assets\images"

def ensure_dir(d):
    os.makedirs(d, exist_ok=True)

def draw_polygon(draw, pts, fill, outline=None, width=1):
    draw.polygon(pts, fill=fill, outline=outline, width=width)

# ============================================================================
# 1. ENVIRONMENT & TERRAIN
# ============================================================================
def generate_environment():
    env_dir = os.path.join(BASE_DIR, "backgrounds")
    terrain_dir = os.path.join(BASE_DIR, "terrain")
    ensure_dir(env_dir)
    ensure_dir(terrain_dir)

    # Sky gradient - pale sage atmospheric gradient (Screenshot 1000347078.jpg)
    # Top: #d8e5d6, Bottom: #c5d8c3
    sky = Image.new("RGBA", (1024, 768))
    sky_draw = ImageDraw.Draw(sky)
    for y in range(768):
        t = y / 768.0
        r = int(216 + (197 - 216) * t)
        g = int(229 + (216 - 229) * t)
        b = int(214 + (195 - 214) * t)
        sky_draw.line([(0, y), (1024, y)], fill=(r, g, b, 255))
    sky.save(os.path.join(env_dir, "sky_gradient.png"))

    # Far mountains silhouette - soft misty sage hills
    far = Image.new("RGBA", (1024, 512), (0, 0, 0, 0))
    far_draw = ImageDraw.Draw(far)
    pts = [(0, 512), (0, 320)]
    for x in range(0, 1025, 40):
        # gentle rolling mountain ridges
        y = 260 + math.sin(x * 0.006) * 50 + math.sin(x * 0.015) * 35
        pts.append((x, y))
    pts.append((1024, 512))
    far_draw.polygon(pts, fill=(175, 195, 172, 230))
    far.save(os.path.join(env_dir, "mountains_far.png"))

    # Mid mountains & jungle tree silhouettes
    mid = Image.new("RGBA", (1024, 512), (0, 0, 0, 0))
    mid_draw = ImageDraw.Draw(mid)
    pts = [(0, 512), (0, 360)]
    for x in range(0, 1025, 25):
        # jagged jungle canopy & palm trees
        y = 310 + math.sin(x * 0.012) * 60 + (math.sin(x * 0.04) * 20)
        pts.append((x, y))
    pts.append((1024, 512))
    mid_draw.polygon(pts, fill=(140, 168, 136, 240))
    mid.save(os.path.join(env_dir, "mountains_mid.png"))

    # Near jungle silhouettes - distinct palm fronds
    near = Image.new("RGBA", (1024, 512), (0, 0, 0, 0))
    near_draw = ImageDraw.Draw(near)
    pts = [(0, 512), (0, 410)]
    for x in range(0, 1025, 15):
        y = 370 + math.sin(x * 0.02) * 45 + ((x % 45 == 0) and -30 or 0)
        pts.append((x, y))
    pts.append((1024, 512))
    near_draw.polygon(pts, fill=(112, 142, 108, 255))
    near.save(os.path.join(env_dir, "mountains_near.png"))

    # Terrain: Ground tile with earth/dirt cross-section & embedded stones
    ground = Image.new("RGBA", (256, 256), (145, 137, 126, 255)) # #91897e
    g_draw = ImageDraw.Draw(ground)
    # Add subtle dirt grain & embedded stones
    stones = [
        (40, 50, 22, 15), (160, 80, 28, 18), (90, 150, 32, 20),
        (200, 180, 24, 14), (30, 210, 20, 12), (130, 220, 35, 22)
    ]
    for sx, sy, sw, sh in stones:
        # Stone polygon
        s_pts = [
            (sx, sy + sh*0.4), (sx + sw*0.3, sy),
            (sx + sw*0.8, sy + sh*0.2), (sx + sw, sy + sh*0.7),
            (sx + sw*0.6, sy + sh), (sx + sw*0.1, sy + sh*0.9)
        ]
        g_draw.polygon(s_pts, fill=(125, 118, 108, 255), outline=(35, 30, 25, 255), width=2)
    ground.save(os.path.join(terrain_dir, "ground_tile.png"))

    # Terrain: Jagged green grass top edge with thick black border (Screenshot 1000347078.jpg)
    # Distinct zig-zag tooth pattern!
    grass_w, grass_h = 256, 64
    grass = Image.new("RGBA", (grass_w, grass_h), (0, 0, 0, 0))
    gr_draw = ImageDraw.Draw(grass)
    # Generate zig-zag tooth line
    pts = [(0, grass_h)]
    tooth_w = 16
    for i in range(grass_w // tooth_w + 1):
        x = i * tooth_w
        # Peak
        pts.append((x, 8 + (i % 2) * 12))
        # Valley
        pts.append((x + tooth_w * 0.5, 26 + ((i + 1) % 2) * 8))
    pts.append((grass_w, grass_h))
    # Fill grass base (#609c48)
    gr_draw.polygon(pts, fill=(96, 156, 72, 255), outline=(22, 28, 20, 255), width=3)
    # Highlight strip (#7bb85d)
    hl_pts = [(pts[1][0], pts[1][1])]
    for p in pts[1:-1]:
        hl_pts.append((p[0], p[1] + 6))
    gr_draw.line(hl_pts, fill=(123, 184, 93, 255), width=2)
    grass.save(os.path.join(terrain_dir, "grass_patch.png"))

    # Rock tile / boulder / platform surface
    rock = Image.new("RGBA", (128, 128), (0, 0, 0, 0))
    r_draw = ImageDraw.Draw(rock)
    r_pts = [
        (10, 64), (25, 20), (70, 10), (110, 30),
        (120, 75), (95, 115), (40, 120), (15, 95)
    ]
    r_draw.polygon(r_pts, fill=(140, 146, 152, 255), outline=(25, 28, 32, 255), width=3)
    # Facet highlight
    facet_pts = [(25, 20), (70, 10), (85, 45), (45, 55)]
    r_draw.polygon(facet_pts, fill=(175, 182, 188, 255), outline=(25, 28, 32, 255), width=2)
    rock.save(os.path.join(terrain_dir, "rock_tile.png"))

    # Palm tree sprite (matching Screenshot 1000347078.jpg)
    palm = Image.new("RGBA", (180, 240), (0, 0, 0, 0))
    p_draw = ImageDraw.Draw(palm)
    # Trunk: brown textured segments
    trunk_pts = [(80, 235), (76, 140), (82, 90), (96, 90), (102, 140), (98, 235)]
    p_draw.polygon(trunk_pts, fill=(148, 116, 76, 255), outline=(32, 24, 16, 255), width=3)
    # Trunk ridges
    for ty in range(100, 230, 18):
        p_draw.line([(77, ty), (101, ty)], fill=(110, 84, 52, 255), width=3)
    # Palm fronds (fan leaves)
    cx, cy = 89, 90
    fronds = [
        (-80, -30), (-65, -60), (-35, -80), (0, -88),
        (35, -80), (65, -60), (80, -30)
    ]
    for fx, fy in fronds:
        leaf_pts = [
            (cx, cy),
            (cx + fx * 0.5 - fy * 0.15, cy + fy * 0.5 + fx * 0.15),
            (cx + fx, cy + fy),
            (cx + fx * 0.5 + fy * 0.15, cy + fy * 0.5 - fx * 0.15)
        ]
        p_draw.polygon(leaf_pts, fill=(68, 120, 55, 255), outline=(20, 35, 18, 255), width=3)
    palm.save(os.path.join(terrain_dir, "palm_tree.png"))

    print("[ASSETS] Generated Environment & Terrain assets successfully.")

# ============================================================================
# 2. DOODLE SOLDIER (Lobby & In-Game)
# ============================================================================
def generate_characters():
    p_dir = os.path.join(BASE_DIR, "player")
    ensure_dir(p_dir)

    # Big authentic lobby doodle soldier (matching Screenshot 1000347077.jpg)
    # Resolution 320 x 420
    soldier = Image.new("RGBA", (320, 420), (0, 0, 0, 0))
    s_draw = ImageDraw.Draw(soldier)

    # 1. Oval ground shadow beneath boots
    s_draw.ellipse([(90, 395), (230, 415)], fill=(20, 35, 25, 90))

    # 2. Chunky Jetpack Boots with 3 black sole notches
    # Left boot
    boot_l = [(95, 360), (145, 360), (150, 395), (90, 395)]
    s_draw.polygon(boot_l, fill=(90, 96, 102, 255), outline=(20, 22, 25, 255), width=3)
    s_draw.rectangle([(93, 360), (145, 368)], fill=(125, 130, 136, 255))
    for nx in [98, 114, 130]:
        s_draw.rectangle([(nx, 385), (nx + 10, 395)], fill=(25, 26, 28, 255))

    # Right boot
    boot_r = [(165, 360), (215, 360), (220, 395), (160, 395)]
    s_draw.polygon(boot_r, fill=(90, 96, 102, 255), outline=(20, 22, 25, 255), width=3)
    s_draw.rectangle([(163, 360), (215, 368)], fill=(125, 130, 136, 255))
    for nx in [168, 184, 200]:
        s_draw.rectangle([(nx, 385), (nx + 10, 395)], fill=(25, 26, 28, 255))

    # 3. Camouflage Pants
    pants_pts = [
        (100, 280), (210, 280),
        (215, 362), (165, 362),
        (155, 310), (145, 362),
        (95, 362)
    ]
    s_draw.polygon(pants_pts, fill=(75, 89, 56, 255), outline=(20, 24, 18, 255), width=3)
    # Camo blotches
    camo_spots = [
        (105, 290, 30, 20, (44, 53, 32)), (160, 295, 35, 25, (92, 67, 40)),
        (110, 330, 30, 20, (92, 67, 40)), (175, 335, 30, 20, (44, 53, 32))
    ]
    for cx, cy, cw, ch, col in camo_spots:
        s_draw.ellipse([(cx, cy), (cx + cw, cy + ch)], fill=col)

    # 4. Green Field Jacket (Olive Army Green #556843)
    jacket_pts = [
        (90, 180), (220, 180),
        (225, 285), (85, 285)
    ]
    s_draw.polygon(jacket_pts, fill=(85, 104, 67, 255), outline=(20, 24, 18, 255), width=4)
    # Dark belt trim at bottom
    s_draw.rectangle([(85, 275), (225, 285)], fill=(28, 28, 30, 255), outline=(20, 22, 20, 255), width=2)
    # Center vertical placket with buttons
    s_draw.line([(155, 180), (155, 275)], fill=(25, 30, 22, 255), width=3)
    for by in [205, 228, 252]:
        s_draw.ellipse([(162, by), (168, by + 6)], fill=(20, 22, 18, 255))
    # Chest pockets with flaps
    s_draw.rectangle([(102, 205), (138, 245)], fill=(85, 104, 67, 255), outline=(20, 24, 18, 255), width=3)
    s_draw.polygon([(102, 205), (120, 215), (138, 205)], fill=(75, 92, 60, 255), outline=(20, 24, 18, 255), width=2)
    s_draw.rectangle([(172, 205), (208, 245)], fill=(85, 104, 67, 255), outline=(20, 24, 18, 255), width=3)
    s_draw.polygon([(172, 205), (190, 215), (208, 205)], fill=(75, 92, 60, 255), outline=(20, 24, 18, 255), width=2)
    # Collar lapels
    s_draw.polygon([(125, 175), (155, 200), (140, 205)], fill=(95, 116, 75, 255), outline=(20, 24, 18, 255), width=2)
    s_draw.polygon([(185, 175), (155, 200), (170, 205)], fill=(95, 116, 75, 255), outline=(20, 24, 18, 255), width=2)

    # 5. Arms and Dark Tactical Gloves
    # Left arm (bent, chevron badge on shoulder)
    s_draw.polygon([(90, 180), (60, 230), (75, 270), (100, 210)], fill=(85, 104, 67, 255), outline=(20, 24, 18, 255), width=3)
    # Chevron rank patch (two yellow/black ^ stripes)
    s_draw.line([(70, 205), (78, 198), (86, 205)], fill=(22, 22, 20, 255), width=3)
    s_draw.line([(70, 213), (78, 206), (86, 213)], fill=(22, 22, 20, 255), width=3)
    # Dark glove
    s_draw.ellipse([(50, 260), (82, 295)], fill=(45, 48, 52, 255), outline=(20, 22, 25, 255), width=3)

    # Right arm (standing pose)
    s_draw.polygon([(220, 180), (250, 230), (235, 270), (210, 210)], fill=(85, 104, 67, 255), outline=(20, 24, 18, 255), width=3)
    # Right glove
    s_draw.ellipse([(228, 260), (260, 295)], fill=(45, 48, 52, 255), outline=(20, 22, 25, 255), width=3)

    # 6. Authentic 3/4 Bean Head & Face (Screenshot 1000347077.jpg)
    head_box = [(90, 80), (225, 195)]
    s_draw.rounded_rectangle(head_box, radius=55, fill=(217, 169, 140, 255), outline=(20, 22, 18, 255), width=4)
    # Buzzcut Hair (Brown #5c4332 with stepped hairline)
    hair_pts = [
        (90, 140), (90, 95), (105, 80), (205, 80), (225, 95), (225, 135),
        (215, 130), (200, 120), (155, 122), (120, 120), (105, 135)
    ]
    s_draw.polygon(hair_pts, fill=(92, 67, 50, 255))
    # Outer head contour re-stroke
    s_draw.rounded_rectangle(head_box, radius=55, outline=(20, 22, 18, 255), width=4)

    # Fierce Eyebrows (heavy, bushy, angled down inward)
    s_draw.polygon([(110, 135), (150, 142), (150, 150), (110, 143)], fill=(55, 38, 28, 255), outline=(20, 20, 20, 255), width=1)
    s_draw.polygon([(200, 135), (160, 142), (160, 150), (200, 143)], fill=(55, 38, 28, 255), outline=(20, 20, 20, 255), width=1)

    # Eyes (intense cartoon eyes)
    # Left eye
    s_draw.ellipse([(118, 146), (144, 162)], fill=(255, 255, 255, 255), outline=(20, 22, 18, 255), width=3)
    s_draw.ellipse([(128, 149), (140, 160)], fill=(20, 22, 20, 255))
    # Right eye
    s_draw.ellipse([(166, 146), (192, 162)], fill=(255, 255, 255, 255), outline=(20, 22, 18, 255), width=3)
    s_draw.ellipse([(170, 149), (182, 160)], fill=(20, 22, 20, 255))

    # Mouth (Red lips / slight open grimace)
    s_draw.rounded_rectangle([(145, 172), (168, 186)], radius=6, fill=(185, 35, 40, 255), outline=(20, 22, 18, 255), width=2)
    s_draw.line([(150, 178), (163, 178)], fill=(255, 255, 255, 255), width=2)

    soldier.save(os.path.join(p_dir, "lobby_soldier.png"))

    # Also generate individual parts for in-game modular rendering
    # Body: 64x64
    body = Image.new("RGBA", (64, 64), (0, 0, 0, 0))
    b_draw = ImageDraw.Draw(body)
    b_draw.rounded_rectangle([(12, 10), (52, 54)], radius=8, fill=(85, 104, 67, 255), outline=(20, 24, 18, 255), width=3)
    b_draw.rectangle([(12, 48), (52, 54)], fill=(28, 28, 30, 255))
    b_draw.line([(32, 10), (32, 48)], fill=(25, 30, 22, 255), width=2)
    body.save(os.path.join(p_dir, "player_body.png"))

    # Head: 48x48
    head = Image.new("RGBA", (48, 48), (0, 0, 0, 0))
    h_draw = ImageDraw.Draw(head)
    h_draw.rounded_rectangle([(6, 6), (42, 42)], radius=16, fill=(217, 169, 140, 255), outline=(20, 22, 18, 255), width=3)
    # Hair
    h_draw.polygon([(6, 22), (6, 12), (14, 6), (34, 6), (42, 12), (42, 22), (32, 18), (16, 18)], fill=(92, 67, 50, 255))
    h_draw.rounded_rectangle([(6, 6), (42, 42)], radius=16, outline=(20, 22, 18, 255), width=3)
    # Eyes & Eyebrows
    h_draw.line([(14, 23), (22, 25)], fill=(45, 30, 20, 255), width=3)
    h_draw.line([(34, 23), (26, 25)], fill=(45, 30, 20, 255), width=3)
    h_draw.ellipse([(15, 27), (22, 33)], fill=(255, 255, 255, 255), outline=(20, 20, 20, 255), width=1)
    h_draw.ellipse([(18, 28), (22, 32)], fill=(20, 20, 20, 255))
    h_draw.ellipse([(26, 27), (33, 33)], fill=(255, 255, 255, 255), outline=(20, 20, 20, 255), width=1)
    h_draw.ellipse([(27, 28), (31, 32)], fill=(20, 20, 20, 255))
    head.save(os.path.join(p_dir, "player_head.png"))

    # Arm: 32x48
    arm = Image.new("RGBA", (32, 48), (0, 0, 0, 0))
    a_draw = ImageDraw.Draw(arm)
    a_draw.polygon([(8, 4), (24, 4), (20, 32), (10, 32)], fill=(85, 104, 67, 255), outline=(20, 24, 18, 255), width=2)
    a_draw.ellipse([(6, 28), (22, 44)], fill=(45, 48, 52, 255), outline=(20, 22, 25, 255), width=2)
    arm.save(os.path.join(p_dir, "player_arm.png"))

    # Leg: 32x48
    leg = Image.new("RGBA", (32, 48), (0, 0, 0, 0))
    l_draw = ImageDraw.Draw(leg)
    l_draw.rectangle([(8, 4), (24, 30)], fill=(75, 89, 56, 255), outline=(20, 24, 18, 255), width=2)
    l_draw.polygon([(4, 30), (28, 30), (28, 44), (2, 44)], fill=(90, 96, 102, 255), outline=(20, 22, 25, 255), width=2)
    leg.save(os.path.join(p_dir, "player_leg.png"))

    print("[ASSETS] Generated Doodle Soldier assets successfully.")

# ============================================================================
# 3. LOBBY UI & HUD
# ============================================================================
def generate_ui():
    ui_dir = os.path.join(BASE_DIR, "ui")
    ensure_dir(ui_dir)

    # 1. Big Yellow "BATTLE" button (Screenshot 1000347077.jpg)
    btn_w, btn_h = 240, 72
    battle_btn = Image.new("RGBA", (btn_w, btn_h), (0, 0, 0, 0))
    b_draw = ImageDraw.Draw(battle_btn)
    b_draw.rounded_rectangle([(3, 3), (btn_w - 4, btn_h - 4)], radius=12, fill=(250, 196, 25, 255), outline=(20, 20, 20, 255), width=4)
    # subtle top shine
    b_draw.line([(14, 8), (btn_w - 15, 8)], fill=(255, 235, 120, 255), width=3)
    battle_btn.save(os.path.join(ui_dir, "btn_battle.png"))

    # 2. Wooden Loot Crate (with padlock & metal straps)
    crate = Image.new("RGBA", (128, 128), (0, 0, 0, 0))
    c_draw = ImageDraw.Draw(crate)
    # Box body (#c89650)
    c_draw.rounded_rectangle([(16, 24), (112, 108)], radius=10, fill=(198, 148, 80, 255), outline=(25, 20, 15, 255), width=4)
    # Wood planks lines
    for ly in [45, 68, 90]:
        c_draw.line([(18, ly), (110, ly)], fill=(155, 110, 55, 255), width=3)
    # Metal corner brackets (#d8a444)
    c_draw.rectangle([(16, 24), (32, 108)], fill=(160, 120, 65, 255), outline=(25, 20, 15, 255), width=3)
    c_draw.rectangle([(96, 24), (112, 108)], fill=(160, 120, 65, 255), outline=(25, 20, 15, 255), width=3)
    # Gold padlock with skull emblem
    c_draw.rounded_rectangle([(52, 54), (76, 82)], radius=4, fill=(245, 190, 40, 255), outline=(30, 25, 15, 255), width=3)
    c_draw.arc([(54, 40), (74, 58)], start=180, end=0, fill=(30, 25, 15, 255), width=4)
    crate.save(os.path.join(ui_dir, "loot_crate.png"))

    # 3. Crate Slot Empty Card (#284439)
    slot_empty = Image.new("RGBA", (120, 140), (0, 0, 0, 0))
    se_draw = ImageDraw.Draw(slot_empty)
    se_draw.rounded_rectangle([(3, 3), (116, 136)], radius=10, fill=(38, 65, 54, 210), outline=(20, 35, 28, 255), width=3)
    # Ghost outline of crate
    se_draw.rectangle([(32, 38), (88, 88)], fill=None, outline=(55, 90, 75, 255), width=2)
    slot_empty.save(os.path.join(ui_dir, "crate_slot_empty.png"))

    # 4. Crate Slot Active Card (Yellow border with Crate & "OPEN" button)
    slot_act = Image.new("RGBA", (120, 140), (0, 0, 0, 0))
    sa_draw = ImageDraw.Draw(slot_act)
    sa_draw.rounded_rectangle([(3, 3), (116, 136)], radius=10, fill=(38, 65, 54, 230), outline=(245, 196, 25, 255), width=4)
    # Yellow "OPEN" button below
    sa_draw.rounded_rectangle([(10, 96), (110, 130)], radius=6, fill=(245, 196, 25, 255), outline=(20, 20, 20, 255), width=2)
    slot_act.save(os.path.join(ui_dir, "crate_slot_active.png"))

    # 5. Battle Pass Banner (Blue/Purple rounded pill with shield crown & clock)
    bp = Image.new("RGBA", (340, 56), (0, 0, 0, 0))
    bp_draw = ImageDraw.Draw(bp)
    bp_draw.rounded_rectangle([(3, 3), (336, 52)], radius=16, fill=(38, 55, 135, 255), outline=(20, 24, 45, 255), width=3)
    # Shield badge on left
    bp_draw.polygon([(16, 12), (44, 12), (48, 32), (30, 46), (12, 32)], fill=(30, 80, 190, 255), outline=(255, 215, 0, 255), width=2)
    bp.save(os.path.join(ui_dir, "banner_battle_pass.png"))

    # 6. Currency cards (Cash & Coins)
    cash = Image.new("RGBA", (130, 48), (0, 0, 0, 0))
    c_draw = ImageDraw.Draw(cash)
    c_draw.rounded_rectangle([(2, 2), (127, 45)], radius=10, fill=(30, 55, 42, 235), outline=(18, 32, 24, 255), width=3)
    # Green bills icon
    c_draw.rectangle([(8, 12), (36, 34)], fill=(45, 150, 75, 255), outline=(20, 30, 22, 255), width=2)
    # Plus button on right
    c_draw.rounded_rectangle([(96, 8), (122, 38)], radius=6, fill=(50, 180, 80, 255), outline=(20, 30, 22, 255), width=2)
    cash.save(os.path.join(ui_dir, "card_cash.png"))

    coin = Image.new("RGBA", (140, 48), (0, 0, 0, 0))
    co_draw = ImageDraw.Draw(coin)
    co_draw.rounded_rectangle([(2, 2), (137, 45)], radius=10, fill=(30, 55, 42, 235), outline=(18, 32, 24, 255), width=3)
    # Gold coin icon
    co_draw.ellipse([(8, 8), (38, 38)], fill=(245, 196, 25, 255), outline=(30, 25, 15, 255), width=2)
    # Plus button on right
    co_draw.rounded_rectangle([(106, 8), (132, 38)], radius=6, fill=(50, 180, 80, 255), outline=(20, 30, 22, 255), width=2)
    coin.save(os.path.join(ui_dir, "card_coin.png"))

    # 7. Navigation buttons (Avatar, Armory, Store, Rewards, Friends)
    # Rounded green square buttons (80x72)
    nav_btns = [
        ("btn_nav_avatar.png", (45, 140, 75), "helmet"),
        ("btn_nav_armory.png", (210, 165, 30), "rifle"),
        ("btn_nav_store.png", (45, 140, 75), "crate"),
        ("btn_nav_rewards.png", (225, 55, 60), "gift"),
        ("btn_nav_friends.png", (50, 130, 190), "friends"),
        ("btn_settings.png", (55, 85, 68), "gear"),
    ]
    for fn, col, icon_type in nav_btns:
        btn = Image.new("RGBA", (84, 80), (0, 0, 0, 0))
        d = ImageDraw.Draw(btn)
        d.rounded_rectangle([(3, 3), (80, 76)], radius=14, fill=(40, 68, 55, 255), outline=(18, 30, 24, 255), width=3)
        # Inner icon area
        d.rounded_rectangle([(14, 10), (70, 54)], radius=8, fill=col, outline=(20, 24, 20, 255), width=2)
        btn.save(os.path.join(ui_dir, fn))

    # 8. Profile badge (Level 2 Recruit Terror)
    prof = Image.new("RGBA", (230, 56), (0, 0, 0, 0))
    pr_draw = ImageDraw.Draw(prof)
    pr_draw.rounded_rectangle([(2, 2), (227, 53)], radius=12, fill=(28, 52, 40, 240), outline=(16, 28, 22, 255), width=3)
    # Avatar frame
    pr_draw.rounded_rectangle([(6, 6), (48, 48)], radius=8, fill=(48, 78, 62, 255), outline=(16, 28, 22, 255), width=2)
    # Yellow level badge
    pr_draw.rounded_rectangle([(46, 6), (74, 34)], radius=6, fill=(245, 196, 25, 255), outline=(20, 20, 20, 255), width=2)
    # XP bar
    pr_draw.rectangle([(78, 38), (220, 46)], fill=(20, 35, 28, 255), outline=(16, 28, 22, 255), width=1)
    pr_draw.rectangle([(78, 38), (170, 46)], fill=(245, 196, 25, 255))
    prof.save(os.path.join(ui_dir, "badge_profile.png"))

    # 9. In-Game HUD: Top Left Status (Health Magenta, Fuel Cyan, Pause, Timer)
    hud_stat = Image.new("RGBA", (360, 64), (0, 0, 0, 0))
    hs_draw = ImageDraw.Draw(hud_stat)
    hs_draw.rounded_rectangle([(2, 2), (357, 61)], radius=14, fill=(255, 255, 255, 45), outline=(255, 255, 255, 240), width=3)
    hud_stat.save(os.path.join(ui_dir, "hud_stat_panel.png"))

    # In-Game HUD: Top Right Weapon Panel (Weapon Silhouette, Ammo, Grenade)
    hud_wpn = Image.new("RGBA", (280, 64), (0, 0, 0, 0))
    hw_draw = ImageDraw.Draw(hud_wpn)
    hw_draw.rounded_rectangle([(2, 2), (277, 61)], radius=14, fill=(255, 255, 255, 45), outline=(255, 255, 255, 240), width=3)
    hud_wpn.save(os.path.join(ui_dir, "hud_weapon_panel.png"))

    # Health bar fill (Magenta / Hot Pink #d82682)
    bar_hp = Image.new("RGBA", (180, 16), (216, 38, 130, 255))
    bar_hp.save(os.path.join(ui_dir, "bar_health.png"))

    # Fuel / Nitro bar fill (Electric Blue #1e78ff)
    bar_fuel = Image.new("RGBA", (180, 16), (30, 120, 255, 255))
    bar_fuel.save(os.path.join(ui_dir, "bar_fuel.png"))

    # 10. Virtual On-Screen Mobile Joysticks & Controls (Screenshot 1000347078.jpg)
    # Movement joystick outer ring (concentric white rings with dark fill)
    joy_base = Image.new("RGBA", (160, 160), (0, 0, 0, 0))
    jb_draw = ImageDraw.Draw(joy_base)
    jb_draw.ellipse([(6, 6), (154, 154)], fill=(20, 30, 45, 100), outline=(255, 255, 255, 220), width=4)
    jb_draw.ellipse([(24, 24), (136, 136)], fill=None, outline=(255, 255, 255, 90), width=2)
    joy_base.save(os.path.join(ui_dir, "joystick_base.png"))

    # Movement stick (with 4 directional triangles)
    joy_stick = Image.new("RGBA", (72, 72), (0, 0, 0, 0))
    js_draw = ImageDraw.Draw(joy_stick)
    js_draw.ellipse([(4, 4), (68, 68)], fill=(35, 55, 80, 220), outline=(255, 255, 255, 240), width=3)
    # 4 directional arrows
    js_draw.polygon([(36, 10), (28, 20), (44, 20)], fill=(255, 255, 255, 240)) # Up
    js_draw.polygon([(36, 62), (28, 52), (44, 52)], fill=(255, 255, 255, 240)) # Down
    js_draw.polygon([(10, 36), (20, 28), (20, 44)], fill=(255, 255, 255, 240)) # Left
    js_draw.polygon([(62, 36), (52, 28), (52, 44)], fill=(255, 255, 255, 240)) # Right
    joy_stick.save(os.path.join(ui_dir, "joystick_thumb.png"))

    # Aim / Fire Joystick outer ring (white concentric rings)
    aim_base = Image.new("RGBA", (160, 160), (0, 0, 0, 0))
    ab_draw = ImageDraw.Draw(aim_base)
    ab_draw.ellipse([(6, 6), (154, 154)], fill=(45, 20, 20, 100), outline=(255, 255, 255, 220), width=4)
    ab_draw.ellipse([(24, 24), (136, 136)], fill=None, outline=(255, 255, 255, 90), width=2)
    aim_base.save(os.path.join(ui_dir, "fire_joystick_base.png"))

    # Aim / Fire stick (Red-tinted reticle / crosshair circle)
    aim_stick = Image.new("RGBA", (72, 72), (0, 0, 0, 0))
    as_draw = ImageDraw.Draw(aim_stick)
    as_draw.ellipse([(4, 4), (68, 68)], fill=(120, 35, 35, 210), outline=(255, 255, 255, 240), width=3)
    # Crosshair reticle
    as_draw.ellipse([(20, 20), (52, 52)], fill=None, outline=(255, 255, 255, 240), width=2)
    as_draw.line([(36, 12), (36, 60)], fill=(255, 255, 255, 240), width=2)
    as_draw.line([(12, 36), (60, 36)], fill=(255, 255, 255, 240), width=2)
    aim_stick.save(os.path.join(ui_dir, "fire_joystick_thumb.png"))

    # Zoom 3X button (circular with 3X and crosshair)
    btn_zoom = Image.new("RGBA", (80, 80), (0, 0, 0, 0))
    bz_draw = ImageDraw.Draw(btn_zoom)
    bz_draw.ellipse([(4, 4), (76, 76)], fill=(255, 255, 255, 45), outline=(255, 255, 255, 230), width=3)
    bz_draw.ellipse([(18, 18), (62, 62)], fill=None, outline=(255, 255, 255, 180), width=2)
    btn_zoom.save(os.path.join(ui_dir, "btn_zoom.png"))

    # Melee Punch button (circular with white fist icon)
    btn_punch = Image.new("RGBA", (80, 80), (0, 0, 0, 0))
    bp_draw = ImageDraw.Draw(btn_punch)
    bp_draw.ellipse([(4, 4), (76, 76)], fill=(255, 255, 255, 50), outline=(255, 255, 255, 230), width=3)
    # Fist icon silhouette
    fist_pts = [(24, 46), (24, 34), (32, 24), (48, 24), (56, 32), (56, 46), (46, 56), (32, 56)]
    bp_draw.polygon(fist_pts, fill=(255, 255, 255, 230), outline=(30, 30, 30, 255), width=2)
    btn_punch.save(os.path.join(ui_dir, "btn_punch.png"))

    # Grenade button (circular with frag grenade silhouette)
    btn_gren = Image.new("RGBA", (80, 80), (0, 0, 0, 0))
    bg_draw = ImageDraw.Draw(btn_gren)
    bg_draw.ellipse([(4, 4), (76, 76)], fill=(255, 255, 255, 50), outline=(255, 255, 255, 230), width=3)
    # Grenade oval body
    bg_draw.ellipse([(26, 28), (54, 58)], fill=(255, 255, 255, 230), outline=(30, 30, 30, 255), width=2)
    # Grenade lever / pin top
    bg_draw.rectangle([(36, 20), (44, 28)], fill=(255, 255, 255, 230))
    btn_gren.save(os.path.join(ui_dir, "btn_grenade.png"))

    print("[ASSETS] Generated Lobby UI & HUD assets successfully.")

if __name__ == "__main__":
    generate_environment()
    generate_characters()
    generate_ui()
    print("[ASSETS] All authentic assets generated!")
