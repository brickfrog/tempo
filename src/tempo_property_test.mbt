// Property tests for the public API. Generators produce raw fields and each
// property builds the tempo value itself, so a constructor that wrongly rejects
// a value is reported as a shrunk counterexample.

// ─── Runner ──────────────────────────────────────────────────────────────────

///|
let property_seed : UInt64 = 20_261_226

///|
/// Run `property` on 2000 generated cases. It raises on failure and returns
/// named boundary conditions; each must hold in at least 10 cases, so a
/// generator that stops reaching a boundary fails the test.
#callsite(autofill(loc))
fn[A : @quickcheck.Arbitrary + @quickcheck.Shrink + Debug] check_property(
  property : (A) -> Array[(String, Bool)] raise,
  loc~ : SourceLoc,
) -> Unit raise {
  let count = 2000
  let hits : Map[String, Int32] = Map([])
  @quickcheck.check(
    input => {
      for pair in property(input) {
        let (name, hit) = pair
        hits[name] = hits.get_or_default(name, 0) + (if hit { 1 } else { 0 })
      }
      true
    },
    count=count.reinterpret_as_uint(),
    max_shrinks=1000,
    seed=property_seed,
    loc~,
  )
  for name, hit in hits {
    if hit < 10 {
      fail("only \{hit} of \{count} cases covered: \{name}", loc~)
    }
  }
}

// ─── Generators ──────────────────────────────────────────────────────────────

///|
/// Year, month and day over the full `Int` year range.
#derive(Debug)
priv struct WideDate {
  year : Int32
  month : Int32
  day : Int32
}

///|
/// Year, month and day in years 0000 to 9999, the range the parsers accept.
#derive(Debug)
priv struct TextDate {
  year : Int32
  month : Int32
  day : Int32
}

///|
#derive(Debug)
priv struct Clock {
  hour : Int32
  minute : Int32
  second : Int32
  nanosecond : Int32
}

///|
/// RFC 3339 offset in minutes, -23:59 to +23:59.
#derive(Debug)
priv struct Offset(Int32)

///|
/// Two moments that often share fields, so that every field decides the order.
#derive(Debug)
priv struct Neighbors {
  a : (WideDate, Clock)
  b : (WideDate, Clock)
}

///|
/// Unix seconds and nanosecond, often next to an `Int64` or calendar limit.
#derive(Debug)
priv struct Instant {
  seconds : Int64
  nanosecond : Int32
}

///|
/// Valid, mutated and arbitrary parser input, including unpaired surrogates.
#derive(Debug)
priv struct Text(String)

///|
let min_calendar_seconds : Int64 = -67_768_100_567_971_200L

///|
let max_calendar_seconds : Int64 = 67_767_976_233_532_799L

///|
fn model_days_in_month(year : Int32, month : Int32) -> Int32 {
  let leap = year % (if year % 100 == 0 { 400 } else { 4 }) == 0
  if month == 2 && leap {
    29
  } else {
    [31, 28, 31, 30, 31, 30, 31, 31, 30, 31, 30, 31][month - 1]
  }
}

///|
fn gen_ymd(
  years : @quickcheck.Generator[Int32],
) -> @quickcheck.Generator[(Int32, Int32, Int32)] {
  let month_days = @quickcheck.one_of([
    @quickcheck.int_range(1, 12, inclusive=true).zip(
      @quickcheck.int_range(1, 31, inclusive=true),
    ),
    @quickcheck.elements([(1, 1), (2, 29), (3, 1), (12, 31)]),
  ])
  years.zip_with(month_days, (year, month_day) => {
    let (month, day) = month_day
    (year, month, day.min(model_days_in_month(year, month)))
  })
}

///|
fn shrink_ymd(
  year : Int32,
  month : Int32,
  day : Int32,
) -> Iter[(Int32, Int32, Int32)] {
  @quickcheck.Shrink::shrink((year, month, day)).filter(ymd => {
    let (year, month, day) = ymd
    month >= 1 && day >= 1 && day <= model_days_in_month(year, month)
  })
}

///|
impl @quickcheck.Arbitrary for WideDate with fn arbitrary(size, state) {
  let years = @quickcheck.one_of([
    @quickcheck.spawn(),
    @quickcheck.int_range(-400, 2400, inclusive=true),
    @quickcheck.elements([
      @int.MIN_VALUE,
      @int.MIN_VALUE + 1,
      -400,
      -100,
      -4,
      -1,
      0,
      1,
      1600,
      1900,
      1969,
      1970,
      2000,
      2024,
      9999,
      10000,
      @int.MAX_VALUE - 1,
      @int.MAX_VALUE,
    ]),
  ])
  let (year, month, day) = gen_ymd(years).run(size, state)
  { year, month, day, }
}

