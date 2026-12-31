"""KataGo itself, to hold our numbers against: the network's raw reading of a position, with the board not turned."""
import re, subprocess, tempfile

GTP_CFG = "/opt/homebrew/share/katago/configs/gtp_example.cfg"


class Oracle:
    def __init__(self, model, side=19):
        self.side = side
        self.p = subprocess.Popen(["/opt/homebrew/bin/katago", "gtp", "-config", GTP_CFG, "-model", model,
                                   "-override-config", "logToStderr=false,logAllGTPCommunication=false,logSearchInfo=false"],
                                  stdin=subprocess.PIPE, stdout=subprocess.PIPE, stderr=subprocess.DEVNULL, text=True, bufsize=1,
                                  cwd=tempfile.mkdtemp())   # KataGo keeps a folder of logs where it is run: not in the repository
        for c in (f"boardsize {side}", "komi 6.5", "kata-set-rules japanese"):
            self.cmd(c)

    def cmd(self, c):
        self.p.stdin.write(c + "\n"); self.p.stdin.flush()
        out = []
        while True:
            line = self.p.stdout.readline()
            if line == "":
                raise RuntimeError("katago closed")
            if line.strip() == "" and out:
                break
            if line.strip():
                out.append(line.rstrip("\n"))
        if not out[0].startswith("="):
            raise RuntimeError(c + " -> " + " ".join(out))
        return out

    def raw(self, moves):
        """moves: [(B|W, name)]. Returns the raw net output for the position after them."""
        self.cmd("clear_board")
        for c, m in moves:
            self.cmd(f"play {c} {m}")
        out = self.cmd("kata-raw-nn 0")
        text = "\n".join(out)
        r = {k: float(re.search(rf"{k}\s+(-?[\d.eE+-]+)", text).group(1))
             for k in ("whiteWin", "whiteLoss", "noResult", "whiteLead", "whiteScoreSelfplay", "policyPass")}
        i = next(n for n, l in enumerate(out) if l.strip() == "policy")
        r["policy"] = [[float("nan") if t.upper() == "NAN" else float(t) for t in out[i + 1 + y].split()] for y in range(self.side)]
        return r

    def close(self):
        self.p.stdin.close(); self.p.wait(timeout=20)
