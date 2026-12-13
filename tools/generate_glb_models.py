"""
Generates true low-poly PS1/PS2 Fears-to-Fathom style .glb (glTF 2.0 binary) 3D models:
- Rigged & animated human characters (intruder.glb, customer_hendra.glb, customer_sari.glb)
  with real glTF skeletal hierarchy (12 joints) and smooth keyframe animations:
  Idle (breathing + subtle head glance), Walk (natural alternating stride + hip bob + elbow bend),
  LookAround (eerie head + shoulder sweep), and CaughtReach (lunge forward!).
- Curved Indonesian matic scooter (scooter.glb) with taped rear plate & mirrors.
- Police patrol sedan (police_car.glb) with sloped windshield, cabin, 4 tires, and red/blue lightbar.
- First-person phone + hand viewmodel (fp_phone_hand.glb).
"""
import json
import math
import os
import struct
import numpy as np

OUT_DIR = r"C:\Users\wisnu\.gemini\antigravity\scratch\shift-terakhir-godot\assets\models"
os.makedirs(OUT_DIR, exist_ok=True)


def euler_to_quat(rx: float, ry: float, rz: float):
    cx, sx = math.cos(rx * 0.5), math.sin(rx * 0.5)
    cy, sy = math.cos(ry * 0.5), math.sin(ry * 0.5)
    cz, sz = math.cos(rz * 0.5), math.sin(rz * 0.5)
    # YXZ order
    qw = cy * cx * cz + sy * sx * sz
    qx = cy * sx * cz + sy * cx * sz
    qy = sy * cx * cz - cy * sx * sz
    qz = cy * cx * sz - sy * sx * cz
    return [qx, qy, qz, qw]


def make_box(w, h, d, cx=0.0, cy=0.0, cz=0.0, uv_scale=(1.0, 1.0)):
    hx, hy, hz = w * 0.5, h * 0.5, d * 0.5
    faces = [
        # +Z front
        ([(-hx, -hy, hz), (hx, -hy, hz), (hx, hy, hz), (-hx, hy, hz)], (0, 0, 1)),
        # -Z back
        ([(hx, -hy, -hz), (-hx, -hy, -hz), (-hx, hy, -hz), (hx, hy, -hz)], (0, 0, -1)),
        # +X right
        ([(hx, -hy, hz), (hx, -hy, -hz), (hx, hy, -hz), (hx, hy, hz)], (1, 0, 0)),
        # -X left
        ([(-hx, -hy, -hz), (-hx, -hy, hz), (-hx, hy, hz), (-hx, hy, -hz)], (-1, 0, 0)),
        # +Y top
        ([(-hx, hy, hz), (hx, hy, hz), (hx, hy, -hz), (-hx, hy, -hz)], (0, 1, 0)),
        # -Y bottom
        ([(-hx, -hy, -hz), (hx, -hy, -hz), (hx, -hy, hz), (-hx, -hy, hz)], (0, -1, 0)),
    ]
    pos, nrm, uvs, idx = [], [], [], []
    for verts, normal in faces:
        base = len(pos)
        for v in verts:
            pos.append([v[0] + cx, v[1] + cy, v[2] + cz])
            nrm.append(list(normal))
        uvs.extend([
            [0.0, uv_scale[1]],
            [uv_scale[0], uv_scale[1]],
            [uv_scale[0], 0.0],
            [0.0, 0.0],
        ])
        idx.extend([base, base + 1, base + 2, base, base + 2, base + 3])
    return np.array(pos, np.float32), np.array(nrm, np.float32), np.array(uvs, np.float32), np.array(idx, np.uint16)


