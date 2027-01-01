"""Packs Pocket Go for the Pocket's SD card: python3 pocket/pack.py bitstream.rbf_r version
What comes out is pocket/sd/ (copy what is inside onto the card) and beside it the same as a zip. Rules: https://www.analogue.co/developer/docs/packaging-a-core"""
import json, os, re, shutil, subprocess, sys, zipfile
import numpy as np
from PIL import Image
TOP = os.path.dirname(os.path.dirname(os.path.abspath(__file__))); os.chdir(TOP)
AUTHOR, NAME, PLATFORM = "EduardoPava11", "PocketGo", "pocket_go"; bits, version = sys.argv[1:3]
date = subprocess.run(["date", "+%Y-%m-%d"], capture_output=True, text=True).stdout.strip()
SD = "pocket/sd"; CORE = f"{SD}/Cores/{AUTHOR}.{NAME}"; COMMON = f"{SD}/Assets/{PLATFORM}/common"; TAPE = "test/data19/net_tape.bin"
# the core refuses any other file than the one it was built for: better to notice it here than on the Pocket
want = [int(x) for x in re.findall(r"'d(\d+)", open("pocket/tape.vh").read())]; have = np.fromfile(TAPE, ">u2"); have = [len(have), int(have.astype(np.uint64).sum()) % 2**32]
have == want or sys.exit(f"{TAPE} is not the file this core was built for: {have}, wanted {want}")
shutil.rmtree(SD, ignore_errors=True)
for d in (CORE, COMMON, f"{SD}/Platforms/_images"): os.makedirs(d)
def put(path, what): open(path, "w").write(json.dumps(what, indent=2) + "\n")
def part(name, **what): put(f"{CORE}/{name}.json", {name: {"magic": "APF_VER_1", **what}})
part("core", metadata=dict(platform_ids=[PLATFORM], shortname=NAME, description="19 x 19 Go against KataGo's network as a circuit", author=AUTHOR,
                           url="https://github.com/EduardoPava11/pocket-go", version=version, date_release=date),
     framework=dict(target_product="Analogue Pocket", version_required="1.1", sleep_supported=False, dock=dict(supported=True, analog_output=False), hardware=dict(link_port=False, cartridge_adapter=-1)),
     cores=[dict(name="default", id=0, filename="bitstream.rbf_r")])
# one file, always the same, taken from the platform's common folder without asking; its length must fit exactly, and the core checks its sum
part("data", data_slots=[dict(name="KataGo network", id=0, required=True, parameters="0x8", filename="katago.bin", extensions=["bin"], size_exact=os.path.getsize(TAPE), address="0x00000000")])
part("video", scaler_modes=[dict(width=800, height=720, aspect_w=10, aspect_h=9, rotation=0, mirror=0)])
part("audio"); # the names of our buttons, for the Pocket's own list of controls: eight at most, of 19 letters at most
names = dict(a=("btn_a", "Play, go there"), b=("btn_b", "Back, bigger steps"), x=("btn_x", "Board or map"), y=("btn_y", "Hint, look ahead"), l=("trig_l", "A move back"), r=("trig_r", "A move on"), start=("btn_start", "The other side"), select=("btn_select", "Menu"))
part("input", controllers=[dict(type="default", mappings=[dict(id=k, name=n, key="pad_" + key) for k, (key, n) in enumerate(names.values())])]); part("interact", variables=[], messages=[]); part("variants", variant_list=[])
put(f"{SD}/Platforms/{PLATFORM}.json", dict(platform=dict(category="Board Games", name="Pocket Go", year=int(date[:4]), manufacturer=AUTHOR)))
open(f"{CORE}/info.txt", "w").write("""Pocket Go

A full 19 x 19 game of Go. KataGo's network runs as a circuit in this chip, and plays against you.

Two views of one game: the board, and the map of the game, turn by turn.

On the board black and white are the players' alone. Colour says whose land it is: blue and amber for who owns a place, green and rose for whose stones reach it. Grey is nobody's. The strips on both sides are the two players: you on the left, the computer on the right. Every turn that gave points away cuts a line into the strip of who played it, two rows of pixels for a point. The number says who leads, and by how much.

On the map every step is a turn. Where the way parts, somebody tried something else. The higher the ground, the better for you. What you can look through has not been played on this way, or not by anybody yet.

Pad: moves you
A: plays here, goes there
B: back. Held, the pad takes bigger steps
X: the other view, board or map
Y: a hint. Held, you look ahead
L, R: a move back, a move on
B with L or R: to the last or the next turn where the game parts
Select: the menu. Pass, play the other colour, a new game, level, handicap
Start: the other side

There is no save yet: when the core ends, the game is gone.
""")
# Pictures: 16 bits a dot, the first byte is the brightness, the whole turned a quarter against the clock
def image(path, a): t = np.rot90(a.astype(np.uint8)); open(path, "wb").write(np.stack([t, np.zeros_like(t)], -1).tobytes())
y, x = np.mgrid[:36, :36] - 17.5; icon = (np.hypot(x, y) < 13) | ((abs(x) < 1) | (abs(y) < 1)); image(f"{CORE}/icon.bin", icon * 255)
# a piece of the board from the README's picture. The Pocket's menu knows only brightness: stones stay as they are, the land and its lines come nearer to the middle, so the stones show on it
strip = np.asarray(Image.open("docs/screen.png").convert("RGB")).astype(int)[40:205, 40:561]
grey = np.where(strip.max(-1) == strip.min(-1), strip[..., 0], 64 + strip @ [77, 150, 29] // 512); image(f"{SD}/Platforms/_images/{PLATFORM}.bin", grey)
shutil.copyfile(bits, f"{CORE}/bitstream.rbf_r"); shutil.copyfile(TAPE, f"{COMMON}/katago.bin")
open(f"{COMMON}/katago.txt", "w").write("katago.bin holds the numbers of one of KataGo's networks, turned into 8 bit whole numbers and put in the order this circuit reads them.\nThe network: https://katagotraining.org  Its licence: https://katagotraining.org/network_license/\n")
# what Analogue's rules limit, checked
limit = lambda text, n: len(text) <= n or sys.exit(f"too long: {text}")
c = json.load(open(f"{CORE}/core.json"))["core"]["metadata"]; limit(c["description"], 63); limit(c["url"], 63); limit(AUTHOR, 31); limit(NAME, 15); limit(PLATFORM, 15); limit(version, 31); limit("bitstream.rbf_r", 15); [limit(n, 19) for _, n in names.values()]
sizes = {f"{CORE}/icon.bin": 36 * 36 * 2, f"{SD}/Platforms/_images/{PLATFORM}.bin": 521 * 165 * 2}
for p, n in sizes.items(): os.path.getsize(p) == n or sys.exit(f"wrong size: {p}")
name = f"pocket/{AUTHOR}.{NAME}_{version}_{date}.zip"
with zipfile.ZipFile(name, "w", zipfile.ZIP_DEFLATED) as z:
    for d, _, files in sorted(os.walk(SD)):
        for f in sorted(files): z.write(f"{d}/{f}", os.path.relpath(f"{d}/{f}", SD))
print(name, os.path.getsize(name), "bytes"); Image.fromarray(grey.astype(np.uint8)).save("quartus/work/platform.png"); Image.fromarray((icon * 255).astype(np.uint8)).save("quartus/work/icon.png")
