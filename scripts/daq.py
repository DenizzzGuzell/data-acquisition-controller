"""DAQ regression front end. Python 3.6+ with no third-party dependencies."""
import datetime
import json
import os
import re
import shlex
import subprocess
import sys
import tempfile
from pathlib import Path

from plan import ROOT, require, validate

ENV = os.environ
RTL = ["rtl/daq_sample_fifo.sv", "rtl/daq_controller.sv"]
TOOLS = ("lint", "rtl-smoke", "xrun", "regress-xrun", "verilator", "regress-verilator")
FORWARD = ("TEST SEED SEEDS ITERS JOBS XC_UVM XRUN VERILATOR COV DRY_RUN ARGS VFLAGS "
           "XC_FLAGS UVM_HOME UVM12").split()


def option(key, default=""):
    return ENV.get(key) or default


def number(value):
    result = int(value)
    require(0 < result < 2**31, "Expected positive 31-bit integer")
    return result


def dry():
    return option("DRY_RUN", "0") == "1"


def flags(key):
    return shlex.split(option(key))


def check_log(text, test):
    for severity in ("ERROR", "FATAL"):
        counts = re.findall(r"^\s*UVM_" + severity + r"\s*:\s*(\d+)\s*$", text, re.M)
        require(counts == ["0"], "Missing, duplicate or nonzero UVM_" + severity + " total")
    require(not re.search(r"\*[EF],|assertion (?:failed|failure)|%Error|DAQ global watchdog"
                          r"|^\s*UVM_(?:ERROR|FATAL)\s+(?!\s*:)", text, re.I | re.M),
            "Simulator, assertion or UVM diagnostic in transcript")
    require(text.count("[DAQ_END] " + test + " completed") == 1,
            "Missing or repeated test-specific end marker")


def dispatch(argv, cwd=ROOT):
    print("+ " + " ".join(shlex.quote(arg) for arg in argv), flush=True)
    if not dry():
        subprocess.run(argv, cwd=str(cwd), check=True)


def uvm_source():
    home = option("UVM_HOME")
    require(home, "Set UVM_HOME to a UVM tree containing src/uvm_pkg.sv")
    src = (Path(home) / "src").resolve()
    require(dry() or (src / "uvm_pkg.sv").is_file(), "Missing UVM source under " + str(src))
    return str(src)


def campaign(kind):
    parent = ROOT / "build" / kind
    if dry():
        return parent / "preview"
    parent.mkdir(parents=True, exist_ok=True)
    stamp = datetime.datetime.utcnow().strftime("%Y%m%dT%H%M%SZ-")
    path = Path(tempfile.mkdtemp(prefix=stamp, dir=str(parent)))
    print("Evidence directory", path, flush=True)
    return path


def version(args):
    try:
        return subprocess.check_output(args, stderr=subprocess.STDOUT,
                                       universal_newlines=True, timeout=15).strip()
    except (OSError, subprocess.SubprocessError):
        return "unavailable"


def record(command, location, test, seed, meta):
    print("+ " + " ".join(shlex.quote(arg) for arg in command), flush=True)
    if dry():
        return
    location.mkdir()
    run = dict(meta, command=command, test=test, seed=seed, cwd=str(location))
    (location / "invocation.json").write_text(json.dumps(run, indent=2), encoding="utf-8")
    log = location / "transcript.log"
    with log.open("w", encoding="utf-8") as out:
        with subprocess.Popen(command, cwd=str(location), stdout=subprocess.PIPE,
                              stderr=subprocess.STDOUT, universal_newlines=True,
                              encoding="utf-8", errors="replace") as child:
            for line in child.stdout:
                print(line, end="")
                out.write(line)
    require(child.returncode == 0, "Simulator exit {} in {}".format(child.returncode, location))
    check_log(log.read_text(encoding="utf-8"), test)


