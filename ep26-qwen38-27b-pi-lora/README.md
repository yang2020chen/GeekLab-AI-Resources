# Qwen3.8-27B · 319MB Pi LoRA launcher scripts & traces (EP26)

Companion source for the EP26 RX 7900 XTX Pi LoRA coding-agent experiment. This archive contains the Windows launch scripts, paired benchmark scorecards, and trace verification summary. Obtain  (), the base GGUF model, and the Pi LoRA adapter separately.

## Download and file integrity

| File | Bytes | SHA-256 |
| --- | ---: | --- |
| [EP26 Pi LoRA scripts & traces ZIP](https://raw.githubusercontent.com/yang2020chen/GeekLab-AI-Resources/main/ep26-qwen38-27b-pi-lora/ep26-qwen38-27b-pi-lora-scripts.zip) | 7,558 |  |

The [per-file checksums](SHA256SUMS.txt) cover the  and  launchers, paired benchmark CSVs, trace summary, diagnostic log excerpt, package manifest, and MIT license. Browse the [individual files](scripts/) or verify the ZIP with .

## Requirements

- Windows 10 or 11 x64 (tested on Windows 11 with AMD Radeon RX 7900 XTX 24 GB + 96 GB DDR4).
- Upstream  server binary (, tested on build  with Vulkan/HIP; obtain from [ggml-org/llama.cpp](https://github.com/ggml-org/llama.cpp/releases)).
- Base model:  (19,771,509,664 bytes; obtain from [unsloth/Qwen3.8-27B-GGUF](https://huggingface.co/unsloth/Qwen3.8-27B-GGUF)).
- Pi LoRA adapter:  (318,802,304 bytes, SHA-256 ; obtain from [harness-hub/Qwen3.8-27B-pi-adapted](https://huggingface.co/harness-hub/Qwen3.8-27B-pi-adapted)).

## Quick start

1. Unzip .
2. Edit the paths in  (or pass , , ,  to ) to point to your local , base GGUF, and Pi LoRA GGUF.
3. Run  or:

   

4. The server binds to port  with . Stop it cleanly with  in the console window.

## Verification and limitations

- The underlying RX 7900 XTX benchmark verified the 8-task paired evaluation () and 170-round scorecard () on Windows 11 +  .
- The  and  scripts are simple parameterized wrappers referencing default local paths () that you must update for your machine; they have not been tested on a second clean Windows machine.

## License and upstream sources

The GeekLab AI scripts, benchmark tables, and documentation distributed here use the [MIT License](../LICENSE). Upstream  and third-party model weights remain subject to their respective licenses. The download contains no engine binaries or model weights.

## Companion article and video

- [English article](https://blog.757688.xyz/en/qwen38-27b-pi-lora-7900xtx-en/)
- [GeekLab AI companion video](https://www.youtube.com/watch?v=7gFhl2IylGw)
- Chinese references — [EP26 setup and benchmark](https://blog.757688.xyz/qwen38-27b-pi-lora-7900xtx/), [玩客笔记 YouTube](https://www.youtube.com/watch?v=z6xCS3q4MO4), [Bilibili](https://www.bilibili.com/video/BV1fasY6dEqx/)
