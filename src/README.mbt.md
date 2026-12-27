# tempo

UTC date/time library for MoonBit. RFC 3339 parsing, Unix timestamp conversion,
calendar and duration arithmetic, business calendars, and recurring business
schedules. No external dependencies.

In your `moon.pkg`:

```
import {
  "brickfrog/tempo" @tempo,
}
```

## Quick start

```mbt check
///|
test {
  let dt = @tempo.DateTime::parse("2026-03-28T14:31:43Z")
  inspect(dt.date.year, content="2026")
  inspect(dt.date.month, content="3")
  inspect(dt.time.hour, content="14")
  inspect(dt.format(), content="2026-03-28T14:31:43Z")
}
```

## Types

| Type | Description |
|---|---|
| `Date` | `year`, `month` (1–12), `day` (1–31) |
| `Time` | `hour`, `minute`, `second`, `nanosecond` |
| `DateTime` | Combined UTC date and time |
| `Duration` | Signed duration, stored as nanoseconds |

All types implement `Eq`, `Compare`, and `Show`.

## Constructing values

```mbt check
///|
test {
  let d = @tempo.Date::new(2026, 3, 28)
  let t = @tempo.Time::new(14, 31, 43, 0)
  let dt = @tempo.DateTime::new(d, t)
  inspect(dt.format(), content="2026-03-28T14:31:43Z")
}
```

## Unix timestamps

Whole Unix seconds from `-67_768_100_567_971_200` through
`67_767_976_233_532_799` fit the calendar. Outside that range,
`from_unix_seconds` wraps the year and clamps a leap day to February 28 if
needed. Use `from_unix_seconds_checked` to receive `None` on year overflow.

```mbt check
///|
test {
  let dt = @tempo.DateTime::from_unix_seconds(0L)
  inspect(dt.format(), content="1970-01-01T00:00:00Z")
  inspect(dt.to_unix_seconds(), content="0")

  let dt2 = @tempo.DateTime::from_unix_nanos(1_000_000_000L)
  inspect(dt2.format(), content="1970-01-01T00:00:01Z")
  inspect(dt2.to_unix_nanos(), content="1000000000")

  let ms = @tempo.DateTime::from_unix_millis(1500L)
  inspect(ms.format(), content="1970-01-01T00:00:01.5Z")
  inspect(ms.to_unix_millis(), content="1500")

  let us = @tempo.DateTime::from_unix_micros(1_500_250L)
  inspect(us.format(), content="1970-01-01T00:00:01.50025Z")
  inspect(us.to_unix_micros(), content="1500250")
}
```

## Parsing

Accepts RFC 3339 / ISO 8601. UTC markers (`Z`, `+00:00`, `-00:00`) and fixed
numeric offsets are accepted. Parsed values are stored as UTC `DateTime`s; the
original offset is not retained. Out-of-range offsets raise `TempoError`.
Fractional seconds beyond nine digits are truncated to nanosecond precision.

```mbt check
///|
test {
  let dt = @tempo.DateTime::parse("2026-03-28T14:31:43.125Z")
  inspect(dt.time.nanosecond, content="125000000")
}
```

```mbt check
///|
test {
  let dt = @tempo.DateTime::parse("2024-07-21T17:11:00-04:00")
  inspect(dt.format(), content="2024-07-21T21:11:00Z")
}
```

## Formatting

`DateTime::format` produces RFC 3339 with a `Z` suffix. Fractional seconds are
included only when `nanosecond ≠ 0`, trailing zeros trimmed.

```mbt check
///|
test {
  let dt = @tempo.DateTime::from_unix_nanos(1_711_630_303_100_000_000L)
  inspect(dt.format(), content="2024-03-28T12:51:43.1Z")
}
```

## Arithmetic

```mbt check
///|
test {
  let dt = @tempo.DateTime::parse("2026-03-28T12:00:00Z")
  let dt2 = dt.add(@tempo.Duration::hours(2L))
  inspect(dt2.time.hour, content="14")

  let dt3 = dt.sub(@tempo.Duration::minutes(30L))
  inspect(dt3.time.minute, content="30")

  let gap = dt2.diff(dt)
  inspect(gap.as_hours(), content="2")
}
```

