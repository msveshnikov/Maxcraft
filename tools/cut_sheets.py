"""Cuts the concept sheets into one square picture per object: input for Tripo."""
import numpy as np, cv2, os
os.chdir(os.path.join(os.path.dirname(os.path.abspath(__file__)), ".."))
SHEETS = {
    "corporation": [["corp_hq", "corp_solar", "corp_depot", "corp_assembly"], ["corp_turret", "corp_worker", "corp_robot", "corp_exo"]],
    "colonists": [["col_hq", "col_borehole", "col_den", "col_workshop", "col_tunnel"], ["col_worker", "col_militia", "col_sniper", "col_buggy"]],
}
for sheet, rows in SHEETS.items():
    im = cv2.imread(f"concept/sheets/{sheet}.png")
    bg = np.median(im[:12].reshape(-1, 3), axis=0)
    lab = cv2.cvtColor(im, cv2.COLOR_BGR2LAB).astype(int)
    if sheet == "colonists":                       # the smoke of the borehole must not become geometry
        part = im[50:243, 480:585]
        grey = (part.max(2).astype(int) - part.min(2)) < 34
        part[grey & (part.mean(2) > 98)] = bg
    mask = (np.abs(im.astype(int) - bg).max(2) > 22).astype(np.uint8)
    mask = cv2.morphologyEx(mask, cv2.MORPH_OPEN, np.ones((2, 2), np.uint8))
    glue = cv2.dilate(mask, np.ones((9, 9), np.uint8))
    n, lbl, st, _ = cv2.connectedComponentsWithStats(glue)
    H = im.shape[0]
    big = [i for i in range(1, n) if st[i, 4] > 9000]
    for r, names in enumerate(rows):
        row = sorted([i for i in big if (st[i, 1] + st[i, 3] / 2 > H * 0.5) == bool(r)], key=lambda i: st[i, 0])
        assert len(row) == len(names), (sheet, r, len(row), [list(st[i]) for i in row])
        for i, name in zip(row, names):
            x, y, w, h = st[i, :4]
            m = (lbl == i)[y:y + h, x:x + w]
            crop = im[y:y + h, x:x + w].copy(); crop[~m] = bg
            s = int(max(w, h) * 1.12); out = np.full((s, s, 3), bg, np.uint8)
            oy, ox = (s - h) // 2, (s - w) // 2; out[oy:oy + h, ox:ox + w] = crop
            cv2.imwrite(f"blender/tripo/input/{name}.png", cv2.resize(out, (1024, 1024), interpolation=cv2.INTER_CUBIC))
