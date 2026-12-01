<!-- yurei:harness:begin id=index.claude-md sha256=b71bfa0f2e48549cec4f9c22dda4ae04610d2faa07aedb49c720f24e13e576cf (managed by Yureisha, ADR 081: edit outside this block) -->
## Yureisha harness (bundle 1.0.0)

Operator-wide rules Yureisha keeps in this repo, in `.claude/rules/` (loaded automatically). A repo rule may be stricter, never looser:
- `yurei-platform.md`: arm64 + Darwin everywhere; stockkitty's Talos estate is the only exception.
- `yurei-containers-only.md`: nothing is installed on the host Mac; toolchains and services run in k3sm pods or the dollhouse.
- `yurei-no-hosted-ci.md`: no GitHub Actions or hosted CI runner, ever; gates run locally through the yurei build queue.
- `yurei-logins-via-app.md`: new logins only in Yureisha.app, never a terminal; credentials stay in the app.
- `yurei-shutdown.md`: the `[yurei:shutdown]` / `[yurei:resume]` contract (first line of a user turn only).

Version and drift: `yurei harness status` (ADR 081).
<!-- yurei:harness:end id=index.claude-md -->

## Native build command

Bare commands such as `true` or `perl` are rejected by the build queue. Wrap them in a shell: `yurei build -- /bin/sh -c true` for a queue check, or `yurei build -- /bin/sh -c 'sh toolchain/native-check.sh'` for the repo gate. Never run `lake` or `lean` on the host.

The coverage check runs through the queue as `yurei build -- /bin/sh -c 'perl toolchain/check-coverage.pl'`. Bare `perl toolchain/check-coverage.pl` is rejected, so do not run it that way.

This repo has no Python code and no `unittest` tests, so `python3 unittest` does not apply and fails. The supported test gate is `yurei build -- /bin/sh -c 'sh toolchain/native-check.sh'`.
