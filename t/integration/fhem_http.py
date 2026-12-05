#!/usr/bin/env python3
"""Real FHEMWEB integration using a pinned FHEM test installation."""
import json
import pathlib
import shutil
import socket
import subprocess
import sys
import time
import urllib.parse
import urllib.request

repo = pathlib.Path(__file__).resolve().parents[2]
fhem = pathlib.Path(sys.argv[1]).resolve()
shutil.copy2(repo / "FHEM/98_SemanticLayer.pm", fhem / "FHEM")
shutil.copytree(repo / "lib/FHEM/SemanticLayer", fhem / "lib/FHEM/SemanticLayer", dirs_exist_ok=True)

def port():
    with socket.socket() as sock:
        sock.bind(("127.0.0.1", 0))
        return sock.getsockname()[1]

web, restricted = port(), port()
while restricted == web:
    restricted = port()
cfg = fhem / "semantic-test.cfg"
cfg.write_text(f"""attr global modpath .
attr global logfile -
attr global nofork 1
attr global verbose 3
define Web FHEMWEB {web}
attr Web csrfToken none
define Restricted FHEMWEB {restricted}
attr Restricted csrfToken none
define Restriction allowed
attr Restriction validFor Restricted
attr Restriction allowedDevices Semantic
attr Restriction allowedCommands get
attr Restriction allowedIfAuthenticatedByMe 0
define Sensor dummy
attr Sensor room Test
setreading Sensor temperature 18.5
define Rule DOIF ([Sensor:temperature] > 30) ()
define Semantic SemanticLayer doif
""", encoding="utf-8")
log = fhem / "semantic-test.log"
with log.open("w") as out:
    proc = subprocess.Popen(["perl", "fhem.pl", cfg.name], cwd=fhem, stdout=out, stderr=subprocess.STDOUT)
    def command(cmd, async_=False, p=web):
        query = urllib.parse.urlencode({"cmd":cmd, "XHR":"1", **({"asyncCmd":"1"} if async_ else {})})
        with urllib.request.urlopen(f"http://127.0.0.1:{p}/fhem?{query}", timeout=15) as r:
            return r.read().decode("utf-8").strip()
    try:
        for _ in range(100):
            if proc.poll() is not None:
                raise RuntimeError("FHEM exited")
            try:
                parent = int(command("{ $$ }"))
                break
            except (OSError, ValueError):
                time.sleep(.2)
        else:
            raise RuntimeError("FHEM did not start")
        assert int(command("{ $$ }", True)) != parent, "Real FHEMWEB fork"
        assert "requires FHEMWEB" in command("get Semantic inventory"), "Synchronous guard"
        assert "requires FHEMWEB" in command("get Semantic device Sensor"), "Targeted guard"
        assert "choose one of" in command("get Semantic ?"), "Get discovery"
        inv = json.loads(command("get Semantic inventory", True))
        devices = {d["name"]:d for d in inv["devices"]}
        assert devices["Sensor"]["attributes"]["room"] == "Test"
        assert {"reading":"temperature","status":"unresolved"} in devices["Sensor"]["points"]
        assert "18.5" not in json.dumps(inv)
        assert any(r["target"] == "Sensor" and r.get("targetReading") == "temperature" for r in devices["Rule"]["relations"])
        assert json.loads(command("get Semantic coverage",True))["coverage"] == inv["coverage"]
        assert json.loads(command("get Semantic device Sensor",True))["device"] == devices["Sensor"]
        assert any(r["sourceDevice"] == "Rule" for r in json.loads(command("get Semantic relations Sensor",True))["incoming"])
        assert "not in inventory" in command("get Semantic device Missing",True)
        assert "Usage:" in command("get Semantic inventory extra",True)
        # Prove the restriction is actually active before testing the new API.
        # CommandGet treats ? as help and bypasses device filtering, so
        # use a real command and compare the unrestricted response.
        assert "No get implemented" in command("get Sensor test")
        denied = command("get Sensor test",False,restricted)
        assert "Please define" in denied, repr(denied)
        denied = command("get Semantic inventory",True,restricted)
        assert "unrestricted device authorization" in denied, repr(denied)
        denied = command("get Semantic device Sensor",True,restricted)
        assert "unrestricted device authorization" in denied, repr(denied)
        assert command("modify Semantic invalid-profile") != ""
        assert json.loads(command("get Semantic coverage",True))["profile"] == "doif"
        assert int(command("{ $$ }")) == parent
        assert command("{ ReadingsVal('Sensor','temperature','') }") == "18.5"
        print("Native FHEMWEB integration PASS")
    finally:
        proc.terminate()
        try:
            proc.wait(timeout=10)
        except subprocess.TimeoutExpired:
            proc.kill()
            proc.wait()
        print(log.read_text(errors="replace"))
