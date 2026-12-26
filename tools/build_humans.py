#!/usr/bin/env python3
"""Tạo model võ sĩ từ MakeHuman/MPFB2 (tài nguyên CC0).
Dùng: python3 build_humans.py <thư mục repo mpfb2> <thư mục repo makehuman> <thư mục xuất>
Cần: numpy, Pillow."""
import json, struct, sys
import numpy as np
from PIL import Image, ImageFilter

MPFB, MH, OUT = sys.argv[1], sys.argv[2], sys.argv[3]
D = MPFB + '/src/mpfb/data/'
T = MH + '/makehuman/data/targets/macrodetails/'
TEX = 1024

verts, uvs, faces, group = [], [], {}, None
for line in open(D + '3dobjs/base.obj'):
    p = line.split()
    if not p: continue
    if p[0] == 'v': verts.append([float(x) for x in p[1:4]])
    elif p[0] == 'vt': uvs.append([float(p[1]), 1.0 - float(p[2])])
    elif p[0] == 'g': group = p[1]
    elif p[0] == 'f':
        c = [tuple(int(i) - 1 for i in s.split('/')[:2]) for s in p[1:]]
        for k in range(1, len(c) - 1):
            faces.setdefault(group, []).append((c[0], c[k], c[k + 1]))
verts, uvs = np.array(verts), np.array(uvs)
rig = json.load(open(D + 'rigs/standard/rig.game_engine.json'))
rig = rig.get('bones', rig)
weights = json.load(open(D + 'rigs/standard/weights.game_engine.json'))['weights']

BONES = ['pelvis', 'abdomen', 'chest', 'neck', 'head',
         'upperarm_l', 'lowerarm_l', 'hand_l', 'upperarm_r', 'lowerarm_r', 'hand_r',
         'thigh_l', 'calf_l', 'foot_l', 'thigh_r', 'calf_r', 'foot_r']
def merged(name):
    if name in BONES: return name
    if name in ('spine_01', 'spine_02'): return 'abdomen'
    if name == 'spine_03' or name.startswith('clavicle'): return 'chest'
    if name == 'neck_01': return 'neck'
    if name.startswith('ball'): return 'foot' + name[-2:]
    if name.split('_')[0] in ('thumb', 'index', 'middle', 'ring', 'pinky'): return 'hand' + name[-2:]
    return 'pelvis'

def target(path, v, w):
    for line in open(path):
        p = line.split()
        if len(p) == 4 and not line.startswith('#'):
            v[int(p[0])] += w * np.array([float(x) for x in p[1:]])

def smoothstep(a, b, x):
    t = np.clip((x - a) / (b - a), 0, 1)
    return t * t * (3 - 2 * t)

def noise3(p, scale, seed):
    q = p * scale
    i = np.floor(q).astype(np.int64); f = q - i; f = f * f * (3 - 2 * f)
    def h(o):
        k = i + np.array(o)
        n = (k[..., 0] * 374761393 + k[..., 1] * 668265263 + k[..., 2] * 2147483647 + seed * 1274126177) & 0x7fffffff
        n = ((n ^ (n >> 13)) * 1103515245) & 0x7fffffff
        return (n % 10007) / 10007.0
    x = lambda y, z: h((0, y, z)) * (1 - f[..., 0]) + h((1, y, z)) * f[..., 0]
    a = x(0, 0) * (1 - f[..., 1]) + x(1, 0) * f[..., 1]
    b = x(0, 1) * (1 - f[..., 1]) + x(1, 1) * f[..., 1]
    return a * (1 - f[..., 2]) + b * f[..., 2]

def mask(name):
    im = Image.open(D + f'textures/mpfb_{name}.jpg').convert('L').resize((TEX, TEX), Image.LANCZOS)
    return np.array(im) / 255.0

