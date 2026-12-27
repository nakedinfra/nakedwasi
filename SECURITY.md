# Security Policy

Report security issues privately via GitHub Security Advisories:
- `https://github.com/nakedinfra/nakedwasi/security/advisories/new`

This project is currently **Research Preview** software. `random_get` uses a deterministic `PRNG_Seed` placeholder in host unit tests and must be backed by hardware `RDRAND`/`RNDR` on bare-metal targets.
