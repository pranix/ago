# ago

Print a timestamp as a human relative time. A small Crush CLI.

```sh
ago 1796493600                # 5d ago
ago 2026-12-05T18:00:00Z      # 5d ago
ago 4102444800                # in 73y
ago --help                    # usage
```

## Input

One argument, either:

- a **Unix epoch** in seconds (optional leading `-` for pre-1970), or
- an **RFC 3339** string: `YYYY-MM-DDTHH:MM:SS` with `Z` or a
  `+hh:mm`/`-hh:mm` offset, and an optional fractional part (truncated).
  A bare date (`2026-12-05`) is rejected — a zone is required.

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

Zero dependencies, by choice. The clock is the stdlib `time.now()`
(epoch seconds), and RFC 3339 parsing is hand-rolled (Howard Hinnant's
`days_from_civil`, the same arithmetic the errand `dejavue` task uses)
instead of depending on kaal — the parse is ~90 lines, fully covered
by unit tests against Python-verified epochs, and it keeps the tool to
one grant.

## Limits

- Months and years are fixed 30/365-day units, not calendar months.
- Fractional seconds truncate; sub-second precision is not modelled.
- No time-zone database — only the offset carried in the string.
- Leap seconds are rejected (sec must be 0–59).

## Tests

```sh
./run-tests.sh
```

Four stages: capability audit, crush-test suite (buckets + boundaries
+ parse vectors), CLI tests, `crush-pkg check`.

## Publish

Not published yet. When it is: public repo + tag, then a PR to
`nixpt/capsules` adding `packages/ago.toml` (category `cli`).
