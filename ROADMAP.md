# tempo roadmap

---

## v0.1 — shipped

- **Core types**: `Date`, `Time`, `DateTime`, `Duration`
- **Unix timestamps**: `from_unix_seconds`, `from_unix_nanos`, `to_unix_seconds`, `to_unix_nanos`
- **RFC 3339 / ISO 8601**: `DateTime::parse`, `DateTime::format`
- **Arithmetic**: `DateTime::add`, `DateTime::sub`, `DateTime::diff`, `Duration` ops (`+`, `-`, unary `-`)
- **Duration constructors**: `nanoseconds`, `microseconds`, `milliseconds`, `seconds`, `minutes`, `hours`, `days`
- **Duration accessors**: `as_nanoseconds` … `as_hours`
- **`DateTime::now()`**: POSIX `time(2)` on native, `Date.now()` on js/wasm-gc
- **`Show`** for all types, **`Eq`** + **`Compare`**
- **Calendar helpers**: `is_leap_year`, `days_in_month`
- Tests pass on **native**, **js**, **wasm-gc**

---

## v0.2 — shipped

**`Date` arithmetic**
`Date::add_days`, `Date::day_of_week`, `Date::day_of_year`, `Date::days_until`.

**`Date::parse` / `Date::format`**
Date-only strings: `2024-03-28`.

**`Time::parse` / `Time::format`**
Time-only strings: `14:31:43`, `14:31:43.123`.

**`Duration::weeks`**
`7 * days`.

**`Duration::as_days`**
Whole-day accessor, completes constructor/accessor symmetry.

**`Duration::is_zero` / `Duration::is_negative`**
Common predicates.

**`Duration::as_weeks`**
Whole-week accessor.

**Negative year formatting**
`pad4_year` now handles negative years via ISO 8601 expanded-year conventions.

**Docstrings**
Added to all public functions.

---

## v0.3 — shipped

Maintenance and toolchain compatibility (JS backend `Int64` FFI, MoonBit
toolchain updates).

---

## v0.4 — shipped

**Fixed-offset parsing**
`DateTime::parse` accepts RFC 3339 numeric offsets (`-04:00`, `+09:00`) and
normalizes to UTC.

**Calendar arithmetic**
`Date::add_months`, `Date::add_years` (end-of-month clamping);
`start_of_month` / `end_of_month` / `start_of_year` / `end_of_year` on `Date`
and `DateTime`.

**Field updaters & accessors**
`with_year` … `with_nanosecond` on `Date` / `Time` / `DateTime`;
`DateTime::to_date` / `to_time`.

**Typed enums**
`Weekday` and `Month` (Int conversions, navigation); `Date::weekday`,
`Date::month_enum`.

**Duration scalar ops**
`abs`, `is_positive`, `signum`, `multiply`, `checked_multiply`, `divide`.

**Timestamp interop**
`from_unix_millis` / `to_unix_millis`, `from_unix_micros` / `to_unix_micros`.

---

## v0.5 through v0.8 — shipped

- **v0.5** added rounding, truncation, comparison helpers, weekday navigation
  and date and instant intervals.
- **v0.6** added hashing and JSON for the core types, ISO duration strings,
  checked nanosecond conversion and checked elapsed-time arithmetic.
- **v0.7** added `FixedOffsetDateTime` for retaining a display offset,
  `Period` and `YearMonth` for calendar arithmetic, and ISO week, ordinal
  date and quarter helpers.
- **v0.8** added ISO week and ordinal date parsing, checked calendar arithmetic,
  `Duration::humanize`, and fixed-width and brace-token date/time
  formatting. See the [changelog](CHANGELOG.md) for patch releases.

---

## v0.10 — shipped

**Sub-second `now()` on native**
All targets now use MoonBit's standard millisecond clock.
See the [changelog](CHANGELOG.md) for the new checked arithmetic APIs.

---

## Unreleased

- `IntervalSet` and `DateIntervalSet` combine normalized time and date ranges.
- `BusinessCalendar` uses a weekly schedule and caller-supplied closures for
  rolling, counting, and advancing by open days.
- `BusinessSchedule` repeats a rule every one or more months, with explicit
  short-month policies and business day adjustments.

---

## deferred

**Timezones**
IANA database is ~3 MB and updated several times a year. Separate library.

**Locale-aware formatting**
Localized month and weekday names and `strftime`-style patterns are deferred.
`DateTime::format_with` supports brace tokens such as `{YYYY}-{MM}-{DD}`.

**Leap seconds**
POSIX ignores them. Correct handling needs a periodically-updated table.

**`wasm` target** (non-GC)
The non-GC target shares the WebAssembly clock import. CI currently tests
native, JavaScript and `wasm-gc`.

**Calendar systems**
Julian, Hebrew, Islamic, etc.
