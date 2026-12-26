"""Cuts the sheets of 0.6 (even grids) into one square picture per object: input for Tripo."""
import numpy as np, cv2, os
os.chdir(os.path.join(os.path.dirname(os.path.abspath(__file__)), ".."))
SHEETS = {
    "ally_buildings1": [["ally_hq", "ally_reactor", "ally_depot", "ally_barracks"], ["ally_factory", "ally_lab", "ally_spaceport"]],
    "ally_buildings2": [["ally_bureau", "ally_wall", "ally_bunker"], ["ally_turret", "ally_dome", "ally_relay"]],
    "ally_units": [["ally_worker", "ally_infantry", "ally_scientist", "ally_apc"], ["ally_artillery", "ally_tank", "ally_lander", "ally_interceptor"]],
    "corp_new": [["corp_scout", "corp_drone", "corp_mech"], ["corp_reactor", "corp_hangar", "corp_server"], ["corp_mechyard", "corp_dish", "corp_beacon"]],
    "col_new": [["col_miner", "col_harvester", "col_glider"], ["col_mine", "col_gliderpad", "col_hall"], ["col_bigdrill", "col_turret", "col_jammer"]],
}
GLUE = {"corp_new": 3, "col_new": 3}
SMOKE = {"ally_reactor": (380, 60, 590, 116), "col_harvester": (505, 0, 640, 44), "col_hall": (1150, 230, 1280, 297), "col_bigdrill": (85, 555, 163, 619), "col_jammer": (1165, 605, 1235, 664)}
for sheet, rows in SHEETS.items():
    im = cv2.imread(f"concept/sheets/{sheet}.png"); H, W = im.shape[:2]
    bg = np.median(im[:12].reshape(-1, 3), axis=0)
    for n, (x0, y0, x1, y1) in SMOKE.items():
        if n in sum(rows, []):                       # smoke must not become geometry
            part = im[y0:y1, x0:x1]; grey = (part.max(2).astype(int) - part.min(2)) < 26
            part[grey & (part.mean(2) > (150 if n == "ally_reactor" else 85))] = bg
    mask = (np.abs(im.astype(int) - bg).max(2) > 22).astype(np.uint8)
    mask = cv2.morphologyEx(mask, cv2.MORPH_OPEN, np.ones((2, 2), np.uint8))
    n, lbl, st, _ = cv2.connectedComponentsWithStats(cv2.dilate(mask, np.ones((GLUE.get(sheet, 13),) * 2, np.uint8)))
    want = sum(map(len, rows)); big = sorted(range(1, n), key=lambda i: -st[i, 4])[:want]
    groups = {i: [i] for i in big}; cen = lambda i: st[i, :2] + st[i, 2:4] / 2
    for i in range(1, n):                            # loose bits go to the nearest big thing
        if i not in groups and st[i, 4] > 220: groups[min(big, key=lambda b: np.hypot(*np.maximum(np.maximum(st[b, :2] - cen(i), cen(i) - st[b, :2] - st[b, 2:4]), 0)))].append(i)
    for r, names in enumerate(rows):
        row = sorted([i for i in big if int(cen(i)[1] / H * len(rows)) == r], key=lambda i: st[i, 0])
        assert len(row) == len(names), (sheet, r, len(row), [list(st[i]) for i in big])
        for i, name in zip(row, names):
            m = np.isin(lbl, groups[i]); ys, xs = np.where(m); y, x, h, w = ys.min(), xs.min(), np.ptp(ys) + 1, np.ptp(xs) + 1
            crop = im[y:y + h, x:x + w].copy(); crop[~m[y:y + h, x:x + w]] = bg
            s = int(max(w, h) * 1.12); out = np.full((s, s, 3), bg, np.uint8)
            oy, ox = (s - h) // 2, (s - w) // 2; out[oy:oy + h, ox:ox + w] = crop
            cv2.imwrite(f"blender/tripo/input/{name}.png", cv2.resize(out, (1024, 1024), interpolation=cv2.INTER_CUBIC))
print("ok")