///|
impl @quickcheck.Shrink for WideDate with fn shrink(self) {
  shrink_ymd(self.year, self.month, self.day).map(ymd => {
    year: ymd.0,
    month: ymd.1,
    day: ymd.2,
  })
}

///|
fn WideDate::date(self : WideDate) -> @tempo.Date raise {
  @tempo.Date::new(self.year, self.month, self.day)
}

///|
impl @quickcheck.Arbitrary for TextDate with fn arbitrary(size, state) {
  let years = @quickcheck.one_of([
    @quickcheck.int_range(0, 9999, inclusive=true),
    @quickcheck.elements([0, 1, 4, 99, 100, 999, 1000, 1900, 2000, 9999]),
  ])
  let (year, month, day) = gen_ymd(years).run(size, state)
  { year, month, day, }
}

///|
impl @quickcheck.Shrink for TextDate with fn shrink(self) {
  shrink_ymd(self.year, self.month, self.day).map(ymd => {
    year: ymd.0,
    month: ymd.1,
    day: ymd.2,
  })
}

///|
fn TextDate::date(self : TextDate) -> @tempo.Date raise {
  @tempo.Date::new(self.year, self.month, self.day)
}

///|
/// Any nanosecond, with 0 to 9 significant fractional digits.
fn gen_nanosecond() -> @quickcheck.Generator[Int32] {
  Generator((size, state) => {
    let unit = @quickcheck.elements([
      1, 10, 1_000, 1_000_000, 100_000_000, 1_000_000_000,
    ]).run(size, state)
    let count = 1_000_000_000 / unit
    let index = @quickcheck.one_of([
      @quickcheck.int_range(0, count, inclusive=false),
      @quickcheck.elements([0, 1 % count, count - 1]),
    ]).run(size, state)
    index * unit
  })
}

///|
impl @quickcheck.Arbitrary for Clock with fn arbitrary(size, state) {
  fn field(max : Int32) -> Int32 {
    @quickcheck.one_of([
      @quickcheck.int_range(0, max, inclusive=true),
      @quickcheck.elements([0, 9, 10, max]),
    ]).run(size, state)
  }

  {
    hour: field(23),
    minute: field(59),
    second: field(59),
    nanosecond: gen_nanosecond().run(size, state),
  }
}

///|
impl @quickcheck.Shrink for Clock with fn shrink(self) {
  @quickcheck.Shrink::shrink(
    (self.hour, self.minute, self.second, self.nanosecond),
  ).map(fields => {
    hour: fields.0,
    minute: fields.1,
    second: fields.2,
    nanosecond: fields.3,
  })
}

///|
fn Clock::time(self : Clock) -> @tempo.Time raise {
  @tempo.Time::new(self.hour, self.minute, self.second, self.nanosecond)
}

///|
impl @quickcheck.Arbitrary for Offset with fn arbitrary(size, state) {
  @quickcheck.one_of([
    @quickcheck.int_range(-1439, 1439, inclusive=true),
    @quickcheck.elements([-1439, -60, -30, -1, 0, 1, 30, 60, 1439]),
  ]).run(size, state)
  |> Offset
}

///|
impl @quickcheck.Shrink for Offset with fn shrink(self) {
  @quickcheck.Shrink::shrink(self.0).map(minutes => Offset(minutes))
}

///|
impl @quickcheck.Arbitrary for Neighbors with fn arbitrary(size, state) {
  let (d, c) : (WideDate, Clock) = @quickcheck.Arbitrary::arbitrary(size, state)
  let (d2, c2) : (WideDate, Clock) = @quickcheck.Arbitrary::arbitrary(
    size, state,
  )
  fn pick(kept : Int32, fresh : Int32) -> Int32 {
    if state.next_uint(limit=4) == 0 {
      fresh
    } else {
      kept
    }
  }

  let year = pick(d.year, d2.year)
  let month = pick(d.month, d2.month)
  let day = pick(d.day, d2.day).min(model_days_in_month(year, month))
  let clock = {
    hour: pick(c.hour, c2.hour),
    minute: pick(c.minute, c2.minute),
    second: pick(c.second, c2.second),
    nanosecond: pick(c.nanosecond, c2.nanosecond),
  }
  { a: (d, c), b: ({ year, month, day, }, clock), }
}

///|
impl @quickcheck.Shrink for Neighbors with fn shrink(self) {
  @quickcheck.Shrink::shrink((self.a, self.b)).map(pair => {
    a: pair.0,
    b: pair.1,
  })
}

