"""Private-bus Notification Center resource acceptance, invoked by smoke.sh section 20h."""

import json
import os
from pathlib import Path
import shutil
import statistics
import subprocess
import sys
import tempfile
import time


root, scratch = map(Path, sys.argv[1:3])
baseline_cpu = float(sys.argv[3])
series_to_run = sys.argv[4] if len(sys.argv) > 4 else "all"
assert series_to_run in ("all", "center", "module")


def wait_for(predicate, seconds=10):
    deadline = time.monotonic() + seconds
    while time.monotonic() < deadline:
        if predicate():
            return True
        time.sleep(0.05)
    return False


with tempfile.TemporaryDirectory(prefix="notification-health-", dir=scratch) as directory:
    private = Path(directory)
    tree = private / "shell"
    tree.mkdir()
    for folder in ("modules", "singletons", "data"):
        shutil.copytree(root / folder, tree / folder)
    shutil.copy2(root / "shell.qml", tree / "shell.qml")
    (tree / "scripts").mkdir()
    shutil.copytree(root / "scripts/bin", tree / "scripts/bin")
    owner = tree / "modules/notifications/Main.qml"
    probe = '''
    IpcHandler {
        target: "notification-health"
        function counts(): string {
            return JSON.stringify({entries: history.entries.count, active: root.active.length,
                center: root.centerOpen, surfaces: Number(centerLoader.active) + Number(backdropLoader.active)});
        }
    }
    '''
    owner.write_text(owner.read_text().replace("import Quickshell\n", "import Quickshell\nimport Quickshell.Io\n", 1)
                     .replace("required property var api", "required property var api\n" + probe, 1))
    config = private / "lumen.json"
    config.write_text(json.dumps({"log": {"level": "debug"}, "modules": {"test-surface": {"enabled": False}}}))
    env = dict(os.environ, LUMEN_CONFIG_FILE=str(config), LUMEN_USER_MODULES_DIR=str(private / "modules"),
               XDG_CONFIG_HOME=str(private / "config"), XDG_STATE_HOME=str(private / "state"),
               XDG_CACHE_HOME=str(private / "cache"))

    with (private / "shell.log").open("w") as log:
        shell = subprocess.Popen(["qs", "-p", str(tree), "--no-color"], env=env,
                                 stdout=log, stderr=subprocess.STDOUT)
        try:
            def ipc(method, *args, target="lumen"):
                reply = subprocess.run(["qs", "ipc", "--pid", str(shell.pid), "call", target, method, *args],
                                       env=env, capture_output=True, timeout=5)
                return reply.stdout.decode().strip() if reply.returncode == 0 else ""

            def parsed(method, *args, target="lumen"):
                try:
                    return json.loads(ipc(method, *args, target=target))
                except ValueError:
                    return {}

            def counts():
                return parsed("counts", target="notification-health")

            def layer_count():
                layers = json.loads(subprocess.check_output(["niri", "msg", "--json", "layers"]))
                return sum(layer["namespace"] in ("lumen-notification-center", "lumen-notification-backdrop") for layer in layers)

            def tick_count():
                fields = Path(f"/proc/{shell.pid}/stat").read_text().rsplit(")", 1)[1].split()
                return int(fields[11]) + int(fields[12])

            def memory():
                result = {}
                for line in Path(f"/proc/{shell.pid}/smaps_rollup").read_text().splitlines():
                    fields = line.split()
                    if len(fields) == 3 and fields[2] == "kB":
                        result[fields[0].rstrip(":")] = int(fields[1])
                return result

            empty = {"entries": 0, "active": 0, "center": False, "surfaces": 0}
            assert wait_for(lambda: counts() == empty and layer_count() == 0)
            time.sleep(30)
            if series_to_run == "all":
                cpus, sizes = [], []
                for index in range(3):
                    started = time.monotonic()
                    ticks = tick_count()
                    time.sleep(60)
                    cpu = 100 * (tick_count() - ticks) / os.sysconf("SC_CLK_TCK") / (time.monotonic() - started)
                    cpus.append(cpu)
                    sizes.append(memory()["Pss"])
                    print(f"Idle {index + 1}: CPU={cpu:.4f}% PSS={sizes[-1]} KiB", flush=True)
                median_cpu = statistics.median(cpus)
                print(f"Idle medians: CPU={median_cpu:.4f}% PSS={statistics.median(sizes)} KiB; baseline CPU={baseline_cpu:.4f}%", flush=True)
                assert median_cpu <= baseline_cpu + 0.5, "idle CPU exceeds baseline plus 0.5 percentage points"
            elif series_to_run == "module":
                # Match the warmed center state of the complete resource run.
                assert parsed("moduleCall", "notifications", "toggle-center").get("result") == "opened"
                assert wait_for(lambda: counts().get("center") and layer_count() == 2)
                assert parsed("moduleCall", "notifications", "toggle-center").get("result") == "closed"
                assert wait_for(lambda: counts() == empty and layer_count() == 0)
                time.sleep(30)

            for series in (("center", "module") if series_to_run == "all" else (series_to_run,)):
                samples = []
                for index in range(20):
                    if series == "center":
                        started = time.monotonic()
                        assert parsed("moduleCall", "notifications", "toggle-center").get("result") == "opened"
                        assert wait_for(lambda: counts().get("center") and layer_count() == 2)
                        print(f"center cycle {index + 1}: compositor layer mapping observed after {(time.monotonic() - started) * 1000:.1f} ms", flush=True)
                        assert parsed("moduleCall", "notifications", "toggle-center").get("result") == "closed"
                    else:
                        ipc("moduleDisable", "notifications")
                        assert wait_for(lambda: parsed("moduleShow", "notifications").get("state") == "disabled" and layer_count() == 0)
                        ipc("moduleEnable", "notifications")
                        assert wait_for(lambda: parsed("moduleShow", "notifications").get("state") == "loaded")
                    assert wait_for(lambda: counts() == empty and layer_count() == 0)
                    time.sleep(30)
                    measured = memory()
                    samples.append(measured["Pss"])
                    breakdown = ", ".join(f"{key}={measured.get(key, 0)}" for key in ("Rss", "Pss_Anon", "Pss_File", "Pss_Shmem", "Private_Clean", "Private_Dirty"))
                    print(f"{series} cycle {index + 1}: {samples[-1]} KiB; {breakdown}; counts returned to zero", flush=True)
                growth = statistics.median(samples[-5:]) - statistics.median(samples[:5])
                print(f"{series} growth: {growth} KiB (limit 5120 KiB)", flush=True)
                assert growth <= 5120, f"{series} retained more than 5 MiB"
        finally:
            if shell.poll() is None:
                shell.terminate()
                try:
                    shell.wait(timeout=10)
                except subprocess.TimeoutExpired:
                    shell.kill()
                    shell.wait()
