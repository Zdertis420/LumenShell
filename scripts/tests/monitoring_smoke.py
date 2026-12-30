#!/usr/bin/env python3
"""Real Quickshell monitoring acceptance with isolated config and optional resource trial."""

import collections
import json
import os
from pathlib import Path
import shutil
import subprocess
import sys
import tempfile
import time


ROOT = Path(sys.argv[1]).resolve()
RESOURCE = len(sys.argv) > 2 and sys.argv[2] == "resource"
EXTENDED = len(sys.argv) > 2 and sys.argv[2] == "extended"
IDS = ["bar-cpu-load", "bar-cpu-temperature", "bar-cpu-fan", "bar-gpu-load",
       "bar-gpu-temperature", "bar-gpu-fan", "bar-ram", "bar-swap", "bar-disk"]


def wait_for(predicate, timeout=8):
    deadline = time.monotonic() + timeout
    while time.monotonic() < deadline:
        try:
            if predicate():
                return
        except (subprocess.CalledProcessError, json.JSONDecodeError):
            pass
        time.sleep(0.1)
    raise AssertionError("timed out waiting for monitoring state")


def process_cpu(pid):
    fields = Path(f"/proc/{pid}/stat").read_text().rsplit(")", 1)[1].split()
    return sum(int(fields[index]) for index in (11, 12, 13, 14)) / os.sysconf("SC_CLK_TCK")


def pss(pid):
    for line in Path(f"/proc/{pid}/smaps_rollup").read_text().splitlines():
        if line.startswith("Pss:"):
            return int(line.split()[1])
    raise AssertionError("PSS unavailable")