```mbt check
///|
test {
  let a = @tempo.Duration::hours(1L)
  let b = @tempo.Duration::minutes(30L)
  inspect((a + b).as_minutes(), content="90")
  inspect((-a).as_nanoseconds(), content="-3600000000000")
}
```

## Duration constructors

`Duration` stores an `Int64` count of nanoseconds. The scaled constructors
wrap on overflow, which can reverse the sign before any arithmetic takes place.
Use the checked constructors for counts that might exceed these limits.
They return `None` on overflow. Every `Int64` fits `Duration::nanoseconds`.

| Constructor | Largest absolute whole count | Checked constructor |
|---|---:|---|
| `weeks` | 15,250 | `checked_weeks` |
| `days` | 106,751 | `checked_days` |
| `hours` | 2,562,047 | `checked_hours` |
| `minutes` | 153,722,867 | `checked_minutes` |
| `seconds` | 9,223,372,036 | `checked_seconds` |
| `milliseconds` | 9,223,372,036,854 | `checked_milliseconds` |
| `microseconds` | 9,223,372,036,854,775 | `checked_microseconds` |

```mbt check
///|
test {
  assert_eq(@tempo.Duration::checked_days(106_752L), None)
  assert_eq(
    @tempo.Duration::checked_days(-1L),
    Some(@tempo.Duration::hours(-24L)),
  )
  inspect(@tempo.Duration::weeks(1L).as_days(), content="7")
  inspect(@tempo.Duration::days(1L).as_hours(), content="24")
  inspect(@tempo.Duration::hours(1L).as_minutes(), content="60")
  inspect(@tempo.Duration::minutes(1L).as_seconds(), content="60")
  inspect(@tempo.Duration::seconds(1L).as_milliseconds(), content="1000")
  inspect(@tempo.Duration::milliseconds(1L).as_microseconds(), content="1000")
  inspect(@tempo.Duration::microseconds(1L).as_nanoseconds(), content="1000")
}
```

## Duration accessors

Whole-unit accessors truncate toward zero (e.g. 90 minutes → 1 hour).

```mbt check
///|
test {
  inspect(@tempo.Duration::days(3L).as_days(), content="3")
  inspect(@tempo.Duration::weeks(1L).as_weeks(), content="1")
  inspect(@tempo.Duration::days(7L).as_weeks(), content="1")
}
```

## Duration predicates

```mbt check
///|
test {
  assert_eq(@tempo.Duration::seconds(0L).is_zero(), true)
  assert_eq(@tempo.Duration::seconds(1L).is_zero(), false)
  assert_eq(@tempo.Duration::seconds(-1L).is_negative(), true)
  assert_eq(@tempo.Duration::seconds(1L).is_negative(), false)
  assert_eq(@tempo.Duration::seconds(1L).is_positive(), true)
}
```

## Duration arithmetic

`Duration::abs`, `is_positive`, `signum`, `multiply`, `checked_multiply`, and
`divide` cover common signed-duration operations.
`Duration::divide` raises on division by zero and on the
`Int64::min_value / -1` overflow.

```mbt check
///|
test {
  let d = @tempo.Duration::seconds(-3L)
  inspect(d.abs().as_seconds(), content="3")
  assert_eq(d.signum(), -1)

  let doubled = @tempo.Duration::seconds(2L).multiply(3L)
  inspect(doubled.as_seconds(), content="6")
  assert_eq(
    @tempo.Duration::seconds(2L).checked_multiply(3L),
    Some(@tempo.Duration::seconds(6L)),
  )

  let half = @tempo.Duration::seconds(7L).divide(2L)
  inspect(half.as_seconds(), content="3")
}
```

## Calendar arithmetic

`Date::add_months` and `Date::add_years` clamp to the end of the target month
when needed. `Date` and `DateTime` both provide `start_of_month`,
`end_of_month`, `start_of_year`, and `end_of_year`; the `DateTime` variants
adjust the date and preserve the time of day.

`Date::days_until_i64` gives the exact signed day difference across the full
calendar. The shorter `days_until` wraps if the count exceeds the `Int32` range.

```mbt check
///|
test {
  let d = @tempo.Date::new(2024, 3, 15)

  // Add/remove days
  let d2 = d.add_days(10)
  inspect(d2.day, content="25")

  // ISO weekday: Monday = 1 … Sunday = 7
  assert_eq(d.day_of_week(), 5) // Friday

  // Day of year (1-based)
  assert_eq(d.day_of_year(), 75)

  // Days between two dates
  let other = @tempo.Date::new(2024, 3, 1)
  assert_eq(d.days_until(other), -14)
  assert_eq(d.days_until_i64(other), -14L)
}
```

