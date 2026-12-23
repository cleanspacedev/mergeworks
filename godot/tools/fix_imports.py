"""Import settings Godot doesn't guess: smaller copies for the menu pictures. Run after adding pictures, then import again."""
import glob, os, re
R = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
for f in glob.glob(R + "/assets/icons/*.import") + glob.glob(R + "/assets/ui/*.import"):
    s = open(f).read(); t = s.replace("mipmaps/generate=false", "mipmaps/generate=true")
    if t != s: open(f, "w").write(t)