///|
impl @quickcheck.Arbitrary for Instant with fn arbitrary(size, state) {
  let any_int64 : Int64 = @quickcheck.Arbitrary::arbitrary(size, state)
  let nanosecond = gen_nanosecond().run(size, state)
  match state.next_uint(limit=4) {
    0 => { seconds: any_int64, nanosecond, }
    1 => { seconds: any_int64 / 1_000_000_000L, nanosecond, }
    2 => { seconds: any_int64 / 128L, nanosecond, }
    _ => {
      // The first and last instants that fit Int64 nanoseconds, microseconds
      // and milliseconds, then the calendar, moved by at most 1 ns.
      let (seconds, nanosecond) : (Int64, Int32) = @quickcheck.elements([
        (-9_223_372_037L, 145_224_192),
        (9_223_372_036L, 854_775_807),
        (-9_223_372_036_855L, 224_192_000),
        (9_223_372_036_854L, 775_807_999),
        (-9_223_372_036_854_776L, 192_000_000),
        (9_223_372_036_854_775L, 807_999_999),
        (min_calendar_seconds, 0),
        (max_calendar_seconds, 999_999_999),
      ]).run(size, state)
      let nanosecond = nanosecond +
        @quickcheck.int_range(-1, 1, inclusive=true).run(size, state)
      if nanosecond < 0 {
        { seconds: seconds - 1L, nanosecond: 999_999_999, }
      } else if nanosecond > 999_999_999 {
        { seconds: seconds + 1L, nanosecond: 0, }
      } else {
        { seconds, nanosecond, }
      }
    }
  }
}

///|
impl @quickcheck.Shrink for Instant with fn shrink(self) {
  @quickcheck.Shrink::shrink((self.seconds, self.nanosecond)).map(pair => {
    seconds: pair.0,
    nanosecond: pair.1,
  })
}

///|
impl @quickcheck.Arbitrary for Text with fn arbitrary(size, state) {
  if state.next_uint(limit=4) == 0 {
    return Text(@quickcheck.Arbitrary::arbitrary(size, state))
  }
  let mut text = @quickcheck.elements([
    "2024-02-29", "2024-366", "2020-W53-7", "0000-12", "23:59:59.999999999", "9999-12-31T23:59:59.999999999-23:59",
    "0000-01-01T00:00:00+23:59", "2024-02-29t12:30:45.5z", "P-2147483648Y2147483647M-1D",
    "P306783378W", "-P106751DT23H47M16.854775808S", "P106751DT23H47M16.854775807S",
    "+PT0.0000000001S", "{YYYY}-{MM}-{DD}T{HH}:{mm}:{ss}.{fff}{{}}",
  ]).run(size, state)
  let pieces = [
    "0",
    "9",
    "99999999999999999999",
    "-",
    "+",
    ":",
    ".",
    "T",
    "Z",
    "W",
    "P",
    "Y",
    "M",
    "D",
    "S",
    "{",
    "}",
    " ",
    "\u{0}",
    "\u{663}",
    "\u{1F600}",
    "\u{1F600}".unsafe_substring(start=0, end=1),
    "\u{1F600}".unsafe_substring(start=1, end=2),
  ]
  for _ in 0U..<state.next_uint(limit=4) {
    let len = text.length()
    let start = @quickcheck.int_range(0, len, inclusive=true).run(size, state)
    let removed = @quickcheck.elements([0, 1, 1, len]).run(size, state)
    let inserted = if state.next_uint(limit=3) == 0 {
      ""
    } else {
      @quickcheck.elements(pieces).run(size, state)
    }
    text = text.unsafe_substring(start=0, end=start) +
      inserted +
      text.unsafe_substring(start=(start + removed).min(len), end=len)
  }
  Text(text)
}

///|
impl @quickcheck.Shrink for Text with fn shrink(self) {
  let text = self.0
  let len = text.length()
  Int32(0)
  .until(len)
  .map(i => {
    Text(
      text.unsafe_substring(start=0, end=i) +
      text.unsafe_substring(start=i + 1, end=len),
    )
  })
}

// ─── Independent models ──────────────────────────────────────────────────────

///|
/// Days since 1970-01-01, counted from whole years and months.
fn model_epoch_day(year : Int32, month : Int32, day : Int32) -> Int64 {
  // Shift by whole 400-year cycles so that truncating division acts as floor.
  let cycles = 6_000_000L
  let past = year.to_int64() - 1 + cycles * 400
  let mut days = past * 365 + past / 4 - past / 100 + past / 400
  for m in 1..<month {
    days += model_days_in_month(year, m).to_int64()
  }
  days + day.to_int64() - 1 - 719_162 - cycles * 146_097
}

///|
fn model_unix_seconds(date : WideDate, clock : Clock) -> Int64 {
  model_epoch_day(date.year, date.month, date.day) * 86_400 +
  (clock.hour * 3600 + clock.minute * 60 + clock.second).to_int64()
}

///|
fn fits_int(value : Int64) -> Bool {
  value >= @int.MIN_VALUE.to_int64() && value <= @int.MAX_VALUE.to_int64()
}

///|
/// The exact value as `Int64`, or `None` when it does not fit.
fn exact_int64(value : BigInt) -> Int64? {
  if value < -9_223_372_036_854_775_808N || value > 9_223_372_036_854_775_807N {
    None
  } else {
    Some(value.to_int64())
  }
}

