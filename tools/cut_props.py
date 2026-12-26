"""Cuts the 3x3 sheets of map objects into blender/tripo/input/<name>.png: python tools/cut_props.py"""
import cv2, numpy as np, os
os.chdir(os.path.join(os.path.dirname(os.path.abspath(__file__)), ".."))
SHEETS = {"map_rocks": ["cliff", "arch", "spires", "basalt", "mesa", "boulder", "rubble", "frost", "volcano"],
          "map_wrecks": ["rocket", "rover", "dome", "tower", "panels", "cargo", "pipe", "lander", "digger"]}
out = []
for sheet, names in SHEETS.items():
    im = cv2.imread(f"concept/sheets/{sheet}.jpg"); H, W = im.shape[:2]
    for i, n in enumerate(names):
        c = im[i // 3 * H // 3:(i // 3 + 1) * H // 3, i % 3 * W // 3:(i % 3 + 1) * W // 3]
        m = c.min(axis=2) < 236; k, lab, st, _ = cv2.connectedComponentsWithStats(m.astype(np.uint8)); m = np.isin(lab, [j for j in range(1, k) if st[j, 4] > 40])
        ys, xs = np.nonzero(m); print(n, "touches the edge" if xs.min() < 2 or ys.min() < 2 or xs.max() > c.shape[1] - 3 or ys.max() > c.shape[0] - 3 else "whole", xs.min(), ys.min(), xs.max(), ys.max())
        c = np.where(cv2.dilate(m.astype(np.uint8), np.ones((3, 3)))[..., None] > 0, c, 255).astype(np.uint8)[ys.min():ys.max() + 1, xs.min():xs.max() + 1]
        s = 880 / max(c.shape); c = cv2.resize(c, None, fx=s, fy=s, interpolation=cv2.INTER_CUBIC)
        q = np.full((1024, 1024, 3), 255, np.uint8); y, x = (1024 - c.shape[0]) // 2, (1024 - c.shape[1]) // 2; q[y:y + c.shape[0], x:x + c.shape[1]] = c
        cv2.imwrite(f"blender/tripo/input/map_{n}.png", q); out.append(cv2.resize(q, (256, 256)))
cv2.imwrite("renders/map_cut.jpg", np.vstack([np.hstack(out[i:i + 6]) for i in range(0, 18, 6)]))