def run_suite(target, rows, jobs):
    cadence = target.endswith("xrun")
    kind = "xrun" if cadence else "verilator"
    tests = [row["test"] for row in rows if cadence or row["profile"] == "both"]
    if not target.startswith("regress-"):
        test = option("TEST", "daq_functional_test")
        require(test in tests, "Unknown or unsupported test for {}: {}".format(kind, test))
        tests = [test]
    seeds = [number(s) for s in option("SEEDS", option("SEED", "17")).replace(",", " ").split()]
    require(seeds and len(set(seeds)) == len(seeds), "Supply distinct seeds")
    iters = number(option("ITERS", "12"))
    args = flags("ARGS")
    require(all(s.startswith("+") and not s.startswith(("+UVM_TESTNAME", "+DAQ_ITERS",
                "+verilator+seed")) for s in args), "Use TEST, SEED and ITERS for run identity")
    cov = option("COV", "0")
    require(cov == "0" or (cov == "1" and cadence and "+DAQ_NO_COV" not in args),
            "COV=1 requires Xcelium and enabled coverage")
    path = campaign(kind)
    meta = {}
    if cadence:
        binary = option("XRUN", "xrun")
        library = option("XC_UVM", "CDNS-1.2")
        compat = option("UVM12", "1" if library == "CDNS-1.2" else "0")
        # Run from the evidence directory. Expand the paths relative to the repo.
        sources = []
        for entry in (ROOT / "filelist.f").read_text().splitlines():
            if entry.startswith("+incdir+"):
                sources.append("+incdir+" + str(ROOT / entry[8:]))
            else:
                sources.append(str(ROOT / entry))
        base = [binary, "-64bit", "-sv", "-uvm", "-uvmhome", library]
        if compat == "1":
            base += ["+define+DAQ_UVM12"]
        base += ["-access", "+rwc", "-timescale", "1ns/1ps", "-top", "tb_top"]
        base += flags("XC_FLAGS") + sources
    else:
        binary = option("VERILATOR", "verilator")
        src = uvm_source()
        require(not any(c.isspace() for c in str(path) + src),
                "Use paths without spaces for Verilator and UVM")
        obj = path / "obj"
        build = [binary, "--binary", "--timing", "--assert", "-j", jobs, "-Wno-fatal",
                 "--top-module", "tb_top", "--Mdir", str(obj), "-o", "daq_sim",
                 "+define+DAQ_PORTABLE", "+define+UVM_NO_DPI", "+incdir+" + src,
                 src + "/uvm_pkg.sv", "-f", "filelist.f"] + flags("VFLAGS")
        dispatch(build)
        meta["build"] = build
        base = [str(obj / "daq_sim")]
    if not dry():
        meta["revision"] = version(["git", "rev-parse", "HEAD"])
        meta["changes"] = version(["git", "status", "--porcelain"])
        meta["tool"] = version([binary, "-version" if cadence else "--version"])
    for seed in seeds:
        for name in tests:
            key = "{}-{}".format(name, seed)
            if cadence:
                command = base + ["-svseed", str(seed)]
                if cov == "1":
                    command += ["-coverage", "all", "-covtest", key]
            else:
                command = base + ["+verilator+seed+" + str(seed)]
            command += ["+UVM_TESTNAME=" + name, "+DAQ_ITERS=" + str(iters)] + args
            record(command, path / key, name, seed, meta)


def main(target):
    os.chdir(str(ROOT))
    if target == "help":
        print("list check-plan static static-portable lint rtl-smoke xrun regress-xrun")
        print("verilator regress-verilator check-log | see docs/runbook.md")
        return
    rows = validate()
    if target == "check-plan":
        print("Validated {} tests and linked plans, sources and blank forms".format(len(rows)))
        return
    if target == "list":
        for row in rows:
            print(row["test_id"], row["test"], row["profile"])
        return
    if target == "check-log":
        require(option("LOG"), "Set LOG to one transcript")
        check_log(Path(ENV["LOG"]).read_text(encoding="utf-8"), option("TEST", "daq_functional_test"))
        return
    require(option("DRY_RUN", "0") in ("0", "1"), "Invalid DRY_RUN")
    if os.name == "nt" and target in TOOLS:
        require(option("WSL", "1") == "1", "Use WSL2 for Linux tools")
        cmd = ["wsl.exe"]
        if option("WSL_DISTRO"):
            cmd += ["-d", ENV["WSL_DISTRO"]]
        cmd += ["--exec", "env"] + [k + "=" + ENV[k] for k in FORWARD if option(k)]
        cmd += ["python3", "scripts/daq.py", target]
        dispatch(cmd)
        return
    if target in ("static", "static-portable"):
        src = uvm_source()
        defines = []
        if target == "static-portable":
            defines = ["-DDAQ_PORTABLE", "-DUVM_NO_DPI"]
        elif option("UVM12") == "1":
            defines = ["-DDAQ_UVM12"]
        dispatch([option("SLANG", "slang"), "--timescale", "1ns/1ps", "--top", "tb_top"]
                 + defines + ["-I", src, src + "/uvm_pkg.sv", "-f", "filelist.f"])
        return
    jobs = str(number(option("JOBS", "4")))
    binary = option("VERILATOR", "verilator")
    if target == "lint":
        dispatch([binary, "--lint-only", "--top-module", "daq_controller", "-Wall"]
                 + flags("VFLAGS") + RTL)
    elif target == "rtl-smoke":
        path = campaign("smoke")
        dispatch([binary, "--binary", "--timing", "-j", jobs, "--Mdir", str(path),
                  "--top-module", "rtl_smoke"] + flags("VFLAGS") + RTL + ["sim/rtl_smoke.sv"])
        dispatch([str(path / "Vrtl_smoke")])
    else:
        require(target in TOOLS, "Unknown target " + target)
        run_suite(target, rows, jobs)


if __name__ == "__main__":
    try:
        main(sys.argv[1] if len(sys.argv) > 1 else "help")
    except (ValueError, OSError, KeyError, subprocess.SubprocessError) as exc:
        sys.exit("DAQ: " + str(exc))
