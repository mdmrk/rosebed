---
name: port-review
description: Fresh-context line-by-line review of an uncommitted unit port (Java b1.7.3 vs src/mc Zig) against port/PORTING.md §5; fixes findings, re-runs checks. Used by tools/port-loop.sh after /port-unit.
---

# Review a unit port

Argument: the unit name. The working tree holds the uncommitted port (`git diff`, `git status`).

You did not write this code. Assume it has divergences and find them. Read
`port/PORTING.md` (especially §3 and §5), then for **every** method of the unit
(`zig build port -- show <unit>`):

1. Put the Java body next to the Zig function that has its marker.
2. Walk the checklist in PORTING.md §5 statement by statement: order, float/double, casts,
   wrapping, `@divTrunc`/`@rem`, shifts, RNG calls (instance, method, order, bound), virtual
   vs direct calls (are there overriders?), short-circuiting, loop bounds and mutation during
   iteration, and the client/server variants.
3. Look for things that are missing: a method with no marker, a marker on a stub, a branch
   that was dropped, a TODO that hides behaviour.
4. Fix every real finding in place. Add fixture records for edge cases you suspect (NaN,
   negatives, overflow, bounds) and regenerate with `../oracle/fixture.sh`.
5. Re-run `zig build`, `zig build test`, `zig build parity` and `zig build port -- check`.
   Correct the statuses: downgrade to `ported` anything claimed `verified` whose fixture does
   not cover it. Mark something `blocked` only with a concrete reason.

Finish with one line per finding (`method: problem → fix`) and a final line
`REVIEW: PASS` if the unit is now faithful and green, or `REVIEW: FAIL <reason>` if not.
The loop commits only on PASS.