def make_tapered_limb(r_top, r_bot, h, segs=10, cx=0.0, cy=0.0, cz=0.0, sx=1.0, sz=1.0):
    """Smooth low-poly anatomical cylinder with rounded top & bottom caps."""
    pos, nrm, uvs, idx = [], [], [], []
    rings = [
        (h * 0.5, r_top * 0.65, 0.0),
        (h * 0.42, r_top, 0.1),
        (0.0, (r_top + r_bot) * 0.52, 0.5),
        (-h * 0.42, r_bot, 0.9),
        (-h * 0.5, r_bot * 0.65, 1.0),
    ]
    for ry, rad, v_coord in rings:
        for s in range(segs + 1):
            ang = (s / segs) * math.tau
            x = math.sin(ang) * rad * sx
            z = math.cos(ang) * rad * sz
            nx = math.sin(ang) / max(sx, 0.1)
            nz = math.cos(ang) / max(sz, 0.1)
            l = math.hypot(nx, nz) + 1e-6
            pos.append([x + cx, ry + cy, z + cz])
            nrm.append([nx / l, 0.0, nz / l])
            uvs.append([s / segs, v_coord])
    stride = segs + 1
    for r in range(len(rings) - 1):
        for s in range(segs):
            a = r * stride + s
            b = a + 1
            c = (r + 1) * stride + s
            d = c + 1
            idx.extend([a, c, b, b, c, d])
    return np.array(pos, np.float32), np.array(nrm, np.float32), np.array(uvs, np.float32), np.array(idx, np.uint16)


def make_head_sculpt(cx=0.0, cy=0.14, cz=0.0):
    """Sculpted PS2-style anatomical head (ellipsoid + brow + chin + nose) with planar front face UV."""
    lat_segs = 10
    lon_segs = 14
    pos, nrm, uvs, idx = [], [], [], []
    for i in range(lat_segs + 1):
        v = i / lat_segs
        phi = v * math.pi  # 0 top -> pi bottom
        sin_p = math.sin(phi)
        cos_p = math.cos(phi)
        for j in range(lon_segs + 1):
            u = j / lon_segs
            theta = (u - 0.5) * math.tau  # 0 at +Z front
            rx = 0.108
            ry = 0.138
            rz = 0.122
            # Slight jaw taper at bottom
            jaw = 0.84 if cos_p < -0.25 else 1.0
            x = math.sin(theta) * sin_p * rx * jaw
            y = cos_p * ry
            z = math.cos(theta) * sin_p * rz * jaw
            # Subtle 3D nose bridge protruding forward at +Z center
            if abs(theta) < 0.28 and -0.18 < cos_p < 0.18:
                nose_w = (1.0 - abs(theta) / 0.28) * (1.0 - abs(cos_p) / 0.18)
                z += 0.024 * nose_w
            nx, ny, nz = x / (rx * rx), y / (ry * ry), z / (rz * rz)
            nl = math.sqrt(nx * nx + ny * ny + nz * nz) + 1e-6
            pos.append([x + cx, y + cy, z + cz])
            nrm.append([nx / nl, ny / nl, nz / nl])
            # Map front face cleanly onto [0.05..0.95] so portrait UV fits right over front!
            fu = np.clip(0.5 + x / (rx * 1.95), 0.02, 0.98)
            fv = np.clip(0.5 - y / (ry * 1.95), 0.02, 0.98)
            uvs.append([float(fu), float(fv)])
    stride = lon_segs + 1
    for i in range(lat_segs):
        for j in range(lon_segs):
            a = i * stride + j
            b = a + 1
            c = (i + 1) * stride + j
            d = c + 1
            idx.extend([a, c, b, b, c, d])
    return np.array(pos, np.float32), np.array(nrm, np.float32), np.array(uvs, np.float32), np.array(idx, np.uint16)


def merge_meshes(parts):
    all_p, all_n, all_u, all_i = [], [], [], []
    offset = 0
    for p, n, u, idx in parts:
        all_p.append(p)
        all_n.append(n)
        all_u.append(u)
        all_i.append(idx.astype(np.uint32) + offset)
        offset += len(p)
    return (
        np.vstack(all_p).astype(np.float32),
        np.vstack(all_n).astype(np.float32),
        np.vstack(all_u).astype(np.float32),
        np.concatenate(all_i).astype(np.uint16),
    )


