"""The `tapnaut` commands that test files can't cover, run against a sample app on a real emulator or
simulator: --shard, --repair, bug, --live, inspect, the MCP tools, and --parallel (with --second).

    python3 ci/check_features.py --platform android --device emulator-5554 [--second emulator-5556]

Needs the sample app installed and ci/sample_backend.py on port 18765. Exits 1 if any check fails.
"""

import argparse
import json
import os
import re
import shutil
import signal
import subprocess
import sys
import time
import traceback
import urllib.error
import urllib.request
import zipfile
from pathlib import Path

APPS = {
    "android": {"app": "dev.tapnaut.samplecalls", "tap": "Sync", "then": "Message: features",
                "renamed": "Sync now"},
    "ios": {"app": "dev.tapnaut.sampleshop", "tap": {"id": "product_card"}, "then": "Add to cart",
            "renamed": {"id": "product_cart"}},
}

ap = argparse.ArgumentParser()
ap.add_argument("--platform", choices=list(APPS), required=True)
ap.add_argument("--device", required=True)
ap.add_argument("--second", help="another device, for --parallel")
ap.add_argument("--only", default="", help="only these checks, e.g. 'live inspect'")
ap.add_argument("--out", default="runs/features")
args = ap.parse_args()
A = APPS[args.platform]
WORK = Path(args.out).resolve()
shutil.rmtree(WORK, ignore_errors=True)
WORK.mkdir(parents=True)
ENV = {**os.environ, "PYTHONUNBUFFERED": "1", "CI": "true"}
ON = ["--platform", args.platform, "--device", args.device]


def write(path, *steps):
    """A test file; JSON is YAML too."""
    f = WORK / path
    f.parent.mkdir(parents=True, exist_ok=True)
    f.write_text(json.dumps({"name": f.stem, "app": A["app"], "steps": list(steps)}, indent=1))
    return path


def tapnaut(*words, code=0):
    r = subprocess.run(["tapnaut", *words], cwd=WORK, env=ENV, text=True, timeout=600,
                       stdout=subprocess.PIPE, stderr=subprocess.STDOUT)
    print(f"$ tapnaut {' '.join(words)}\n{r.stdout}", flush=True)
    assert r.returncode == code, f"tapnaut {words[0]} exited with {r.returncode}, expected {code}"
    return r.stdout


def call(url, path, body=None):
    base, token = url.split("/?t=")
    req = urllib.request.Request(f"{base}{path}?t={token}", data=None if body is None else json.dumps(body).encode())
    with urllib.request.urlopen(req, timeout=60) as r:
        return r.read()


def started(words, log):
    """Start a command that serves a page; returns the process and the page's address."""
    out = open(WORK / log, "w")
    p = subprocess.Popen(["tapnaut", *words], cwd=WORK, env=ENV, stdout=out, stderr=subprocess.STDOUT)
    for _ in range(240):
        m = re.search(r"http://127\.0\.0\.1:\d+/\?t=\S+", (WORK / log).read_text())
        if m:
            return p, m.group(0)
        assert p.poll() is None, f"it ended early: {(WORK / log).read_text()[-800:]}"
        time.sleep(0.5)
    p.kill()
    raise AssertionError("no page address after 2 minutes")


def until(what, get, seconds=90):
    end = time.time() + seconds
    while time.time() < end:
        got = get()
        if got:
            return got
        time.sleep(0.3)
    raise AssertionError(f"waited {seconds} s for {what}")


def shard():
    write("shard/a.yaml", {"tap": A["tap"]}, {"check": A["then"]})
    write("shard/b.yaml", {"tap": A["tap"]}, {"check": A["then"]})
    one = tapnaut("run", "shard", "--shard", "1/2", "--no-video", *ON)
    two = tapnaut("run", "shard", "--shard", "2/2", "--no-video", *ON)
    assert re.search(r"PASSED\s+a:", one) and not re.search(r"PASSED\s+b:", one)
    assert re.search(r"PASSED\s+b:", two) and not re.search(r"PASSED\s+a:", two)