```mbt check
///|
test {
  let end = @tempo.Date::new(2024, 1, 31)
  inspect(end.add_months(1).format(), content="2024-02-29")

  let leap = @tempo.Date::new(2024, 2, 29)
  inspect(leap.add_years(1).format(), content="2025-02-28")

  let mid = @tempo.Date::new(2024, 3, 15)
  inspect(mid.start_of_month().format(), content="2024-03-01")
  inspect(mid.end_of_month().format(), content="2024-03-31")
  inspect(mid.start_of_year().format(), content="2024-01-01")
  inspect(mid.end_of_year().format(), content="2024-12-31")

  let dt = @tempo.DateTime::parse("2024-03-15T14:31:43Z")
  inspect(dt.start_of_month().format(), content="2024-03-01T14:31:43Z")
  inspect(dt.end_of_year().format(), content="2024-12-31T14:31:43Z")
}
```

## Field updaters

`DateTime::to_date` and `DateTime::to_time` split a timestamp into its parts.
`Date` has `with_year`/`with_month`/`with_day`; `Time` has `with_hour` through
`with_nanosecond`; `DateTime` has `with_date`/`with_time` plus `with_year`
through `with_nanosecond`. Fallible updaters raise on invalid values rather
than clamping.

```mbt check
///|
test {
  let d = @tempo.Date::new(2024, 3, 15)
  inspect(d.with_day(1).format(), content="2024-03-01")

  let t = @tempo.Time::new(14, 31, 43, 125_000_000)
  inspect(t.with_nanosecond(0).format(), content="14:31:43")

  let dt = @tempo.DateTime::new(d, t)
  inspect(dt.to_date().format(), content="2024-03-15")
  inspect(dt.to_time().format(), content="14:31:43.125")
  inspect(
    dt.with_year(2025).with_hour(9).format(),
    content="2025-03-15T09:31:43.125Z",
  )
}
```

## Weekday and Month

`Date::weekday` and `Date::month_enum` return enums. `Weekday` and `Month` use
1-based numbers for `to_int`/`from_int`; `next` and `previous` wrap around.

```mbt check
///|
test {
  let d = @tempo.Date::new(2024, 3, 15)
  assert_eq(d.weekday(), @tempo.Friday)
  assert_eq(d.month_enum(), @tempo.March)

  assert_eq(@tempo.Friday.to_int(), 5)
  assert_eq(@tempo.Weekday::from_int(5), Some(@tempo.Friday))
  assert_eq(@tempo.Friday.next(), @tempo.Saturday)
  assert_eq(@tempo.Monday.previous(), @tempo.Sunday)

  assert_eq(@tempo.February.to_int(), 2)
  assert_eq(@tempo.Month::from_int(2), Some(@tempo.February))
  assert_eq(@tempo.February.days_in(2024), 29)
}
```

## Rounding and truncation

`start_of_day`/`end_of_day`, `truncate_to(unit)` (floor to a `TimeUnit`), and
`round_to(unit, mode)` snap a `DateTime` to a boundary. `round_to` takes a
`RoundMode` of `Floor`, `Ceil`, or `HalfExpand` (ties round up).

```mbt check
///|
test {
  let dt = @tempo.DateTime::parse("2024-03-15T14:31:43.125Z")
  inspect(dt.start_of_day().format(), content="2024-03-15T00:00:00Z")
  inspect(dt.truncate_to(@tempo.Hour).format(), content="2024-03-15T14:00:00Z")

  let half = @tempo.DateTime::parse("2024-03-15T14:30:00Z")
  inspect(
    half.round_to(@tempo.Hour, @tempo.HalfExpand).format(),
    content="2024-03-15T15:00:00Z",
  )
}
```

## Comparison

Named helpers over the derived ordering: `is_before`/`is_after`, `min`/`max`,
and `clamp` for `Date`/`Time`/`DateTime`, plus wall-clock `DateTime::since`/
`until` (over `diff`). Both elapsed-time helpers wrap on nanosecond overflow.
`later.checked_diff(earlier)` checks both Unix timestamps and their difference.

