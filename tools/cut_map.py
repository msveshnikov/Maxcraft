"""Cuts the map objects out of concept/sheets/craters.png into blender/tripo/input/map_*.png (white background for Tripo)."""
import cv2, numpy as np, os
os.chdir(os.path.join(os.path.dirname(os.path.abspath(__file__)), "..")); im = cv2.imread("concept/sheets/craters.png")
BOX = {"map_iron": (95, 525, 490, 775), "map_ice": (405, 25, 660, 185), "map_rock": (62, 812, 290, 960)}
for n, (x0, y0, x1, y1) in BOX.items():
    c = im[y0:y1, x0:x1].copy(); h, w = c.shape[:2]; hsv = cv2.cvtColor(c, cv2.COLOR_BGR2HSV).astype(int)
    m = np.full((h, w), cv2.GC_PR_BGD, np.uint8); ground = (hsv[..., 1] > 165) & (hsv[..., 0] < 14) & (hsv[..., 2] > 110)
    m[~ground] = cv2.GC_PR_FGD; m[ground] = cv2.GC_PR_BGD; m[:3] = m[-3:] = 0; m[:, :3] = m[:, -3:] = 0
    cv2.grabCut(c, m, None, np.zeros((1, 65)), np.zeros((1, 65)), 5, cv2.GC_INIT_WITH_MASK)
    a = ((m == 1) | (m == 3)).astype(np.uint8); a = cv2.morphologyEx(a, cv2.MORPH_CLOSE, np.ones((5, 5)))
    k, lab, st, _ = cv2.connectedComponentsWithStats(a); keep = np.isin(lab, [i for i in range(1, k) if st[i, 4] > {"map_iron": .06, "map_ice": .02, "map_rock": .5}[n] * a.sum()])
    a = cv2.GaussianBlur((keep * 255).astype(np.uint8), (3, 3), 0)[..., None] / 255.
    o = (c * a + 255 * (1 - a)).astype(np.uint8); yy, xx = np.nonzero(a[..., 0] > .5); o = o[yy.min():yy.max() + 1, xx.min():xx.max() + 1]; s = 860 / max(o.shape); o = cv2.resize(o, None, fx=s, fy=s, interpolation=cv2.INTER_CUBIC)
    q = np.full((1024, 1024, 3), 255, np.uint8); y, x = (1024 - o.shape[0]) // 2, (1024 - o.shape[1]) // 2; q[y:y + o.shape[0], x:x + o.shape[1]] = o
    cv2.imwrite(f"blender/tripo/input/{n}.png", q)