def repair():
    t = write("repair/renamed.yaml", {"tap": A["renamed"], "timeout": 3}, {"check": A["then"]})
    tapnaut("run", t, "--repair", "apply", "--no-video", *ON, code=1)  # the test as written still fails
    fixed = WORK / "repair/renamed.repaired.yaml"
    assert fixed.exists(), "no repaired copy"
    print(fixed.read_text())
    tapnaut("run", "repair/renamed.repaired.yaml", "--no-video", *ON)
    if args.platform == "ios":  # TEMPORARY: is the first tap after the launch sometimes lost?
        lost = 0
        for i in range(5):
            r = subprocess.run(["tapnaut", "run", "repair/renamed.repaired.yaml", "--no-video", "--out", f"first-tap-{i}", *ON],
                               cwd=WORK, env=ENV, text=True, timeout=600, capture_output=True)
            rep = json.loads(next(WORK.glob(f"first-tap-{i}/*/report.json")).read_text())
            print("first tap", i, r.returncode, [(s.get("summary", "")[:30], s.get("seconds"), s.get("observe_seconds")) for s in rep.get("steps", [])], flush=True)
            lost += r.returncode != 0
        assert not lost, f"{lost} of 5 lost"


def bugs():
    t = write("bugs/broken.yaml", {"check": "No such text", "timeout": 2})
    tapnaut("run", t, "--no-video", *ON, code=1)
    listed = [line for line in tapnaut("bug", "list").splitlines() if "broken:" in line]
    assert len(listed) == 1, listed
    bug = listed[0].split()[0]
    assert "No such text" in tapnaut("bug", "show", bug)
    assert ": reproduced" in tapnaut("bug", "verify", bug, "--times", "2", *ON, code=1)
    write("bugs/broken.yaml", {"tap": A["tap"]}, {"check": A["then"]})  # "fixed"
    assert ": not reproduced" in tapnaut("bug", "verify", bug, "--times", "1", *ON)
    tapnaut("bug", "export", bug, "--out", "bug.zip")
    names = zipfile.ZipFile(WORK / "bug.zip").namelist()
    assert "report.md" in names and "run/report.html" in names, names


def live():
    t = write("live/watched.yaml", *[{"wait": 2}] * 8, {"tap": A["tap"]}, {"check": A["then"]})
    p, url = started(["run", t, "--live", "--no-video", *ON], "live.txt")
    try:
        try:
            urllib.request.urlopen(url.split("?")[0] + "state", timeout=10)
            raise AssertionError("the page answered without its token")
        except urllib.error.HTTPError as e:
            assert e.code == 403
        state = lambda: json.loads(call(url, "/state"))  # noqa: E731
        began = time.time()
        until("the test to start", lambda: state()["status"] == "running" and len(state()["captions"]) > 1, 300)
        print(f"first step after {time.time() - began:.0f} s")
        until("a picture of the phone", lambda: len(call(url, "/frame")) > 1000)
        assert "pause first" in json.loads(call(url, "/act", {"kind": "swipe_down"}))["error"]
        call(url, "/pause", {})
        until("the pause", lambda: state()["status"] == "paused")
        seen = len(state()["captions"])
        for kind in ("swipe_down", "swipe_up"):
            error = json.loads(call(url, "/act", {"kind": kind}))["error"]
            assert not error, error
        time.sleep(4)
        assert state()["status"] == "paused" and len(state()["captions"]) == seen + 2, "the test went on while paused"
        call(url, "/resume", {})
        code = p.wait(timeout=180)
        assert code == 0, f"exit {code}: {(WORK / 'live.txt').read_text()[-800:]}"
    finally:
        p.kill()
        print((WORK / "live.txt").read_text())