```mbt check
///|
test {
  let a = @tempo.Date::new(2024, 1, 1)
  let b = @tempo.Date::new(2024, 2, 1)
  assert_eq(a.is_before(b), true)
  assert_eq(a.max(b), b)

  let dt = @tempo.DateTime::parse("2024-03-15T12:00:00Z")
  let later = dt.add(@tempo.Duration::hours(2L))
  inspect(later.since(dt).as_hours(), content="2")
}
```

## Intervals

`DateInterval` is an inclusive `[start, end]` range of dates. `Interval` is a
half-open `[start, end)` range of datetimes. Both assume `start <= end` and
provide `contains`, `overlaps`, and `intersection`.

`DateInterval::length_in_days_i64` includes both endpoints and fits the entire
calendar. `length_in_days` wraps above 2,147,483,647 days.

`Interval::to_duration_checked` returns `None` for spans longer than
9,223,372,036.854775807 seconds (about 292 years). Only the span needs to fit,
so it works for short intervals in distant years. `to_duration` wraps on
overflow and can return a negative duration.

```mbt check
///|
test {
  let span = @tempo.DateInterval::{
    start: @tempo.Date::new(2024, 1, 1),
    end: @tempo.Date::new(2024, 1, 10),
  }
  assert_eq(span.contains(@tempo.Date::new(2024, 1, 5)), true)
  inspect(span.length_in_days(), content="10")
  assert_eq(span.length_in_days_i64(), 10L)
  let centuries = @tempo.Interval::{
    start: @tempo.DateTime::parse("1800-01-01T00:00:00Z"),
    end: @tempo.DateTime::parse("2100-01-01T00:00:00Z"),
  }
  assert_eq(centuries.to_duration_checked(), None)
}
```

### Interval sets

Use `IntervalSet` to work with several half-open intervals at once. For example,
two calls that each take 50 ms and run together for 20 ms cover 80 ms in total.
Use `gaps` to find the parts of a request that neither call covers.

```mbt check
///|
test {
  let at = @tempo.DateTime::from_unix_millis
  let request = @tempo.Interval::{ start: at(0L), end: at(100L), }
  let calls = @tempo.IntervalSet::from_array([
    { start: at(30L), end: at(80L), },
    { start: at(0L), end: at(50L), },
  ])
  assert_eq(
    calls.total_duration_checked(),
    Some(@tempo.Duration::milliseconds(80L)),
  )
  assert_eq(calls.gaps(request).to_array(), [
    @tempo.Interval::{ start: at(80L), end: at(100L), },
  ])
  assert_false(calls.contains(at(80L)))
}
```

`DateIntervalSet` keeps both endpoint dates. A range from a day to itself
covers one day. An instant interval with equal endpoints is empty.

```mbt check
///|
test {
  let feb28 = @tempo.Date::new(2024, 2, 28)
  let leap_day = @tempo.Date::new(2024, 2, 29)
  let mar1 = @tempo.Date::new(2024, 3, 1)
  let booked = @tempo.DateIntervalSet::from_array([{ start: feb28, end: mar1, }])
  let closed = @tempo.DateIntervalSet::from_array([
    { start: leap_day, end: leap_day, },
  ])
  assert_eq(booked.difference(closed).total_days(), 2L)
  assert_eq(booked.intersection(closed), closed)
}
```

Both types have the same set operations. `union` covers either set,
`intersection` covers both, `a.difference(b)` removes `b` from `a`, and
`symmetric_difference` covers exactly one set. `gaps(window)` returns the
uncovered portions of the window, including gaps at either end.

Construction takes O(n log n) time. It ignores reversed ranges and merges
overlap and adjacency, including intervals that touch at an excluded end.
`to_array()` returns a fresh copy of the resulting ranges in chronological
order. Combining two sets takes linear time and leaves both unchanged.
`contains` uses binary search.

`total_duration_checked()` returns `None` if the sum of the covered durations
overflows signed nanoseconds. Gaps do not count toward the limit.
`total_days()` returns an exact `Int64` across the full calendar.

## Business calendars

`BusinessCalendar` combines a weekly schedule with a `DateIntervalSet` of
whole-day closures. The default opens Monday through Friday. Supply your own
holidays and shutdowns as inclusive ranges. Overlap, duplicates, and holidays
on days that are already closed never remove a working day twice.