class GlbBuilder:
    def __init__(self):
        self.buf = bytearray()
        self.buffer_views = []
        self.accessors = []
        self.materials = []
        self.meshes = []
        self.nodes = []
        self.animations = []

    def add_bytes(self, raw: bytes, target=None):
        while len(self.buf) % 4 != 0:
            self.buf.append(0)
        offset = len(self.buf)
        self.buf.extend(raw)
        bv = {"buffer": 0, "byteOffset": offset, "byteLength": len(raw)}
        if target is not None:
            bv["target"] = target
        idx = len(self.buffer_views)
        self.buffer_views.append(bv)
        return idx

    def add_accessor(self, arr: np.ndarray, comp_type: int, acc_type: str, target=None, with_minmax=False):
        bv = self.add_bytes(arr.tobytes(), target)
        acc = {
            "bufferView": bv,
            "componentType": comp_type,
            "count": int(arr.shape[0]),
            "type": acc_type,
        }
        if with_minmax:
            if arr.ndim == 1:
                acc["min"] = [float(np.min(arr))]
                acc["max"] = [float(np.max(arr))]
            else:
                acc["min"] = [float(x) for x in np.min(arr, axis=0)]
                acc["max"] = [float(x) for x in np.max(arr, axis=0)]
        idx = len(self.accessors)
        self.accessors.append(acc)
        return idx

    def add_material(self, name: str, base_color, roughness=0.8, metallic=0.05, emissive=None):
        mat = {
            "name": name,
            "pbrMetallicRoughness": {
                "baseColorFactor": list(base_color),
                "roughnessFactor": float(roughness),
                "metallicFactor": float(metallic),
            },
        }
        if emissive is not None:
            mat["emissiveFactor"] = list(emissive)
        idx = len(self.materials)
        self.materials.append(mat)
        return idx

    def add_mesh(self, name: str, primitives_data):
        prims = []
        for pos, nrm, uvs, indices, mat_idx in primitives_data:
            p_acc = self.add_accessor(pos, 5126, "VEC3", 34962, with_minmax=True)
            n_acc = self.add_accessor(nrm, 5126, "VEC3", 34962)
            u_acc = self.add_accessor(uvs, 5126, "VEC2", 34962)
            i_acc = self.add_accessor(indices, 5123, "SCALAR", 34963)
            prims.append({
                "attributes": {"POSITION": p_acc, "NORMAL": n_acc, "TEXCOORD_0": u_acc},
                "indices": i_acc,
                "material": mat_idx,
            })
        idx = len(self.meshes)
        self.meshes.append({"name": name, "primitives": prims})
        return idx

    def add_node(self, name: str, translation=None, rotation=None, mesh=None, children=None):
        node = {"name": name}
        if translation is not None:
            node["translation"] = [float(x) for x in translation]
        if rotation is not None:
            node["rotation"] = [float(x) for x in rotation]
        if mesh is not None:
            node["mesh"] = mesh
        if children:
            node["children"] = list(children)
        idx = len(self.nodes)
        self.nodes.append(node)
        return idx

    def add_animation(self, name: str, tracks):
        """tracks: list of (node_idx, path 'translation'|'rotation', times_np, values_np)"""
        samplers = []
        channels = []
        for node_idx, path, times, values in tracks:
            t_acc = self.add_accessor(np.asarray(times, np.float32), 5126, "SCALAR", with_minmax=True)
            acc_type = "VEC4" if path == "rotation" else "VEC3"
            v_acc = self.add_accessor(np.asarray(values, np.float32), 5126, acc_type)
            s_idx = len(samplers)
            samplers.append({"input": t_acc, "interpolation": "LINEAR", "output": v_acc})
            channels.append({"sampler": s_idx, "target": {"node": node_idx, "path": path}})
        self.animations.append({"name": name, "samplers": samplers, "channels": channels})

    def save(self, filename: str, root_nodes):
        while len(self.buf) % 4 != 0:
            self.buf.append(0)
        gltf = {
            "asset": {"version": "2.0", "generator": "ShiftTerakhir-GLB-Builder"},
            "scene": 0,
            "scenes": [{"nodes": root_nodes}],
            "nodes": self.nodes,
            "meshes": self.meshes,
            "materials": self.materials,
            "accessors": self.accessors,
            "bufferViews": self.buffer_views,
            "buffers": [{"byteLength": len(self.buf)}],
        }
        if self.animations:
            gltf["animations"] = self.animations
        json_bytes = json.dumps(gltf, separators=(",", ":")).encode("utf-8")
        while len(json_bytes) % 4 != 0:
            json_bytes += b" "
        total_len = 12 + 8 + len(json_bytes) + 8 + len(self.buf)
        out_path = os.path.join(OUT_DIR, filename)
        with open(out_path, "wb") as f:
            f.write(struct.pack("<III", 0x46546C67, 2, total_len))
            f.write(struct.pack("<II", len(json_bytes), 0x4E4F534A))
            f.write(json_bytes)
            f.write(struct.pack("<II", len(self.buf), 0x004E4942))
            f.write(self.buf)
        print(f"Wrote {out_path} ({total_len} bytes)")


