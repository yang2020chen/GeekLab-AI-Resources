# Licence audit — files actually shipped in this package (public-release gate)

Scope: only the components that this ZIP distributes or requires at runtime, plus our own
scripts and documentation. No unrelated legal research. Audit date: 2026-11-25.
Verdict summary: **10 of 10 component groups PASS** — the Microsoft VC++ runtime is no longer
distributed (it is a documented user prerequisite, checked by the launcher). The package
contains no Microsoft binary, so no Microsoft redistribution right is claimed or needed.

## 1. How the audit was done

- Component inventory taken from the real package file list (engine\, runtime\, scripts\,
  docs\, licenses\) and from the PE import chain of `llama-server.exe`/`ggml-hip.dll`.
- For each upstream project the licence was read from the upstream repository itself
  (GitHub license API + raw `LICENSE` file), not from a generic "the project is MIT" claim.
- Where a binary is an AMD build of an MIT project, the MIT notice is satisfied by shipping
  the copyright line plus the MIT text; source availability is given by the upstream URL.
- The Microsoft VC++ runtime was checked against Microsoft's own documentation, not against
  the fact that the DLLs happen to exist on this PC.

## 2. Result table

| # | Component (shipped files) | Upstream / version | Licence (evidence) | Obligation met? | Status |
|---|---|---|---|---|---|
| 1 | `engine\llama-server.exe`, `llama-server-impl.dll`, `llama-common.dll`, `llama.dll`, `ggml*.dll`, `mtmd.dll` | `Ajay9o9/llama.cpp` @ `4703b7d6`, Windows HIP build | MIT (repo `LICENSE`, api.github.com/repos/Ajay9o9/llama.cpp/license = MIT) | copyright + MIT text shipped (`llama.cpp-MIT.txt`), source URL given, 3 local build patches documented | **PASS** |
| 2 | `runtime\amdhip64_7.dll` | ROCm HIP runtime, HIP 7.17, from TheRock portable SDK | MIT (`ROCm/hip` LICENSE.md; `ROCm/TheRock` LICENSE = MIT) | AMD copyright + MIT text shipped (`hipamd-runtime-MIT.md`, `therock-MIT.md`), source URL given | **PASS** |
| 3 | `runtime\rocm_kpack.dll` | `ROCm/rocm-kpack` | MIT, © Stella Laurenzo 2025 (`ROCm/rocm-kpack` LICENSE) | copyright + MIT text shipped (`rocm-kpack-MIT.md`) | **PASS** |
| 4 | `runtime\hipblas.dll` | `ROCm/hipBLAS` | MIT (repo LICENSE.md + ROCm component licence table) | AMD copyright + MIT text shipped (`hipblas-MIT.md`) | **PASS** |
| 5 | `runtime\rocblas.dll`, `runtime\rocblas\**` (gfx1100 `.co/.hsaco/.dat`) | `ROCm/rocBLAS` | MIT (repo LICENSE.md + ROCm component licence table) | AMD copyright + MIT text shipped (`rocblas-MIT.md`); data files are part of the same MIT-licensed library | **PASS** |
| 6 | `runtime\rocsolver.dll` | `ROCm/rocsolver` | BSD-3-Clause (repo LICENSE.md) | copyright + full BSD-3 text shipped (`rocsolver-BSD-3-Clause.md`) | **PASS** |
| 7 | `runtime\libhipblaslt.dll` | `ROCm/hipBLASLt` | MIT (repo LICENSE.md, api license = MIT) | copyright + MIT text shipped (`hipblaslt-MIT.md`) | **PASS** |
| 8 | `runtime\libtensilelite-host.dll` | `ROCm/Tensile` (TensileLite host) | MIT (repo LICENSE.md, api license = MIT) | MIT text shipped (`rocblas-MIT.md`, identical MIT terms) | **PASS** |
| 9 | `runtime\origami.dll` | `ROCm/rocm-libraries` → `shared/origami` | MIT (source headers `SPDX-License-Identifier: MIT`, folder LICENSE.md) | AMD copyright + MIT text shipped (`origami-MIT.md`) | **PASS** |
| 10 | *(formerly app-local)* `msvcp140.dll`, `vcruntime140.dll`, `vcruntime140_1.dll` | Microsoft VC++ 2015-2022 x64 runtime | Microsoft Software License Terms — redistribution limited to licensed Visual Studio users | **not distributed any more**: the three files were removed from `runtime\`; the user installs the official runtime, and `scripts\vc-runtime.ps1` verifies it before start | **PASS (not shipped)** |

Not distributed (therefore out of scope): model weights (see `docs\MODELS.md`, downloaded by the
user from the original publishers, Apache-2.0 model cards), the 17 GB offline model folder,
any other project or private material.

Our own files (`Start.bat`, `Stop.bat`, `scripts\dspine.ps1`, `presets\presets.json`, `docs\**`,
this audit and the tool-only packaging) are original work for this project and can be released
under MIT together with the package.

## 3. Microsoft VC++ runtime: resolved by not shipping it

Microsoft's documentation states:

> "Distribution of the Visual C++ Runtime Redistributable package, merge modules, and
> individual binaries is limited to licensed Visual Studio users and is subject to Microsoft
> Software License Terms."
> — <https://learn.microsoft.com/en-us/cpp/windows/redistributing-visual-cpp-files>

The engine DLLs were built with clang (not MSVC), so the packager cannot claim the Visual Studio
licence that this sentence requires. Earlier builds copied the three DLLs from the local Windows
installation; that copy has now been removed and is **not** part of this package.

Instead, the runtime is a documented prerequisite installed by the user from Microsoft:

- detection: `scripts\vc-runtime.ps1`, called by `scripts\dspine.ps1` before any start, searching
  the package's `runtime\` folder first and then `%SystemRoot%\System32` (the same order the
  Windows loader uses);
- required files: `msvcp140.dll`, `vcruntime140.dll`, `vcruntime140_1.dll` (all three are
  imported by the engine binaries `llama-server*.dll`, `llama*.dll`, `ggml*.dll`, `mtmd.dll`);
- minimum version **14.20.0**: the Visual Studio 2019 generation, the first to ship
  `vcruntime140_1.dll`; Microsoft states the 2015-2022 runtimes are binary-compatible and
  recommends the newest redistributable (official build at audit time: 14.44.35211);
- on failure: English message naming the missing/too-old files, the official download link
  <https://aka.ms/vc14/vc_redist.x64.exe>, and a stop. Nothing is installed, elevated or
  downloaded automatically, and no Microsoft installer is mirrored.

Consequences: the ZIP contains no Microsoft binary, no Microsoft licence text is needed, and the
user's own installation of the official runtime is governed by the user's agreement with
Microsoft.

## 4. Evidence that the change works (this machine, 2026-11-25)

Before the change, a probe renamed the three DLLs away and the package still started
(`[Ready] Loaded in 9.8 s, PID 11016`, `/health ok`), proving the system runtime is what actually
loads. After the change, the rebuilt ZIP was extracted to a clean folder and started with the
three files absent from `runtime\`:

- preflight passes and reports the versions it found (`msvcp140.dll 14.44.35211.0` etc. from
  `C:\Windows\System32`);
- engine starts, `/health` ok, `/v1/models` returns the expected alias, `GET /` 200;
- the process module list shows `msvcp140.dll` / `vcruntime140*.dll` loaded from
  `C:\Windows\System32` (not from the package folder);
- the missing-dependency branch was exercised with the real checker pointed at an empty
  directory: it reports the three missing files and prints the official download link.
- not proven: a machine where the runtime is genuinely absent (no such machine available) —
  the branch that handles it is the same code that was exercised above.

## 5. Why no Microsoft binary is shipped (decision record)

Owner decision (Issue #205, 2026-11-25): option A — documented prerequisite, no app-local VC++
DLLs. Option B (keeping the DLLs under a claimed Visual Studio licence) was not chosen, and this
package must not reintroduce the three files without a new explicit decision and a licence text
to go with them.

## 6. Reusable checklist for the next release

## 6. Reusable checklist for the next release

1. Re-run the file inventory and compare with this table; only shipped files matter.
2. Re-read the upstream `LICENSE` for every component whose version changed.
3. Keep `NOTICE.md` and the licence texts in sync with the inventory.
4. Re-check the Microsoft runtime question whenever the packaging model changes.
5. Re-verify the model pins in `docs\MODELS.md` (revision + LFS SHA-256) before publishing.
