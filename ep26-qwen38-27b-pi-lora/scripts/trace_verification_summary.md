# Windows 原始日志与轨迹核验摘要

- 核验日期：2026-11-19
- 拉取来源：`666@192.168.0.110`（`D:\AgentBench\` 只读复制到 `sources/windows-raw/`）
- 哈希校验：全部 17 份已拉取文件见 `sha256_verified.json`，其中 13 份在交接索引/CSV 中声明期望 SHA256 的文件 **100% 一致（0 失败）**；敏感凭据正则扫描命中 **0 条**。

## 一、LoRA 实装与显存核验（`diag_Q5_K_M.log`）

- 设备：`Vulkan0 : AMD Radeon RX 7900 XTX (24560 MiB, 23740 MiB free)`
- 底座模型：`D:\Qwen3.8 27B Q5\Qwen3.8-27B-UD-Q5_K_M.gguf`（866 tensors，66/66 层卸载至 GPU，`Vulkan0 model buffer size = 17828.31 MiB`，`CPU_Mapped = 682.03 MiB`）
- LoRA 适配器：`D:\AgentBench\Qwen3.8-27B-pi-lora-F16.gguf`（`general.architecture = qwen35`，`adapter.lora.alpha = 64.0`）
- 加载实证：`Vulkan0 LoRA buffer size = 304.00 MiB`，`loaded 512 tensors from lora file`，`Vulkan0 KV buffer size = 2048.00 MiB`
- 推理解码速度（`round170_llama_server_lora.daemon.log` / `round171_llama_server_lora.daemon.log`）：单 token 解码约 `86.0~87.2 ms/token`（约 `11.5 tokens/s`），证实端到端省时并非靠单卡解码暴涨，而是靠减少轮次与输出 Token。

## 二、代表性 JSONL 轨迹实测核对（与 `round170_scorecard.csv` / `round171_scorecard.csv` 逐项完全一致）

| 轨迹文件 | Assistant 步数 | 工具调用总数 | 工具分布 | 输出 Token | 与交接报告一致的行为特征 |
|---|---:|---:|---|---:|---|
| `round170_bugfix_base.jsonl` | 12 | 16 | `bash:8, read:7, edit:1` | 1727 | 逐个读取 7 个文件后跑 npm test、修改 coupons.mjs，在 npm test 通过后又连续执行 5 次重复 node -e 边界校验 |
| `round170_bugfix_lora.jsonl` | 5 | 8 | `bash:2, read:5, edit:1` | 745 | find 后同轮并行读取 5 个核心文件，1 次 edit 后直接 npm test 收敛通过 |
| `round170_terminal_base.jsonl` | 10 | 17 | `bash:9, read:6, edit:2` | 1395 | 逐一读取 6 个文件；尝试 xxd 失败后改用 od -c 与 node -e 检查编码，再分步修改验证 |
| `round170_terminal_lora.jsonl` | 7 | 7 | `bash:5, edit:2` | 921 | 合并命令行批量读取与检查，仅 2 次 edit + 1 次组合验证通过 |
| `round171_02-cursor-feed_base.jsonl` | 8 | 11 | `bash:4, read:4, write:3` | 1596 | 完整 read 4 文件后编写 ordering/feed，并做边界自检后二次修正 feed.mjs，全量通过 |
| `round171_02-cursor-feed_lora.jsonl` | 6 | 6 | `bash:3, write:3` | 970 | 未单独 read，bash 探查后重写 ordering.mjs 两次、feed.mjs 一次即结束，漏过游标分页隐藏测试 |
| `round171_03-payment-events_base.jsonl` | 9 | 13 | `bash:6, read:5, write:1, edit:1` | 1471 | 修改 reducer/project 但未处理同时间戳按 event id 稳定排序的隐藏用例，FAIL |
| `round171_03-payment-events_lora.jsonl` | 5 | 8 | `bash:2, read:4, write:1, edit:1` | 1038 | read 4 文件后直改 reducer.mjs 与 project.mjs，1 次测试通过（LoRA 独赢） |
| `round171_04-routing-rules_base.jsonl` | 19 | 23 | `bash:14, read:5, write:2, edit:2` | 2350 | 反复试错 19 步、23 次工具调用（含 14 次 bash），仍未通过大小写与缺失字段隐藏测试 |
| `round171_04-routing-rules_lora.jsonl` | 6 | 8 | `bash:2, read:4, write:2` | 900 | 仅 6 步 8 次工具快速收敛完成修改，但同样未通过隐藏测试（快≠一定对） |