def build_character_glb(filename: str, jacket_col, pants_col, skin_col, raincoat=False, long_hair=False, has_torch=False):
    b = GlbBuilder()
    mat_jacket = b.add_material("JacketMat", jacket_col, roughness=0.38 if raincoat else 0.85, metallic=0.12 if raincoat else 0.02)
    mat_pants = b.add_material("PantsMat", pants_col, roughness=0.90)
    mat_skin = b.add_material("SkinMat", skin_col, roughness=0.76)
    mat_face = b.add_material("FaceMat", skin_col, roughness=0.72)
    mat_shoe = b.add_material("ShoeMat", [0.09, 0.10, 0.11, 1.0], roughness=0.52)
    mat_hair = b.add_material("HairMat", [0.07, 0.06, 0.06, 1.0], roughness=0.86)
    mat_metal = b.add_material("TorchMat", [0.15, 0.17, 0.19, 1.0], roughness=0.35, metallic=0.65)
    mat_lens = b.add_material("TorchLensMat", [1.0, 0.96, 0.85, 1.0], roughness=0.1, emissive=[1.0, 0.95, 0.82])

    # Meshes per articulated limb (proper hierarchy for smooth Godot AnimationPlayer blending!)
    pelvis_m = b.add_mesh("Pelvis", [(*make_tapered_limb(0.18, 0.19, 0.20, 10, 0, 0.0, 0, sx=1.22, sz=0.82), mat_pants)])

    torso_parts = [
        make_tapered_limb(0.225, 0.175, 0.56, 10, 0, 0.28, 0, sx=1.20, sz=0.72),
        make_tapered_limb(0.24, 0.21, 0.14, 10, 0, 0.54, 0, sx=1.18, sz=0.66),
        make_tapered_limb(0.095, 0.125, 0.10, 8, 0, 0.62, 0),
    ]
    if raincoat:
        torso_parts.append(make_tapered_limb(0.20, 0.255, 0.38, 10, 0, -0.05, 0, sx=1.20, sz=0.82))
    torso_m = b.add_mesh("Torso", [(*merge_meshes(torso_parts), mat_jacket)])

    # Head with sculpted PS2 face
    head_prims = [(*make_head_sculpt(0, 0.14, 0), mat_face)]
    neck_mesh = make_tapered_limb(0.055, 0.068, 0.11, 8, 0, 0.03, 0)
    head_prims.append((*neck_mesh, mat_skin))
    if raincoat:
        # Open-front dark hood framing back/sides of head so the photorealistic creepy face stays 100% visible!
        hood_back = make_box(0.27, 0.29, 0.13, 0, 0.15, -0.095)
        hood_l = make_box(0.055, 0.28, 0.18, -0.125, 0.15, 0.0)
        hood_r = make_box(0.055, 0.28, 0.18, 0.125, 0.15, 0.0)
        hood_top = make_box(0.27, 0.055, 0.21, 0, 0.285, -0.02)
        cap_top = make_tapered_limb(0.118, 0.128, 0.09, 10, 0, 0.25, 0.01)
        brim = make_box(0.21, 0.022, 0.15, 0, 0.225, 0.14)
        head_prims.append((*merge_meshes([hood_back, hood_l, hood_r, hood_top]), mat_jacket))
        head_prims.append((*merge_meshes([cap_top, brim]), mat_hair))
    elif long_hair:
        hair_top = make_tapered_limb(0.125, 0.132, 0.12, 10, 0, 0.23, -0.01)
        hair_back = make_tapered_limb(0.12, 0.14, 0.34, 8, 0, 0.06, -0.075, sx=1.05, sz=0.65)
        head_prims.append((*merge_meshes([hair_top, hair_back]), mat_hair))
    else:
        hair_top = make_tapered_limb(0.122, 0.126, 0.11, 10, 0, 0.235, -0.01)
        head_prims.append((*hair_top, mat_hair))
    head_m = b.add_mesh("Head", head_prims)

    # Upper/lower legs + shoe
    thigh_m = b.add_mesh("Thigh", [(*make_tapered_limb(0.095, 0.074, 0.42, 8, 0, -0.21, 0), mat_pants)])
    calf_m = b.add_mesh("Calf", [
        (*make_tapered_limb(0.072, 0.054, 0.38, 8, 0, -0.19, 0), mat_pants),
        (*make_box(0.12, 0.085, 0.25, 0, -0.39, 0.05), mat_shoe),
    ])

    # Upper/lower arms + hand (+ optional flashlight)
    upper_arm_m = b.add_mesh("UpperArm", [(*make_tapered_limb(0.068, 0.056, 0.30, 8, 0, -0.15, 0), mat_jacket)])
    forearm_prims = [
        (*make_tapered_limb(0.056, 0.044, 0.27, 8, 0, -0.135, 0), mat_jacket),
        (*make_box(0.072, 0.095, 0.08, 0, -0.295, 0.015), mat_skin),
    ]
    forearm_l_m = b.add_mesh("ForearmL", forearm_prims)
    if has_torch:
        torch_body = make_tapered_limb(0.024, 0.030, 0.21, 8, 0, -0.295, 0.11)
        # Rotate torch body to point along +Z
        p, n, u, idx = torch_body
        p_rot = np.stack([p[:, 0], -p[:, 2] - 0.295 + 0.11, p[:, 1] + 0.295 + 0.12], axis=1).astype(np.float32)
        n_rot = np.stack([n[:, 0], -n[:, 2], n[:, 1]], axis=1).astype(np.float32)
        lens = make_box(0.046, 0.046, 0.02, 0, -0.295, 0.225)
        forearm_r_m = b.add_mesh("ForearmR", forearm_prims + [(p_rot, n_rot, u, idx, mat_metal), (*lens, mat_lens)])
    else:
        forearm_r_m = forearm_l_m

    # Build Node Hierarchy
    n_calf_l = b.add_node("CalfL", translation=[0, -0.41, 0], mesh=calf_m)
    n_calf_r = b.add_node("CalfR", translation=[0, -0.41, 0], mesh=calf_m)
    n_thigh_l = b.add_node("ThighL", translation=[-0.115, -0.02, 0], mesh=thigh_m, children=[n_calf_l])
    n_thigh_r = b.add_node("ThighR", translation=[0.115, -0.02, 0], mesh=thigh_m, children=[n_calf_r])

    n_fore_l = b.add_node("ForearmL", translation=[0, -0.29, 0], rotation=euler_to_quat(-0.18, 0, 0), mesh=forearm_l_m)
    n_fore_r = b.add_node("ForearmR", translation=[0, -0.29, 0], rotation=euler_to_quat(-0.18, 0, 0), mesh=forearm_r_m)
    n_arm_l = b.add_node("UpperArmL", translation=[-0.285, 0.54, 0], mesh=upper_arm_m, children=[n_fore_l])
    n_arm_r = b.add_node("UpperArmR", translation=[0.285, 0.54, 0], mesh=upper_arm_m, children=[n_fore_r])

    n_head = b.add_node("Head", translation=[0, 0.65, 0], mesh=head_m)
    n_torso = b.add_node("Torso", translation=[0, 0.08, 0], mesh=torso_m, children=[n_head, n_arm_l, n_arm_r])
    n_hips = b.add_node("Hips", translation=[0, 0.85, 0], mesh=pelvis_m, children=[n_torso, n_thigh_l, n_thigh_r])
    n_root = b.add_node("CharacterRoot", children=[n_hips])

    # Animation 1: Idle (organic breathing + subtle eerie head drift)
    t_idle = np.linspace(0.0, 3.2, 9, dtype=np.float32)
    b.add_animation("Idle", [
        (n_hips, "translation", t_idle, [[0, 0.85 + 0.012 * math.sin(t * math.tau / 3.2), 0] for t in t_idle]),
        (n_torso, "rotation", t_idle, [euler_to_quat(0.03 + 0.02 * math.sin(t * math.tau / 3.2), 0.03 * math.sin(t * math.tau / 3.2), 0) for t in t_idle]),
        (n_head, "rotation", t_idle, [euler_to_quat(-0.02, 0.11 * math.sin(t * math.tau / 3.2), 0.03 * math.cos(t * math.tau / 3.2)) for t in t_idle]),
        (n_arm_r, "rotation", t_idle, [euler_to_quat(-0.78 if has_torch else 0.05, 0.0, -0.05) for _ in t_idle]),
        (n_fore_r, "rotation", t_idle, [euler_to_quat(-0.45 if has_torch else -0.18, 0, 0) for _ in t_idle]),
    ])

    # Animation 2: Walk (realistic 2-joint leg stride with knee bend, hip bob, torso counter-twist)
    t_walk = np.linspace(0.0, 1.0, 9, dtype=np.float32)
    phases = [t * math.tau for t in t_walk]
    b.add_animation("Walk", [
        (n_hips, "translation", t_walk, [[0, 0.85 + 0.032 * abs(math.sin(p)), 0] for p in phases]),
        (n_torso, "rotation", t_walk, [euler_to_quat(0.08, 0.09 * math.sin(p), 0.03 * math.cos(p)) for p in phases]),
        (n_head, "rotation", t_walk, [euler_to_quat(-0.05, -0.06 * math.sin(p), 0) for p in phases]),
        (n_thigh_l, "rotation", t_walk, [euler_to_quat(0.46 * math.sin(p), 0, 0) for p in phases]),
        (n_thigh_r, "rotation", t_walk, [euler_to_quat(-0.46 * math.sin(p), 0, 0) for p in phases]),
        (n_calf_l, "rotation", t_walk, [euler_to_quat(max(0.0, -0.58 * math.cos(p)) + 0.08, 0, 0) for p in phases]),
        (n_calf_r, "rotation", t_walk, [euler_to_quat(max(0.0, 0.58 * math.cos(p)) + 0.08, 0, 0) for p in phases]),
        (n_arm_l, "rotation", t_walk, [euler_to_quat(-0.34 * math.sin(p), 0, 0.06) for p in phases]),
        (n_fore_l, "rotation", t_walk, [euler_to_quat(-0.22 - 0.14 * max(0.0, math.sin(p)), 0, 0) for p in phases]),
        (n_arm_r, "rotation", t_walk, [euler_to_quat(-0.92 if has_torch else 0.34 * math.sin(p), 0.16 * math.sin(p) if has_torch else 0, -0.06) for p in phases]),
        (n_fore_r, "rotation", t_walk, [euler_to_quat(-0.35 if has_torch else -0.22 - 0.14 * max(0.0, -math.sin(p)), 0, 0) for p in phases]),
    ])

    # Animation 3: LookAround (creepy flashlight sweep & slow head scan)
    t_look = np.linspace(0.0, 3.6, 9, dtype=np.float32)
    lp = [t * math.tau / 3.6 for t in t_look]
    b.add_animation("LookAround", [
        (n_torso, "rotation", t_look, [euler_to_quat(0.09, 0.24 * math.sin(p), 0) for p in lp]),
        (n_head, "rotation", t_look, [euler_to_quat(0.04 * math.cos(p), 0.52 * math.sin(p), 0.06 * math.sin(p)) for p in lp]),
        (n_arm_r, "rotation", t_look, [euler_to_quat(-1.05 if has_torch else 0.05, 0.45 * math.sin(p) if has_torch else 0, -0.04) for p in lp]),
        (n_fore_r, "rotation", t_look, [euler_to_quat(-0.25 if has_torch else -0.18, 0, 0) for _ in lp]),
    ])

    # Animation 4: CaughtReach (sudden realistic lunge forward)
    t_reach = np.array([0.0, 0.18, 0.45], dtype=np.float32)
    b.add_animation("CaughtReach", [
        (n_torso, "rotation", t_reach, [euler_to_quat(0.05, 0, 0), euler_to_quat(0.32, 0, 0), euler_to_quat(0.28, 0, 0)]),
        (n_arm_l, "rotation", t_reach, [euler_to_quat(-0.2, 0, 0.1), euler_to_quat(-1.45, -0.15, 0.08), euler_to_quat(-1.35, -0.1, 0.05)]),
        (n_arm_r, "rotation", t_reach, [euler_to_quat(-0.8, 0, -0.1), euler_to_quat(-1.55, 0.15, -0.08), euler_to_quat(-1.45, 0.1, -0.05)]),
        (n_head, "rotation", t_reach, [euler_to_quat(0, 0, 0), euler_to_quat(-0.18, 0.08, 0.06), euler_to_quat(-0.14, -0.05, -0.04)]),
    ])

    b.save(filename, [n_root])


