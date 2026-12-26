import cv2, sys, glob, os, numpy as np
os.chdir(os.path.join(os.path.dirname(os.path.abspath(__file__)), "..")); names = sys.argv[2:] or sorted({os.path.basename(f)[:-6] for f in glob.glob("renders/models/*_0.png")})
rows = []
for n in names:
    r = np.hstack([cv2.imread(f"renders/models/{n}_{i}.png")[..., :3] for i in range(3)]); cv2.putText(r, n, (8, 22), 0, .6, (255, 255, 255), 2); rows.append(r)
k = 3 if len(rows) > 4 else 1
while len(rows) % k: rows.append(np.zeros_like(rows[0]))
im = np.vstack([np.hstack(rows[i:i + k]) for i in range(0, len(rows), k)]); s = min(1, 1600 / max(im.shape)); cv2.imwrite(sys.argv[1], cv2.resize(im, None, fx=s, fy=s, interpolation=cv2.INTER_AREA))
