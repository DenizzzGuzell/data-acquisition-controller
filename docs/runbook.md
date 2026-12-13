# Build and regression runbook

Use a local checkout outside sync folders. Run all commands from its root. The two GNU Make front ends use one [Python runner](../scripts/daq.py) and the [same manifest](../verification/traceability.csv). It requires Python 3.6 or later with the standard library. Prefer a maintained Python 3 release. Use plain ASCII paths without spaces for simulator workspaces. Some MinGW Make builds report `readdir .` in paths containing non-ASCII characters. On Windows, extract the release under `C:/work/data-acquisition-controller` or clone it directly there.

## Tool profiles

| Host and target | Dependencies | Scope |
| --- | --- | --- |
| Windows native | GNU Make for Windows, Python 3 launcher, optional slang and UVM sources | Plan, runner self-tests, log review, static elaboration |
| Windows with WSL2 | Windows prerequisites plus a WSL2 distribution with Linux Python 3, Verilator, GNU Make, C++ compiler and solver for constrained random | Linux tool execution from PowerShell |
| CentOS or equivalent Linux server | GNU Make 3.82+, Python 3, site environment for licensed Cadence Xcelium and IMC | Full UVM, assertions, covergroups, HDL backdoor, code coverage |
| Linux portable | Timing-capable recent Verilator, compatible compiler, Make, supported SMT solver and matching UVM 2020 source | RTL lint, standalone smoke and a reduced UVM regression |