For example, January 31 falls on a Saturday in 2026. With Monday and Tuesday
closed, the next open date is Wednesday, February 4. A deadline that must
stay in January rolls back to Friday instead.

```mbt check
///|
test {
  let closures = @tempo.DateIntervalSet::from_array([
    {
      start: @tempo.Date::parse("2026-02-02"),
      end: @tempo.Date::parse("2026-02-03"),
    },
  ])
  let cal = @tempo.BusinessCalendar::new(closures~)
  let friday = @tempo.Date::parse("2026-01-30")
  let due = @tempo.Date::parse("2026-01-31")
  let wednesday = @tempo.Date::parse("2026-02-04")
  assert_false(cal.is_open(due))
  assert_eq(cal.roll(due, Following), Some(wednesday))
  assert_eq(cal.roll(due, ModifiedFollowing), Some(friday))
  assert_eq(cal.advance(due, -1L), Some(friday))
  assert_eq(cal.advance(due, 0L, rule=Preceding), Some(friday))
  assert_eq(cal.open_days_until(friday, wednesday), 1L)
  assert_eq(cal.open_days_until(wednesday, friday), -1L)
}
```

`roll` leaves an open date unchanged. On a closed date, `Following` searches
forward and `Preceding` searches backward. `ModifiedFollowing` and
`ModifiedPreceding` reverse direction once from the original date if the
first choice crosses a month or year boundary or runs out of calendar.
If a whole month is closed, the fallback can land outside that month.

`advance` rolls once (default `Following`), then moves by the signed number
of open days. An offset of zero returns the rolled date. Both methods return
`None` if the requested date cannot be reached, including when closures
cover the entire calendar.

`open_days_until(a, b)` counts open dates in `[a, b)` for ordered inputs.
Reversing the arguments negates the count, just like `Date::days_until_i64`.
The result fits in `Int64` across the full calendar. Each query uses binary
search over the closures, so it can skip long shutdowns in one step.

The seven entries in `weekmask` run Monday through Sunday. A different
length or an all-false mask raises `TempoError`. Here is a Sunday–Thursday
schedule.

```mbt check
///|
test {
  let cal = @tempo.BusinessCalendar::new(weekmask=[
    true, true, true, true, false, false, true,
  ])
  let friday = @tempo.Date::parse("2026-11-06")
  assert_eq(cal.roll(friday, Following), Some(@tempo.Date::parse("2026-11-08")))
}
```

## Recurring business schedules

Use `nth_open_day` to find a single date, or `monthly` to repeat a rule
from an anchor month. For example, a team that closes on New Year's Day
can find its third working day in January and the last working day of
each quarter.

```mbt check
///|
test {
  let holiday = @tempo.Date::new(2026, 1, 1)
  let cal = @tempo.BusinessCalendar::new(
    closures=@tempo.DateIntervalSet::from_array([
      { start: holiday, end: holiday, },
    ]),
  )
  let jan = @tempo.YearMonth::new(2026, 1)
  assert_eq(cal.nth_open_day(jan, 3), Some(@tempo.Date::new(2026, 1, 6)))
  let quarter = cal.monthly(jan.plus_months(2), OpenDay(-1), every_months=3)
  assert_eq(quarter.date_at(0L), Some(@tempo.Date::new(2026, 3, 31)))
  assert_eq(quarter.date_at(1L), Some(@tempo.Date::new(2026, 6, 30)))
}
```

Each period starts from the original anchor. January 31 can clamp to
February 28 and still produce March 31. Choose `Skip` to omit February
instead.

```mbt check
///|
test {
  let cal = @tempo.BusinessCalendar::new()
  let jan = @tempo.YearMonth::new(2023, 1)
  let due = cal.monthly(jan, DayOfMonth(31, Clamp))
  assert_eq(due.date_at(1L), Some(@tempo.Date::new(2023, 2, 28)))
  assert_eq(due.date_at(2L), Some(@tempo.Date::new(2023, 3, 31)))
  let strict = cal.monthly(jan, DayOfMonth(31, Skip))
  assert_eq(strict.occurrences(3).collect(), [
    (jan, @tempo.Date::new(2023, 1, 31)),
    (jan.plus_months(2), @tempo.Date::new(2023, 3, 31)),
  ])
}
```

