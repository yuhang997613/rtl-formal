# RTL Formal Verification

Rocq/Coq models and proofs for the QIS pipeline and control FSM, NuSMV model-checking models and the formal test harness.

> One repository, one subproject. Part of a fine-grained portfolio extracted
> from the WeaveSummer monorepo (source commit `a68ec4a0ce57ee1e455592095faafa563aa9da41`).

## What is in here

| Component | Files | Size |
|---|---:|---:|
| `qis_formal` | 33 | 357 KiB |
| `tests_qis_formal` | 2 | 20 KiB |
| `nusmv` | 3 | 14 KiB |

38 files, 0.4 MiB.

## Quick start

```bash
git clone https://github.com/yuhang997613/rtl-formal.git
cd rtl-formal
python verify.py
```

## Verification

`python verify.py` checks every file hash in `PROVENANCE.json`, compiles the
Python sources and resolves README links. CI runs the same check.

## Provenance

Extracted from the WeaveSummer monorepo at commit `a68ec4a0ce57ee1e455592095faafa563aa9da41`. Every file's
source path, source hash and export hash is recorded in `PROVENANCE.json`.

## License

MIT.