///|
/// The parsed value, or `None` when `parse` raises `TempoError`.
fn[T] accepted(
  parse : (String) -> T raise @tempo.TempoError,
  text : String,
) -> T? {
  Some(parse(text)) catch {
    TempoError(_) => None
  }
}

///|
fn signum(n : Int32) -> Int32 {
  if n < 0 {
    -1
  } else if n > 0 {
    1
  } else {
    0
  }
}

///|
fn assert_valid_date(date : @tempo.Date) -> Unit raise {
  assert_eq(@tempo.Date::new(date.year, date.month, date.day), date)
}

// ─── Calendar ────────────────────────────────────────────────────────────────

///|
test "property: Date and epoch day convert both ways over every Int year" {
  let epoch = @tempo.Date::new(1970, 1, 1)
  check_property((input : WideDate) => {
    let date = input.date()
    let day = model_epoch_day(input.year, input.month, input.day)
    assert_eq(epoch.days_until_i64(date), day)
    for second in [0L, 86_399L] {
      let back = @tempo.DateTime::from_unix_seconds_checked(
        day * 86_400L + second,
      )
      assert_eq(back.map(dt => dt.to_date()), Some(date))
    }
    assert_eq(date.day_of_week().to_int64(), (day % 7L + 3L + 7L) % 7L + 1L)
    [
      ("year Int::min_value", input.year == @int.MIN_VALUE),
      ("year Int::max_value", input.year == @int.MAX_VALUE),
      ("year 0 or before", input.year <= 0),
      ("before the epoch", day < 0L),
      ("leap day", input.month == 2 && input.day == 29),
      (
        "leap day in a century year",
        input.month == 2 && input.day == 29 && input.year % 100 == 0,
      ),
      ("last day of year", input.month == 12 && input.day == 31),
    ]
  })
}

///|
test "property: ordinal and ISO week dates convert both ways" {
  check_property((input : WideDate) => {
    let date = input.date()
    assert_eq(@tempo.Date::from_ordinal(date.year, date.day_of_year()), date)
    let week_year = date.iso_week_year()
    // The ISO week belongs to the year that contains its Thursday.
    let thursday = date.add_days_checked(4 - date.day_of_week())
    if thursday is Some(thursday) {
      assert_eq(week_year, thursday.year)
      assert_eq(date.iso_week(), (thursday.day_of_year() - 1) / 7 + 1)
      assert_eq(
        @tempo.Date::from_iso_week(
          week_year,
          date.iso_week(),
          date.day_of_week(),
        ),
        date,
      )
    }
    [
      ("day 366", date.day_of_year() == 366),
      ("week 53", date.iso_week() == 53),
      ("week year before calendar year", week_year < date.year),
      ("week year after calendar year", week_year > date.year),
    ]
  })
}

///|
test "property: checked Date arithmetic returns None exactly on overflow" {
  let min_day = model_epoch_day(@int.MIN_VALUE, 1, 1)
  let max_day = model_epoch_day(@int.MAX_VALUE, 12, 31)
  check_property((input : (WideDate, Int32)) => {
    let (raw, n) = input
    let date = raw.date()
    let day = model_epoch_day(raw.year, raw.month, raw.day) + n.to_int64()
    let added = date.add_days_checked(n)
    if day >= min_day && day <= max_day {
      assert_eq(added, Some(date.add_days(n)))
      assert_eq(date.days_until_i64(date.add_days(n)), n.to_int64())
      if n != @int.MIN_VALUE {
        assert_eq(date.add_days(n).add_days_checked(-n), Some(date))
      }
    } else {
      assert_eq(added, None)
      assert_valid_date(date.add_days(n))
    }
    fn check_months(
      added : @tempo.Date?,
      wrapped : @tempo.Date,
      months : Int64,
    ) -> Bool raise {
      let total = raw.year.to_int64() * 12L +
        (raw.month - 1).to_int64() +
        months
      let first = @int.MIN_VALUE.to_int64() * 12L
      let last = @int.MAX_VALUE.to_int64() * 12L + 11L
      if total >= first && total <= last {
        assert_eq(added, Some(wrapped))
        assert_eq(
          wrapped.year.to_int64() * 12L + (wrapped.month - 1).to_int64(),
          total,
        )
        let max_day = model_days_in_month(wrapped.year, wrapped.month)
        assert_eq(wrapped.day, raw.day.min(max_day))
        true
      } else {
        assert_eq(added, None)
        assert_valid_date(wrapped)
        false
      }
    }

    let months_fit = check_months(
      date.add_months_checked(n),
      date.add_months(n),
      n.to_int64(),
    )
    let years_fit = check_months(
      date.add_years_checked(n),
      date.add_years(n),
      n.to_int64() * 12L,
    )
    [
      ("days underflow", day < min_day),
      ("days overflow", day > max_day),
      ("months overflow", !months_fit),
      ("years overflow", !years_fit),
      ("negative step in range", n < 0 && added is Some(_)),
      ("month end clamped", months_fit && date.add_months(n).day < raw.day),
      (
        "leap day clamped",
        years_fit && raw.month == 2 && date.add_years(n).day < raw.day,
      ),
    ]
  })
}