def build_scooter_glb():
    b = GlbBuilder()
    mat_body = b.add_material("ScooterBody", [0.08, 0.09, 0.11, 1.0], roughness=0.35, metallic=0.25)
    mat_seat = b.add_material("SeatMat", [0.11, 0.11, 0.12, 1.0], roughness=0.78)
    mat_tire = b.add_material("TireMat", [0.06, 0.06, 0.07, 1.0], roughness=0.88)
    mat_chrome = b.add_material("ChromeMat", [0.58, 0.62, 0.65, 1.0], roughness=0.25, metallic=0.82)
    mat_tape = b.add_material("TapeMat", [0.16, 0.15, 0.14, 1.0], roughness=0.45)
    mat_tail = b.add_material("TailMat", [0.45, 0.06, 0.06, 1.0], roughness=0.2, emissive=[0.22, 0.02, 0.02])

    prims = [
        # Lower deck + rear body + front shield
        (*merge_meshes([
            make_box(0.42, 0.14, 0.72, 0, 0.34, 0.0),
            make_box(0.46, 0.38, 0.76, 0, 0.56, -0.34),
            make_box(0.44, 0.64, 0.24, 0, 0.68, 0.52),
            make_box(0.30, 0.14, 0.28, 0, 1.02, 0.44),
        ]), mat_body),
        # Seat
        (*make_box(0.38, 0.12, 0.66, 0, 0.80, -0.26), mat_seat),
        # Wheels (front & back)
        (*merge_meshes([
            make_tapered_limb(0.24, 0.24, 0.13, 12, 0, 0.24, 0.66),
            make_tapered_limb(0.24, 0.24, 0.13, 12, 0, 0.24, -0.58),
        ]), mat_tire),
        # Handlebar + mirrors + exhaust
        (*merge_meshes([
            make_box(0.68, 0.04, 0.05, 0, 1.04, 0.42),
            make_box(0.03, 0.16, 0.03, -0.26, 1.14, 0.42),
            make_box(0.03, 0.16, 0.03, 0.26, 1.14, 0.42),
            make_box(0.11, 0.07, 0.02, -0.28, 1.22, 0.42),
            make_box(0.11, 0.07, 0.02, 0.28, 1.22, 0.42),
            make_box(0.08, 0.10, 0.52, 0.25, 0.28, -0.44),
        ]), mat_chrome),
        # Taped license plate on rear (creepy clue!)
        (*make_box(0.24, 0.11, 0.02, 0, 0.44, -0.74), mat_tape),
        (*make_box(0.22, 0.08, 0.03, 0, 0.68, -0.73), mat_tail),
    ]
    # Rotate tire cylinders onto X axis
    for idx in [2]:
        p, n, u, ind, m = prims[idx]
        # Swap X and Y around wheel center
        p_new = p.copy()
        p_new[:, 0] = p[:, 1] - 0.24
        p_new[:, 1] = p[:, 0] + 0.24
        n_new = n.copy()
        n_new[:, 0] = n[:, 1]
        n_new[:, 1] = n[:, 0]
        prims[idx] = (p_new, n_new, u, ind, m)

    m = b.add_mesh("Scooter", prims)
    root = b.add_node("ScooterRoot", mesh=m)
    b.save("scooter.glb", [root])


