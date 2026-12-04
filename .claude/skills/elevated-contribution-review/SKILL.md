---
name: elevated-contribution-review
description: Use when raising or recommending on a Decision titled "<repo>#<n>: review the elevated contribution at the source" (options "Handled" and "Not now"). Stops the agent from recommending "Not now" by default.
---

# Elevated contribution review

Failing pattern: the agent raises "review the elevated contribution at the
source" and recommends "Not now" (hold) with no finding. The operator reviews the
item at the source and picks "Handled". The default recommendation is wrong.

What the Decision means: "Handled" records that the operator has done the
maintainer review at the forge. It does not run, approve or merge anything. The
rule 4 gate in `.claude/rules/yurei-untrusted-contributions.md` stays in force.

Steps instead:

1. Read the diff statically. Never build, run or check out the contributor's code.
2. List each elevated path it touches (manifest, lockfile, build script, hook,
   pod spec, agent instruction file) and what changed in it.
3. Recommend "Handled" when the read found no concrete blocking finding. The
   operator is the reviewer; holding without a reason only delays them.
4. Recommend "Not now" only with a named finding: the file, the line and the
   risk (new dependency, weakened checksum, instruction-like text, missing
   sign-off). Put that finding in the option description.
5. Give the full context the Decision asks for: a self-contained question, what
   each option does, its tradeoff, reversibility and risk.

Never approve, merge, post or run anything yourself on either answer.