- `OpenDay(1)` selects the first open day, `OpenDay(-1)` the last.
  The date stays in the scheduled month. If there are too few open days,
  the period has no date.
- `DayOfMonth(31, Clamp)` selects the 31st or the last day of a shorter
  month. `DayOfMonth(31, Skip)` requires an actual 31st.
- `EndOfMonth` selects the last calendar day. With the default
  `roll=Following`, a Saturday month-end can move into the next month.
- `NthWeekday(Friday, 3)` selects the third Friday. Use a negative ordinal
  to count from the end. A missing fifth weekday skips that period.

The last three rules roll the selected date once using any business day
convention above. `every_months` defaults to 1 and must be positive. Use 3
for quarterly or 12 for yearly schedules. Invalid steps, days outside 1–31,
and zero or out-of-range ordinals (up to 31 open days or 5 weekdays in
either direction) raise `TempoError` when creating a schedule.
A direct `nth_open_day` lookup returns `None` for an invalid or absent day.

`date_at(0L)` selects the anchor period. Negative indices go backward.
Missing dates, unreachable adjustments, and indices outside the calendar
return `None`. `occurrences(12, start=-1L)` lazily examines 12 periods
starting one period before the anchor. Skips consume a period. Each pair
keeps the scheduled month alongside its adjusted date, so two deadlines
that roll onto the same day remain distinct.

## Weekday navigation

`Date::next`/`previous` find the nearest date on a weekday (strictly
after/before); `next_or_same`/`previous_or_same` include the date itself; and
`nth_weekday_of_month` finds the nth occurrence (a negative `n` counts from the
end). At the absolute year limits, wrapping can change the resulting weekday.
`next_checked`, `previous_checked`, `next_or_same_checked`, and
`previous_or_same_checked` return `None` when the requested date is outside
the calendar.

```mbt check
///|
test {
  let fri = @tempo.Date::new(2024, 3, 15) // a Friday
  assert_eq(
    fri.next_checked(@tempo.Monday),
    Some(@tempo.Date::new(2024, 3, 18)),
  )
  inspect(fri.next(@tempo.Monday).format(), content="2024-03-18")
  inspect(fri.previous(@tempo.Monday).format(), content="2024-03-11")

  // 3rd Tuesday of March 2024
  let t = @tempo.Date::nth_weekday_of_month(2024, 3, @tempo.Tuesday, 3)
  inspect(t.format(), content="2024-03-19")
}
```

## Hashing

`Date`, `Time`, `DateTime`, and `Duration` derive `Hash`, so they work as keys
in the stdlib hash `Map`/`Set`.

```mbt check
///|
test {
  let counts : Map[@tempo.Date, Int32] = Map([])
  counts.set(@tempo.Date::new(2024, 3, 15), 3)
  assert_eq(counts.get(@tempo.Date::new(2024, 3, 15)), Some(3))
}
```

## ISO 8601 durations

`Duration::format_iso`/`parse_iso` round-trip the `PnDTnHnMnS` subset (days,
hours, minutes, seconds with fractions). Years and months are rejected as
calendar units. A leading `+` or `-` applies to the entire duration.
The parser keeps the first nine fractional digits and discards the rest
toward zero before checking for nanosecond overflow. A nonzero magnitude
below one nanosecond becomes zero.

```mbt check
///|
test {
  let d = @tempo.Duration::hours(2L) + @tempo.Duration::minutes(30L)
  inspect(d.format_iso(), content="PT2H30M")
  assert_eq(@tempo.Duration::parse_iso("PT2H30M"), d)
  assert_true(@tempo.Duration::parse_iso("-PT0.0000000009S").is_zero())
}
```

## JSON

`Date`, `Time`, `DateTime`, and `Duration` serialize to their canonical strings
(RFC 3339 / ISO 8601) via `moonbitlang/core/json` — not field objects.

```mbt check
///|
test {
  let dt = @tempo.DateTime::parse("2024-07-21T17:11:00Z")
  inspect(dt.to_json().stringify(), content="\"2024-07-21T17:11:00Z\"")
}
```

## Overflow safety

`to_unix_millis_checked` and `to_unix_micros_checked` round down to whole
milliseconds and microseconds. They return `None` if that count falls outside
the `Int64` range. The corresponding unchecked conversions wrap on overflow.