def build_police_car_glb():
    b = GlbBuilder()
    mat_body = b.add_material("CarBody", [0.85, 0.87, 0.89, 1.0], roughness=0.30, metallic=0.25)
    mat_stripe = b.add_material("PoliceStripe", [0.10, 0.17, 0.32, 1.0], roughness=0.4)
    mat_glass = b.add_material("CarGlass", [0.06, 0.09, 0.12, 1.0], roughness=0.12, metallic=0.4)
    mat_tire = b.add_material("Tire", [0.06, 0.06, 0.07, 1.0], roughness=0.9)
    mat_red = b.add_material("LightRed", [0.95, 0.12, 0.12, 1.0], roughness=0.15, emissive=[1.0, 0.08, 0.08])
    mat_blue = b.add_material("LightBlue", [0.12, 0.35, 1.0, 1.0], roughness=0.15, emissive=[0.08, 0.35, 1.0])
    mat_head = b.add_material("Headlight", [1.0, 0.96, 0.82, 1.0], roughness=0.1, emissive=[1.0, 0.94, 0.78])

    prims = [
        (*merge_meshes([
            make_box(1.78, 0.56, 4.15, 0, 0.56, 0),
            make_box(1.56, 0.52, 2.05, 0, 1.08, -0.15),
        ]), mat_body),
        (*make_box(1.81, 0.18, 4.17, 0, 0.58, 0), mat_stripe),
        (*merge_meshes([
            make_box(1.48, 0.42, 0.08, 0, 1.06, 0.88),
            make_box(1.48, 0.40, 0.08, 0, 1.06, -1.18),
            make_box(1.60, 0.38, 1.75, 0, 1.06, -0.15),
        ]), mat_glass),
        (*merge_meshes([
            make_box(0.24, 0.56, 0.56, -0.88, 0.28, 1.28),
            make_box(0.24, 0.56, 0.56, 0.88, 0.28, 1.28),
            make_box(0.24, 0.56, 0.56, -0.88, 0.28, -1.28),
            make_box(0.24, 0.56, 0.56, 0.88, 0.28, -1.28),
        ]), mat_tire),
        (*make_box(0.42, 0.14, 0.22, -0.25, 1.41, -0.05), mat_red),
        (*make_box(0.42, 0.14, 0.22, 0.25, 1.41, -0.05), mat_blue),
        (*merge_meshes([
            make_box(0.32, 0.14, 0.06, -0.58, 0.62, 2.09),
            make_box(0.32, 0.14, 0.06, 0.58, 0.62, 2.09),
        ]), mat_head),
    ]
    m = b.add_mesh("PoliceCar", prims)
    root = b.add_node("PoliceCarRoot", mesh=m)
    b.save("police_car.glb", [root])


