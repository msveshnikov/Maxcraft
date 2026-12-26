"""Takes the Suno files into the game: python tools/add_music.py <files.mp3>. The name says which tune it is: Menu, Battle, Calm,
Victory or Defeat; the second file of a tune becomes <tune>2.ogg. Silence at the ends goes away, loudness is -16 LUFS."""
import os, re, subprocess, sys
os.chdir(os.path.join(os.path.dirname(os.path.abspath(__file__)), "..")); n = {}
for f in sorted(sys.argv[1:]):
    t = re.search("Menu|Battle|Calm|Victory|Defeat", os.path.basename(f), re.I).group().lower(); n[t] = n.get(t, 0) + 1
    out = f"assets/audio/music/{t}{'' if n[t] == 1 else n[t]}.ogg"
    cut = "silenceremove=start_periods=1:start_threshold=-50dB,areverse,silenceremove=start_periods=1:start_threshold=-50dB,areverse"
    subprocess.run(["ffmpeg", "-v", "error", "-y", "-i", f, "-vn", "-af", cut + ",loudnorm=I=-16:TP=-1.5:LRA=11", "-ar", "44100", "-c:a", "libvorbis", "-b:a", "80k", out], check=True); print(f, "->", out)