def build(tag, ethnic, muscle, skin, hair_rgb, hairline, stubble):
    v = verts.copy()
    target(T + f'{ethnic}-male-young.target', v, 1.0)
    target(T + 'universal-male-young-maxmuscle-averageweight.target', v, muscle * 0.6)
    target(T + 'universal-male-young-maxmuscle-maxweight.target', v, muscle * 0.4)
    target(T + 'universal-male-young-averagemuscle-averageweight.target', v, 1 - muscle)

    def joint(spec):
        if spec.get('cube_name'):
            idx = sorted({c[0] for f in faces[spec['cube_name']] for c in f})
            return v[idx].mean(0)
        if spec.get('vertex_indices'): return v[spec['vertex_indices']].mean(0)
        if 'vertex_index' in spec: return v[spec['vertex_index']]
        return np.array(spec['default_position'])
    head = {b: joint(rig[b]['head']) for b in rig}
    tail = {b: joint(rig[b]['tail']) for b in rig}

    n = len(v)
    W = np.zeros((n, len(BONES)))
    fine = {}
    for b, lst in weights.items():
        col = np.zeros(n)
        for i, w in lst: col[i] = w
        fine[b] = col
        W[:, BONES.index(merged(b))] += col

    # Nắm tay: gập các ngón trước khi gộp vào xương bàn tay.
    for s in ('_l', '_r'):
        wrist = head['hand' + s]
        nrm = np.cross(head['index_01' + s] - wrist, head['pinky_01' + s] - wrist)
        nrm /= np.linalg.norm(nrm)
        inward = np.array([-np.sign(wrist[0]), -1.0, 0.0])
        if np.dot(nrm, inward) < 0: nrm = -nrm
        for fg, angles in (('index', (70, 85, 55)), ('middle', (72, 88, 55)), ('ring', (74, 88, 55)),
                           ('pinky', (76, 85, 55)), ('thumb', (18, 30, 40))):
            names = [f'{fg}_0{k}{s}' for k in (1, 2, 3)]
            d = head[names[1]] - head[names[0]]
            axis = np.cross(d, nrm); axis /= np.linalg.norm(axis)
            # Xoay từ đốt ngoài vào đốt trong, quanh khớp gốc ban đầu.
            for k in (2, 1, 0):
                a = np.radians(angles[k]); o = head[names[k]]
                infl = sum(fine.get(names[j], 0) for j in range(k, 3))
                rel = v - o
                rot = rel * np.cos(a) + np.cross(axis, rel) * np.sin(a) + np.outer(rel @ axis, axis) * (1 - np.cos(a))
                v += (rot - rel) * np.clip(infl, 0, 1)[:, None]

    # Đổi sang hệ toạ độ game: mét, chân chạm đất, mặt hướng -Z.
    body_idx = sorted({c[0] for f in faces['body'] for c in f})
    floor = v[body_idx, 1].min()
    scale = 1.80 / (v[body_idx, 1].max() - floor)
    def conv(p):
        q = (p - np.array([0, floor, 0])) * scale
        return q * np.array([-1, 1, -1])
    v = conv(v)
    head = {k: conv(p) for k, p in head.items()}
    tail = {k: conv(p) for k, p in tail.items()}

    def normals(pos, tris):
        nr = np.zeros_like(pos)
        t = np.array([[c[0] for c in f] for f in tris])
        fn = np.cross(pos[t[:, 1]] - pos[t[:, 0]], pos[t[:, 2]] - pos[t[:, 0]])
        for k in range(3): np.add.at(nr, t[:, k], fn)
        return nr / (np.linalg.norm(nr, axis=1, keepdims=True) + 1e-12)
    body = faces['body']
    N = normals(v, body)

    # Đắp thêm cơ ở vai, tay, ngực, cổ, đùi cho ra dáng võ sĩ.
    for bone, grow in (('upperarm', 0.009), ('lowerarm', 0.004), ('chest', 0.008), ('neck', 0.007), ('thigh', 0.008), ('calf', 0.004)):
        cols = [i for i, b in enumerate(BONES) if b.startswith(bone)]
        v[:n] += N * (grow * W[:, cols].sum(1))[:, None]
    N = normals(v, body)

    # Độ lõm của bề mặt -> đổ bóng nhẹ cho rãnh cơ.
    nb = np.zeros_like(v); cnt = np.zeros(n)
    for f in body:
        for k in range(3):
            a, b = f[k][0], f[(k + 1) % 3][0]
            nb[a] += v[b]; cnt[a] += 1; nb[b] += v[a]; cnt[b] += 1
    cavity = np.zeros(n)
    m = cnt > 0
    cavity[m] = np.einsum('ij,ij->i', nb[m] / cnt[m, None] - v[m], N[m])
    cavity = np.clip(cavity / 0.0025, -1, 1)

    eye = {}
    for s in 'lr':
        idx = sorted({c[0] for f in faces[f'helper-{s}-eye'] for c in f})
        eye[s] = v[idx].mean(0)
    ey = (eye['l'][1] + eye['r'][1]) / 2
    ez = (eye['l'][2] + eye['r'][2]) / 2
    skull_w = W[:, BONES.index('head')]

    # ---------- Vẽ da lên UV ----------
    pos_map = np.zeros((TEX, TEX, 3)); cav_map = np.zeros((TEX, TEX)); hw_map = np.zeros((TEX, TEX))
    cov = np.zeros((TEX, TEX), bool)
    for f in body:
        vi = [c[0] for c in f]; uv = np.array([uvs[c[1]] for c in f]) * TEX
        x0, y0 = np.floor(uv.min(0)).astype(int); x1, y1 = np.ceil(uv.max(0)).astype(int)
        x0, y0 = max(x0, 0), max(y0, 0); x1, y1 = min(x1, TEX - 1), min(y1, TEX - 1)
        X, Y = np.meshgrid(np.arange(x0, x1 + 1) + .5, np.arange(y0, y1 + 1) + .5)
        a, b, c = uv
        den = (b[1] - c[1]) * (a[0] - c[0]) + (c[0] - b[0]) * (a[1] - c[1])
        if abs(den) < 1e-9: continue
        l0 = ((b[1] - c[1]) * (X - c[0]) + (c[0] - b[0]) * (Y - c[1])) / den
        l1 = ((c[1] - a[1]) * (X - c[0]) + (a[0] - c[0]) * (Y - c[1])) / den
        l2 = 1 - l0 - l1
        ins = (l0 >= -0.02) & (l1 >= -0.02) & (l2 >= -0.02)
        yy, xx = np.nonzero(ins)
        L = np.stack([l0[ins], l1[ins], l2[ins]], 1)
        pos_map[yy + y0, xx + x0] = L @ v[vi]
        cav_map[yy + y0, xx + x0] = L @ cavity[vi]
        hw_map[yy + y0, xx + x0] = L @ skull_w[vi]
        cov[yy + y0, xx + x0] = True
    P = pos_map
    col = np.ones((TEX, TEX, 3)) * np.array(skin)
    col *= (0.90 + 0.20 * noise3(P, 22, 1))[..., None]
    col *= (0.93 + 0.14 * noise3(P, 140, 2))[..., None]
    col *= (0.95 + 0.10 * noise3(P, 600, 3))[..., None]
    red = noise3(P, 45, 4)
    col[..., 1] *= 1 - 0.07 * red; col[..., 2] *= 1 - 0.06 * red
    col *= (1 - 0.30 * np.clip(cav_map, 0, 1) + 0.08 * np.clip(-cav_map, 0, 1))[..., None]
    def blend(a, rgb):
        nonlocal col
        col = col * (1 - a[..., None]) + np.array(rgb) * a[..., None]
    base = np.array(skin)
    blend(0.55 * mask('lips'), base * [0.90, 0.60, 0.62])
    blend(0.65 * mask('aureolae'), base * [0.72, 0.52, 0.50])
    blend(0.25 * mask('ears'), base * [1.05, 0.70, 0.68])
    blend(0.30 * mask('eyelids'), base * [0.80, 0.62, 0.60])
    blend(0.35 * mask('fingernails') + 0.35 * mask('toenails'), [0.85, 0.65, 0.62])
    X_, Yp, Z = P[..., 0], P[..., 1], P[..., 2]
    on_head = smoothstep(0.35, 0.75, hw_map)
    front = smoothstep(ez + 0.085, ez + 0.02, Z)     # 1 = phía trước mặt
    # Lông mày
    for s in 'lr':
        dx = X_ - eye[s][0]
        arch = ey + 0.022 - 3.0 * dx * dx
        a = smoothstep(0.0075, 0.002, np.abs(Yp - arch)) * smoothstep(0.030, 0.018, np.abs(dx)) * front * on_head
        blend(np.clip(a * (0.35 + 0.9 * noise3(P, 900, 5)), 0, 0.92), np.array(hair_rgb) * 0.8)
    # Tóc cắt ngắn
    line = ey + hairline + 0.006 * (noise3(P, 90, 6) - 0.5)
    low = ey - 0.035
    back = smoothstep(ez + 0.05, ez + 0.12, Z)
    hl = line * (1 - back) + low * back
    hair = smoothstep(hl - 0.004, hl + 0.008, Yp) * on_head
    blend(np.clip(hair * (0.72 + 0.45 * noise3(P, 700, 7)), 0, 1), hair_rgb)
    # Râu lún phún
    nose_y = ey - 0.045
    jaw = smoothstep(nose_y, nose_y - 0.02, Yp) * smoothstep(ey - 0.16, ey - 0.12, Yp) * smoothstep(ez + 0.09, ez + 0.05, Z) * on_head
    blend(np.clip(jaw * stubble * (0.4 + 1.2 * noise3(P, 800, 8)), 0, 0.8) * (1 - mask('lips')), hair_rgb)
    img = Image.fromarray((np.clip(col, 0, 1) * 255).astype(np.uint8))
    # Lấp viền UV để không lộ đường nối.
    arr = np.array(img); filled = cov.copy()
    for _ in range(6):
        for sh, ax in ((1, 0), (-1, 0), (1, 1), (-1, 1)):
            src = np.roll(filled, sh, ax) & ~filled
            arr[src] = np.roll(arr, sh, ax)[src]; filled |= src
    arr[~filled] = (base * 255).astype(np.uint8)
    Image.fromarray(arr).save(f'{OUT}/skin_{tag}.png')

    # ---------- Quần, găng ----------
    idx_of = BONES.index
    pelvis_y = head['pelvis'][1]; knee_y = head['calf_l'][1]; hip_y = head['thigh_l'][1]
    waist = pelvis_y + 0.085
    hem = knee_y + (hip_y - knee_y) * 0.48
    core = W[:, [idx_of(b) for b in ('pelvis', 'abdomen', 'thigh_l', 'thigh_r')]].sum(1)
    in_trunk = (core > 0.55) & (v[:, 1] < waist) & (v[:, 1] > hem)
    hand_core = W[:, idx_of('hand_l')] + W[:, idx_of('hand_r')]
    tips = sum(fine.get(f'{f}_0{k}_{s}', 0) for f in ('index', 'middle', 'ring', 'pinky') for k in (2, 3) for s in 'lr')
    tips = tips + sum(fine.get(f'thumb_03_{s}', 0) for s in 'lr')
    fore = W[:, idx_of('lowerarm_l')] + W[:, idx_of('lowerarm_r')]
    cuff = np.zeros(n, bool)
    for s in 'lr':
        a, b = head['lowerarm_' + s], head['hand_' + s]
        t = (v - a) @ (b - a) / ((b - a) @ (b - a))
        cuff |= (t > 0.80) & (t < 1.04) & ((fore + hand_core) > 0.6) & (W[:, idx_of('hand_' + s)] + W[:, idx_of('lowerarm_' + s)] > 0.6)
    in_glove = ((hand_core > 0.45) & (tips < 0.45)) | cuff

    hairmask = smoothstep(ey + hairline, ey + hairline + 0.02, v[:, 1]) * skull_w
    backm = smoothstep(ez + 0.05, ez + 0.12, v[:, 2])
    hairmask = np.maximum(hairmask, backm * smoothstep(ey - 0.03, ey + 0.01, v[:, 1]) * skull_w)
    skin_v = v + N * (0.006 * hairmask)[:, None]

    out_w = []
    for i in range(n):
        order = np.argsort(W[i])[::-1][:4]
        w = W[i][order]
        s = w.sum()
        out_w.append((order, w / s if s > 0 else np.array([1., 0, 0, 0])))

    surfaces = []
    def surface(name, tris, pos, color=None):
        nr = normals(pos, tris)
        keymap, P_, N_, U_, B_, Wt_, C_, I_ = {}, [], [], [], [], [], [], []
        for f in tris:
            # Godot coi mặt trước là chiều kim đồng hồ.
            for vi, ti in (f[0], f[2], f[1]):
                k = (vi, ti)
                if k not in keymap:
                    keymap[k] = len(P_)
                    P_.append(pos[vi]); N_.append(nr[vi]); U_.append(uvs[ti])
                    B_.append(out_w[vi][0]); Wt_.append(out_w[vi][1])
                    C_.append(color(vi) if color else (1, 1, 1))
                I_.append(keymap[k])
        surfaces.append((name, P_, N_, U_, B_, Wt_, C_, I_))

    all_in = lambda f, m_: all(m_[c[0]] for c in f)
    deep = in_trunk & (v[:, 1] < waist - 0.02) & (v[:, 1] > hem + 0.03)
    surface('skin', [f for f in body if not all_in(f, deep)], skin_v)

    loose = 0.010 + 0.016 * smoothstep(hip_y, hem, v[:, 1])
    trunk_v = v + N * loose[:, None]
    for i in np.nonzero(in_trunk)[0]:
        if abs(v[i, 1] - waist) < 0.015: trunk_v[i] = v[i] + N[i] * 0.014
    band = lambda f: np.mean([v[c[0], 1] for c in f]) > waist - 0.045
    trunk = [f for f in body if all_in(f, in_trunk)]
    surface('trunks', [f for f in trunk if not band(f)], trunk_v)
    surface('band', [f for f in trunk if band(f)], trunk_v)

    glove_v = v + N * np.where(cuff, 0.007, 0.013)[:, None]
    glove = [f for f in body if all_in(f, in_glove)]
    surface('glove', [f for f in glove if not all_in(f, cuff)], glove_v)
    surface('cuff', [f for f in glove if all_in(f, cuff)], glove_v)

    def eye_color(vi):
        s = 'l' if np.linalg.norm(v[vi] - eye['l']) < np.linalg.norm(v[vi] - eye['r']) else 'r'
        d = v[vi] - eye[s]; d = d / (np.linalg.norm(d) + 1e-9)
        if -d[2] > 0.965: return (0.03, 0.02, 0.02)
        if -d[2] > 0.86: return (0.20, 0.11, 0.06)
        return (0.78, 0.74, 0.71)
    surface('eyes', faces['helper-l-eye'] + faces['helper-r-eye'], v, eye_color)

    # ---------- Ghi file ----------
    seg = {
        'pelvis': (head['pelvis'], head['spine_01']), 'abdomen': (head['spine_01'], head['spine_03']),
        'chest': (head['spine_03'], head['neck_01']), 'neck': (head['neck_01'], head['head']),
        'head': (head['head'], tail['head']),
    }
    for s in ('_l', '_r'):
        seg['upperarm' + s] = (head['upperarm' + s], head['lowerarm' + s])
        seg['lowerarm' + s] = (head['lowerarm' + s], head['hand' + s])
        seg['hand' + s] = (head['hand' + s], head['middle_01' + s])
        seg['thigh' + s] = (head['thigh' + s], head['calf' + s])
        seg['calf' + s] = (head['calf' + s], head['foot' + s])
        seg['foot' + s] = (head['foot' + s], tail['ball' + s])
    with open(f'{OUT}/fighter_{tag}.bin', 'wb') as fh:
        fh.write(struct.pack('<4sII', b'FLH1', len(BONES), len(surfaces)))
        for b in BONES:
            fh.write(np.concatenate(seg[b]).astype('<f4').tobytes())
        for name, P_, N_, U_, B_, Wt_, C_, I_ in surfaces:
            fh.write(struct.pack('<8sII', name.encode(), len(P_), len(I_)))
            for a in (P_, N_, U_): fh.write(np.array(a, '<f4').tobytes())
            fh.write(np.array(B_, '<i4').tobytes())
            fh.write(np.array(Wt_, '<f4').tobytes())
            fh.write(np.array(C_, '<f4').tobytes())
            fh.write(np.array(I_, '<i4').tobytes())
    print(tag, {s[0]: len(s[1]) for s in surfaces}, 'cao đầu', round(head['head'][1], 2), 'hông', round(pelvis_y, 2))
    for b in BONES: print('  ', b, np.round(seg[b][0], 3), round(float(np.linalg.norm(seg[b][1] - seg[b][0])), 3))


build('a', 'asian', 0.85, (0.72, 0.52, 0.39), (0.045, 0.035, 0.03), 0.068, 0.30)
build('b', 'caucasian', 0.95, (0.78, 0.58, 0.47), (0.16, 0.09, 0.05), 0.072, 0.55)
build('c', 'african', 0.95, (0.40, 0.25, 0.17), (0.025, 0.02, 0.018), 0.066, 0.40)