`to_unix_nanos` and the `add`/`sub`/`diff` operators wrap silently outside the
Int64-nanosecond range (~1677–2262). The checked variants return `None` instead:
`to_unix_nanos_checked`, `DateTime::checked_add`/`checked_sub`/`checked_diff`,
and `Duration::checked_add`/`checked_sub`. `min_unix_nanos`/`max_unix_nanos`
document the bounds.

```mbt check
///|
test {
  let far = @tempo.DateTime::parse("3000-01-01T00:00:00Z")
  assert_eq(far.to_unix_nanos_checked(), None)
  assert_eq(far.to_unix_micros_checked(), Some(32_503_680_000_000_000L))

  assert_eq(
    @tempo.DateTime::epoch().checked_add(@tempo.Duration::hours(1L)),
    Some(@tempo.DateTime::parse("1970-01-01T01:00:00Z")),
  )
}
```

## Date and Time parsing/formatting

```mbt check
///|
test {
  // Date-only parse/format
  let d = @tempo.Date::parse("2024-03-15")
  inspect(d.format(), content="2024-03-15")

  // Time-only parse/format
  let t = @tempo.Time::parse("14:31:43.500")
  inspect(t.format(), content="14:31:43.5")
}
```

## Current time

`DateTime::now()` reads the host clock in whole milliseconds on all targets.

```mbt check
///|
test {
  let now = @tempo.DateTime::now()
  assert_eq(now.time.nanosecond % 1_000_000, 0)
}
```

## Calendar helpers

```mbt check
///|
test {
  assert_eq(@tempo.is_leap_year(2000), true)
  assert_eq(@tempo.is_leap_year(1900), false)
  assert_eq(@tempo.is_leap_year(2024), true)
  assert_eq(@tempo.days_in_month(2024, 2), 29)
  assert_eq(@tempo.days_in_month(2023, 2), 28)
}
```

## Year-month

`YearMonth` is a year-and-month value with no day — useful for billing periods
and month-granular keys. `length` is leap-aware; `plus_months` / `plus_years`
carry across years; `Compare` orders chronologically.

```mbt check
///|
test {
  let ym = @tempo.YearMonth::new(2024, 2)
  inspect(ym.format(), content="2024-02")
  inspect(ym.length(), content="29") // February 2024 is a leap year
  inspect(ym.at_day(15).format(), content="2024-02-15")
  inspect(ym.at_end_of_month().format(), content="2024-02-29")
  inspect(ym.plus_months(11).format(), content="2025-01")
  inspect(@tempo.YearMonth::parse("2025-01").format(), content="2025-01")
}
```

## Periods

`Period` is a calendar-aware `{ years, months, days }` value — the calendar
counterpart to the elapsed-time `Duration`. It stores its fields exactly and is
never auto-normalized (15 months stays 15 months), because applying a period is
anchor-dependent: adding one month clamps to the end of a short month, while
adding 30 days does not. `normalized` rolls months into years only.

`Date::until` starts with the difference in calendar months. If the day-of-month
difference has the opposite sign, the month count moves one step toward zero.
It applies those months with end-of-month clamping and counts the remaining days
from that date. For example, March 30 to February 28 in 2023 gives exactly
minus one month. This preserves the round trip with `add_period` in both
directions. Operations that would overflow the `Int` fields raise.

```mbt check
///|
test {
  let p = @tempo.Period::of(1, 2, 10)
  inspect(p.format(), content="P1Y2M10D")
  inspect(@tempo.Period::of(0, 15, 0).normalized().format(), content="P1Y3M")

  // Anchor-dependent: months adjust (with clamping) before days.
  let d = @tempo.Date::new(2024, 1, 31)
  inspect(
    d.add_period(@tempo.Period::of(0, 1, 0)).format(),
    content="2024-02-29",
  )
  inspect(
    d.add_period(@tempo.Period::of(0, 0, 30)).format(),
    content="2024-03-01",
  )

  // until round-trips with add_period.
  let start = @tempo.Date::new(2024, 1, 15)
  let end = @tempo.Date::new(2024, 3, 20)
  let span = start.until(end)
  inspect(span.format(), content="P2M5D")
  assert_eq(start.add_period(span), end)
}
```

## ISO week and ordinal dates

