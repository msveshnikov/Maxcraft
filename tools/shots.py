"""Contact sheet: python tools/shots.py out.jpg cols name name ..."""
import sys, os
from PIL import Image
o, c, n = sys.argv[1], int(sys.argv[2]), sys.argv[3:]; w = 1920 // c; h = w * 9 // 16; q = Image.new("RGB", (w * c, h * -(-len(n) // c)))
for i, x in enumerate(n):
    f = f"renders/game/{x}.jpg"
    if os.path.exists(f): a = Image.open(f); a.thumbnail((w, h)); q.paste(a, (i % c * w, i // c * h))
q.save(o, quality=88)
