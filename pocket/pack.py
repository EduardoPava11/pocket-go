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
part("audio"); part("input", controllers=[]); part("interact", variables=[], messages=[]); part("variants", variant_list=[])
put(f"{SD}/Platforms/{PLATFORM}.json", dict(platform=dict(category="Board Games", name="Pocket Go", year=int(date[:4]), manufacturer=AUTHOR)))
open(f"{CORE}/info.txt", "w").write("Pocket Go\n\nA full 19 x 19 game of Go. KataGo's network runs as a circuit in this chip.\n\nBlack and white are the players' alone. Blue and amber say who owns a place, green and rose whose stones have influence there. Azure is Black's safe land, orange White's. On violet and lime stand dead stones. Grey is nobody's. A colour that swings: the place goes to whoever plays there first.\n\nA: play a stone\nL, R: a move back, a move on; B with L or R: from fork to fork\nX: the points that are sure (hold)\nY: the network's five ideas (hold)\nSelect: the next way at a fork\nStart: menu, with pass, new game and level\n")
# Pictures: 16 bits a dot, the first byte is the brightness, the whole turned a quarter against the clock
def image(path, a): t = np.rot90(a.astype(np.uint8)); open(path, "wb").write(np.stack([t, np.zeros_like(t)], -1).tobytes())
y, x = np.mgrid[:36, :36] - 17.5; icon = (np.hypot(x, y) < 13) | ((abs(x) < 1) | (abs(y) < 1)); image(f"{CORE}/icon.bin", icon * 255)
# a piece of the board from the README's picture. The Pocket's menu knows only brightness: stones stay as they are, the land and its lines come nearer to the middle, so the stones show on it
strip = np.asarray(Image.open("docs/screen.png").convert("RGB")).astype(int)[8 + 5 * 37 - 8:, 8 + 2 * 37 - 1:][:165, :521]
grey = np.where(strip.max(-1) == strip.min(-1), strip[..., 0], 64 + strip @ [77, 150, 29] // 512); image(f"{SD}/Platforms/_images/{PLATFORM}.bin", grey)
shutil.copyfile(bits, f"{CORE}/bitstream.rbf_r"); shutil.copyfile(TAPE, f"{COMMON}/katago.bin")
open(f"{COMMON}/katago.txt", "w").write("katago.bin holds the numbers of one of KataGo's networks, turned into 8 bit whole numbers and put in the order this circuit reads them.\nThe network: https://katagotraining.org  Its licence: https://katagotraining.org/network_license/\n")
# what Analogue's rules limit, checked
limit = lambda text, n: len(text) <= n or sys.exit(f"too long: {text}")
c = json.load(open(f"{CORE}/core.json"))["core"]["metadata"]; limit(c["description"], 63); limit(c["url"], 63); limit(AUTHOR, 31); limit(NAME, 15); limit(PLATFORM, 15); limit(version, 31); limit("bitstream.rbf_r", 15)
sizes = {f"{CORE}/icon.bin": 36 * 36 * 2, f"{SD}/Platforms/_images/{PLATFORM}.bin": 521 * 165 * 2}
for p, n in sizes.items(): os.path.getsize(p) == n or sys.exit(f"wrong size: {p}")
name = f"pocket/{AUTHOR}.{NAME}_{version}_{date}.zip"
with zipfile.ZipFile(name, "w", zipfile.ZIP_DEFLATED) as z:
    for d, _, files in sorted(os.walk(SD)):
        for f in sorted(files): z.write(f"{d}/{f}", os.path.relpath(f"{d}/{f}", SD))
print(name, os.path.getsize(name), "bytes"); Image.fromarray(grey.astype(np.uint8)).save("quartus/work/platform.png"); Image.fromarray((icon * 255).astype(np.uint8)).save("quartus/work/icon.png")
