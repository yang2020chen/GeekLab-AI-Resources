# Qwen3.8-27B · 319MB Pi LoRA launcher scripts & traces (EP26)

Companion source for the EP26 RX 7900 XTX Pi LoRA coding-agent experiment (`v1.1-sanitized-loopback`). This archive contains the Windows launch scripts (loopback-only by default), sanitized paired benchmark scorecards, and trace verification summary. Obtain `llama.cpp` (`llama-server.exe`), the base GGUF model, and the Pi LoRA adapter separately.

## Download and file integrity

| File | Bytes | SHA-256 |
| --- | ---: | --- |
| [EP26 Pi LoRA scripts & traces ZIP](https://raw.githubusercontent.com/yang2020chen/GeekLab-AI-Resources/main/ep26-qwen38-27b-pi-lora/ep26-qwen38-27b-pi-lora-scripts.zip) | 7,888 | `f73ea83af96052bffa93158fb10ac11c5633b53285dc746cfac49957899d24e8` |

The [per-file checksums](SHA256SUMS.txt) and [`PACKAGE_MANIFEST.json`](scripts/PACKAGE_MANIFEST.json) cover the `.bat` and `.ps1` launchers, paired benchmark CSVs, sanitized trace summary, diagnostic log excerpt, and MIT license. Browse the [individual files](scripts/) or verify the ZIP with `Get-FileHash .\ep26-qwen38-27b-pi-lora-scripts.zip -Algorithm SHA256`.

## Requirements

- Windows 10 or 11 x64 (original benchmark ran on Windows 11 with AMD Radeon RX 7900 XTX 24 GB + 96 GB DDR4).
- Upstream `llama.cpp` server binary (`llama-server.exe`, benchmarked on build `b12019` with Vulkan; obtain from [ggml-org/llama.cpp](https://github.com/ggml-org/llama.cpp/releases)).
- Base model: `Qwen3.8-27B-UD-Q5_K_M.gguf` (19,771,509,664 bytes; obtain from [unsloth/Qwen3.8-27B-GGUF](https://huggingface.co/unsloth/Qwen3.8-27B-GGUF)).
- Pi LoRA adapter: `Qwen3.8-27B-pi-lora-F16.gguf` (318,802,304 bytes, SHA-256 `A64F91844F19E67DA500D8628BDF9383AA334E61B7AB687805802E7D272D7B67`; obtain from [harness-hub/Qwen3.8-27B-pi-adapted](https://huggingface.co/harness-hub/Qwen3.8-27B-pi-adapted)).

## Quick start and network security

1. Unzip `ep26-qwen38-27b-pi-lora-scripts.zip`.
2. Place `llama-server.exe` under `.\bin\` and the GGUF files under `.\models\` (or pass custom paths via environment variables / `-LlamaServer`, `-BaseModel`, `-LoraFile`).
3. Run `start_qwen38_27b_pi_lora.bat` or:

   ```powershell
   powershell.exe -NoProfile -ExecutionPolicy Bypass -File ".\start_qwen38_27b_pi_lora.ps1"
   ```

4. **Loopback-only by default**: both launchers bind to `127.0.0.1:18080` (`-c 32768 -ngl 999 -fa on --reasoning off --jinja`). Stop cleanly with `Ctrl+C`.
5. **Optional LAN opt-in**: `llama-server` provides no built-in authentication. If you explicitly need LAN access, override `BIND_HOST` (`.bat`) or `-BindHost` (`.ps1`) only on a trusted network protected by host firewall rules.

## Verification and limitations

- The underlying RX 7900 XTX benchmark verified the 8-task paired evaluation (`hard8_paired_results.csv`) and 170-round scorecard (`round170_scorecard.csv`) on Windows 11 + `llama.cpp` `b12019`.
- This `v1.1-sanitized-loopback` public archive was checked offline for default `127.0.0.1` binding, path/host sanitization, JSON/CSV/ZIP integrity, and SHA-256 checksums; the updated public scripts have **not** been re-executed on a clean Windows machine.

## License and upstream sources

The GeekLab AI scripts, benchmark tables, and documentation distributed here use the [MIT License](../LICENSE). Upstream `llama.cpp` and third-party model weights remain subject to their respective licenses. The download contains no engine binaries or model weights.

## Companion article and video

- [English article](https://blog.757688.xyz/en/qwen38-27b-pi-lora-7900xtx-en/)
- [GeekLab AI companion video](https://www.youtube.com/watch?v=7gFhl2IylGw)
- Chinese references — [EP26 setup and benchmark](https://blog.757688.xyz/qwen38-27b-pi-lora-7900xtx/), [玩客笔记 YouTube](https://www.youtube.com/watch?v=z6xCS3q4MO4), [Bilibili](https://www.bilibili.com/video/BV1fasY6dEqx/)