def inspect():
    write_message("features")
    p, url = started(["inspect", A["app"], "--no-browser", *ON], "inspect.txt")
    try:
        def find():
            s = json.loads(call(url, "/state"))
            want = A["tap"]
            for e in s["elements"]:
                if e["label"] == want or (isinstance(want, dict) and e["resource_id"].endswith(want["id"])):
                    assert s["image"], "no picture of the screen"
                    return e

        el = until(f"{A['tap']} on the page", find)
        left, top, right, bottom = el["bounds"]
        done = json.loads(call(url, "/act", {"kind": "tap", "x": (left + right) // 2, "y": (top + bottom) // 2}))
        assert not done.get("error"), done
        until(A["then"], lambda: A["then"] in call(url, "/state").decode())
        print(done["steps"])
        assert "- tap:" in done["steps"], "the tap wasn't recorded"
    finally:
        p.send_signal(signal.SIGINT)
        try:
            p.wait(timeout=20)
        except subprocess.TimeoutExpired:
            p.kill()


def mcp():
    import anyio
    from mcp import Client, StdioServerParameters

    server = StdioServerParameters(command="tapnaut", args=["mcp", "--root", str(WORK)], cwd=str(WORK),
                                   env={**ENV, "TAPNAUT_DEVICE": args.device})

    async def go():
        async with Client(server, read_timeout_seconds=180) as c:
            async def tool(name, **kw):
                r = await c.call_tool(name, kw)
                text = "\n".join(getattr(x, "text", "") for x in r.content)
                print(f"{name}: {text[:600]}")
                assert not r.is_error, f"{name}: {text[:400]}"
                return r

            r = await tool("do_steps", app=A["app"], steps=[{"launch_app": True}, {"tap": A["tap"]},
                                                            {"check": A["then"]}])
            assert json.loads(r.content[0].text)["status"] == "passed"
            r = await tool("look", screenshot=True)
            assert A["then"] in r.content[0].text and len(r.content) == 2
            await tool("save_steps", path="mcp/kept.yaml")
            await tool("end_session")

    anyio.run(go)
    tapnaut("run", "mcp/kept.yaml", "--no-video", *ON)


def parallel():
    for n in "abcd":
        write(f"parallel/{n}.yaml", {"tap": A["tap"]}, {"check": A["then"]}, {"wait": 3})
    tapnaut("run", "parallel", "--platform", args.platform, "--parallel", f"{args.device},{args.second}",
            "--out", "parallel-runs", "--junit", "parallel.xml", "--no-video")
    reports = [json.loads(p.read_text()) for p in WORK.glob("parallel-runs/*/report.json")]
    used = {r["device"] for r in reports}
    print("devices used:", used)
    assert len(reports) == 4 and len(used) == 2, f"{len(reports)} reports on {used}"
    order = re.findall(r'<testcase[^>]* name="(\w)"', (WORK / "parallel.xml").read_text())
    assert order == list("abcd"), order


def write_message(text):
    req = urllib.request.Request("http://127.0.0.1:18765/message", method="PUT",
                                 data=json.dumps({"text": text}).encode())
    urllib.request.urlopen(req, timeout=10).read()


checks = [shard, repair, bugs, live, inspect]
if args.platform == "android":
    checks.append(mcp)  # the MCP server drives Android devices
if args.second:
    checks.append(parallel)
if args.only:
    checks = [c for c in checks if c.__name__ in args.only.split()]
failed = []
for check in checks:
    print(f"::group::{check.__name__}", flush=True)
    start = time.time()
    try:
        write_message("features")
        check()
        result = "passed"
    except Exception:  # noqa: BLE001 - reported, and the other checks still run
        traceback.print_exc(file=sys.stdout)
        failed.append(check.__name__)
        result = "FAILED"
    print("::endgroup::")
    print(f"FEATURE {result}: {check.__name__} ({time.time() - start:.0f} s)", flush=True)
sys.exit(1 if failed else 0)