Confirm exact host and simulator compatibility with the installed tool release. A CentOS image may require a site compiler module or a separate Python installation. Do not replace the OS Python. The [Verilator Windows FAQ](https://verilator.org/guide/latest/faq.html) recommends WSL2. Check [UVM support tracking](https://github.com/verilator/verilator/issues/1538) when selecting a matching toolchain. The portable flow uses `UVM_NO_DPI`. Simulator support for classes, randomization and scheduling depends on the exact release.

## CentOS server

Load the site's Cadence environment and license configuration first. Use `gmake` if that is the installed GNU Make command. An alternative Python executable can be selected with `make PYTHON=/opt/python/bin/python3 check-plan`.

```bash
git rev-parse HEAD
git status --short
make --version
python3 --version
xrun -version
make check-plan
make self-test
make list
make xrun TEST=daq_capture_test DRY_RUN=1
```

`DRY_RUN=1` constructs commands without launching a simulator or creating run evidence. Inspect paths and flags first. For the planned full run, use the following commands after checking the environment.

```bash
make xrun TEST=daq_capture_test SEED=17 ARGS=+DAQ_TRACE
make regress-xrun COV=1 SEED=17 ITERS=12
make xrun TEST=daq_random_test COV=1 SEEDS=83,211,997 ITERS=64
make xrun TEST=daq_stream_stress_test COV=1 SEEDS=83,211,997 ITERS=64
```

The default Xcelium selection is `-uvmhome CDNS-1.2` and `+define+DAQ_UVM12`. For a supported IEEE 1800.2 kit set `XC_UVM` to the installed selector and `UVM12=0`. A custom path to a 1.2 kit needs `UVM12=1`. The runner uses [the SystemVerilog seed option](https://community.cadence.com/cadence_technology_forums/f/functional-verification/42123/a-test-runs-differently-if-i-use-the--svseed-command-line-switch-or-i-set-the-seed-via-tcl-and-then-give-run) `-svseed`. Use `xrun -helpall` to check local library selectors, coverage and access options. HDL reads and deposits require `-access +rwc`. The command is built from absolute paths in file-list order so each execution can use a fresh work directory.

## PowerShell

Use a GNU Make executable such as `mingw32-make.exe`, not NMake. Adjust `PYTHON=python` if the Python launcher is absent. The following checks run locally on Windows without WSL.

```powershell
mingw32-make -f Makefile.windows check-plan
mingw32-make -f Makefile.windows self-test
mingw32-make -f Makefile.windows list
mingw32-make -f Makefile.windows static UVM_HOME=C:/eda/uvm-core SLANG=C:/eda/slang.exe
mingw32-make -f Makefile.windows static UVM12=1 UVM_HOME=C:/eda/uvm-1.2
```

For simulation, use WSL2 with the checkout accessible from Linux. The wrapper calls `wsl.exe --exec` from the checkout and passes Make settings explicitly. No login shell is loaded. Install tools on the WSL PATH or give absolute **Linux** tool paths. `WSL_DISTRO` is optional. A Windows UVM path is only appropriate for native static targets.

```powershell
mingw32-make -f Makefile.windows lint WSL_DISTRO=Ubuntu
mingw32-make -f Makefile.windows rtl-smoke
mingw32-make -f Makefile.windows verilator TEST=daq_capture_test UVM_HOME=/opt/eda/uvm
mingw32-make -f Makefile.windows regress-verilator UVM_HOME=/opt/eda/uvm
```

On Windows `DRY_RUN=1` previews the WSL invocation. To preview the inner commands, use the Linux Makefile inside WSL. Run licensed Xcelium on the supported Linux server. No native Windows Xcelium installation is assumed.

## Linux portable and static profiles

```bash
make lint
make rtl-smoke JOBS=4
export UVM_HOME=/opt/eda/uvm
make static
make static-portable
make verilator TEST=daq_service_test SEED=17
make regress-verilator JOBS=4
```

`UVM_HOME` points to the tree containing `src/uvm_pkg.sv`. For static checks see [slang](https://sv-lang.com/) and [Accellera UVM](https://github.com/accellera-official/uvm-core). Static elaboration does not require a simulator license. Use the full UVM 2020 API by default or `UVM12=1` for the legacy callback. The Verilator profile always expects UVM 2020. Its [command reference](https://verilator.org/guide/latest/exe_verilator.html) documents timing, binary builds and jobs. The two backdoor tests are excluded. A standalone smoke requires no UVM library.

## Parameters and evidence

| Setting | Default | Meaning |
| --- | --- | --- |
| TEST | daq_functional_test | One factory class from `make list` |
| SEED / SEEDS | 17 | One positive seed or a comma-separated list overriding SEED |
| ITERS | 12 | Random loop count. Budget simulation time against the 5 ms watchdog |
| ARGS | empty | Extra plusargs such as `+DAQ_TRACE +UVM_VERBOSITY=UVM_MEDIUM` |
| XRUN / VERILATOR / SLANG | xrun / verilator / slang | Executable name or absolute path |
| XC_FLAGS / VFLAGS | empty | Extra compile options, parsed with POSIX quoting |
| COV | 0 | Set 1 for Xcelium `-coverage all -covtest <test-seed>` |
| JOBS | 4 | Parallel build workers for Verilator |

Every real UVM campaign uses `build/<tool>/<UTC>-<unique>/<test>-<seed>/`. Keep `invocation.json`, `transcript.log`, waveforms if enabled and the raw coverage work directory. The JSON captures test, seed, command, working directory, Git revision, workspace changes and simulator version where available. Record UVM source identity and platform separately. Preserve the campaign directory before cleaning local build storage. No target overwrites the tracked result templates.

The regression stops at the first failing command or log gate. Resume remaining cases with single-test commands. Check an existing transcript using `make check-log TEST=daq_capture_test LOG=/path/to/transcript.log`. The checker requires a test-specific completion marker and exactly one zero summary for each UVM error and fatal count. Review all warnings and assertion diagnostics manually. Use `+DAQ_NO_COV` only for debug without coverage. The [coverage plan](coverage_plan.md) describes database review and merging.

Copy [verification/templates](../verification/templates) outside the tracked tree for each campaign. For a local working copy use `cp -R verification/templates build/review-001` after creating `build`, or `Copy-Item verification/templates build/review-001 -Recurse` in PowerShell. Archive the reviewed forms with the evidence. Remove secrets and site paths before external distribution.
