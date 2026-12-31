"""tools/story/text/*.txt (the lines of campaigns 2-5, one a row) -> data/story.json. Lines of the first campaign stay as they are.
    python3 tools/story/text.py"""
import glob, json
f = "data/story.json"; d = json.load(open(f)); n = 0
d["cast"].update({
    "leya": {"ru": "Лея Морено", "en": "Leya Moreno", "side": "ally", "voice": "Leda", "style": "a young woman pilot of about thirty, quick, lively, ironic, warm, natural film acting"},
    "seven": {"ru": "Седьмой", "en": "Seven", "side": "corp", "voice": "Umbriel", "style": "a kind old loader robot, male voice, soft, polite, naive and sincere, slightly slow, natural film acting"},
    "prime": {"ru": "Прайм", "en": "Prime", "side": "corp", "voice": "Charon", "style": "an artificial intelligence, deep male voice, cold, flat, without any emotion"},
    "salim": {"ru": "Доктор Салим", "en": "Doctor Salim", "side": "ally", "voice": "Achird", "style": "a young enthusiastic scientist, male, talks fast, excited, absent-minded, warm, natural film acting"},
    "lindt": {"ru": "Инспектор Линдт", "en": "Inspector Lindt", "side": "corp", "voice": "Gacrux", "style": "a strict elderly woman, a tax inspector, dry, icy, bureaucratic, perfectly calm, natural film acting"},
})
new = {}
for t in sorted(glob.glob("tools/story/text/*.txt")):
    for l in open(t):
        p = [x.strip() for x in l.split("|")]
        if len(p) < 4 or l[0] == "#": continue
        assert p[1] in d["cast"] and p[0] not in new, l
        x = {"who": p[1], "ru": p[2], "en": p[3]}
        if len(p) > 4 and p[4]: x["style"] = p[4]
        new[p[0]] = x
d["lines"] = {k: v for k, v in d["lines"].items() if int(k[1:k.index("_")]) <= 5} | new
row = lambda x: ",\n".join(f"    {json.dumps(k)}: {json.dumps(v, ensure_ascii=False)}" for k, v in x.items())
open(f, "w").write('{\n  "cast": {\n' + row(d["cast"]) + '\n  },\n  "lines": {\n' + row(d["lines"]) + "\n  }\n}\n")
L = d["lines"].values(); print(len(new), "new lines;", {k: sum(len(x[k]) for x in new.values()) for k in ("ru", "en")}, "letters")