///|
test "property: Date::until is undone by add_period" {
  check_property((input : (WideDate, WideDate)) => {
    let (a, b) = (input.0.date(), input.1.date())
    let period = Some(a.until(b)) catch { _ => None }
    match period {
      Some(period) => {
        assert_eq(a.add_period(period), b)
        assert_true(period.months.abs() < 12 && period.days.abs() < 31)
        let sign = signum(b.compare(a))
        for part in [period.years, period.months, period.days] {
          assert_true(part == 0 || signum(part) == sign)
        }
      }
      None => assert_false(fits_int(b.year.to_int64() - a.year.to_int64()))
    }
    [
      ("backward", period is Some(_) && b < a),
      ("backward with days", period is Some({ days, .. }) && days < 0),
      ("year count does not fit", period is None),
      ("from a month end", period is Some(_) && a == a.end_of_month()),
    ]
  })
}

// ─── Unix time and durations ─────────────────────────────────────────────────

///|
test "property: Unix units round-trip every Int64" {
  check_property((n : Int64) => {
    let nanos = @tempo.DateTime::from_unix_nanos(n)
    assert_eq(nanos.to_unix_nanos(), n)
    assert_eq(nanos.to_unix_nanos_checked(), Some(n))
    let micros = @tempo.DateTime::from_unix_micros(n)
    assert_eq(micros.to_unix_micros(), n)
    assert_eq(micros.to_unix_micros_checked(), Some(n))
    let millis = @tempo.DateTime::from_unix_millis(n)
    assert_eq(millis.to_unix_millis(), n)
    assert_eq(millis.to_unix_millis_checked(), Some(n))
    for dt in [nanos, micros, millis] {
      assert_true(dt.time.nanosecond is (0..<1_000_000_000))
    }
    [
      ("epoch", n == 0L),
      ("Int64::min_value", n == @tempo.DateTime::min_unix_nanos()),
      ("Int64::max_value", n == @tempo.DateTime::max_unix_nanos()),
      ("negative with a fraction", n < 0L && n % 1_000_000_000L != 0L),
    ]
  })
}

///|
test "property: checked Unix conversions return None exactly on overflow" {
  check_property((input : Instant) => {
    let { seconds, nanosecond, } = input
    let whole = @tempo.DateTime::from_unix_seconds(seconds)
    assert_valid_date(whole.to_date())
    let in_calendar = seconds >= min_calendar_seconds &&
      seconds <= max_calendar_seconds
    let checked = @tempo.DateTime::from_unix_seconds_checked(seconds)
    assert_eq(checked, if in_calendar { Some(whole) } else { None })
    let mut near_limit = false
    let mut overflows = false
    if in_calendar {
      assert_eq(whole.to_unix_seconds(), seconds)
      let dt = whole.with_nanosecond(nanosecond)
      for
        unit in [
          (1, dt.to_unix_nanos_checked(), dt.to_unix_nanos()),
          (1_000, dt.to_unix_micros_checked(), dt.to_unix_micros()),
          (1_000_000, dt.to_unix_millis_checked(), dt.to_unix_millis()),
        ] {
        let (size, checked, wrapping) = unit
        let exact = BigInt::from_int64(seconds) *
          BigInt::from_int(1_000_000_000 / size) +
          BigInt::from_int(nanosecond / size)
        assert_eq(checked, exact_int64(exact))
        match checked {
          Some(value) => {
            assert_eq(wrapping, value)
            near_limit = near_limit ||
              value == @tempo.DateTime::min_unix_nanos() ||
              value == @tempo.DateTime::max_unix_nanos()
          }
          None => overflows = true
        }
      }
    }
    [
      ("outside the calendar", !in_calendar),
      (
        "first or last second of the calendar",
        seconds == min_calendar_seconds || seconds == max_calendar_seconds,
      ),
      ("a unit overflows", overflows),
      ("a unit is at an Int64 limit", near_limit),
      (
        "before the epoch with a fraction",
        in_calendar && seconds < 0L && nanosecond != 0,
      ),
    ]
  })
}

