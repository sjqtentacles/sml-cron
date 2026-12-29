# sml-cron

A cron-expression parser and schedule calculator in pure Standard ML — parse
the standard 5-field cron syntax (`minute hour day-of-month month day-of-week`)
and compute the next/previous firing instants relative to a caller-supplied
timestamp. Calendar arithmetic (leap years, month lengths, day-of-week, instant
math) is delegated entirely to
[`sml-datetime`](https://github.com/sjqtentacles/sml-datetime). No FFI, no
external dependencies at runtime, **never reads a clock**, and **deterministic**,
byte-identically under both [MLton](http://mlton.org/) and
[Poly/ML](https://www.polyml.org/).

[![CI](https://github.com/sjqtentacles/sml-cron/actions/workflows/ci.yml/badge.svg)](https://github.com/sjqtentacles/sml-cron/actions/workflows/ci.yml)

## Status

- 134 assertions, green on MLton and Poly/ML.
- Basis-library + vendored `sml-datetime` only; deterministic across compilers.
- Vendors `sml-datetime` (Layout B) under
  `lib/github.com/sjqtentacles/sml-datetime/`, so the repo builds standalone.

## Purity

No FFI, no IO inside the library, **no wall-clock**, no ambient randomness, and
no threads. The "now" is *always* an input: `next`, `prev`, and `nextN` all take
the reference instant as a `DateTime.datetime` argument and never consult the
system clock. The same expression and the same reference instant always produce
the same firing times across runs, machines, and compilers — the test suite and
the demo are byte-identical under MLton and Poly/ML. Firing instants are exact
`datetime` values, so tests compare them through epoch seconds (an exact
integer), never string or `real` equality.

## Install

With [`smlpkg`](https://github.com/diku-dk/smlpkg):

```
smlpkg add github.com/sjqtentacles/sml-cron
smlpkg sync
```

Include the MLB from your own (it pulls in the vendored `sml-datetime`):

```
local
  $(SML_LIB)/basis/basis.mlb
  lib/github.com/sjqtentacles/sml-cron/... (via smlpkg)
in
  ...
end
```

This brings `structure Cron` (and the vendored `DateTime`) into scope.

## Quick start

```sml
(* "now" is always supplied by the caller -- this library never reads a clock *)
val now : DateTime.datetime =
  { date = { year = 2024, month = 6, day = 15 },
    time = { hour = 13, minute = 37, second = 0, nano = 0 } }

val SOME sched = Cron.parse "0 9 * * 1-5"     (* weekdays at 09:00 *)

val isNow  = Cron.matches sched now           (* false (13:37, not 09:00) *)
val fire1  = Cron.next sched now              (* 2024-06-17T09:00:00 (Mon) *)
val back1  = Cron.prev sched now              (* 2024-06-14T09:00:00 (Fri) *)
val fires  = Cron.nextN sched now 3           (* next three weekday 09:00s *)
```

## Supported cron syntax

Five whitespace-separated fields (spaces and/or tabs; leading/trailing
whitespace ignored):

```
 minute  hour  day-of-month  month  day-of-week
  0-59   0-23      1-31       1-12      0-6        (0 = Sunday)
```

Each field is a comma-separated list of one or more *elements*, where an element
is one of:

| Syntax  | Meaning                                            | Example  |
|---------|----------------------------------------------------|----------|
| `*`     | every value in the field's range                  | `* * * * *` |
| `a`     | a single value                                     | `0 0 1 * *` |
| `a-b`   | the inclusive range `a..b`                         | `0 9 * * 1-5` |
| `a,b,c` | a list (each item may itself be a range/step)      | `0 0 1,15 * *` |
| `*/n`   | every `n`-th value across the whole range          | `*/15 * * * *` |
| `a-b/n` | every `n`-th value within `a..b`                   | `0-30/5 * * * *` |
| `a/n`   | every `n`-th value from `a` to the field maximum   | `5/15 * * * *` |

Steps must be `>= 1`; ranges must have `a <= b`; all values must fall within the
field's range. Names for months/weekdays (`JAN`, `MON`, …) are **not** supported
— use numbers. `parse` returns `NONE` for any malformed input.

### Day-of-month / day-of-week semantics

Following Vixie cron: when **neither** the day-of-month nor the day-of-week
field begins with `*`, a day fires if it satisfies **either** field (union). When
one of them begins with `*`, a day must satisfy **both**. For example
`0 0 13 * 5` fires at midnight on the 13th of any month **and** on every Friday,
whereas `0 0 13 * *` fires only on the 13th, and `0 0 */2 * 1` fires only on
Mondays that fall on an odd day of the month.

### Firing instants

Cron fires at the start of a minute, so a firing instant is a `datetime` whose
`second` and `nano` are both `0`. `matches` only holds for such minute-aligned
instants, and `next`/`prev` only ever return minute-aligned instants.

### Bounded search

Some expressions can never fire (e.g. `0 0 30 2 *` — February never has 30
days). `next`/`prev`/`nextN` scan minute by minute but cap the horizon at 9
years (which comfortably covers the worst-case gap between firings, the 8-year
leap-day skip around non-leap century years). If no firing instant is found
within the horizon they raise `Cron.Unsatisfiable` rather than looping forever.

## API (`signature CRON`)

```sml
type datetime = DateTime.datetime
type expr                                       (* opaque parsed schedule *)
exception Unsatisfiable

val parse   : string -> expr option             (* NONE on malformed input *)
val matches : expr -> datetime -> bool          (* minute-aligned instants only *)
val next    : expr -> datetime -> datetime      (* strictly after *)
val prev    : expr -> datetime -> datetime      (* strictly before *)
val nextN   : expr -> datetime -> int -> datetime list  (* ascending, distinct *)
```

`nextN e t n` returns the next `n` firing instants strictly after `t` in
strictly ascending order (the empty list for `n <= 0`). `next`/`prev`/`nextN`
raise `Unsatisfiable` if a (further) firing does not occur within the search
horizon.

## Build & test

```
make test        # MLton
make test-poly   # Poly/ML
make all-tests   # both
make example     # build + run examples/demo.sml
make clean
```

Both compilers run the same strict-TDD suite (134 assertions), pinned to
hand-computed reference values:

- **parsing** — accepts `* * * * *`, `*/15 * * * *`, `0 9 * * 1-5`, `0 0 1 * *`,
  and lists/ranges/steps; rejects wrong field counts, out-of-range values
  (including oversized fields that would overflow a 32-bit `int`), zero
  or negative steps, inverted ranges, and dangling separators;
- **matches** — hand-picked timestamps for every-minute, `*/15`, weekday, first
  of month, the dom/dow rule for every mix of `*`, `*/2` and lists, and month
  lists;
- **next/prev** — correct across minute, hour, day, month, and year rollovers
  (e.g. `0 0 1 * *` from mid-month → the 1st of next month at `00:00`), weekend
  skipping for `0 9 * * 1-5`, the leap-day jump `2024-02-29 → 2028-02-29`, and a
  `next`/`prev` round-trip;
- **nextN** — returns the requested count in strictly ascending order, matching
  iterated `next`, with the right edge-case behavior for `n <= 0`;
- **bounded search** — impossible schedules (`0 0 30 2 *`, `0 0 31 4 *`) raise
  `Unsatisfiable`, while rare-but-possible ones (`0 0 29 2 *`) are still found.

## Vendoring

This library depends on
[`sml-datetime`](https://github.com/sjqtentacles/sml-datetime), whose sources
are vendored verbatim under `lib/github.com/sjqtentacles/sml-datetime/`
(`datetime.sig`, `datetime.sml`, and `datetime.mlb`); the dependency's own tests
are **not** vendored. `src/cron.mlb` references that `datetime.mlb` first, then
`cron.sig`/`cron.sml`; the Poly/ML `use`-chain loads the vendored signature and
structure first, in dependency order. `sml.pkg` records the dependency in its
`require` block so `smlpkg sync` can refresh it. All calendar math —
`toEpochSecond`/`fromEpochSecond`, `dayOfWeek`, leap-year and month-length
handling, ISO formatting in the demo — is delegated to `sml-datetime`; this
library never reimplements it.

## Example

`make example` parses a handful of schedules and lists their upcoming firings
relative to a fixed reference instant (output is byte-identical under MLton and
Poly/ML):

```
=== sml-cron demo =============================================

Reference instant ("now", supplied by caller): 2024-06-15T13:37:00Z
Built on the vendored sml-datetime for all calendar arithmetic.

Schedule: * * * * *   (every minute)
  -> 2024-06-15T13:38:00Z
  -> 2024-06-15T13:39:00Z
  -> 2024-06-15T13:40:00Z

Schedule: */15 * * * *   (every 15 minutes)
  -> 2024-06-15T13:45:00Z
  -> 2024-06-15T14:00:00Z
  -> 2024-06-15T14:15:00Z

Schedule: 0 9 * * 1-5   (weekdays at 09:00)
  -> 2024-06-17T09:00:00Z
  -> 2024-06-18T09:00:00Z
  -> 2024-06-19T09:00:00Z

Schedule: 0 0 1 * *   (first of every month at midnight)
  -> 2024-07-01T00:00:00Z
  -> 2024-08-01T00:00:00Z
  -> 2024-09-01T00:00:00Z

Schedule: 59 23 31 12 *   (New Year's Eve, last minute)
  -> 2024-12-31T23:59:00Z
  -> 2025-12-31T23:59:00Z
  -> 2026-12-31T23:59:00Z

Schedule: 0 0 29 2 *   (leap day at midnight)
  -> 2028-02-29T00:00:00Z
  -> 2032-02-29T00:00:00Z
  -> 2036-02-29T00:00:00Z

Schedule: 0 0 30 2 *   (impossible (Feb 30))
  (no firing within the search horizon)

Previous weekday-09:00 firing strictly before now:
  <- 2024-06-14T09:00:00Z

===============================================================
```

### Poly/ML note

CI builds Poly/ML 5.9.1 from source rather than using the Ubuntu package
(Poly/ML 5.7.1), whose X86 code generator crashes (`asGenReg raised while
compiling`) on some code. See `.github/workflows/ci.yml`.

## License

MIT — see [LICENSE](LICENSE).
