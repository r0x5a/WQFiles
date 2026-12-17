# Vendored BLAKE3 C implementation

Source: https://github.com/BLAKE3-team/BLAKE3
Commit: 3d2992d47ca48a023da9f20dd458d1dadc3ab895
Version: 1.8.9

The following files are copied from the upstream `c/` directory:

- `blake3.c`, `blake3.h`, `blake3_impl.h`, `blake3_dispatch.c`, `blake3_portable.c`

The `WQFiles` build compiles only the portable implementation:

```text
-DBLAKE3_USE_NEON=0 -DBLAKE3_NO_SSE2 -DBLAKE3_NO_SSE41 -DBLAKE3_NO_AVX2 -DBLAKE3_NO_AVX512
```

BLAKE3 is dual-licensed under CC0 1.0 Universal and Apache License 2.0; the
upstream license texts are included as `LICENSE_CC0` and `LICENSE_A2`.