///|
test "property: DateTime arithmetic agrees with exact nanoseconds" {
  check_property((input : (Instant, Instant, Int64)) => {
    let (first, second, step) = input
    fn build(instant : Instant) -> (@tempo.DateTime, Int64?) raise {
      let { seconds, nanosecond, } = instant
      let dt = @tempo.DateTime::from_unix_seconds(
        seconds.clamp(min=min_calendar_seconds, max=max_calendar_seconds),
      ).with_nanosecond(nanosecond)
      (dt, dt.to_unix_nanos_checked())
    }

    let (a, a_nanos) = build(first)
    let (b, b_nanos) = build(second)
    let d = @tempo.Duration::nanoseconds(step)
    let exact_step = BigInt::from_int64(step)
    let sum = a_nanos.bind(n => exact_int64(BigInt::from_int64(n) + exact_step))
    let less = a_nanos.bind(n => exact_int64(BigInt::from_int64(n) - exact_step))
    assert_eq(a.checked_add(d).map(dt => dt.to_unix_nanos()), sum)
    assert_eq(a.checked_sub(d).map(dt => dt.to_unix_nanos()), less)
    if a_nanos is Some(_) {
      assert_eq(a.add(d).sub(d), a)
      assert_eq(a.sub(d).add(d), a)
    }
    if a.checked_add(d) is Some(moved) {
      assert_eq(moved, a.add(d))
      assert_eq(moved.checked_sub(d), Some(a))
      assert_eq(moved.checked_diff(a), Some(d))
    }
    let diff = match (a_nanos, b_nanos) {
      (Some(a), Some(b)) =>
        exact_int64(BigInt::from_int64(a) - BigInt::from_int64(b))
      _ => None
    }
    assert_eq(a.checked_diff(b).map(d => d.as_nanoseconds()), diff)
    let span = BigInt::from_int64(a.to_unix_seconds() - b.to_unix_seconds()) *
      1_000_000_000N +
      BigInt::from_int(a.time.nanosecond - b.time.nanosecond)
    assert_eq(
      interval(b, a).to_duration_checked().map(d => d.as_nanoseconds()),
      exact_int64(span),
    )
    [
      ("start outside Int64 nanoseconds", a_nanos is None),
      ("add overflows", a_nanos is Some(_) && sum is None),
      ("sub overflows", a_nanos is Some(_) && less is None),
      ("negative step fits", step < 0L && sum is Some(_)),
      (
        "difference overflows",
        a_nanos is Some(_) && b_nanos is Some(_) && diff is None,
      ),
      ("difference fits", diff is Some(_)),
    ]
  })
}

///|
test "property: checked Duration arithmetic returns None exactly on overflow" {
  check_property((input : (Int64, Int64)) => {
    let (a, b) = (BigInt::from_int64(input.0), BigInt::from_int64(input.1))
    let x = @tempo.Duration::nanoseconds(input.0)
    let y = @tempo.Duration::nanoseconds(input.1)
    assert_eq(x + y - y, x)
    let mut overflows = 0
    for
      result in [
        (x.checked_add(y), x + y, a + b),
        (x.checked_sub(y), x - y, a - b),
        (x.checked_multiply(input.1), x.multiply(input.1), a * b),
        (
          @tempo.Duration::checked_microseconds(input.0),
          @tempo.Duration::microseconds(input.0),
          a * 1_000N,
        ),
        (
          @tempo.Duration::checked_seconds(input.0),
          @tempo.Duration::seconds(input.0),
          a * 1_000_000_000N,
        ),
        (
          @tempo.Duration::checked_weeks(input.0),
          @tempo.Duration::weeks(input.0),
          a * 604_800_000_000_000N,
        ),
      ] {
      let (checked, wrapping, exact) = result
      assert_eq(checked.map(d => d.as_nanoseconds()), exact_int64(exact))
      match checked {
        Some(d) => assert_eq(d, wrapping)
        None => overflows += 1
      }
    }
    [
      ("nothing overflows", overflows == 0),
      ("add overflows", x.checked_add(y) is None),
      ("sub overflows", x.checked_sub(y) is None),
      (
        "product at least 2^32 fits",
        x.checked_multiply(input.1) is Some({ nanoseconds, }) &&
        nanoseconds >= 0x1_0000_0000L,
      ),
    ]
  })
}

// ─── Ordering ────────────────────────────────────────────────────────────────