with tempfile.TemporaryDirectory(prefix="lumen-monitoring-") as directory:
    work = Path(directory)
    config = work / "config.json"
    fixtures = work / "modules"
    fixtures.mkdir()
    for name in ("monitoring-allowed", "monitoring-denied"):
        shutil.copytree(ROOT / "scripts/tests/fixtures/modules" / name, fixtures / name)
    env = dict(os.environ, LUMEN_CONFIG_FILE=str(config), LUMEN_USER_MODULES_DIR=str(fixtures),
               XDG_CONFIG_HOME=str(work / "config"), XDG_CACHE_HOME=str(work / "cache"),
               XDG_STATE_HOME=str(work / "state"))
    counts = work / "counts"
    fault = work / "fault"
    if not RESOURCE:
        helpers = work / "bin"
        helpers.mkdir()
        for name in ("config", "palette", "modules", "lumen"):
            (helpers / name).symlink_to(ROOT / "scripts/bin" / name)
        helper = helpers / "monitoring"
        helper.write_text(
            "#!/usr/bin/env python3\n"
            "import json, os, sys\n"
            f"counts={str(counts)!r}\n"
            f"fault={str(fault)!r}\n"
            f"real={str(ROOT / 'scripts/bin/monitoring')!r}\n"
            "data=sys.stdin.buffer.read(); req=json.loads(data)\n"
            "with open(counts,'a') as f: f.write(req.get('group','discover:'+','.join(req.get('domains',[])))+'\\n')\n"
            "if os.path.exists(fault) and req.get('group')=='memory':\n"
            " print(json.dumps({'ok':True,'protocol':1,'data':{'measurements':[dict(r,state='unavailable',value=None,total=None,observedAtMs=None,reason='invalid_reading') for r in req['requests']]}})); sys.exit(0)\n"
            "fd,w=os.pipe(); os.write(w,data); os.close(w); os.dup2(fd,0); os.close(fd); os.execv(real,[real,*sys.argv[1:]])\n"
        )
        helper.chmod(0o755)
        env["LUMEN_HELPER_DIR"] = str(helpers)

    outputs = json.loads(subprocess.check_output(["niri", "msg", "--json", "outputs"]))
    one_screen = [next(iter(outputs))]
    cpu_fan = None
    if RESOURCE:
        catalog = json.loads(subprocess.check_output(
            [str(ROOT / "scripts/bin/monitoring"), "discover"],
            input='{"protocol":1,"domains":["cpu-sensors"]}', text=True))["data"]
        for source in catalog["sources"]:
            if "cpu-fan" in source["metrics"]:
                cpu_fan = source["id"]
                break

    wallpaper = work / "wallpaper.png"
    wallpaper.write_bytes(b"fixture wallpaper")
    if EXTENDED:
        env["LUMEN_MATUGEN"] = str(ROOT / "scripts/tests/fixtures/matugen-fake.sh")

    def write_config(items, screens=None, interval=2, edge="top", style="solid", theme=None, appearance=None, mount="/"):
        bar = {"left": items[:5], "center": items[5:7], "right": items[7:],
               "screens": screens or ["all"], "edge": edge, "style": style}
        modules = {"bar": bar, "test-surface": {"enabled": False}, "notifications": {"enabled": False}}
        if not RESOURCE:
            modules.update({"monitoring-allowed": {"enabled": True}, "monitoring-denied": {"enabled": True}})
        for item in IDS:
            modules[item] = {"refreshInterval": interval}
            if appearance:
                modules[item].update(appearance)
        if cpu_fan:
            modules["bar-cpu-fan"]["sensor"] = cpu_fan
        if mount != "/":
            modules["bar-disk"]["mount"] = mount
        data = {"modules": modules, "log": {"level": "debug"}}
        if theme:
            data["theme"] = theme
        config.write_text(json.dumps(data))

    if EXTENDED:
        write_config(IDS, one_screen, theme={"source":"wallpaper","wallpaper":str(work / "missing.png")})
    else:
        write_config([], one_screen)
    with open(work / "shell.log", "w+") as log:
        shell = subprocess.Popen(["qs", "-p", str(ROOT), "--no-color"], env=env, stdout=log, stderr=subprocess.STDOUT)

        def ipc(target, command, *args):
            return subprocess.check_output(["qs", "ipc", "--pid", str(shell.pid), "call", target, command, *map(str, args)],
                                           env=env, text=True, timeout=3, stderr=subprocess.DEVNULL).strip()

        def show(name):
            return json.loads(ipc("lumen", "moduleShow", name))

        def readings():
            return json.loads(ipc("monitoring-test", "readings"))

        def group_counts():
            return collections.Counter(counts.read_text().splitlines() if counts.exists() else [])

        try:
            wait_for(lambda: show("bar")["state"] == "loaded")
            if RESOURCE:
                # Account for shell and reaped child CPU, not just surviving processes.
                time.sleep(30)
                start = process_cpu(shell.pid)
                clock = time.monotonic()
                time.sleep(300)
                baseline = (process_cpu(shell.pid) - start) / (time.monotonic() - clock) * 100
                print(f"Five-minute baseline: {baseline:.3f}% of one CPU", flush=True)
                write_config(IDS, one_screen)
                time.sleep(30)
                start = process_cpu(shell.pid)
                clock = time.monotonic()
                time.sleep(300)
                enabled = (process_cpu(shell.pid) - start) / (time.monotonic() - clock) * 100
                print(f"Five-minute monitoring: {enabled:.3f}%, additional {enabled-baseline:.3f}%", flush=True)
                assert enabled - baseline < 2, "monitoring CPU budget exceeded"
                write_config([], one_screen)
                time.sleep(3)
                print("Resource acceptance passed")
            elif EXTENDED:
                def focus_id():
                    try:
                        window = json.loads(subprocess.check_output(["niri","msg","--json","focused-window"],text=True))
                        return window.get("id") if window else None
                    except (subprocess.CalledProcessError, json.JSONDecodeError):
                        return None

                def logged(needle):
                    return needle in (work / "shell.log").read_text()

                wait_for(lambda: logged("theme: using fallback palette"))
                for item in IDS:
                    wait_for(lambda item=item: show(item)["contributions"][0]["state"] == "shown")
                focus_before = focus_id()
                durations = []
                appearance = {"fontFamily":"sans-serif","fontSize":12,"fontWeight":"medium","fontItalic":True,
                              "textRole":"onSurface","backgroundRole":"surface","backgroundOpacity":1,
                              "padding":5,"crossPadding":1,"margin":2,"gap":3,"radius":6,
                              "borderWidth":1,"borderRole":"outline","borderOpacity":0.8,
                              "minimumLength":20,"maximumLength":180,"alignment":"center","showIcon":True,
                              "icon":"•","iconFontFamily":"sans-serif","iconSize":10,"iconRole":"onSurface"}
                for edge in ("top","bottom","left","right"):
                    for style in ("solid","islands","frame"):
                        start = time.monotonic()
                        write_config(IDS, edge=edge, style=style, theme={"source":"preset","preset":"tokyo-night"}, appearance=appearance)
                        wait_for(lambda: show("bar")["settingValues"]["edge"] == edge and show("bar")["settingValues"]["style"] == style, 2)
                        durations.append(time.monotonic()-start)
                        assert all(show(item)["runtimeErrors"] == 0 for item in IDS)
                for theme in ({"source":"preset","preset":"catppuccin-latte"},
                              {"source":"wallpaper","wallpaper":str(wallpaper),"mode":"light"},
                              {"source":"wallpaper","wallpaper":str(wallpaper),"mode":"dark"}):
                    write_config(IDS, theme=theme, appearance=appearance)
                    wait_for(lambda: logged('"palette":"'+("wallpaper" if theme["source"]=="wallpaper" else theme["preset"])+'","mode":"'+theme.get("mode","light")+'"'))
                    assert all(show(item)["runtimeErrors"] == 0 for item in IDS)
                print("Twelve edge/style combinations; fallback, two presets and both fixture wallpaper modes")
                print("Longest observed layout config change:",max(durations),"seconds")
                print("Output scales:", sorted(set(output["logical"]["scale"] for output in outputs.values() if output.get("logical"))))
                write_config(["bar-disk"],one_screen)
                wait_for(lambda: show("bar-disk")["contributions"][0]["state"] == "shown")
                time.sleep(3)
                initial = pss(shell.pid)
                focus_trials = 0
                for cycle in range(100):
                    mount = "/lumen-monitoring-test-missing" if cycle % 2 == 0 else "/"
                    previous_focus = focus_id()
                    write_config(["bar-disk"],one_screen,mount=mount)
                    wait_for(lambda: show("bar-disk")["settingValues"]["mount"] == mount,2)
                    if cycle < 20 and previous_focus is not None:
                        assert focus_id() == previous_focus, "monitoring changed application focus"
                        focus_trials += 1
                time.sleep(3)
                final = pss(shell.pid)
                print(f"100 source selection changes: PSS {initial} -> {final} kB; focus trials {focus_trials}/20")
                assert final <= initial*1.12, "PSS growth exceeded 12%"
                assert all(show(item)["runtimeErrors"] == 0 for item in IDS)
                write_config([],one_screen)
                time.sleep(3)
                before = group_counts()
                time.sleep(2)
                assert group_counts() == before
                print("Extended acceptance passed")
            else:
                wait_for(lambda: show("monitoring-allowed")["state"] == "loaded")
                time.sleep(1)
                assert not group_counts(), "collection without demand or denied permission"
                ipc("monitoring-test", "discover")
                wait_for(lambda: json.loads(ipc("monitoring-test", "sources")) is not None)
                catalog = json.loads(ipc("monitoring-test", "sources"))
                assert catalog["state"] == "ok" and catalog["sources"]
                write_config(IDS, one_screen)
                for metric in ("cpu-load", "ram", "swap", "disk"):
                    ipc("monitoring-test", "add", metric, "{}", 2)
                wait_for(lambda: len(readings()) == 4 and all(r["state"] in ("available", "disabled") for r in readings()), 5)
                assert all(show(item)["runtimeErrors"] == 0 for item in IDS)
                before = group_counts()
                time.sleep(5)
                single = group_counts() - before
                write_config(IDS)
                time.sleep(2)
                before = group_counts()
                time.sleep(5)
                multi = group_counts() - before
                for group in ("cpu", "memory", "disk:/"):
                    assert 2 <= single[group] <= 4, (group, single)
                    assert 2 <= multi[group] <= 4, (group, multi)
                print("Shared collection per five seconds:", dict(single), dict(multi))
                fault.touch()
                wait_for(lambda: readings()[1]["state"] == "unavailable", 4)
                assert readings()[0]["state"] == "available"
                fault.unlink()
                wait_for(lambda: readings()[1]["state"] == "available", 4)
                assert ipc("monitoring-test", "update", 1, "{}", 1) == "true"
                time.sleep(2)
                before = group_counts()
                time.sleep(4)
                assert (group_counts() - before)["memory"] >= 3
                for _ in range(9):
                    fault.touch()
                    wait_for(lambda: readings()[1]["state"] == "unavailable", 3)
                    fault.unlink()
                    wait_for(lambda: readings()[1]["state"] == "available", 3)
                print("Failure isolation, recovery and faster demand passed")
                ipc("monitoring-test", "release")
                write_config([])
                time.sleep(3)
                before = group_counts()
                time.sleep(3)
                assert group_counts() == before, "collection continued after last release"
                assert all(show(item)["runtimeErrors"] == 0 for item in IDS)
                print("Nine modules loaded without runtime errors; last demand stopped")
                log.flush()
                log.seek(0)
                text = log.read()
                assert "monitoring denied: true" in text and "source discovery: denied" in text
                print("Denied subscription and discovery verified")
                # The explicit source and unrelated user keys survive a full restart;
                # a bad interval falls back independently of a valid appearance override.
                data = json.loads(config.read_text())
                data["modules"]["bar"]["left"] = ["bar-disk"]
                data["modules"]["bar-disk"] = {"mount":"/lumen-monitoring-test-missing", "refreshInterval":0, "fontSize":18}
                data["fixtureUnknown"] = {"keep":True}
                config.write_text(json.dumps(data))
                wait_for(lambda: show("bar-disk")["settingValues"]["fontSize"] == 18)
                details = show("bar-disk")
                assert details["settingValues"]["refreshInterval"] == 2
                assert details["settingErrors"] and details["settingValues"]["mount"] == "/lumen-monitoring-test-missing"
                original_config = config.read_bytes()
                shell.terminate()
                shell.wait(timeout=10)
                log.seek(0, os.SEEK_END)
                shell = subprocess.Popen(["qs", "-p", str(ROOT), "--no-color"], env=env, stdout=log, stderr=subprocess.STDOUT)
                wait_for(lambda: show("bar-disk")["state"] == "loaded")
                assert show("bar-disk")["settingValues"]["mount"] == "/lumen-monitoring-test-missing"
                assert config.read_bytes() == original_config
                del data["modules"]["bar-disk"]["mount"]
                del data["modules"]["bar-disk"]["refreshInterval"]
                config.write_text(json.dumps(data))
                wait_for(lambda: show("bar-disk")["settingValues"]["mount"] == "/")
                assert json.loads(config.read_text())["fixtureUnknown"] == {"keep":True}
                print("Explicit source, per-key fallback and override-only restart/reset passed")
        except BaseException:
            print("Observed collection groups:", dict(group_counts()), file=sys.stderr)
            log.flush()
            log.seek(0)
            print(log.read()[-15000:], file=sys.stderr)
            raise
        finally:
            if shell.poll() is None:
                shell.terminate()
                try:
                    shell.wait(timeout=10)
                except subprocess.TimeoutExpired:
                    shell.kill()
                    shell.wait()
