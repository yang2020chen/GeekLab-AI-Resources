# RTX 3060 12 GB · Qwen4-35B-A3B Launcher Scripts V1.0 (EP42)

Companion launcher source and frozen Strata `0.1.77` presets for the **EP42 RTX 3060 12 GB (PCIe Gen3 ×16)** experiment (**玩客笔记 / GeekLab AI**).

> **Important Scope Notice**: This is a community-made launcher tool, **not an official Strata plugin**. This public GitHub archive contains **only** the MIT-licensed launcher scripts, UI, monitor view, presets, and manifests. Obtain the official Strata `0.1.77` engine, Control runtime, and external model weights separately.

## Download and File Integrity

| File | Bytes | SHA-256 |
| --- | ---: | --- |
| [`qwen4-35b-rtx3060-v1.0-scripts.zip`](qwen4-35b-rtx3060-v1.0-scripts.zip) | `48,092` | `32f4e84e8f5050a3b520e14c71f75dcb692a0931a2b0930195d0e62fb400fa38` |
| [`SHA256SUMS.txt`](SHA256SUMS.txt) | — | Covers the ZIP and all 20 source files under `scripts/` |

Verify in Windows PowerShell:

```powershell
Get-FileHash .\qwen4-35b-rtx3060-v1.0-scripts.zip -Algorithm SHA256
```

## Verified Hardware & Benchmark Summary

Tested on an ordinary PCIe Gen3 ×16 home PC (**MSI B450M MORTAR MAX** + **AMD Ryzen 7 3700X** + **48 GB DDR4-3200** + **GIGABYTE RTX 3060 12 GB**, driver `610.88`, Windows 11):

- **Everyday 128K usage (3 real runs incl. coding)**: `102.9 tok/s` average (Snake `118.8 tok/s`, live monitor peak `120.4 tok/s`; 32,319-token Pelican web app incl. thinking & code `101.0 tok/s`).
- **Formal 3-run cold-start non-thinking long-context medians**:
  - **128K preset (`129,019` tokens / 98.4% fill)**: Prefill `2,044.6 tok/s` · Decode **`96.7 tok/s`** · TTFT `63.15s` · ~`10.0 GB` free RAM · `3/3` start/mid/end needle hits × 3 runs.
  - **256K preset (`256,961` tokens / 98.0% fill)**: Prefill `1,775.9 tok/s` · Decode **`91.4 tok/s`** · TTFT `144.78s` · ~`8.5 GB` free RAM · `3/3` needle hits × 3 runs.

## Requirements & Upstream Components

- **OS & GPU**: Windows 10/11 x64, NVIDIA RTX 3060 12 GB, driver `>= 580.65` (verified on `610.88`), **48 GB system RAM** (`32 GB` RAM is untested—no guarantees).
- **Strata Engine & Control (`0.1.77`)**: Download the official Strata release (`v0.2.29` / Engine `0.1.77` CUDA 13 + Control `0.1.77`) from [Niko1221/Strata Releases](https://github.com/Niko1221/Strata/releases) and verify archives against [`scripts/config/adapter.json`](scripts/config/adapter.json):
  - `strata-q4-lite-0.1.77-windows-x86_64-cuda-cuda13.tar.gz` (`SHA-256: 01fadbf3d2e33d00c9a1be936c80a99563525a59e82b1d6fd6141341fc52b808`)
  - `strata-control-0.1.77-windows-x86_64.zip` (`SHA-256: 3326137c8e8a575a9fba5e82ba214d36337b2c662e208d807297f619120aab12`)
- **External Model Assets (~`30.91 GiB`, 17 files)**: Obtain `Qwen4-35B-A3B` (`UD-IQ4_XS` from [Unsloth Hugging Face](https://huggingface.co/unsloth/Qwen4-35B-A3B-GGUF/tree/main/UD-IQ4_XS)) and prepare the matching Strata `trunk40`, `PLE`, updated `Q8_0 MTP`, and `expert-profile` layout listed in [`scripts/config/assets.manifest.json`](scripts/config/assets.manifest.json).

## Quick Start

1. Unzip `qwen4-35b-rtx3060-v1.0-scripts.zip`.
2. Extract the official Strata `0.1.77` engine into `engine\` (must contain `strata.exe`) and Strata Control `0.1.77` into `control\` (must contain `BUNDLE.json` and `python\python.exe`) next to `core\` and `config\`.
3. Double-click `START-QWEN4-3060.bat` (or run `powershell.exe -NoProfile -ExecutionPolicy Bypass -File ".\core\Launcher.ps1"`).
4. Press **`4`** first to point to your external model folder (performs read-only in-place SHA-256 verification across all 17 files without copying or modifying originals).
5. Back at the main menu, press **Enter** for **`[1] 128K`** (recommended default) or **`2`** for **`[2] 256K`**.
6. **Thinking Tip**: Option **`[6]`** sets the API/server default to `OFF`, while Strata's native WebUI (`Chat settings`) independently defaults to `High`. For instant replies in the WebUI, switch `Chat settings` to **`None`** and click **`Apply`**.
7. Local OpenAI-compatible API defaults to `http://127.0.0.1:8097/v1` (press **`5`** for optional LAN access with auto-generated DPAPI API Key; press **`H`** for specs and `curl` examples; press **`9`** or run `STOP-QWEN4-3060.bat` for graceful shutdown).

## Honest Caveats & Boundaries

- The updated `Q8_0` MTP runtime file shrank from ~`2 GB` to `0.925 GB` on disk; this is a file-size change only and **does not equal equivalent VRAM savings**.
- `32 GB` system RAM has not been benchmarked; `PCIe Gen3 ×16` works well in this single-concurrency setup but is not bottleneck-free for every workload.
- `256K` Run 2 showed transient page reads without sustained swap thrashing; `3/3` needle anchor hits verify retrieval, not 100% score on all complex reasoning.

## License

The launcher scripts, presets, and documentation in this directory are licensed under the [MIT License](../LICENSE). Strata, NVIDIA CUDA runtimes, Microsoft VC++ runtimes, and model weights remain subject to their respective upstream licenses and are **not** bundled here.

## Companion Video & Full Walkthrough

- **Chinese Benchmark & Setup Guide (Blog)**: https://blog.757688.xyz/rtx-3060-12gb-qwen4-35b-pcie3-100-tps-launcher-guide/
- **YouTube (`玩客笔记 @chen_yang`, ZH + EN captions)**: https://www.youtube.com/watch?v=6uF1Wz2zP7A
- **Bilibili (`玩客笔记`)**: https://www.bilibili.com/video/BV184CBznEt6
- **Qwen4-35B Topic Resource Page**: https://blog.757688.xyz/resources/qwen4-35b/
