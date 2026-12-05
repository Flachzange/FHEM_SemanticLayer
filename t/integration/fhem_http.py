#!/usr/bin/env python3
"""Real FHEMWEB integration using a pinned FHEM test installation."""
import json
import pathlib
import functools
import http.server
import threading
import socket
import subprocess
import sys
import time
import urllib.parse
import urllib.request

repo = pathlib.Path(__file__).resolve().parents[2]
fhem = pathlib.Path(sys.argv[1]).resolve()


def port():
    with socket.socket() as sock:
        sock.bind(("127.0.0.1", 0))
        return sock.getsockname()[1]

web, restricted = port(), port()
while restricted == web:
    restricted = port()
api = port()
while api in (web, restricted):
    api = port()
cfg = fhem / "semantic-test.cfg"
cfg.write_text(f"""attr global modpath .
attr global logfile -
attr global nofork 1
attr global verbose 3
attr global updateInBackground 0
define Web FHEMWEB {web}
attr Web csrfToken none
define Restricted FHEMWEB {restricted}
attr Restricted csrfToken none
define Restriction allowed
attr Restriction validFor Restricted
attr Restriction allowedDevices Semantic
attr Restriction allowedCommands get,semanticSearch
attr Restriction allowedIfAuthenticatedByMe 0
define Api FHEMWEB {api}
attr Api csrfToken none
define ApiPermission allowed
attr ApiPermission validFor Api
attr ApiPermission allowedCommands jsonlist2
attr ApiPermission allowedIfAuthenticatedByMe 0
define Sensor dummy
attr Sensor room Test,Außen
attr Sensor alias Wärmesensor
setreading Sensor temperature 18.5
define Rule DOIF ([Sensor:temperature] > 30) ()
""", encoding="utf-8")
handler = functools.partial(http.server.SimpleHTTPRequestHandler, directory=str(repo))
server = http.server.ThreadingHTTPServer(("127.0.0.1", 0), handler)
threading.Thread(target=server.serve_forever, daemon=True).start()
source = f"http://127.0.0.1:{server.server_port}/controls_semanticlayer.txt"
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
        # Install through the real FHEM updater, not by copying module files.
        paths = [line.split(maxsplit=3)[3] for line in
                 (repo / "controls_semanticlayer.txt").read_text().splitlines()
                 if line.startswith("UPD ")]
        assert len(paths) == len(set(paths)) and paths, paths
        assert all(not (fhem / p).exists() for p in paths), "Fresh install required"
        check = command(f"update check {source}")
        assert all(f"UPD {p}" in check for p in paths), check
        installed = command(f"update all {source}")
        assert "update finished" in installed, installed
        for path in paths:
            assert (fhem / path).read_bytes() == (repo / path).read_bytes(), path
        assert "nothing to do" in command(f"update check {source}")
        # The core scans module filenames at startup; newly installed modules
        # must be registered with reload before the first define.
        loaded = command("reload 98_SemanticLayer")
        assert loaded == "", repr(loaded)
        defined = command("define Semantic SemanticLayer doif")
        assert defined == "", repr(defined)
        print(f"Native FHEM updater installed {len(paths)} exact runtime files; second check clean")
        assert int(command("{ $$ }", True)) != parent, "Real FHEMWEB fork"
        assert "requires FHEMWEB" in command("get Semantic inventory"), "Synchronous guard"
        assert "requires FHEMWEB" in command("get Semantic device Sensor"), "Targeted guard"
        assert "choose one of" in command("get Semantic ?"), "Get discovery"
        inv = json.loads(command("get Semantic inventory", True))
        devices = {d["name"]:d for d in inv["devices"]}
        assert devices["Sensor"]["attributes"]["room"] == "Test,Außen"
        assert devices["Sensor"]["attributes"]["alias"] == "Wärmesensor"
        assert {"reading":"temperature","status":"unresolved"} in devices["Sensor"]["points"]
        found = json.loads(command("get Semantic search property=temperature room=Außen limit=1", True))
        assert found["totalMatches"] == 0 and found["matches"] == [], found
        assert "requires FHEMWEB" in command("get Semantic search property=temperature")
        assert "invalid or duplicate" in command("get Semantic search property=x property=y", True)
        assert "Invalid search offset or limit" in command("get Semantic search property=x limit=51", True)
        assert "unrestricted device authorization" in command("get Semantic search property=temperature", True, restricted)
        selector = "property=temperature room=Außen limit=1"
        # Real FHEM command authorization, not a mocked permission check.
        denied = command("semanticSearch Semantic " + selector, True, api)
        assert "Forbidden command semanticSearch" in denied, repr(denied)
        assert command("attr ApiPermission allowedCommands jsonlist2,semanticSearch") == ""
        assert json.loads(command("semanticSearch Semantic " + selector, True, api)) == found
        assert "Forbidden command get" in command("get Semantic search " + selector, True, api)
        assert "Forbidden command get" in command("get Sensor test", True, api)
        assert "Forbidden command set" in command("set Sensor on", True, api)
        assert "Forbidden command" in command("{ 1 }", True, api)
        assert json.loads(command("jsonlist2 Sensor", False, api))["Results"][0]["Name"] == "Sensor"
        assert "requires FHEMWEB" in command("semanticSearch Semantic " + selector, False, api)
        assert "unrestricted device authorization" in command("semanticSearch Semantic " + selector, True, restricted)
        for target in ("Sensor", "Missing"):
            assert "target not available" in command("semanticSearch " + target + " " + selector, True, api)
        assert "Usage:" in command("semanticSearch .* " + selector, True, api)
        assert "invalid or duplicate" in command("semanticSearch Semantic property=x property=y", True, api)
        print("Dedicated semanticSearch ACL integration PASS")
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
        server.shutdown()
        server.server_close()
        print(log.read_text(errors="replace"))
