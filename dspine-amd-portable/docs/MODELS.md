# Models — exact files, pinned revisions and hashes

The tool ships **no weights**. Download the exact files below yourself (Hugging Face, free
account may be required by the provider), put them into `models\` with the exact file names,
and the tool recognises them automatically. The tool never downloads anything by itself.

## 1. Pinned revisions (important)

The `main` branch of the main-model repository was **re-quantized on 2026-11-10/11-12**.
`main` now serves a different, larger file that does **not** match the tested package:

- `main` today: `Qwen3.8-27B-UD-IQ4_XS.gguf`, 14,352,911,264 B, SHA-256 `4b194b34…0a38`
- tested version: 14,252,845,984 B, SHA-256 `40fac405…6199`

Therefore always use the pinned revision below (a commit hash, not `main`). The tool checks
the byte size, so a wrong download is rejected with an English message.

## 2. Download commands

Hugging Face CLI (recommended, resumable):

```bash
pip install -U "huggingface_hub"
hf download unsloth/Qwen3.8-27B-GGUF Qwen3.8-27B-UD-IQ4_XS.gguf \
  --revision 4ca720788d1e01f1bff70c033e0d0028fd02e502 --local-dir models
hf download unsloth/Qwen3.8-27B-GGUF MTP/mtp-Qwen3.8-27B-Q4_0.gguf \
  --revision 4ca720788d1e01f1bff70c033e0d0028fd02e502 --local-dir models
hf download aj9o9/Qwen3.8-27B-DSpine-b16-GGUF Qwen3.8-27B-DSpine-b16-Q4_K_M.gguf \
  --revision d8f145b29efc36fbddb454a5f03bb19f7ef56c74 --local-dir models
```

Direct links (302 to the CDN, verified reachable anonymously on 2026-11-25):

| File | Pinned link |
|---|---|
| Main model | `https://huggingface.co/unsloth/Qwen3.8-27B-GGUF/resolve/4ca720788d1e01f1bff70c033e0d0028fd02e502/Qwen3.8-27B-UD-IQ4_XS.gguf` |
| MTP draft | `https://huggingface.co/unsloth/Qwen3.8-27B-GGUF/resolve/4ca720788d1e01f1bff70c033e0d0028fd02e502/MTP/mtp-Qwen3.8-27B-Q4_0.gguf` |
| DSpine draft | `https://huggingface.co/aj9o9/Qwen3.8-27B-DSpine-b16-GGUF/resolve/d8f145b29efc36fbddb454a5f03bb19f7ef56c74/Qwen3.8-27B-DSpine-b16-Q4_K_M.gguf` |

The MTP file lives in the `MTP/` sub-folder of the main repo; keep the file name
`mtp-Qwen3.8-27B-Q4_0.gguf` when copying it into `models\`.

## 3. File table

| Key | Repository / revision | File | Bytes | SHA-256 |
|---|---|---|---|---|
| main | `unsloth/Qwen3.8-27B-GGUF` @ `4ca720788d1e01f1bff70c033e0d0028fd02e502` | `Qwen3.8-27B-UD-IQ4_XS.gguf` | 14,252,845,984 | `40FAC4050E940397DBF13087AFD50F4734A11805BF9D65EF8DDD7483470E6199` |
| dspine | `aj9o9/Qwen3.8-27B-DSpine-b16-GGUF` @ `d8f145b29efc36fbddb454a5f03bb19f7ef56c74` | `Qwen3.8-27B-DSpine-b16-Q4_K_M.gguf` | 1,257,892,896 | `0C6C984AC18611288D7B8F497BC347C4921E8231B1B6ABF28650481EAF35FF55` |
| mtp | `unsloth/Qwen3.8-27B-GGUF` @ same revision as main | `mtp-Qwen3.8-27B-Q4_0.gguf` | 1,369,590,656 | `50D9CE5A6DA381BBCFB31061CF73DF94A90E6FAF8EFEDDEE379A9CB8F1501C6E` |

How the hashes were verified (no multi-GB re-download): Hugging Face returns the Git-LFS
pointer for each file, whose `oid sha256` **is** the SHA-256 of the full file, together with
its exact `size`. Those values equal the SHA-256 we computed locally on the tested copies
(`#199`/`#203` runs). The same check was done for the current `main` to show it changed.

## 4. Licences of the weights

- `unsloth/Qwen3.8-27B-GGUF` model card: **apache-2.0**. `aj9o9/Qwen3.8-27B-DSpine-b16-GGUF`
  model card: **apache-2.0** (verified via the Hugging Face API on 2026-11-25).
- These weights are **not redistributed by this project** — you download them from the
  original publisher and their terms apply to you. Base model: `Qwen/Qwen3.8-27B`.

## 5. Sanity check after download (PowerShell)

```powershell
Get-ChildItem .\models\*.gguf | ForEach-Object {
  "{0}  {1}  {2}" -f $_.Name, $_.Length, (Get-FileHash $_.FullName -Algorithm SHA256).Hash
}
```

Compare with the table above; the tool also refuses files with a wrong size or a non-GGUF
header.
