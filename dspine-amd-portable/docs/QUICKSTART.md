# DSpine AMD Portable v1.0 (English) — Quick Start

A self-contained local LLM chat tool for Windows + AMD GPUs: the engine is a prebuilt,
already-validated HIP build (no compiling, no CUDA, no Python), with five English presets,
the built-in llama.cpp web UI and an OpenAI-compatible API.

## 1. Requirements

- Windows 11 x64 (only tested on Windows 11 26200, single RX 7900 XTX 24 GB, 96 GB RAM).
- An **AMD GPU driver** must be installed (tested with 32.0.32015.7029). The driver ships the
  HIP runtime (`amdhip64_7.dll`); a copy is also bundled in `runtime\` as a fallback.
- No Visual Studio, ROCm SDK, Python or CUDA needed; no administrator rights needed.
- **Microsoft Visual C++ 2015-2022 Redistributable (x64)** must be installed (free, official
  installer: <https://aka.ms/vc14/vc_redist.x64.exe>). This package deliberately ships **no**
  Microsoft DLLs: Microsoft's terms limit redistribution of those files to licensed Visual
  Studio users. The launcher checks the runtime before starting and, if it is missing or older
  than 14.20, stops with an English message containing the official download link. Nothing is
  installed or elevated automatically.

## 2. First run

1. Extract the whole folder anywhere (spaces and non-ASCII characters in the path are fine).
2. Double-click `Start.bat` to open the English menu (`Stop.bat` only stops the service
   started by this package).
3. Put the model files into the `models\` folder (see `docs\MODELS.md` for exact names,
   sizes and SHA-256), or press `6` and set the three model paths.
   The tool **never downloads models**; if a file is missing or the size differs you get an
   English message with the pinned official download URL.
4. Press Enter (or `1`) to start **DSpine 64K**, wait ~10-30 s, and the browser opens the
   built-in chat page. The API address is printed in the same block.

## 3. The five presets

| Menu | Preset | Context | Main KV | Draft | Notes |
|---|---|---|---|---|---|
| 1 | DSpine 64K (default) | 65536 | Q8_0 | DSpine, n-max 15 / ubatch 16 | Best all-rounder; ~20 GB VRAM measured |
| 2 | DSpine 32K | 32768 | Q8_0 | same | Same precision as 64K, lower VRAM |
| 3 | DSpine 128K | 131072 | **Q4_0 (lossy)** | same (Q8_0) | Very long context, slower, asks for confirmation |
| 4 | MTP 32K | 32768 | Q8_0 | built-in MTP, n-max 2 | Steadier on long Chinese text |
| 5 | Plain 32K | 32768 | Q8_0 | none | Most stable, lowest VRAM, slowest |

All presets are fixed to `-np 1` (single slot), `-ngl 999` (all layers on GPU), `-fa on`,
`--jinja`, `--reasoning off`, engine-default batch/ubatch (2048/512). Only one instance runs
at a time; the menu asks before switching presets.

## 4. Web, API, status

- Web chat: `http://127.0.0.1:8080/`
- OpenAI-compatible API: `http://127.0.0.1:8080/v1`, model alias `qwen3.8-27b-ud-iq4xs`
- Loopback only (`127.0.0.1`), no LAN access, no firewall rules. If port 8080 is taken the tool
  shows the owning process and offers another port; it never kills the other process.
- Menu `7` Status: PID, preset, context, KV type, port, health check, uptime, RAM and VRAM.
- Menu `8` / `Stop.bat`: stops only the process this package started (PID + exe path + start
  time are all verified) and waits until the process is gone and the port is released.
- Menu `0` Exit: asks whether to keep the running service.

## 5. Layout

```
Start.bat / Stop.bat     entry points (they only call scripts\dspine.ps1)
scripts\dspine.ps1       menu, presets, model checks, start/stop/status
presets\presets.json     five presets and model list (read-only in practice)
engine\                  llama-server.exe + llama/ggml DLLs (prebuilt, not rebuilt)
runtime\                 hipBLAS / rocBLAS / rocsolver / hipBLASLt + rocBLAS gfx1100 kernels
models\                  where model files go (empty in the tool-only ZIP)
licenses\                license texts + LICENSE_AUDIT.md + NOTICE.md
docs\                    this file + MODELS.md
config\  logs\  state\   created at runtime (safe to delete)
```

The launcher only adds `engine\` and `runtime\` to the PATH of the child process. It does not
change system environment variables, execution policy, services or firewall rules.

## 6. Troubleshooting

| Symptom | What to do |
|---|---|
| "Missing dependency" (Microsoft Visual C++ runtime) | Install the official x64 runtime from the link printed in the message, then start again |
| "Port in use" | Enter another port (1024-65535); the owning process is not touched |
| "Model missing or mismatch" | Put the exact file into `models\`, or set the path in menu 6 |
| Loading > 300 s or quits | Check the last lines of the log in `logs\`; usually VRAM, wrong model or missing driver |
| Out of VRAM | Use preset 2 or 5, close other GPU apps |
| Page does not open | Open the printed URL manually; check nothing else took the port |

## 7. Known limits (real boundaries)

- Tested only on this one Windows 11 machine (RX 7900 XTX 24 GB, 96 GB RAM). No independent
  clean-machine test yet; other AMD GPUs and 32/64 GB RAM are unverified.
- 128K is a capacity setting, not a filled-context test: only "starts and answers a short
  question" was verified.
- Speed figures come from fixed benchmark loads (greedy, fixed seed, no cache) and vary with
  real prompts.
- Not included: GUI, installer, LAN sharing, model downloader, Thinking-on preset.