///|
test "property: ordering agrees with epoch order" {
  fn check_order(
    sign : Int32,
    compared : Int32,
    operators : (Bool, Bool, Bool, Bool, Bool),
    helpers : (Bool, Bool),
  ) -> Unit raise {
    assert_eq(signum(compared), sign)
    assert_eq(operators, (sign < 0, sign <= 0, sign == 0, sign >= 0, sign > 0))
    assert_eq(helpers, (sign < 0, sign > 0))
  }

  check_property((input : Neighbors) => {
    let (date_a, clock_a) = input.a
    let (date_b, clock_b) = input.b
    let (a, b) = (
      @tempo.DateTime::new(date_a.date(), clock_a.time()),
      @tempo.DateTime::new(date_b.date(), clock_b.time()),
    )
    let seconds = model_unix_seconds(date_a, clock_a).compare(
      model_unix_seconds(date_b, clock_b),
    )
    let nanos = clock_a.nanosecond.compare(clock_b.nanosecond)
    let sign = signum(if seconds != 0 { seconds } else { nanos })
    check_order(
      sign,
      a.compare(b),
      (a < b, a <= b, a == b, a >= b, a > b),
      (a.is_before(b), a.is_after(b)),
    )
    assert_eq((a.min(b), a.max(b)), if sign <= 0 { (a, b) } else { (b, a) })
    let (d, e) = (a.to_date(), b.to_date())
    let days = model_epoch_day(date_a.year, date_a.month, date_a.day).compare(
      model_epoch_day(date_b.year, date_b.month, date_b.day),
    )
    check_order(
      signum(days),
      d.compare(e),
      (d < e, d <= e, d == e, d >= e, d > e),
      (d.is_before(e), d.is_after(e)),
    )
    let (t, u) = (a.to_time(), b.to_time())
    let epoch = WideDate::{ year: 1970, month: 1, day: 1, }
    let within_day = model_unix_seconds(epoch, clock_a).compare(
      model_unix_seconds(epoch, clock_b),
    )
    check_order(
      signum(if within_day != 0 { within_day } else { nanos }),
      t.compare(u),
      (t < u, t <= u, t == u, t >= u, t > u),
      (t.is_before(u), t.is_after(u)),
    )
    [
      ("equal", sign == 0),
      ("only nanoseconds differ", seconds == 0 && nanos != 0),
      ("same day", days == 0 && seconds != 0),
      ("same year", days != 0 && date_a.year == date_b.year),
      ("only one before year 0", (date_a.year < 0) != (date_b.year < 0)),
    ]
  })
}

// ─── Text and JSON ───────────────────────────────────────────────────────────

///|
test "property: RFC 3339 text round-trips with nanoseconds and offsets" {
  check_property((input : (TextDate, Clock, Offset)) => {
    let (raw_date, raw_clock, Offset(offset)) = input
    let wall = @tempo.DateTime::new(raw_date.date(), raw_clock.time())
    assert_eq(@tempo.DateTime::parse(wall.format()), wall)
    assert_eq(@tempo.DateTime::parse(wall.format_fixed()), wall)
    let sign = if offset < 0 { "-" } else { "+" }
    let hours = (offset.abs() / 60).to_string().pad_start(2, '0')
    let minutes = (offset.abs() % 60).to_string().pad_start(2, '0')
    let zone = if offset == 0 { "Z" } else { "\{sign}\{hours}:\{minutes}" }
    let text = "\{raw_date.date()}T\{raw_clock.time()}\{zone}"
    let parsed = @tempo.FixedOffsetDateTime::parse(text)
    assert_eq(parsed.format(), text)
    assert_eq(parsed.offset_seconds(), offset * 60)
    let utc = parsed.to_utc()
    assert_eq(@tempo.DateTime::parse(text), utc)
    assert_eq(
      utc.to_unix_seconds(),
      wall.to_unix_seconds() - (offset * 60).to_int64(),
    )
    assert_eq(utc.time.nanosecond, raw_clock.nanosecond)
    assert_eq(
      @tempo.FixedOffsetDateTime::from_datetime_and_offset(utc, offset * 60),
      parsed,
    )
    let nanosecond = raw_clock.nanosecond
    [
      ("offset -23:59", offset == -1439),
      ("offset +23:59", offset == 1439),
      ("negative offset under an hour", offset < 0 && offset > -60),
      ("UTC falls on another day", utc.to_date() != wall.to_date()),
      ("UTC falls in another year", utc.date.year != wall.date.year),
      ("year below 1000", raw_date.year < 1000),
      ("whole second", nanosecond == 0),
      ("nine fractional digits", nanosecond % 10 != 0),
      (
        "fraction with leading zeros",
        nanosecond > 0 && nanosecond < 100_000_000,
      ),
    ]
  })
}

///|
test "property: date text parses back exactly in years 0000 to 9999" {
  check_property((input : (WideDate, TextDate)) => {
    let mut accepted_years = 0
    for date in [input.0.date(), input.1.date()] {
      let in_range = date.year >= 0 && date.year <= 9999
      let expected = if in_range { Some(date) } else { None }
      assert_eq(accepted(@tempo.Date::parse, date.format()), expected)
      assert_eq(
        accepted(@tempo.Date::parse_ordinal, date.format_ordinal()),
        expected,
      )
      let month = @tempo.YearMonth::new(date.year, date.month)
      assert_eq(
        accepted(@tempo.YearMonth::parse, month.format()),
        if in_range {
          Some(month)
        } else {
          None
        },
      )
      let week_year = date.iso_week_year()
      assert_eq(
        accepted(@tempo.Date::parse_iso_week, date.format_iso_week()),
        if week_year >= 0 && week_year <= 9999 {
          Some(date)
        } else {
          None
        },
      )
      if in_range {
        accepted_years += 1
      }
    }
    [
      ("expanded year is rejected", accepted_years == 1),
      ("week year -0001", input.1.date().iso_week_year() == -1),
      ("day 366", input.1.date().day_of_year() == 366),
    ]
  })
}

