# GeekLab AI Resources

Official companion resources, portable launchers, and benchmark documentation for the **GeekLab AI** YouTube channel (`@geeklab_ai`).

---

## Featured Release: DSpine AMD Portable v1.0 (English · Experimental)

Run **Qwen3.8 27B** locally on Windows with **Tencent DSpine parallel speculative decoding** (`b16`, `n-max=15`) on an AMD Radeon RX 7900 XTX — no compiling, no ROCm SDK installation, and no complex CLI flags.

- **Release Page**: https://github.com/yang2020chen/GeekLab-AI-Resources/releases/tag/dspine-amd-v1.0-en
- **Download Asset**: `DSpine-AMD-Portable-v1.0-EN.zip` (`51,069,428` bytes / ~51 MB tool-only ZIP; **does not bundle model weights**)
- **SHA-256**: `0D1ABF88EDB3484A707801C0DB36BA77E8A2ECBC5AD877150E194D07919F9B0B`
- **Full Benchmark Article**: https://blog.757688.xyz/en/tencent-dspine-qwen38-27b-coding-benchmark-en/
- **Companion Video (GeekLab AI)**: https://www.youtube.com/watch?v=kGQq5yNQhdQ

### Recommended Requirements

- **OS**: Windows 11 (x64)
- **GPU**: 24GB AMD RDNA 3 GPU (verified on Radeon RX 7900 XTX 24GB)
- **System RAM**: **32GB+ System RAM** (peak process RAM observed at ~14.5 GB; 32GB is sufficient)
- **Prerequisite Runtime**: [Microsoft Visual C++ 2015–2022 Redistributable (x64)](https://aka.ms/vc14/vc_redist.x64.exe) (minimum version `14.20`)
  - This ZIP intentionally ships **zero** Microsoft DLLs (`vc_dlls=0`).
  - `Start.bat` runs a built-in preflight check (`scripts/vc-runtime.ps1`) and stops with clear English instructions and the official Microsoft link if the runtime is missing or outdated.
- **Model Weights** (~16.8 GB downloaded separately into `models\` — see [`dspine-amd-portable/docs/MODELS.md`](dspine-amd-portable/docs/MODELS.md) for exact pinned revisions & SHA-256 checksums)

### Included 5 Presets (`Start.bat`)

1. **DSpine 64K (default, recommended)** — Main KV `Q8_0`, lossless daily coding driver (~19.8 GB VRAM)
2. **DSpine 32K** — Lower VRAM footprint
3. **DSpine 128K** — Main KV `Q4_0` (lossy) / Draft KV `Q8_0`, cuts 120K-token documents from ~17 min down to ~3m 45s
4. **MTP 32K** — Multi-Token Prediction (`n-max=2`) for general chat / prose
5. **Plain 32K** — Standard baseline decoding (no speculation)

Also includes local loopback-only **Web Chat UI** (`http://127.0.0.1:8080/`), **OpenAI-compatible API** (`http://127.0.0.1:8080/v1`), VRAM/health status view (`7`), and PID-verified clean shutdown (`8`).

### Experimental Release Scope & Honest Limits

- **Verified environment**: Windows 11 x64 + single AMD Radeon RX 7900 XTX 24GB (peak process RAM ~14.5 GB, so **32GB+ system RAM is sufficient**; our benchmark rig happened to have 96GB DDR4 installed).
- **Not yet verified**: Not yet tested on a second independent clean AMD Windows machine or other AMD GPU models (e.g., 7900 XT / 7800 XT / 9070 XT).
- **Context notes**: 128K preset uses lossy `Q4_0` main KV cache (keep `64K + Q8_0` for daily coding); 256K is intentionally excluded due to severe slowdown and truncation on 24GB.
- **Feedback / Issues**: If you hit a snag on another AMD GPU or clean Windows setup, please open an Issue with your GPU model, driver version, RAM size, and the tail of `logs\`.

### Third-Party Licenses

The launcher scripts and documentation in this repository are licensed under the [MIT License](LICENSE). Bundled upstream `llama.cpp` and AMD ROCm/HIP runtime components retain their original MIT / BSD-3-Clause licenses; see [`dspine-amd-portable/licenses/NOTICE.md`](dspine-amd-portable/licenses/NOTICE.md) and [`dspine-amd-portable/licenses/LICENSE_AUDIT.md`](dspine-amd-portable/licenses/LICENSE_AUDIT.md).

## RTX 3060 12GB · Qwen4-35B-A3B launcher scripts V1.0 (EP42)

[EP42 companion launcher scripts and Windows setup](ep42-rtx3060-qwen4-35b/). Includes the self-made PowerShell/Python launcher source and frozen Strata `0.1.77` 128K/256K presets verified on a PCIe Gen3 ×16 RTX 3060 12GB + 48GB RAM PC (`102.9 tok/s` everyday avg; `96.7 / 91.4 tok/s` cold full-fill medians). Obtain Strata `0.1.77` engine, Control runtime, and external model assets separately.

## RTX 3080 · Qwen4-35B-A3B launcher scripts V1.2

[EP41 companion scripts and Windows setup](ep41-rtx3080-qwen4-35b/). The download includes the launcher source and Strata presets. Get the engine, runtime and model assets separately.

## Qwen3.8-27B · 319MB Pi LoRA launcher scripts & traces (EP26)

[EP26 companion scripts and benchmark traces](ep26-qwen38-27b-pi-lora/). The download includes the Windows `.bat`/`.ps1` launchers and paired evaluation CSVs. Obtain `llama.cpp` and model/LoRA weights separately.