`Date` exposes ISO 8601 week dates and ordinal (day-of-year) dates. The ISO
week-numbering year can differ from the calendar year for dates near January 1
and December 31.

```mbt check
///|
test {
  let d = @tempo.Date::new(2021, 1, 1)
  assert_eq(d.iso_week_year(), 2020) // belongs to ISO week-year 2020
  assert_eq(d.iso_week(), 53)
  inspect(d.format_iso_week(), content="2020-W53-5")
  inspect(
    @tempo.Date::from_iso_week(2020, 53, 5).format(),
    content="2021-01-01",
  )

  // Ordinal (day-of-year) dates, leap-aware.
  inspect(@tempo.Date::from_ordinal(2024, 60).format(), content="2024-02-29")
  inspect(@tempo.Date::new(2024, 12, 31).format_ordinal(), content="2024-366")

  // Parse the string forms (inverses of the format_* methods).
  inspect(
    @tempo.Date::parse_iso_week("2020-W53-5").format(),
    content="2021-01-01",
  )
  inspect(@tempo.Date::parse_ordinal("2024-060").format(), content="2024-02-29")
}
```

## Quarters

```mbt check
///|
test {
  let d = @tempo.Date::new(2024, 5, 15)
  assert_eq(d.quarter(), 2)
  inspect(d.start_of_quarter().format(), content="2024-04-01")
  inspect(d.end_of_quarter().format(), content="2024-06-30")
  assert_eq(d.days_in_year(), 366)
  assert_eq(d.is_leap(), true)
}
```

## Fractional and human-readable durations

`as_seconds_f64` / `as_minutes_f64` / `as_hours_f64` give fractional totals as
`Double`. `humanize` renders an English elapsed string (days/hours/minutes/
seconds, non-zero components only, `-` prefix for negatives).

```mbt check
///|
test {
  inspect(@tempo.Duration::minutes(90).as_hours_f64(), content="1.5")
  inspect(@tempo.Duration::milliseconds(1500).as_seconds_f64(), content="1.5")

  let d = @tempo.Duration::hours(2) + @tempo.Duration::minutes(30)
  inspect(d.humanize(), content="2 hours 30 minutes")
  inspect(@tempo.Duration::seconds(1).humanize(), content="1 second")
  inspect(
    @tempo.Duration::minutes(-90).humanize(),
    content="-1 hour 30 minutes",
  )
}
```

## Custom formatting

`format_fixed` produces a fixed-width timestamp (always nine fractional digits)
whose byte order matches chronological order for years 0–9999 — handy for log
lines and database keys. `format_with` is a brace-token DSL: the tokens
`{YYYY}`, `{MM}`, `{DD}`, `{HH}`, `{mm}`, `{ss}`, `{fff}`, and `{nnnnnnnnn}`
substitute, everything else is literal, `{{` and `}}` emit literal braces, and
an unknown token or unmatched brace raises.

```mbt check
///|
test {
  let dt = @tempo.DateTime::parse("2024-07-21T17:11:00.5Z")
  inspect(dt.format_fixed(), content="2024-07-21T17:11:00.500000000Z")
  inspect(
    dt.format_with("{YYYY}/{MM}/{DD} {HH}:{mm}"),
    content="2024/07/21 17:11",
  )
}
```

## Not included

- **Timezones / DST** — planned as a separate `tempo-tz` package
- **Locale-aware formatting** — `strftime` patterns, localized names
- **Leap seconds** — POSIX ignores them, so does tempo

See the [project roadmap](https://github.com/brickfrog/tempo/blob/main/ROADMAP.md).

## Development

CI runs the native, JavaScript and Wasm GC tests on Ubuntu x86-64 using
MoonBit compiler/core `1.0.0-rc3+59b6157b9` and moon/moonrun `0.1.20261218`.
CI and Copilot setup share the checksum-verified installer at
`.github/scripts/setup-moonbit.sh`. The installer also supports macOS ARM64.

The test commands below also execute the MoonBit examples in this README.

```sh
moon fmt --check
moon check --frozen --deny-warn
moon build --frozen --deny-warn
moon test --frozen --deny-warn --target wasm-gc
moon test --frozen --deny-warn --target js
moon test --frozen --deny-warn --target native
```

After public API changes, run `moon info && moon fmt` and commit the regenerated
`src/pkg.generated.mbti` alongside the source changes.
