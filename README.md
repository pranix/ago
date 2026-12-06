# ago

Print a timestamp as a human relative time, or a duration in
normalized form. A small Crush CLI.

```sh
ago 2026-12-05T18:00:00Z      # 5d ago
ago 90m                       # 1h30m
ago --since 2026-12-01T00:00:00Z 2026-11-15T00:00:00Z   # 21d ago, exit 0
```

## Input

A timestamp, a duration, or the `--since` filter:

- a **timestamp**: a Unix epoch in seconds (optional leading `-` for
  pre-1970), or an **RFC 3339** string: `YYYY-MM-DDTHH:MM:SS` with `Z`
  or a `+hh:mm`/`-hh:mm` offset, and an optional fractional part
  (truncated). A bare date (`2026-12-05`) is rejected — a zone is
  required. Lowercase `t`/`z` are accepted (RFC 3339 permits them).
- a **duration**: one or more `<integer><unit>` groups, units `s/m/h/d`:
  `90m`, `1h30m`, `3661s`, `2d`, `1d2h3m4s`. It prints normalized,
  largest units first (`90m` → `1h30m`, `3661s` → `1h1m1s`, `0s` →
  `0s`). A bare number (`90`) is an epoch timestamp, not a duration —
  a unit suffix is required. Durations are non-negative and cap at
  days: no month/year units (calendar-ambiguous).
- `--since <iso> <timestamp>`: prints the relative time, and the exit
  code is the predicate — **0 iff the timestamp is strictly older
  than `<iso>`, 1 iff it is equal or newer**. That is the "older than"
  filter for vstar status/orient/away. `<iso>` accepts any timestamp
  form (epoch or RFC 3339). A duration cannot be the filtered value.

Invalid input prints `ago: error: ...` and exits 1.

## Buckets

`ago_relative(now, then)` on the absolute difference, in seconds:

| diff | output |
|---|---|
| < 5s | `just now` |
| < 60s | `45s ago` / `in 45s` |
| < 1h | `3m ago` / `in 3m` |
| < 1d | `2h ago` / `in 2h` |
| < 30d | `5d ago` / `in 5d` |
| < 365d | `3mo ago` / `in 3mo` |
| otherwise | `2y ago` / `in 2y` |

Future timestamps print `in ...` with the same buckets. A month is 30
days and a year is 365 days — both approximate. Units are abbreviated,
so there is no singular/plural distinction (`1m ago`, `1d ago`).

## Capabilities

`ago` needs exactly `--time: time.now` (see `crush-run caps`).
`io.print` is ambient. No network, no files, no other grants. Note:
errors print to stdout — 0.13.0 has no stderr print — so the non-zero
exit is what marks a failure.

## Design

RFC 3339 parsing comes from **kaal** (nixpt/kaal-crush v0.1.1, zero
caps): `ts_parse_rfc3339` returns epoch milliseconds, converted to
whole seconds with floor division so a fractional part truncates
exactly as v1's hand-rolled parser did — including pre-1970, where
-500ms is -1s, not 0s. v1's hand-rolled parser (Howard Hinnant's
`days_from_civil`, ~90 lines) is deleted; every v1 parse vector still
passes against kaal, including the Python-verified epochs. Two
documented differences from v1: kaal accepts lowercase `t`/`z`
(RFC 3339 permits them; v1 rejected them), and a bad timestamp now
reports one generic message instead of v1's per-field reasons
("month out of range", etc.) — kaal's outcome carries no reason.
The clock is the stdlib `time.now()` (epoch seconds).

## Limits

- Months and years are fixed 30/365-day units, not calendar months.
- Fractional seconds truncate; sub-second precision is not modelled.
- No time-zone database — only the offset carried in the string.
- Leap seconds are rejected (sec must be 0–59).
- Durations cap at days and are non-negative; no `--in <unit>` form
  (print the total in a requested unit) yet.

## Tests

```sh
./run-tests.sh
```

Four stages: capability audit, crush-test suite (buckets + boundaries
+ parse vectors + duration cases + the --since predicate), CLI tests
(including durations and --since exit codes), `crush-pkg check`.

## Publish

Not published yet. When it is: public repo + tag, then a PR to
`nixpt/capsules` adding `packages/ago.toml` (category `cli`).
