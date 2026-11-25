# NOTICE — third-party components and their licences

This package redistributes or uses the third-party components below. Full licence texts are
in this folder; the copyright lines are reproduced here as required by their licences.

| Component (files) | Copyright | Licence | Licence text |
|---|---|---|---|
| llama.cpp / ggml engine (`llama-server.exe`, `llama-server-impl.dll`, `llama-common.dll`, `llama.dll`, `ggml*.dll`, `mtmd.dll`) | The ggml authors (2023-2026) | MIT | `llama.cpp-MIT.txt` |
| HIP runtime (`amdhip64_7.dll`) | Advanced Micro Devices, Inc. | MIT | `hipamd-runtime-MIT.md` |
| ROCm kpack (`rocm_kpack.dll`) | Stella Laurenzo (2025) | MIT | `rocm-kpack-MIT.md` |
| hipBLAS (`hipblas.dll`) | Advanced Micro Devices, Inc. | MIT | `hipblas-MIT.md` |
| rocBLAS (`rocblas.dll`, `runtime\rocblas\**`) | Advanced Micro Devices, Inc. | MIT | `rocblas-MIT.md` |
| rocSOLVER (`rocsolver.dll`) | Advanced Micro Devices, Inc. (2018-2025) | BSD-3-Clause | `rocsolver-BSD-3-Clause.md` |
| hipBLASLt (`libhipblaslt.dll`) | Advanced Micro Devices, Inc. | MIT | `hipblaslt-MIT.md` |
| Tensile / TensileLite (`libtensilelite-host.dll`) | Advanced Micro Devices, Inc. | MIT | `rocblas-MIT.md` (same MIT terms) |
| origami (`origami.dll`) | Advanced Micro Devices, Inc. | MIT | `origami-MIT.md` |
| ROCm core / TheRock (`rocm-core` metadata, build tooling) | Advanced Micro Devices, Inc. | MIT | `rocm-core-MIT.md`, `therock-MIT.md` |

**Not included: Microsoft Visual C++ runtime.** The engine imports `msvcp140.dll`,
`vcruntime140.dll` and `vcruntime140_1.dll`, but this package ships none of them (Microsoft
limits redistribution of those files to licensed Visual Studio users). The user installs the
official "Microsoft Visual C++ 2015-2022 Redistributable (x64)" themselves; the launcher checks
it before starting. See `LICENSE_AUDIT.md` section 3.

Engine source: <https://github.com/Ajay9o9/llama.cpp> (branch `dspine`, commit `4703b7d6ffc3a5978f9b6956ad2420052e172f8b`).
ROCm component sources: <https://github.com/ROCm/hip>, <https://github.com/ROCm/rocm-kpack>,
<https://github.com/ROCm/rocBLAS>, <https://github.com/ROCm/hipBLAS>, <https://github.com/ROCm/rocsolver>,
<https://github.com/ROCm/hipBLASLt>, <https://github.com/ROCm/Tensile>, <https://github.com/ROCm/rocm-libraries> (shared/origami),
<https://github.com/ROCm/TheRock>.

Model weights are **not** included and **not** redistributed; they are downloaded by the user
from the original publishers (Qwen3.8-27B by the Qwen team, quantized by unsloth, DSpine draft
by aj9o9) under their own model-card terms.
