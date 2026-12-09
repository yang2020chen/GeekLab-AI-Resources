# RTX 3080 10 GB · Qwen4-35B-A3B launcher scripts V1.2

Companion source for the EP41 RTX 3080 experiment. This archive contains the GeekLab AI launcher and its frozen Strata presets. Obtain the engine, Control runtime, and model files separately.

## Download and file integrity

| File | Bytes | SHA-256 |
| --- | ---: | --- |
| [Qwen4-35B V1.2 scripts ZIP](https://raw.githubusercontent.com/yang2020chen/GeekLab-AI-Resources/main/ep41-rtx3080-qwen4-35b/qwen4-35b-v1.2-scripts.zip) | 47,154 | `5e9e103d0f19d2a339a9b187a726e6a625d91c65e613a010f08f40c51120f33c` |

The [per-file checksums](SHA256SUMS.txt) cover the launcher, UI, Strata adapter and helpers, configuration, and MIT license. Browse the [individual files](scripts/) or check the ZIP with `Get-FileHash .\qwen4-35b-v1.2-scripts.zip -Algorithm SHA256`.

## Requirements

- Windows 10 or 11 x64 with Windows PowerShell 5.1. The underlying benchmark used Windows 11, an RTX 3080 10 GB, and NVIDIA driver 610.88. The engine requires driver 580.65 or later. The launcher preflight checks for at least 9,000 MiB free VRAM and 50 GB free system RAM.
- The [official Strata v0.2.28 release](https://github.com/Niko1221/Strata/releases/tag/v0.2.28) supplies the [Q4 Lite 0.1.75.1 CUDA 13 engine](https://github.com/Niko1221/Strata/releases/download/v0.2.28/strata-q4-lite-0.1.75.1-windows-x86_64-cuda-cuda13.tar.gz) and [Control 0.1.75.1](https://github.com/Niko1221/Strata/releases/download/v0.2.28/strata-control-0.1.75.1-windows-x86_64.zip). Verify both downloads against [adapter.json](scripts/config/adapter.json).
- Obtain the [model publisher's UD-IQ4_XS GGUF source](https://huggingface.co/unsloth/Qwen4-35B-A3B-GGUF/tree/main/UD-IQ4_XS) and prepare the matching Strata trunk40, PLE, Q8_0 MTP and expert-profile artifacts using the upstream tools and the setup in the Chinese walkthrough. The [asset manifest](scripts/config/assets.manifest.json) lists 17 exact files, sizes and hashes for the tested layout. A stock GGUF alone does not satisfy this manifest. The model assets require approximately 31.9 GiB.

## Quick start

1. Unzip the script archive. Extract the official engine into `engine\` and Control into `control\` next to `core\` and `config\`. The top level of `engine\` must contain `strata.exe`; `control\` must contain `BUNDLE.json` and `python\python.exe`.
2. From the extracted folder, open a Windows command prompt and run the existing PowerShell entry.

   ```bat
   powershell.exe -NoProfile -ExecutionPolicy Bypass -File ".\core\Launcher.ps1"
   ```

3. In the launcher, choose option **4** to register the external model folder. Keep the asset hash check enabled. Start with **2 · 64K** (69,632 tokens) for a short setup check. **1 · 128K** is the recommended preset, and **3 · 256K** is the extended preset.
4. Keep the default loopback binding. The local API defaults to `http://127.0.0.1:8097/v1`. Stop from the launcher or run the same entry with `-Action stop -Force` to stop the launcher's managed instance. `START-QWEN4.bat` and `STOP-QWEN4.bat` are the original wrappers. The direct entry above also works around the wrappers' PowerShell 7 path check on systems with `pwsh` on PATH.

## Verification and limitations

- The underlying RTX 3080 benchmark verified the pinned engine/model setup. The V1.2 launcher source and preset files come from the same locked revision as the internal V1.2 package build. That build passed offline menu validation. This script-only archive was checked separately for PowerShell syntax, Python syntax, JSON parsing, ZIP integrity and checksums. Runtime behavior of this public archive and a clean Windows installation have yet to be verified.
- The 128K and 256K presets are available in the launcher. Performance depends on actual context, memory availability and request shape. The menu's preset names alone do not establish an inference result.

## License and upstream sources

The GeekLab AI scripts, presets and documentation distributed here use the [MIT License](../LICENSE). The ZIP contains the same license. Strata, its bundled runtimes, the NVIDIA driver, and the original and derived model assets remain subject to the respective suppliers' terms. The download contains no engine, Control runtime, driver, model weights, third-party binaries, fonts, or images.

## Companion article and video

- [English benchmark & setup guide](https://blog.757688.xyz/en/rtx-3080-10gb-qwen4-35b-strata-106-tps-256k-benchmark/).
- [GeekLab AI companion video](https://www.youtube.com/watch?v=TNu-P7zUOWw).
- Chinese references — [EP41 setup and benchmark](https://blog.757688.xyz/rtx-3080-10gb-qwen4-35b-strata-106-tps-256k-guide/), [玩客笔记 YouTube](https://www.youtube.com/watch?v=VX1oWEJmpDY), [Bilibili](https://www.bilibili.com/video/BV1mqkozaEGY/).
