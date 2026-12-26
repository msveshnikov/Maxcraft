"""Picture of a map with its resources, warm points and starts: python tools/show_map.py [name] -> renders/map_<name>.jpg"""
import json, cv2, sys, os, numpy as np
os.chdir(os.path.join(os.path.dirname(os.path.abspath(__file__)), "..")); n = sys.argv[1] if len(sys.argv) > 1 else "canyons"
m = json.load(open(f"assets/levels/{n}.json")); im = cv2.resize(cv2.imread(f"assets/textures/{n}_mini.jpg"), (960, 960)); k = 960 / m["size"]
for r in m["resources"]: cv2.circle(im, (int(r["x"] * k), int(r["y"] * k)), 9, (0, 0, 255) if r["type"] == "iron" else (255, 200, 0), 2)
for a, b in m["thermals"]: cv2.circle(im, (int(a * k), int(b * k)), 7, (0, 220, 255), 2)
for a, b in m["starts"]: cv2.circle(im, (int(a * k), int(b * k)), 16, (0, 255, 0), 3)
B = np.array([[c == "1" for c in r] for r in m["blocked"]], np.uint8) * 255
cv2.imwrite(f"renders/map_{n}.jpg", np.hstack([im, cv2.cvtColor(cv2.resize(B, (960, 960), interpolation=0), cv2.COLOR_GRAY2BGR)]))