///|
test "property: Duration and Period text round-trips" {
  check_property((input : (Int64, Int32, Int32, Int32)) => {
    let (nanoseconds, years, months, days) = input
    let duration = @tempo.Duration::nanoseconds(nanoseconds)
    assert_eq(@tempo.Duration::parse_iso(duration.format_iso()), duration)
    let period = @tempo.Period::of(years, months, days)
    assert_eq(@tempo.Period::parse(period.format()), period)
    [
      (
        "Int64::min_value nanoseconds",
        nanoseconds == @tempo.DateTime::min_unix_nanos(),
      ),
      (
        "negative under one second",
        nanoseconds < 0L && nanoseconds > -1_000_000_000L,
      ),
      ("zero duration", nanoseconds == 0L),
      ("Int::min_value field", years == @int.MIN_VALUE),
      ("omitted field", years != 0 && months == 0),
      ("mixed signs", years < 0 && days > 0),
    ]
  })
}

///|
fn[T : ToJson + @json.FromJson] reread(value : T) -> T raise {
  @json.from_json(@json.parse(ToJson::to_json(value).stringify()))
}

///|
test "property: JSON round-trips through text" {
  check_property((input : (TextDate, Clock, Int64)) => {
    let (raw_date, raw_clock, nanoseconds) = input
    let date = raw_date.date()
    let time = raw_clock.time()
    let duration = @tempo.Duration::nanoseconds(nanoseconds)
    assert_eq(reread(date), date)
    assert_eq(reread(time), time)
    let dt = @tempo.DateTime::new(date, time)
    assert_eq(reread(dt), dt)
    assert_eq(reread(duration), duration)
    [
      ("leap day", raw_date.month == 2 && raw_date.day == 29),
      ("year 0", raw_date.year == 0),
      ("last nanosecond of a second", raw_clock.nanosecond == 999_999_999),
      ("negative duration", nanoseconds < 0L),
    ]
  })
}

///|
/// Whether `parse` accepts `text`. An accepted value must survive reformatting,
/// and with `exact` the text must already be in the form that `format` writes.
/// An abort ends the test run, and the type of `parse` rules out other errors.
fn[T : Eq + Debug] check_parser(
  parse : (String) -> T raise @tempo.TempoError,
  format : (T) -> String,
  text : String,
  exact~ : Bool = false,
) -> Bool raise {
  match accepted(parse, text) {
    Some(value) => {
      assert_eq(parse(format(value)), value)
      if exact {
        assert_eq(format(value), text)
      }
      true
    }
    None => false
  }
}

///|
test "property: parsers accept only values that survive reformatting" {
  let epoch = @tempo.DateTime::epoch()
  check_property((input : Text) => {
    let text = input.0
    let date = [
      check_parser(@tempo.Date::parse, d => d.format(), text, exact=true),
      check_parser(
        @tempo.Date::parse_ordinal,
        d => d.format_ordinal(),
        text,
        exact=true,
      ),
      check_parser(
        @tempo.Date::parse_iso_week,
        d => d.format_iso_week(),
        text,
        exact=true,
      ),
      check_parser(@tempo.YearMonth::parse, m => m.format(), text, exact=true),
    ].contains(true)
    let time = check_parser(@tempo.Time::parse, t => t.format(), text)
    let fixed = accepted(@tempo.FixedOffsetDateTime::parse, text)
    assert_eq(
      accepted(@tempo.DateTime::parse, text),
      fixed.map(dt => dt.to_utc()),
    )
    let datetime = check_parser(
      @tempo.FixedOffsetDateTime::parse,
      dt => dt.format(),
      text,
    )
    let duration = check_parser(
      @tempo.Duration::parse_iso,
      d => d.format_iso(),
      text,
    )
    let period = check_parser(@tempo.Period::parse, p => p.format(), text)
    let pattern = accepted(p => epoch.format_with(p), text) is Some(_)
    let rejected = !(date || time || datetime || duration || period)
    [
      ("date accepted", date),
      ("time accepted", time),
      ("datetime accepted", datetime),
      ("duration accepted", duration),
      ("period accepted", period),
      ("format pattern with tokens accepted", pattern && text.contains("{")),
      ("mutated input rejected", rejected && text.has_prefix("2024-")),
      (
        "unpaired surrogate",
        text.iter().any(c => c.to_int() is (0xD800..<=0xDFFF)),
      ),
      ("empty", text == ""),
    ]
  })
}
