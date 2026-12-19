"""Run a real host and guests through an isolated UDP relay. No router changes."""
import argparse
import json
import os
from pathlib import Path
import subprocess
import sys
import time

here = Path(__file__).resolve().parent
root = here.parents[1]
p = argparse.ArgumentParser()
p.add_argument("--out", type=Path, required=True)
source = p.add_mutually_exclusive_group(required=True)
source.add_argument("--exe", type=Path)
source.add_argument("--engine", type=Path)
p.add_argument("--count", type=int, choices=[2, 3, 4], default=4)
p.add_argument("--duration", type=int, default=30)
p.add_argument("--delay", type=float, default=75)
p.add_argument("--jitter", type=float, default=20)
p.add_argument("--loss", type=float, default=3)
p.add_argument("--blackout", action="append", default=[])
p.add_argument("--breach",action="store_true")
p.add_argument("--full", action="store_true")
p.add_argument("--stall", action="store_true")
p.add_argument("--pulse", action="store_true")
p.add_argument("--seed", type=int, default=42)
p.add_argument("--host", default="127.0.0.1")
p.add_argument("--listen", default="127.0.0.1")
p.add_argument("--linux-roles", type=int, nargs="+", default=[], help="run these seats under WSL2 with mirrored localhost")
p.add_argument("--wsl-engine", help="native Linux Godot executable (Linux path)")
p.add_argument("--wsl-pack", help="exported Godot pack (Linux path)")
p.add_argument("--wsl-distro", default="Ubuntu-24.04")
a = p.parse_args()
assert a.duration >= 22 and all(0<=i<a.count for i in a.linux_roles)
assert not a.linux_roles or (a.wsl_engine and a.wsl_pack)
def mounted(path):
    return "/mnt/"+path.drive[0].lower()+path.as_posix()[2:]
out = a.out.resolve()
out.mkdir(parents=True, exist_ok=False)
flags = getattr(subprocess, "CREATE_NO_WINDOW", 0)
relaycmd = [sys.executable, "-u", str(here/"wan_relay.py"), "--listen", a.listen+":32446",
            "--upstream", a.host+":32445", "--delay", str(a.delay), "--jitter", str(a.jitter),
            "--loss", str(a.loss), "--seed", str(a.seed), "--report", str(out/"relay.json"),
            "--duration", str(a.duration+110)]
for window in a.blackout:
    relaycmd += ["--blackout", window]
runner = [str(a.exe.resolve())] if a.exe else [str(a.engine.resolve()), "--path", str(root/"game")]
opts = ["measure"] + [x for x in ["full","pulse","breach"] if getattr(a,x)] + (["jitter"] if a.stall else [])
processes = []
logs = []
summary = dict(params=vars(a), results=[], metrics=[], failures=[])
relay = subprocess.Popen(relaycmd, stdout=subprocess.PIPE, text=True, creationflags=flags)
try:
    assert "READY" in relay.stdout.readline(), "relay failed"
    print("READY", out, flush=True)
    for i in range(a.count):
        log = out/f"{i}.log"
        logs.append(log)
        home = out/f"qa{i}"
        home.mkdir()
        env = dict(os.environ, APPDATA=str(home), XDG_DATA_HOME=str(home), WC_TEST_ROOM=a.listen if i else a.host,
                   WC_TEST_PORT="32446")
        cmd = runner+["--headless","--log-file",str(log),"--script",str(here/"friends25.gd"),
                      "--",str(i),str(a.count),str(a.duration)]+opts
        if i in a.linux_roles:
            cmd = ["wsl.exe","-d",a.wsl_distro,"--","env","XDG_DATA_HOME="+mounted(home),
                   "XDG_CACHE_HOME="+mounted(home),"XDG_CONFIG_HOME="+mounted(home),
                   "WC_TEST_ROOM="+env["WC_TEST_ROOM"],"WC_TEST_PORT=32446",
                   "timeout",str(a.duration+63),a.wsl_engine,"--headless","--main-pack",a.wsl_pack,
                   "--log-file",mounted(log),"--script",mounted(here/"friends25.gd"),
                   "--",str(i),str(a.count),str(a.duration)]+opts
        processes.append(subprocess.Popen(cmd,env=env,stdin=subprocess.DEVNULL,stdout=subprocess.DEVNULL,
                                          stderr=subprocess.DEVNULL,creationflags=flags))
        time.sleep(3 if i==0 else (1.2 if i==1 else .8))
        if processes[-1].poll() is not None:
            raise RuntimeError(log.read_text(encoding="utf-8",errors="replace")[:1200])
    end = time.monotonic()+a.duration+60
    for i,proc in enumerate(processes):
        proc.wait(timeout=max(1,end-time.monotonic()))
        lines = logs[i].read_text(encoding="utf-8",errors="replace").splitlines()
        if proc.returncode or any("ERROR:" in s or "WARNING:" in s for s in lines):
            summary["failures"].append(i)
            print("FAILED",i,lines[-8:])
        for prefix,key in [("RESULT ","results"),("METRICS ","metrics")]:
            for line in lines:
                if line.startswith(prefix):
                    item=json.loads(line[len(prefix):])
                    summary[key].append(item)
                    print(i,key,item,flush=True)
    summary["wire"]=json.loads((out/"relay.json").read_text(encoding="utf-8"))
    scores=[r["score"][::-1] if r["role"]%2 else r["score"] for r in summary["results"]]
    summary["pass"]=(not summary["failures"] and len(scores)==len(processes)==len(summary["metrics"])
                     and all(s==scores[0] for s in scores) and all(r["errors"]==0 for r in summary["results"])
                     and all(summary["wire"][k]["errors"]==0 for k in ("up","down")))
    (out/"summary.json").write_text(json.dumps(summary,default=str,indent=2),encoding="utf-8")
    if not summary["pass"]:
        raise SystemExit(1)
    print("WAN PASS",len(scores),"processes",a.duration,"seconds")
finally:
    for proc in processes+[relay]:
        if proc.poll() is None:
            proc.terminate()
            proc.wait(timeout=10)