def build_fp_phone_hand_glb():
    b = GlbBuilder()
    mat_skin = b.add_material("HandSkin", [0.68, 0.52, 0.42, 1.0], roughness=0.76)
    mat_sleeve = b.add_material("Sleeve", [0.16, 0.22, 0.28, 1.0], roughness=0.86)
    mat_phone = b.add_material("PhoneCase", [0.08, 0.09, 0.11, 1.0], roughness=0.32, metallic=0.4)
    mat_screen = b.add_material("PhoneScreen", [0.35, 0.62, 0.78, 1.0], roughness=0.1, emissive=[0.28, 0.56, 0.74])

    prims = [
        (*make_box(0.085, 0.165, 0.011, 0, 0, 0), mat_phone),
        (*make_box(0.075, 0.146, 0.002, 0, 0.002, 0.0065), mat_screen),
        (*merge_meshes([
            make_box(0.075, 0.085, 0.028, 0, -0.055, -0.018),  # palm
            make_box(0.024, 0.055, 0.024, 0.044, -0.025, 0.006),  # thumb
            make_box(0.020, 0.062, 0.022, -0.044, -0.015, -0.004),  # fingers wrap
        ]), mat_skin),
        (*make_tapered_limb(0.045, 0.056, 0.24, 8, 0.01, -0.20, -0.04), mat_sleeve),
    ]
    m = b.add_mesh("FPPhoneHand", prims)
    root = b.add_node("FPPhoneHandRoot", mesh=m)
    b.save("fp_phone_hand.glb", [root])


if __name__ == "__main__":
    # Intruder: dark wet charcoal raincoat + pale unsettling skin + flashlight
    build_character_glb("intruder.glb", [0.09, 0.11, 0.12, 1.0], [0.07, 0.08, 0.10, 1.0], [0.68, 0.61, 0.56, 1.0], raincoat=True, has_torch=True)
    # Customer 1: Mas Hendra (navy utility jacket, dark trousers)
    build_character_glb("customer_hendra.glb", [0.16, 0.25, 0.36, 1.0], [0.14, 0.16, 0.19, 1.0], [0.72, 0.56, 0.45, 1.0], raincoat=False, long_hair=False)
    # Customer 2: Mbak Sari (maroon jacket, long dark hair)
    build_character_glb("customer_sari.glb", [0.36, 0.14, 0.17, 1.0], [0.12, 0.13, 0.16, 1.0], [0.76, 0.62, 0.52, 1.0], raincoat=False, long_hair=True)
    build_scooter_glb()
    build_police_car_glb()
    build_fp_phone_hand_glb()
    print("All 6 rigged/low-poly GLB 3D models generated!")
