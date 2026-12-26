// Blackbox tests for brickfrog/tempo public API.

///|
/// Assert that `thunk` raises. Checks error occurrence only, never message
/// content, so tests stay stable when error text changes.
#callsite(autofill(loc))
fn[T] assert_raises(thunk : () -> T raise, loc~ : SourceLoc) -> Unit raise {
  try thunk() |> ignore catch {
    _ => ()
  } noraise {
    _ => fail("expected the expression to raise", loc~)
  }
}

///|
test "Date::new valid" {
  let d = @tempo.Date::new(2024, 3, 15)
  assert_eq(d.year, 2024)
  assert_eq(d.month, 3)
  assert_eq(d.day, 15)
}

///|
test "Date::new leap day" {
  let d = @tempo.Date::new(2000, 2, 29)
  assert_eq(d.day, 29)
}

///|
test "Date::new non-leap day 28 ok" {
  let d = @tempo.Date::new(2001, 2, 28)
  assert_eq(d.day, 28)
}

///|
test "Date::new invalid month" {
  assert_raises(() => @tempo.Date::new(2024, 13, 1))
}

///|
test "Date::new invalid day" {
  assert_raises(() => @tempo.Date::new(2024, 2, 30))
}

///|
test "Date::new non-leap Feb 29 invalid" {
  assert_raises(() => @tempo.Date::new(2001, 2, 29))
}

///|
test "Date::add_days forward" {
  let d = @tempo.Date::new(2024, 3, 15)
  let d2 = d.add_days(10)
  assert_eq(d2.year, 2024)
  assert_eq(d2.month, 3)
  assert_eq(d2.day, 25)
}

///|
test "Date::add_days backward" {
  let d = @tempo.Date::new(2024, 3, 15)
  let d2 = d.add_days(-14)
  assert_eq(d2.month, 3)
  assert_eq(d2.day, 1)
}

///|
test "Date::add_days crosses month" {
  let d = @tempo.Date::new(2024, 1, 31)
  let d2 = d.add_days(1)
  assert_eq(d2.month, 2)
  assert_eq(d2.day, 1)
}

///|
test "Date::add_days leap day" {
  let d = @tempo.Date::new(2024, 2, 28)
  let d2 = d.add_days(1)
  assert_eq(d2.month, 2)
  assert_eq(d2.day, 29)
}

///|
test "Date::add_days clamps leap day after wrapping across either year limit" {
  let last = @tempo.Date::new(@int.MAX_VALUE, 12, 31)
  let first = @tempo.Date::new(@int.MIN_VALUE, 1, 1)
  // In the unbounded calendar these reach February 29 in 2147483796 and -2147483796.
  assert_eq(last.add_days(54_116), @tempo.Date::new(-2_147_483_500, 2, 28))
  assert_eq(first.add_days(-53_997), @tempo.Date::new(2_147_483_500, 2, 28))
  assert_eq(last.add_days_checked(54_116), None)
  assert_eq(first.add_days_checked(-53_997), None)
}

///|
test "Date::add_months clamps end of month" {
  assert_eq(
    @tempo.Date::new(2023, 1, 31).add_months(1),
    @tempo.Date::new(2023, 2, 28),
  )
  assert_eq(
    @tempo.Date::new(2024, 1, 31).add_months(1),
    @tempo.Date::new(2024, 2, 29),
  )
  assert_eq(
    @tempo.Date::new(2024, 3, 31).add_months(1),
    @tempo.Date::new(2024, 4, 30),
  )
}

///|
test "Date::add_months preserves valid target day" {
  assert_eq(
    @tempo.Date::new(2024, 1, 31).add_months(2),
    @tempo.Date::new(2024, 3, 31),
  )
  assert_eq(
    @tempo.Date::new(2024, 2, 28).add_months(1),
    @tempo.Date::new(2024, 3, 28),
  )
  assert_eq(
    @tempo.Date::new(2024, 1, 31).add_months(12),
    @tempo.Date::new(2025, 1, 31),
  )
}

///|
test "Date::add_months wraps years and handles negatives" {
  assert_eq(
    @tempo.Date::new(2024, 12, 10).add_months(1),
    @tempo.Date::new(2025, 1, 10),
  )
  assert_eq(
    @tempo.Date::new(2024, 3, 15).add_months(-1),
    @tempo.Date::new(2024, 2, 15),
  )
  assert_eq(
    @tempo.Date::new(2024, 3, 31).add_months(-1),
    @tempo.Date::new(2024, 2, 29),
  )
  assert_eq(
    @tempo.Date::new(2024, 1, 10).add_months(-1),
    @tempo.Date::new(2023, 12, 10),
  )
  assert_eq(
    @tempo.Date::new(2024, 1, 31).add_months(25),
    @tempo.Date::new(2026, 2, 28),
  )
}

///|
test "Date::add_years clamps leap day" {
  assert_eq(
    @tempo.Date::new(2024, 2, 29).add_years(1),
    @tempo.Date::new(2025, 2, 28),
  )
  assert_eq(
    @tempo.Date::new(2024, 2, 29).add_years(4),
    @tempo.Date::new(2028, 2, 29),
  )
}

///|
test "Date::add_years handles negative and normal dates" {
  assert_eq(
    @tempo.Date::new(2024, 2, 29).add_years(-1),
    @tempo.Date::new(2023, 2, 28),
  )
  assert_eq(
    @tempo.Date::new(2024, 3, 15).add_years(1),
    @tempo.Date::new(2025, 3, 15),
  )
}

///|
test "Date::add_years avoids Int month overflow" {
  assert_eq(
    @tempo.Date::new(2024, 1, 1).add_years(178_956_971),
    @tempo.Date::new(178958995, 1, 1),
  )
}

///|
test "Period stores calendar fields structurally" {
  let p = @tempo.Period::of(0, 15, 0)
  assert_eq(p.years, 0)
  assert_eq(p.months, 15)
  assert_eq(p.days, 0)
  assert_eq(p.years(), 0)
  assert_eq(p.months(), 15)
  assert_eq(p.days(), 0)
  assert_eq(@tempo.Period::of_years(2), @tempo.Period::of(2, 0, 0))
  assert_eq(@tempo.Period::of_months(15), p)
  assert_eq(@tempo.Period::of_days(30), @tempo.Period::of(0, 0, 30))
  assert_eq(@tempo.Period::zero(), @tempo.Period::of(0, 0, 0))
  assert_eq(@tempo.Period::of(0, 15, 0) == @tempo.Period::of(1, 3, 0), false)
}

///|
test "Period normalization rolls months only" {
  assert_eq(
    @tempo.Period::of(1, 15, 0).normalized(),
    @tempo.Period::of(2, 3, 0),
  )
  assert_eq(
    @tempo.Period::of(0, 15, 5).normalized(),
    @tempo.Period::of(1, 3, 5),
  )
  assert_eq(
    @tempo.Period::of(1, -25, 0).normalized(),
    @tempo.Period::of(-1, -1, 0),
  )
  assert_eq(@tempo.Period::of(2, 3, 5).to_total_months(), 27L)
}

///|
test "Period normalization raises on Int overflow" {
  assert_raises(() => {
    @tempo.Period::of(@int.MAX_VALUE, @int.MAX_VALUE, 0).normalized()
  })
  assert_raises(() => {
    @tempo.Period::of(@int.MIN_VALUE, @int.MIN_VALUE, 0).normalized()
  })
}

///|
test "Period field arithmetic is checked and non-normalizing" {
  assert_eq(
    @tempo.Period::of(1, 15, 3).plus(@tempo.Period::of(2, -5, 7)),
    @tempo.Period::of(3, 10, 10),
  )
  assert_eq(
    @tempo.Period::of(1, 15, 3).minus(@tempo.Period::of(2, -5, 7)),
    @tempo.Period::of(-1, 20, -4),
  )
  assert_eq(@tempo.Period::of(1, -2, 3).negated(), @tempo.Period::of(-1, 2, -3))
  assert_eq(@tempo.Period::zero().is_zero(), true)
  assert_eq(@tempo.Period::of(0, 0, 1).is_zero(), false)
  assert_raises(() => {
    @tempo.Period::of(@int.MAX_VALUE, 0, 0).plus(@tempo.Period::of(1, 0, 0))
  })
  assert_raises(() => @tempo.Period::of(@int.MIN_VALUE, 0, 0).negated())
}

///|
test "Period of_weeks stores checked days" {
  assert_eq(@tempo.Period::of_weeks(2), @tempo.Period::of(0, 0, 14))
  assert_raises(() => @tempo.Period::of_weeks(@int.MAX_VALUE))
}

///|
test "Date::add_period applies months before days" {
  assert_eq(
    @tempo.Date::new(2024, 1, 31).add_period(@tempo.Period::of(0, 1, 0)),
    @tempo.Date::new(2024, 2, 29),
  )
  assert_eq(
    @tempo.Date::new(2024, 1, 31).add_period(@tempo.Period::of(0, 0, 30)),
    @tempo.Date::new(2024, 3, 1),
  )
  assert_eq(
    @tempo.Date::new(2024, 2, 29).add_period(@tempo.Period::of(0, 13, 0)),
    @tempo.Date::new(2025, 3, 29),
  )
  assert_eq(
    @tempo.Date::new(2024, 1, 31).add_period(@tempo.Period::of(1, 1, 1)),
    @tempo.Date::new(2025, 3, 1),
  )
}

///|
test "Date::add_period raises on date overflow" {
  assert_raises(() => {
    @tempo.Date::new(@int.MAX_VALUE, 12, 31).add_period(
      @tempo.Period::of_months(1),
    )
  })
  assert_raises(() => {
    @tempo.Date::new(@int.MIN_VALUE, 1, 1).add_period(
      @tempo.Period::of_months(-1),
    )
  })
  assert_raises(() => {
    @tempo.Date::new(@int.MAX_VALUE, 12, 31).add_period(
      @tempo.Period::of_days(1),
    )
  })
}

///|
test "Date checked arithmetic returns None on year overflow" {
  assert_true(
    @tempo.Date::new(2024, 1, 31).add_months_checked(1) ==
    Some(@tempo.Date::new(2024, 2, 29)),
  )
  assert_true(
    @tempo.Date::new(2024, 2, 29).add_years_checked(1) ==
    Some(@tempo.Date::new(2025, 2, 28)),
  )
  assert_true(
    @tempo.Date::new(2024, 1, 31).add_days_checked(1) ==
    Some(@tempo.Date::new(2024, 2, 1)),
  )
  assert_true(
    @tempo.Date::new(@int.MAX_VALUE, 12, 31).add_days_checked(1) is None,
  )
  assert_true(
    @tempo.Date::new(@int.MIN_VALUE, 1, 1).add_days_checked(-1) is None,
  )
  assert_true(
    @tempo.Date::new(@int.MAX_VALUE, 12, 31).add_months_checked(1) is None,
  )
  assert_true(
    @tempo.Date::new(@int.MIN_VALUE, 1, 1).add_months_checked(-1) is None,
  )
  assert_true(
    @tempo.Date::new(@int.MAX_VALUE, 1, 1).add_years_checked(1) is None,
  )
  assert_true(
    @tempo.Date::new(@int.MIN_VALUE, 1, 1).add_years_checked(-1) is None,
  )
}

///|
test "Date::until returns round-tripping Periods" {
  let forward = @tempo.Date::new(2024, 1, 31)
  let forward_end = @tempo.Date::new(2024, 3, 30)
  let forward_period = forward.until(forward_end)
  assert_eq(forward.add_period(forward_period), forward_end)
  assert_eq(forward_period, @tempo.Period::of(0, 1, 30))
  let backward_clamp = @tempo.Date::new(2023, 3, 30)
  let backward_clamp_end = @tempo.Date::new(2023, 2, 28)
  let backward_clamp_period = backward_clamp.until(backward_clamp_end)
  assert_eq(
    backward_clamp.add_period(backward_clamp_period),
    backward_clamp_end,
  )
  assert_eq(backward_clamp_period, @tempo.Period::of(0, -1, 0))
  let backward_leap_clamp = @tempo.Date::new(2024, 3, 30)
  let backward_leap_clamp_end = @tempo.Date::new(2024, 1, 31)
  let backward_leap_clamp_period = backward_leap_clamp.until(
    backward_leap_clamp_end,
  )
  assert_eq(
    backward_leap_clamp.add_period(backward_leap_clamp_period),
    backward_leap_clamp_end,
  )
  assert_eq(backward_leap_clamp_period, @tempo.Period::of(0, -1, -29))
  let forward_clamp = @tempo.Date::new(2024, 1, 31)
  let forward_clamp_end = @tempo.Date::new(2024, 3, 1)
  let forward_clamp_period = forward_clamp.until(forward_clamp_end)
  assert_eq(forward_clamp.add_period(forward_clamp_period), forward_clamp_end)
  assert_eq(forward_clamp_period, @tempo.Period::of(0, 1, 1))
  let negative_non_clamp = @tempo.Date::new(2024, 5, 15)
  let negative_non_clamp_end = @tempo.Date::new(2024, 3, 10)
  let negative_non_clamp_period = negative_non_clamp.until(
    negative_non_clamp_end,
  )
  assert_eq(
    negative_non_clamp.add_period(negative_non_clamp_period),
    negative_non_clamp_end,
  )
  assert_eq(negative_non_clamp_period, @tempo.Period::of(0, -2, -5))
}

///|
test "Date::until raises when Period fields cannot represent distance" {
  assert_raises(() => {
    @tempo.Date::new(@int.MIN_VALUE, 1, 1).until(
      @tempo.Date::new(@int.MAX_VALUE, 12, 31),
    )
  })
  assert_raises(() => {
    @tempo.Date::new(@int.MAX_VALUE, 12, 31).until(
      @tempo.Date::new(@int.MIN_VALUE, 1, 1),
    )
  })
}

///|
test "Period format parse round-trips date components" {
  assert_eq(@tempo.Period::of(1, 2, 3).format(), "P1Y2M3D")
  assert_eq(@tempo.Period::zero().format(), "P0D")
  assert_eq(@tempo.Period::of(-1, -2, -3).format(), "P-1Y-2M-3D")
  let values = [
    @tempo.Period::zero(),
    @tempo.Period::of(1, 2, 3),
    @tempo.Period::of(-1, -2, -3),
    @tempo.Period::of(0, 15, 0),
    @tempo.Period::of(0, 0, -14),
  ]
  for p in values {
    assert_eq(@tempo.Period::parse(p.format()), p)
  }
  assert_eq(@tempo.Period::parse("P2W"), @tempo.Period::of(0, 0, 14))
  assert_eq(@tempo.Period::parse("P-2W"), @tempo.Period::of(0, 0, -14))
  assert_raises(() => @tempo.Period::parse("P1YT2H"))
  assert_raises(() => @tempo.Period::parse("PT2H"))
  inspect(@tempo.Period::of(1, 2, 3), content="P1Y2M3D")
}

///|
test "Period::parse rejects invalid grammar and component overflow" {
  for
    input in [
      "", "1Y", "P", "P+", "P1", "P1X", "PZ", "P1Y2Y", "P1M2M", "P1D2D", "P1D2M",
      "P1M2Y", "P1W2D", "P1D2W", "P1WT", "P1Y2W", "P2147483648Y", "P-2147483649D",
      "P306783379W",
    ] {
    assert_raises(() => @tempo.Period::parse(input))
  }
  assert_eq(
    @tempo.Period::parse("P+2147483647Y-2147483648D"),
    @tempo.Period::of(@int.MAX_VALUE, 0, @int.MIN_VALUE),
  )
}

///|
test "Period is a hash collection key" {
  let values : Map[@tempo.Period, String] = Map([])
  values.set(@tempo.Period::of(0, 15, 0), "fifteen months")
  values.set(@tempo.Period::of(1, 3, 0), "one year three months")
  assert_true(values.get(@tempo.Period::of(0, 15, 0)) == Some("fifteen months"))
  assert_true(
    values.get(@tempo.Period::of(1, 3, 0)) == Some("one year three months"),
  )
}

///|
test "Date::with field updaters" {
  let d = @tempo.Date::new(2024, 3, 15)
  assert_eq(d.with_day(1), @tempo.Date::new(2024, 3, 1))
  assert_eq(d.with_month(12), @tempo.Date::new(2024, 12, 15))
  assert_eq(d.with_year(2025), @tempo.Date::new(2025, 3, 15))
}

///|
test "Date::with field updaters reject invalid dates" {
  assert_raises(() => @tempo.Date::new(2024, 2, 29).with_year(2023))
  assert_raises(() => @tempo.Date::new(2024, 1, 31).with_month(2))
  assert_raises(() => @tempo.Date::new(2024, 3, 15).with_day(32))
}

///|
test "Date boundary adjusters for month ends" {
  assert_eq(
    @tempo.Date::new(2024, 2, 10).end_of_month(),
    @tempo.Date::new(2024, 2, 29),
  )
  assert_eq(
    @tempo.Date::new(2023, 2, 10).end_of_month(),
    @tempo.Date::new(2023, 2, 28),
  )
  assert_eq(
    @tempo.Date::new(2024, 4, 15).end_of_month(),
    @tempo.Date::new(2024, 4, 30),
  )
  assert_eq(
    @tempo.Date::new(2024, 7, 9).end_of_month(),
    @tempo.Date::new(2024, 7, 31),
  )
}

///|
test "Date boundary adjusters for month and year starts" {
  assert_eq(
    @tempo.Date::new(2024, 4, 15).start_of_month(),
    @tempo.Date::new(2024, 4, 1),
  )
  assert_eq(
    @tempo.Date::new(2024, 7, 9).start_of_year(),
    @tempo.Date::new(2024, 1, 1),
  )
  assert_eq(
    @tempo.Date::new(2024, 7, 9).end_of_year(),
    @tempo.Date::new(2024, 12, 31),
  )
}

///|
test "Date quarter boundary accessors" {
  assert_eq(@tempo.Date::new(2024, 3, 31).quarter(), 1)
  assert_eq(@tempo.Date::new(2024, 4, 1).quarter(), 2)
  assert_eq(@tempo.Date::new(2024, 7, 1).quarter(), 3)
  assert_eq(@tempo.Date::new(2024, 10, 1).quarter(), 4)
}

///|
test "Date days_in_year and is_leap accessors" {
  assert_eq(@tempo.Date::new(2024, 1, 1).days_in_year(), 366)
  assert_eq(@tempo.Date::new(2023, 1, 1).days_in_year(), 365)
  assert_eq(@tempo.Date::new(2024, 1, 1).is_leap(), true)
  assert_eq(@tempo.Date::new(1900, 1, 1).is_leap(), false)
  assert_eq(@tempo.Date::new(2000, 1, 1).is_leap(), true)
}

///|
test "Date quarter boundary adjusters" {
  assert_eq(
    @tempo.Date::new(2024, 2, 10).start_of_quarter(),
    @tempo.Date::new(2024, 1, 1),
  )
  assert_eq(
    @tempo.Date::new(2024, 2, 10).end_of_quarter(),
    @tempo.Date::new(2024, 3, 31),
  )
  assert_eq(
    @tempo.Date::new(2024, 5, 15).start_of_quarter(),
    @tempo.Date::new(2024, 4, 1),
  )
  assert_eq(
    @tempo.Date::new(2024, 5, 15).end_of_quarter(),
    @tempo.Date::new(2024, 6, 30),
  )
  assert_eq(
    @tempo.Date::new(2024, 8, 20).start_of_quarter(),
    @tempo.Date::new(2024, 7, 1),
  )
  assert_eq(
    @tempo.Date::new(2024, 8, 20).end_of_quarter(),
    @tempo.Date::new(2024, 9, 30),
  )
  assert_eq(
    @tempo.Date::new(2024, 11, 30).start_of_quarter(),
    @tempo.Date::new(2024, 10, 1),
  )
  assert_eq(
    @tempo.Date::new(2024, 11, 30).end_of_quarter(),
    @tempo.Date::new(2024, 12, 31),
  )
}

///|
test "DateTime boundary adjusters preserve time of day" {
  let dt = @tempo.DateTime::parse("2024-03-15T14:30:00Z")
  assert_eq(dt.start_of_month().format(), "2024-03-01T14:30:00Z")
  assert_eq(dt.end_of_month().format(), "2024-03-31T14:30:00Z")
  assert_eq(dt.start_of_year().format(), "2024-01-01T14:30:00Z")
  assert_eq(dt.end_of_year().format(), "2024-12-31T14:30:00Z")
}

///|
test "DateTime day boundary adjusters set time of day" {
  let dt = @tempo.DateTime::parse("2024-03-15T14:31:43.125Z")
  assert_eq(dt.start_of_day().format(), "2024-03-15T00:00:00Z")
  assert_eq(dt.end_of_day().format(), "2024-03-15T23:59:59.999999999Z")
  assert_eq(dt.start_of_day().date, dt.date)
  assert_eq(dt.end_of_day().date, dt.date)
}

///|
test "DateTime truncate_to floors to unit boundary" {
  let dt = @tempo.DateTime::parse("2024-03-15T14:31:43.125Z")
  assert_eq(dt.truncate_to(@tempo.Second).format(), "2024-03-15T14:31:43Z")
  assert_eq(dt.truncate_to(@tempo.Minute).format(), "2024-03-15T14:31:00Z")
  assert_eq(dt.truncate_to(@tempo.Hour).format(), "2024-03-15T14:00:00Z")
  assert_eq(dt.truncate_to(@tempo.Day), dt.start_of_day())
  assert_eq(dt.truncate_to(@tempo.Hour).date, dt.date)
}

///|
test "DateTime truncate_to day is calendar anchored for far future dates" {
  let dt = @tempo.DateTime::parse("3000-01-01T14:31:43.125Z")
  assert_eq(dt.truncate_to(@tempo.Day).format(), "3000-01-01T00:00:00Z")
  assert_eq(dt.truncate_to(@tempo.Hour).format(), "3000-01-01T14:00:00Z")
}

///|
test "DateTime::round_to second distinguishes exact boundaries and ties" {
  let base = @tempo.DateTime::parse("1969-12-31T23:59:59Z")
  let next = @tempo.DateTime::epoch()
  assert_eq(base.round_to(@tempo.Second, @tempo.Ceil), base)
  assert_eq(base.with_nanosecond(1).round_to(@tempo.Second, @tempo.Ceil), next)
  assert_eq(
    base.with_nanosecond(499_999_999).round_to(@tempo.Second, @tempo.HalfExpand),
    base,
  )
  assert_eq(
    base.with_nanosecond(500_000_000).round_to(@tempo.Second, @tempo.HalfExpand),
    next,
  )
  assert_eq(
    base.with_nanosecond(999_999_999).round_to(@tempo.Second, @tempo.Floor),
    base,
  )
}

///|
test "DateTime::round_to hour modes" {
  assert_eq(
    @tempo.DateTime::parse("2024-03-15T14:30:00Z")
    .round_to(@tempo.Hour, @tempo.HalfExpand)
    .format(),
    "2024-03-15T15:00:00Z",
  )
  assert_eq(
    @tempo.DateTime::parse("2024-03-15T14:29:59.999999999Z")
    .round_to(@tempo.Hour, @tempo.HalfExpand)
    .format(),
    "2024-03-15T14:00:00Z",
  )
  assert_eq(
    @tempo.DateTime::parse("2024-03-15T14:31:00Z")
    .round_to(@tempo.Hour, @tempo.HalfExpand)
    .format(),
    "2024-03-15T15:00:00Z",
  )
  assert_eq(
    @tempo.DateTime::parse("2024-03-15T14:59:00Z")
    .round_to(@tempo.Hour, @tempo.Floor)
    .format(),
    "2024-03-15T14:00:00Z",
  )
  assert_eq(
    @tempo.DateTime::parse("2024-03-15T14:00:00Z")
    .round_to(@tempo.Hour, @tempo.Ceil)
    .format(),
    "2024-03-15T14:00:00Z",
  )
  assert_eq(
    @tempo.DateTime::parse("2024-03-15T14:01:00Z")
    .round_to(@tempo.Hour, @tempo.Ceil)
    .format(),
    "2024-03-15T15:00:00Z",
  )
}

///|
test "DateTime::round_to minute half expand" {
  assert_eq(
    @tempo.DateTime::parse("2024-03-15T14:31:29Z")
    .round_to(@tempo.Minute, @tempo.HalfExpand)
    .format(),
    "2024-03-15T14:31:00Z",
  )
  assert_eq(
    @tempo.DateTime::parse("2024-03-15T14:31:30Z")
    .round_to(@tempo.Minute, @tempo.HalfExpand)
    .format(),
    "2024-03-15T14:32:00Z",
  )
}

///|
test "DateTime::round_to day half expand carries date" {
  assert_eq(
    @tempo.DateTime::parse("2024-03-15T11:59:59Z")
    .round_to(@tempo.Day, @tempo.HalfExpand)
    .format(),
    "2024-03-15T00:00:00Z",
  )
  assert_eq(
    @tempo.DateTime::parse("2024-03-15T12:00:00Z")
    .round_to(@tempo.Day, @tempo.HalfExpand)
    .format(),
    "2024-03-16T00:00:00Z",
  )
}

///|
test "DateTime::round_to ceil carries across day and month" {
  assert_eq(
    @tempo.DateTime::parse("2024-03-15T23:30:00Z")
    .round_to(@tempo.Hour, @tempo.Ceil)
    .format(),
    "2024-03-16T00:00:00Z",
  )
  assert_eq(
    @tempo.DateTime::parse("2024-02-29T23:30:00Z")
    .round_to(@tempo.Hour, @tempo.Ceil)
    .format(),
    "2024-03-01T00:00:00Z",
  )
}

///|
test "DateTime::round_to far future avoids epoch nanos overflow" {
  assert_eq(
    @tempo.DateTime::parse("3000-01-01T14:31:30Z")
    .round_to(@tempo.Minute, @tempo.HalfExpand)
    .format(),
    "3000-01-01T14:32:00Z",
  )
  assert_eq(
    @tempo.DateTime::parse("3000-01-01T23:30:00Z")
    .round_to(@tempo.Hour, @tempo.Ceil)
    .format(),
    "3000-01-02T00:00:00Z",
  )
}

///|
test "RoundMode Show output" {
  inspect(@tempo.HalfExpand, content="HalfExpand")
}

///|
test "DateTime accessors and component updaters" {
  let date = @tempo.Date::new(2024, 3, 15)
  let time = @tempo.Time::new(12, 34, 56, 789)
  let dt = @tempo.DateTime::new(date, time)
  assert_eq(dt.to_date(), date)
  assert_eq(dt.to_time(), time)
  assert_eq(
    dt.with_date(@tempo.Date::new(2025, 1, 2)),
    @tempo.DateTime::new(@tempo.Date::new(2025, 1, 2), time),
  )
  assert_eq(
    dt.with_time(@tempo.Time::new(1, 2, 3, 4)),
    @tempo.DateTime::new(date, @tempo.Time::new(1, 2, 3, 4)),
  )
}

///|
test "DateTime scalar updaters delegate to date and time" {
  let dt = @tempo.DateTime::parse("2024-03-15T12:34:56.000000789Z")
  assert_eq(dt.with_day(1).format(), "2024-03-01T12:34:56.000000789Z")
  assert_eq(dt.with_hour(1).format(), "2024-03-15T01:34:56.000000789Z")
  assert_eq(dt.with_month(12).date, @tempo.Date::new(2024, 12, 15))
  assert_eq(dt.with_minute(2).time, @tempo.Time::new(12, 2, 56, 789))
  assert_eq(dt.with_second(3).time, @tempo.Time::new(12, 34, 3, 789))
  assert_eq(dt.with_nanosecond(4).time, @tempo.Time::new(12, 34, 56, 4))
  assert_eq(dt.with_year(2025).date, @tempo.Date::new(2025, 3, 15))
}

///|
test "DateTime scalar updaters reject invalid delegated fields" {
  let dt = @tempo.DateTime::parse("2024-02-15T12:34:56Z")
  assert_raises(() => dt.with_day(31))
}

///|
test "Date::day_of_week ISO" {
  // 1970-01-01 Thursday; 2024-01-01 Monday; 2024-03-15 Friday
  assert_eq(@tempo.Date::new(1970, 1, 1).day_of_week(), 4)
  assert_eq(@tempo.Date::new(2024, 1, 1).day_of_week(), 1)
  assert_eq(@tempo.Date::new(2024, 3, 15).day_of_week(), 5)
  assert_eq(@tempo.Date::new(2024, 3, 17).day_of_week(), 7)
}

///|
test "Date ISO week-date accessors and format boundary cases" {
  let new_year_monday = @tempo.Date::new(2024, 1, 1)
  assert_eq(new_year_monday.iso_week_year(), 2024)
  assert_eq(new_year_monday.iso_week(), 1)
  assert_eq(new_year_monday.format_iso_week(), "2024-W01-1")
  let prior_week_year = @tempo.Date::new(2021, 1, 1)
  assert_eq(prior_week_year.iso_week_year(), 2020)
  assert_eq(prior_week_year.iso_week(), 53)
  assert_eq(prior_week_year.format_iso_week(), "2020-W53-5")
  let prior_week_year_sunday = @tempo.Date::new(2023, 1, 1)
  assert_eq(prior_week_year_sunday.iso_week_year(), 2022)
  assert_eq(prior_week_year_sunday.iso_week(), 52)
  assert_eq(prior_week_year_sunday.format_iso_week(), "2022-W52-7")
  let next_week_year = @tempo.Date::new(2024, 12, 30)
  assert_eq(next_week_year.iso_week_year(), 2025)
  assert_eq(next_week_year.iso_week(), 1)
  assert_eq(next_week_year.format_iso_week(), "2025-W01-1")
  let week_53_end = @tempo.Date::new(2026, 12, 31)
  assert_eq(week_53_end.iso_week_year(), 2026)
  assert_eq(week_53_end.iso_week(), 53)
  assert_eq(week_53_end.format_iso_week(), "2026-W53-4")
  assert_eq(@tempo.Date::new(2027, 1, 1).format_iso_week(), "2026-W53-5")
  let large_next_week_year = @tempo.Date::new(5_999_990, 12, 31)
  assert_eq(large_next_week_year.iso_week_year(), 5_999_991)
  assert_eq(large_next_week_year.iso_week(), 1)
  assert_eq(large_next_week_year.format_iso_week(), "5999991-W01-1")
  assert_eq(
    @tempo.Date::new(@int.MAX_VALUE, 12, 31).format_iso_week(),
    "2147483648-W01-2",
  )
}

///|
test "Date::from_iso_week known ISO week dates" {
  assert_eq(
    @tempo.Date::from_iso_week(2024, 1, 1),
    @tempo.Date::new(2024, 1, 1),
  )
  assert_eq(
    @tempo.Date::from_iso_week(2020, 53, 5),
    @tempo.Date::new(2021, 1, 1),
  )
  assert_eq(
    @tempo.Date::from_iso_week(2025, 1, 1),
    @tempo.Date::new(2024, 12, 30),
  )
  assert_eq(
    @tempo.Date::from_iso_week(2026, 53, 4),
    @tempo.Date::new(2026, 12, 31),
  )
  assert_eq(
    @tempo.Date::from_iso_week(2024, 21, 3),
    @tempo.Date::new(2024, 5, 22),
  )
}

///|
test "Date::from_iso_week round-trips boundary dates" {
  let d = @tempo.Date::new(2015, 12, 31)
  assert_eq(
    @tempo.Date::from_iso_week(
      d.iso_week_year(),
      d.iso_week(),
      d.weekday().number_from_monday(),
    ),
    d,
  )
  let d = @tempo.Date::new(2016, 1, 1)
  assert_eq(
    @tempo.Date::from_iso_week(
      d.iso_week_year(),
      d.iso_week(),
      d.weekday().number_from_monday(),
    ),
    d,
  )
  let d = @tempo.Date::new(2024, 1, 1)
  assert_eq(
    @tempo.Date::from_iso_week(
      d.iso_week_year(),
      d.iso_week(),
      d.weekday().number_from_monday(),
    ),
    d,
  )
  let d = @tempo.Date::new(2024, 12, 30)
  assert_eq(
    @tempo.Date::from_iso_week(
      d.iso_week_year(),
      d.iso_week(),
      d.weekday().number_from_monday(),
    ),
    d,
  )
  let d = @tempo.Date::new(2026, 12, 31)
  assert_eq(
    @tempo.Date::from_iso_week(
      d.iso_week_year(),
      d.iso_week(),
      d.weekday().number_from_monday(),
    ),
    d,
  )
}

///|
test "Date::from_iso_week rejects invalid week and weekday" {
  assert_raises(() => @tempo.Date::from_iso_week(2021, 53, 1))
  assert_raises(() => @tempo.Date::from_iso_week(2024, 53, 1))
  assert_raises(() => @tempo.Date::from_iso_week(2024, 0, 1))
  assert_raises(() => @tempo.Date::from_iso_week(2024, 54, 1))
  assert_raises(() => @tempo.Date::from_iso_week(2024, 1, 0))
  assert_raises(() => @tempo.Date::from_iso_week(2024, 1, 8))
}

///|
test "Date::from_iso_week raises on residual Int year overflow" {
  assert_raises(() => @tempo.Date::from_iso_week(@int.MIN_VALUE, 1, 1))
}

///|
test "Date::parse_iso_week valid and round-trips" {
  assert_eq(
    @tempo.Date::parse_iso_week("2020-W53-5"),
    @tempo.Date::new(2021, 1, 1),
  )
  let new_year_monday = @tempo.Date::new(2024, 1, 1)
  assert_eq(
    @tempo.Date::parse_iso_week(new_year_monday.format_iso_week()),
    new_year_monday,
  )
  let prior_week_year = @tempo.Date::new(2021, 1, 1)
  assert_eq(
    @tempo.Date::parse_iso_week(prior_week_year.format_iso_week()),
    prior_week_year,
  )
  let week_53_end = @tempo.Date::new(2026, 12, 31)
  assert_eq(
    @tempo.Date::parse_iso_week(week_53_end.format_iso_week()),
    week_53_end,
  )
}

///|
test "Date::parse_iso_week rejects malformed and out-of-range input" {
  assert_raises(() => @tempo.Date::parse_iso_week("2024-W54-1"))
  assert_raises(() => @tempo.Date::parse_iso_week("2024-01-1"))
  assert_raises(() => @tempo.Date::parse_iso_week("2024-W1-1"))
  assert_raises(() => @tempo.Date::parse_iso_week("2024-W01"))
  assert_raises(() => @tempo.Date::parse_iso_week("2024-W01-8"))
  assert_raises(() => @tempo.Date::parse_iso_week("2024-W01-1Z"))
}

///|
test "Weekday conversion helpers" {
  assert_true(@tempo.Weekday::from_int(1) == Some(@tempo.Monday))
  assert_eq(@tempo.Monday.to_int(), 1)
  assert_true(@tempo.Weekday::from_int(2) == Some(@tempo.Tuesday))
  assert_eq(@tempo.Tuesday.to_int(), 2)
  assert_true(@tempo.Weekday::from_int(3) == Some(@tempo.Wednesday))
  assert_eq(@tempo.Wednesday.to_int(), 3)
  assert_true(@tempo.Weekday::from_int(4) == Some(@tempo.Thursday))
  assert_eq(@tempo.Thursday.to_int(), 4)
  assert_true(@tempo.Weekday::from_int(5) == Some(@tempo.Friday))
  assert_eq(@tempo.Friday.to_int(), 5)
  assert_true(@tempo.Weekday::from_int(6) == Some(@tempo.Saturday))
  assert_eq(@tempo.Saturday.to_int(), 6)
  assert_true(@tempo.Weekday::from_int(7) == Some(@tempo.Sunday))
  assert_eq(@tempo.Sunday.to_int(), 7)
  assert_eq(@tempo.Wednesday.number_from_monday(), 3)
  assert_eq(@tempo.Wednesday.number_from_sunday(), 4)
  assert_true(@tempo.Weekday::from_int(0) is None)
  assert_true(@tempo.Weekday::from_int(8) is None)
}

///|
test "Weekday cyclic navigation and ordering" {
  assert_true(@tempo.Monday.next() == @tempo.Tuesday)
  assert_true(@tempo.Tuesday.next() == @tempo.Wednesday)
  assert_true(@tempo.Wednesday.next() == @tempo.Thursday)
  assert_true(@tempo.Thursday.next() == @tempo.Friday)
  assert_true(@tempo.Friday.next() == @tempo.Saturday)
  assert_true(@tempo.Saturday.next() == @tempo.Sunday)
  assert_true(@tempo.Sunday.next() == @tempo.Monday)
  assert_true(@tempo.Monday.previous() == @tempo.Sunday)
  assert_true(@tempo.Tuesday.previous() == @tempo.Monday)
  assert_true(@tempo.Wednesday.previous() == @tempo.Tuesday)
  assert_true(@tempo.Thursday.previous() == @tempo.Wednesday)
  assert_true(@tempo.Friday.previous() == @tempo.Thursday)
  assert_true(@tempo.Saturday.previous() == @tempo.Friday)
  assert_true(@tempo.Sunday.previous() == @tempo.Saturday)
  assert_eq(@tempo.Monday < @tempo.Sunday, true)
}

///|
test "Weekday Show output" {
  inspect(@tempo.Wednesday, content="Wednesday")
}

///|
test "Month conversion helpers" {
  assert_true(@tempo.Month::from_int(1) == Some(@tempo.January))
  assert_eq(@tempo.January.to_int(), 1)
  assert_true(@tempo.Month::from_int(2) == Some(@tempo.February))
  assert_eq(@tempo.February.to_int(), 2)
  assert_true(@tempo.Month::from_int(3) == Some(@tempo.March))
  assert_eq(@tempo.March.to_int(), 3)
  assert_true(@tempo.Month::from_int(4) == Some(@tempo.April))
  assert_eq(@tempo.April.to_int(), 4)
  assert_true(@tempo.Month::from_int(5) == Some(@tempo.May))
  assert_eq(@tempo.May.to_int(), 5)
  assert_true(@tempo.Month::from_int(6) == Some(@tempo.June))
  assert_eq(@tempo.June.to_int(), 6)
  assert_true(@tempo.Month::from_int(7) == Some(@tempo.July))
  assert_eq(@tempo.July.to_int(), 7)
  assert_true(@tempo.Month::from_int(8) == Some(@tempo.August))
  assert_eq(@tempo.August.to_int(), 8)
  assert_true(@tempo.Month::from_int(9) == Some(@tempo.September))
  assert_eq(@tempo.September.to_int(), 9)
  assert_true(@tempo.Month::from_int(10) == Some(@tempo.October))
  assert_eq(@tempo.October.to_int(), 10)
  assert_true(@tempo.Month::from_int(11) == Some(@tempo.November))
  assert_eq(@tempo.November.to_int(), 11)
  assert_true(@tempo.Month::from_int(12) == Some(@tempo.December))
  assert_eq(@tempo.December.to_int(), 12)
  assert_true(@tempo.Month::from_int(0) is None)
  assert_true(@tempo.Month::from_int(13) is None)
}

///|
test "Month cyclic navigation ordering and days" {
  assert_true(@tempo.January.next() == @tempo.February)
  assert_true(@tempo.February.next() == @tempo.March)
  assert_true(@tempo.March.next() == @tempo.April)
  assert_true(@tempo.April.next() == @tempo.May)
  assert_true(@tempo.May.next() == @tempo.June)
  assert_true(@tempo.June.next() == @tempo.July)
  assert_true(@tempo.July.next() == @tempo.August)
  assert_true(@tempo.August.next() == @tempo.September)
  assert_true(@tempo.September.next() == @tempo.October)
  assert_true(@tempo.October.next() == @tempo.November)
  assert_true(@tempo.November.next() == @tempo.December)
  assert_true(@tempo.December.next() == @tempo.January)
  assert_true(@tempo.January.previous() == @tempo.December)
  assert_true(@tempo.February.previous() == @tempo.January)
  assert_true(@tempo.March.previous() == @tempo.February)
  assert_true(@tempo.April.previous() == @tempo.March)
  assert_true(@tempo.May.previous() == @tempo.April)
  assert_true(@tempo.June.previous() == @tempo.May)
  assert_true(@tempo.July.previous() == @tempo.June)
  assert_true(@tempo.August.previous() == @tempo.July)
  assert_true(@tempo.September.previous() == @tempo.August)
  assert_true(@tempo.October.previous() == @tempo.September)
  assert_true(@tempo.November.previous() == @tempo.October)
  assert_true(@tempo.December.previous() == @tempo.November)
  assert_eq(@tempo.January < @tempo.December, true)
  assert_eq(@tempo.February.days_in(2024), 29)
  assert_eq(@tempo.February.days_in(2023), 28)
}

///|
test "Month Show output" {
  inspect(@tempo.March, content="March")
}

///|
test "YearMonth::new valid exposes fields and month enum" {
  let ym = @tempo.YearMonth::new(2024, 2)
  assert_eq(ym.year, 2024)
  assert_eq(ym.month, 2)
  assert_true(ym.month_enum() == @tempo.February)
}

///|
test "YearMonth::new rejects invalid months" {
  assert_raises(() => @tempo.YearMonth::new(2024, 0))
  assert_raises(() => @tempo.YearMonth::new(2024, 13))
}

///|
test "YearMonth::length is leap-aware" {
  assert_eq(@tempo.YearMonth::new(2024, 2).length(), 29)
  assert_eq(@tempo.YearMonth::new(2023, 2).length(), 28)
}

///|
test "YearMonth::at_day and at_end_of_month" {
  let feb = @tempo.YearMonth::new(2024, 2)
  assert_eq(feb.at_day(29), @tempo.Date::new(2024, 2, 29))
  assert_raises(() => @tempo.YearMonth::new(2023, 2).at_day(29))
  assert_eq(feb.at_end_of_month(), @tempo.Date::new(2024, 2, 29))
  assert_eq(
    @tempo.YearMonth::new(2023, 4).at_end_of_month(),
    @tempo.Date::new(2023, 4, 30),
  )
}

///|
test "YearMonth::plus_months crosses year boundaries" {
  assert_eq(
    @tempo.YearMonth::new(2024, 11).plus_months(3),
    @tempo.YearMonth::new(2025, 2),
  )
  assert_eq(
    @tempo.YearMonth::new(2024, 2).plus_months(-3),
    @tempo.YearMonth::new(2023, 11),
  )
}

///|
test "YearMonth::plus_years preserves month with Int64 intermediate" {
  assert_eq(
    @tempo.YearMonth::new(2024, 2).plus_years(1),
    @tempo.YearMonth::new(2025, 2),
  )
  assert_eq(
    @tempo.YearMonth::new(2024, 2).plus_years(-1),
    @tempo.YearMonth::new(2023, 2),
  )
  assert_eq(
    @tempo.YearMonth::new(2024, 1).plus_years(178_956_971),
    @tempo.YearMonth::new(178958995, 1),
  )
}

///|
test "YearMonth::format parse round-trip and Show" {
  let ym = @tempo.YearMonth::new(2024, 2)
  assert_eq(ym.format(), "2024-02")
  assert_eq(@tempo.YearMonth::parse("2024-02"), ym)
  assert_eq(@tempo.YearMonth::parse(ym.format()), ym)
  inspect(ym, content="2024-02")
}

///|
test "YearMonth::parse rejects malformed or out-of-range input" {
  assert_raises(() => @tempo.YearMonth::parse("2024-00"))
  assert_raises(() => @tempo.YearMonth::parse("2024-13"))
  assert_raises(() => @tempo.YearMonth::parse("2024-2"))
  assert_raises(() => @tempo.YearMonth::parse("2024-02x"))
  assert_raises(() => @tempo.YearMonth::parse("abcd-01"))
}

///|
test "YearMonth Compare orders chronologically" {
  assert_eq(
    @tempo.YearMonth::new(2024, 1) < @tempo.YearMonth::new(2024, 2),
    true,
  )
  assert_eq(
    @tempo.YearMonth::new(2023, 12) < @tempo.YearMonth::new(2024, 1),
    true,
  )
}

///|
test "YearMonth is a hash collection key" {
  let values : Map[@tempo.YearMonth, String] = Map([])
  let feb = @tempo.YearMonth::new(2024, 2)
  values.set(feb, "leap-february")
  assert_true(
    values.get(@tempo.YearMonth::new(2024, 2)) == Some("leap-february"),
  )
}

///|
test "Date typed weekday and month accessors" {
  let d = @tempo.Date::new(2024, 3, 15)
  assert_eq(d.weekday().to_int(), d.day_of_week())
  assert_true(@tempo.Date::new(2024, 3, 11).weekday() == @tempo.Monday)
  assert_true(@tempo.Date::new(2024, 3, 12).weekday() == @tempo.Tuesday)
  assert_true(@tempo.Date::new(2024, 3, 13).weekday() == @tempo.Wednesday)
  assert_true(@tempo.Date::new(2024, 3, 14).weekday() == @tempo.Thursday)
  assert_true(@tempo.Date::new(2024, 3, 15).weekday() == @tempo.Friday)
  assert_true(@tempo.Date::new(2024, 3, 16).weekday() == @tempo.Saturday)
  assert_true(@tempo.Date::new(2024, 3, 17).weekday() == @tempo.Sunday)
  assert_true(d.month_enum() == @tempo.March)
}

///|
test "Date weekday navigation is strictly next and previous" {
  let d = @tempo.Date::new(2024, 3, 15)
  assert_eq(d.next(@tempo.Monday), @tempo.Date::new(2024, 3, 18))
  assert_eq(d.next(@tempo.Friday), @tempo.Date::new(2024, 3, 22))
  assert_eq(d.previous(@tempo.Monday), @tempo.Date::new(2024, 3, 11))
  assert_eq(d.previous(@tempo.Friday), @tempo.Date::new(2024, 3, 8))
}

///|
test "Date weekday navigation or_same variants allow identity" {
  let d = @tempo.Date::new(2024, 3, 15)
  assert_eq(d.next_or_same(@tempo.Friday), d)
  assert_eq(d.next_or_same(@tempo.Monday), @tempo.Date::new(2024, 3, 18))
  assert_eq(d.previous_or_same(@tempo.Friday), d)
  assert_eq(d.previous_or_same(@tempo.Monday), @tempo.Date::new(2024, 3, 11))
}

///|
test "Date weekday navigation crosses year boundary" {
  assert_eq(
    @tempo.Date::new(2024, 12, 30).next(@tempo.Monday),
    @tempo.Date::new(2025, 1, 6),
  )
}

///|
test "checked weekday navigation respects both absolute year limits" {
  let first = @tempo.Date::new(@int.MIN_VALUE, 1, 1)
  let last = @tempo.Date::new(@int.MAX_VALUE, 12, 31)
  assert_eq(first.weekday(), @tempo.Tuesday)
  assert_eq(last.weekday(), @tempo.Tuesday)
  assert_eq(first.previous_checked(@tempo.Monday), None)
  assert_eq(first.previous_or_same_checked(@tempo.Monday), None)
  assert_eq(first.previous_checked(@tempo.Tuesday), None)
  assert_eq(first.previous_or_same_checked(@tempo.Tuesday), Some(first))
  assert_eq(last.next_checked(@tempo.Wednesday), None)
  assert_eq(last.next_or_same_checked(@tempo.Wednesday), None)
  assert_eq(last.next_checked(@tempo.Tuesday), None)
  assert_eq(last.next_or_same_checked(@tempo.Tuesday), Some(last))
  let week_later = @tempo.Date::new(@int.MIN_VALUE, 1, 8)
  let week_earlier = @tempo.Date::new(@int.MAX_VALUE, 12, 24)
  assert_eq(week_later.previous_checked(@tempo.Tuesday), Some(first))
  assert_eq(week_earlier.next_checked(@tempo.Tuesday), Some(last))
  assert_eq(
    first.next_or_same_checked(@tempo.Wednesday),
    Some(@tempo.Date::new(@int.MIN_VALUE, 1, 2)),
  )
  assert_eq(
    last.previous_or_same_checked(@tempo.Monday),
    Some(@tempo.Date::new(@int.MAX_VALUE, 12, 30)),
  )
}

///|
test "Date::nth_weekday_of_month finds weekdays from either end" {
  assert_eq(
    @tempo.Date::nth_weekday_of_month(2024, 3, @tempo.Tuesday, 3),
    @tempo.Date::new(2024, 3, 19),
  )
  assert_eq(
    @tempo.Date::nth_weekday_of_month(2024, 3, @tempo.Friday, -1),
    @tempo.Date::new(2024, 3, 29),
  )
}

///|
test "Date::nth_weekday_of_month rejects missing or zero occurrences" {
  assert_raises(() => {
    @tempo.Date::nth_weekday_of_month(2024, 3, @tempo.Monday, 5)
  })
  assert_raises(() => {
    @tempo.Date::nth_weekday_of_month(2024, 3, @tempo.Tuesday, 0)
  })
  assert_raises(() => {
    @tempo.Date::nth_weekday_of_month(2024, 3, @tempo.Monday, 613_566_758)
  })
  assert_raises(() => {
    @tempo.Date::nth_weekday_of_month(2024, 3, @tempo.Monday, -613_566_757)
  })
}

///|
test "Date::day_of_year" {
  assert_eq(@tempo.Date::new(2024, 1, 1).day_of_year(), 1)
  assert_eq(@tempo.Date::new(2024, 3, 15).day_of_year(), 75)
  assert_eq(@tempo.Date::new(2023, 12, 31).day_of_year(), 365)
  assert_eq(@tempo.Date::new(2024, 12, 31).day_of_year(), 366)
}

///|
test "Date::from_ordinal valid days" {
  assert_eq(@tempo.Date::from_ordinal(2024, 1), @tempo.Date::new(2024, 1, 1))
  assert_eq(
    @tempo.Date::from_ordinal(2024, 366),
    @tempo.Date::new(2024, 12, 31),
  )
  assert_eq(@tempo.Date::from_ordinal(2024, 60), @tempo.Date::new(2024, 2, 29))
}

///|
test "Date::from_ordinal invalid days" {
  assert_raises(() => @tempo.Date::from_ordinal(2023, 366))
  assert_raises(() => @tempo.Date::from_ordinal(2024, 0))
}

///|
test "Date::from_ordinal is inverse of day_of_year" {
  let jan1 = @tempo.Date::new(2024, 1, 1)
  assert_eq(@tempo.Date::from_ordinal(jan1.year, jan1.day_of_year()), jan1)
  let leap_day = @tempo.Date::new(2024, 2, 29)
  assert_eq(
    @tempo.Date::from_ordinal(leap_day.year, leap_day.day_of_year()),
    leap_day,
  )
  let leap_dec31 = @tempo.Date::new(2024, 12, 31)
  assert_eq(
    @tempo.Date::from_ordinal(leap_dec31.year, leap_dec31.day_of_year()),
    leap_dec31,
  )
  let common_dec31 = @tempo.Date::new(2023, 12, 31)
  assert_eq(
    @tempo.Date::from_ordinal(common_dec31.year, common_dec31.day_of_year()),
    common_dec31,
  )
}

///|
test "Date::days_until" {
  let a = @tempo.Date::new(2024, 3, 1)
  let b = @tempo.Date::new(2024, 3, 15)
  assert_eq(a.days_until(b), 14)
  assert_eq(b.days_until(a), -14)
  assert_eq(a.days_until(a), 0)
}

///|
test "wide day counts remain exact across Int32 and calendar limits" {
  let epoch = @tempo.Date::new(1970, 1, 1)
  let end = @tempo.Date::new(5_881_580, 7, 11)
  let later = @tempo.Date::new(5_881_580, 7, 12)
  assert_eq(epoch.days_until(end), @int.MAX_VALUE)
  assert_eq(date_interval(epoch, end).length_in_days_i64(), 2_147_483_648L)
  assert_eq(epoch.days_until_i64(later), 2_147_483_648L)
  assert_eq(later.days_until_i64(epoch), -2_147_483_648L)
  let first = @tempo.Date::new(@int.MIN_VALUE, 1, 1)
  let last = @tempo.Date::new(@int.MAX_VALUE, 12, 31)
  assert_eq(first.days_until_i64(last), 1_568_704_592_609L)
  assert_eq(last.days_until_i64(first), -1_568_704_592_609L)
  assert_eq(date_interval(first, last).length_in_days_i64(), 1_568_704_592_610L)
  assert_eq(date_interval(last, last).length_in_days_i64(), 1L)
}

///|
test "Date comparison helpers" {
  let jan = @tempo.Date::new(2024, 1, 1)
  let feb = @tempo.Date::new(2024, 2, 1)
  let mar = @tempo.Date::new(2024, 3, 1)
  assert_eq(jan.is_before(feb), true)
  assert_eq(feb.is_before(jan), false)
  assert_eq(feb.is_after(jan), true)
  assert_eq(jan.is_after(feb), false)
  assert_eq(mar.min(jan), jan)
  assert_eq(jan.max(mar), mar)
  assert_eq(jan.clamp(feb, mar), feb)
  assert_eq(feb.clamp(jan, mar), feb)
  assert_eq(mar.add_days(1).clamp(jan, mar), mar)
}

///|
test "Date::parse valid" {
  let d = @tempo.Date::parse("2024-03-15")
  assert_eq(d.year, 2024)
  assert_eq(d.month, 3)
  assert_eq(d.day, 15)
}

///|
test "Date::format" {
  let d = @tempo.Date::new(2024, 3, 5)
  assert_eq(d.format(), "2024-03-05")
}

///|
test "Date::format uses expanded BCE years" {
  assert_eq(@tempo.Date::new(-1, 1, 1).format(), "-0001-01-01")
  assert_eq(@tempo.Date::new(-44, 3, 15).format(), "-0044-03-15")
}

///|
test "Date::format supports full Int year range" {
  assert_eq(
    @tempo.Date::new(@int.MIN_VALUE, 1, 1).format(),
    "-2147483648-01-01",
  )
  assert_eq(
    @tempo.Date::new(@int.MAX_VALUE, 12, 31).format(),
    "2147483647-12-31",
  )
}

///|
test "Date::format_ordinal" {
  assert_eq(@tempo.Date::new(2024, 1, 1).format_ordinal(), "2024-001")
  assert_eq(@tempo.Date::new(2024, 7, 20).format_ordinal(), "2024-202")
  let d = @tempo.Date::new(2024, 7, 20)
  assert_eq(
    @tempo.Date::from_ordinal(d.year, d.day_of_year()).format_ordinal(),
    d.format_ordinal(),
  )
}

///|
test "Date::parse_ordinal valid and round-trips" {
  assert_eq(
    @tempo.Date::parse_ordinal("2024-060"),
    @tempo.Date::new(2024, 2, 29),
  )
  let jan1 = @tempo.Date::new(2024, 1, 1)
  assert_eq(@tempo.Date::parse_ordinal(jan1.format_ordinal()), jan1)
  let leap_day = @tempo.Date::new(2024, 2, 29)
  assert_eq(@tempo.Date::parse_ordinal(leap_day.format_ordinal()), leap_day)
  let leap_dec31 = @tempo.Date::new(2024, 12, 31)
  assert_eq(@tempo.Date::parse_ordinal(leap_dec31.format_ordinal()), leap_dec31)
  let common_dec31 = @tempo.Date::new(2023, 12, 31)
  assert_eq(
    @tempo.Date::parse_ordinal(common_dec31.format_ordinal()),
    common_dec31,
  )
}

///|
test "Date::parse_ordinal rejects malformed and out-of-range input" {
  assert_raises(() => @tempo.Date::parse_ordinal("2023-366"))
  assert_raises(() => @tempo.Date::parse_ordinal("2024-000"))
  assert_raises(() => @tempo.Date::parse_ordinal("2024-60"))
  assert_raises(() => @tempo.Date::parse_ordinal("2024-0060"))
  assert_raises(() => @tempo.Date::parse_ordinal("2024/060"))
  assert_raises(() => @tempo.Date::parse_ordinal("2024-060Z"))
}

///|
test "Date::parse roundtrip" {
  let s = "2000-02-29"
  let d = @tempo.Date::parse(s)
  assert_eq(d.format(), s)
}

///|
test "Date::parse invalid month" {
  assert_raises(() => @tempo.Date::parse("2024-13-01"))
}

///|
test "Date::parse trailing junk" {
  assert_raises(() => @tempo.Date::parse("2024-01-01Z"))
}

///|
test "Time::new valid" {
  let t = @tempo.Time::new(23, 59, 59, 999_999_999)
  assert_eq(t.hour, 23)
  assert_eq(t.minute, 59)
  assert_eq(t.second, 59)
  assert_eq(t.nanosecond, 999_999_999)
}

///|
test "Time::with field updaters" {
  let t = @tempo.Time::new(12, 34, 56, 789)
  assert_eq(t.with_hour(1), @tempo.Time::new(1, 34, 56, 789))
  assert_eq(t.with_minute(2), @tempo.Time::new(12, 2, 56, 789))
  assert_eq(t.with_second(3), @tempo.Time::new(12, 34, 3, 789))
  assert_eq(t.with_nanosecond(4), @tempo.Time::new(12, 34, 56, 4))
}

///|
test "Time::with field updaters reject invalid times" {
  assert_raises(() => @tempo.Time::new(12, 34, 56, 789).with_hour(24))
  assert_raises(() => {
    @tempo.Time::new(12, 34, 56, 789).with_nanosecond(1_000_000_000)
  })
}

///|
test "Time comparison helpers" {
  let early = @tempo.Time::new(8, 0, 0, 0)
  let mid = @tempo.Time::new(12, 0, 0, 0)
  let late = @tempo.Time::new(17, 0, 0, 0)
  assert_eq(early.is_before(mid), true)
  assert_eq(mid.is_before(early), false)
  assert_eq(mid.is_after(early), true)
  assert_eq(early.is_after(mid), false)
  assert_eq(late.min(early), early)
  assert_eq(early.max(late), late)
  assert_eq(early.clamp(mid, late), mid)
  assert_eq(mid.clamp(early, late), mid)
  assert_eq(late.clamp(early, mid), mid)
}

///|
test "Time::new invalid hour" {
  assert_raises(() => @tempo.Time::new(24, 0, 0, 0))
}

///|
test "is_leap_year" {
  assert_eq(@tempo.is_leap_year(2000), true)
  assert_eq(@tempo.is_leap_year(1900), false)
  assert_eq(@tempo.is_leap_year(2024), true)
  assert_eq(@tempo.is_leap_year(2023), false)
}

///|
test "days_in_month" {
  assert_eq(@tempo.days_in_month(2024, 2), 29)
  assert_eq(@tempo.days_in_month(2023, 2), 28)
  assert_eq(@tempo.days_in_month(2024, 1), 31)
  assert_eq(@tempo.days_in_month(2024, 4), 30)
}

///|
test "DateTime::epoch" {
  let e = @tempo.DateTime::epoch()
  assert_eq(e.date.year, 1970)
  assert_eq(e.date.month, 1)
  assert_eq(e.date.day, 1)
  assert_eq(e.time.hour, 0)
  assert_eq(e.time.nanosecond, 0)
}

///|
test "from_unix_seconds epoch" {
  let dt = @tempo.DateTime::from_unix_seconds(0L)
  assert_eq(dt.date.year, 1970)
  assert_eq(dt.date.month, 1)
  assert_eq(dt.date.day, 1)
  assert_eq(dt.time.hour, 0)
  assert_eq(dt.time.minute, 0)
  assert_eq(dt.time.second, 0)
}

///|
test "from_unix_seconds known date" {
  // 2024-03-15T12:34:56Z
  // python: datetime(2024,3,15,12,34,56,tzinfo=timezone.utc).timestamp() = 1710506096
  let dt = @tempo.DateTime::from_unix_seconds(1710506096L)
  assert_eq(dt.date.year, 2024)
  assert_eq(dt.date.month, 3)
  assert_eq(dt.date.day, 15)
  assert_eq(dt.time.hour, 12)
  assert_eq(dt.time.minute, 34)
  assert_eq(dt.time.second, 56)
}

///|
test "to_unix_seconds epoch" {
  let dt = @tempo.DateTime::epoch()
  assert_eq(dt.to_unix_seconds(), 0L)
}

///|
test "to_unix_seconds roundtrip" {
  let ts = 1710506096L
  let dt = @tempo.DateTime::from_unix_seconds(ts)
  assert_eq(dt.to_unix_seconds(), ts)
}

///|
test "from_unix_seconds pre-epoch" {
  // 1969-12-31T23:59:59Z = -1
  let dt = @tempo.DateTime::from_unix_seconds(-1L)
  assert_eq(dt.date.year, 1969)
  assert_eq(dt.date.month, 12)
  assert_eq(dt.date.day, 31)
  assert_eq(dt.time.hour, 23)
  assert_eq(dt.time.minute, 59)
  assert_eq(dt.time.second, 59)
}

///|
test "from_unix_seconds_checked covers exactly the Date year range" {
  let first = @tempo.DateTime::new(
    @tempo.Date::new(@int.MIN_VALUE, 1, 1),
    @tempo.Time::new(0, 0, 0, 0),
  )
  let last = @tempo.DateTime::new(
    @tempo.Date::new(@int.MAX_VALUE, 12, 31),
    @tempo.Time::new(23, 59, 59, 0),
  )
  let min = -67_768_100_567_971_200L
  let max = 67_767_976_233_532_799L
  assert_eq(first.to_unix_seconds(), min)
  assert_eq(last.to_unix_seconds(), max)
  assert_eq(@tempo.DateTime::from_unix_seconds_checked(min), Some(first))
  assert_eq(@tempo.DateTime::from_unix_seconds_checked(max), Some(last))
  for
    ts in [
      min - 1L,
      max + 1L,
      -9_223_372_036_854_775_808L,
      9_223_372_036_854_775_807L,
    ] {
    assert_eq(@tempo.DateTime::from_unix_seconds_checked(ts), None)
  }
}

///|
test "from_unix_seconds preserves valid dates when a leap year wraps" {
  // February 29 in years 1900 + 2^32 and 2000 + 2^32.
  let common = 135_536_074_597_526_400L
  let leap = 135_536_077_753_286_400L
  assert_eq(
    @tempo.DateTime::from_unix_seconds(common).date,
    @tempo.Date::new(1900, 2, 28),
  )
  assert_eq(
    @tempo.DateTime::from_unix_seconds(leap).date,
    @tempo.Date::new(2000, 2, 29),
  )
  assert_eq(@tempo.DateTime::from_unix_seconds_checked(common), None)
  assert_eq(@tempo.DateTime::from_unix_seconds_checked(leap), None)
}

///|
test "from_unix_nanos with sub-second" {
  let ns = 1710506096_000_000_001L
  let dt = @tempo.DateTime::from_unix_nanos(ns)
  assert_eq(dt.date.year, 2024)
  assert_eq(dt.time.second, 56)
  assert_eq(dt.time.nanosecond, 1)
}

///|
test "to_unix_nanos roundtrip" {
  let ns = 1710506096_123_456_789L
  let dt = @tempo.DateTime::from_unix_nanos(ns)
  assert_eq(dt.to_unix_nanos(), ns)
}

///|
test "to_unix_nanos_checked epoch" {
  assert_true(@tempo.DateTime::epoch().to_unix_nanos_checked() == Some(0L))
}

///|
test "to_unix_nanos_checked in-range matches wrapping conversion" {
  let dt = @tempo.DateTime::parse("2024-03-15T12:34:56.123456789Z")
  assert_true(dt.to_unix_nanos_checked() == Some(dt.to_unix_nanos()))
}

///|
test "to_unix_nanos_checked rejects far future and far past" {
  assert_true(
    @tempo.DateTime::parse("3000-01-01T00:00:00Z").to_unix_nanos_checked()
    is None,
  )
  assert_true(
    @tempo.DateTime::parse("1000-01-01T00:00:00Z").to_unix_nanos_checked()
    is None,
  )
}

///|
test "to_unix_nanos_checked accepts max representable instant" {
  let dt = @tempo.DateTime::parse("2262-04-11T23:47:16.854775807Z")
  assert_true(dt.to_unix_nanos_checked() == Some(9_223_372_036_854_775_807L))
}

///|
test "to_unix_nanos_checked accepts min representable instant" {
  let min = @tempo.DateTime::min_unix_nanos()
  let dt = @tempo.DateTime::from_unix_nanos(min)
  assert_true(dt.to_unix_nanos_checked() == Some(min))
}

///|
test "to_unix_nanos_checked agrees with wrapping conversion at bounds" {
  let max = @tempo.DateTime::max_unix_nanos()
  let max_dt = @tempo.DateTime::from_unix_nanos(max)
  assert_true(max_dt.to_unix_nanos_checked() == Some(max))
  assert_eq(max_dt.to_unix_nanos(), max)
  let min = @tempo.DateTime::min_unix_nanos()
  let min_dt = @tempo.DateTime::from_unix_nanos(min)
  assert_true(min_dt.to_unix_nanos_checked() == Some(min))
  assert_eq(min_dt.to_unix_nanos(), min)
}

///|
test "to_unix_nanos_checked rejects instants just outside bounds" {
  assert_true(
    @tempo.DateTime::parse("2262-04-11T23:47:16.854775808Z").to_unix_nanos_checked()
    is None,
  )
  assert_true(
    @tempo.DateTime::parse("2262-04-11T23:47:17Z").to_unix_nanos_checked()
    is None,
  )
  assert_true(
    @tempo.DateTime::parse("1677-09-21T00:12:43.145224191Z").to_unix_nanos_checked()
    is None,
  )
  assert_true(
    @tempo.DateTime::parse("1677-09-21T00:12:42.145224192Z").to_unix_nanos_checked()
    is None,
  )
}

///|
test "DateTime Unix nanos representable bounds" {
  assert_eq(@tempo.DateTime::min_unix_nanos(), -9_223_372_036_854_775_808L)
  assert_eq(@tempo.DateTime::max_unix_nanos(), 9_223_372_036_854_775_807L)
}

///|
test "from_unix_millis epoch" {
  assert_eq(@tempo.DateTime::from_unix_millis(0L), @tempo.DateTime::epoch())
  assert_eq(@tempo.DateTime::epoch().to_unix_millis(), 0L)
}

///|
test "from_unix_millis fractional roundtrip" {
  let ms = 1500L
  assert_eq(@tempo.DateTime::from_unix_millis(ms).to_unix_millis(), ms)
}

///|
test "from_unix_millis negative roundtrip" {
  let ms = -500L
  assert_eq(@tempo.DateTime::from_unix_millis(ms).to_unix_millis(), ms)
}

///|
test "from_unix_micros epoch plus one second" {
  assert_eq(
    @tempo.DateTime::from_unix_micros(1_000_000L),
    @tempo.DateTime::from_unix_seconds(1L),
  )
}

///|
test "from_unix_micros fractional roundtrip" {
  let us = 2_500_000L
  assert_eq(@tempo.DateTime::from_unix_micros(us).to_unix_micros(), us)
}

///|
test "from_unix_micros negative roundtrip" {
  let us = -1_500_000L
  assert_eq(@tempo.DateTime::from_unix_micros(us).to_unix_micros(), us)
}

///|
test "to_unix_millis uses floor seconds plus subsecond millis" {
  let dt = @tempo.DateTime::from_unix_nanos(1710506096_123_456_789L)
  assert_eq(dt.to_unix_millis(), dt.to_unix_seconds() * 1000L + 123L)
}

///|
test "to_unix_millis and micros support wide range" {
  let dt = @tempo.DateTime::parse("3000-01-01T00:00:00Z")
  let ms = 32_503_680_000_000L
  let us = 32_503_680_000_000_000L
  assert_eq(dt.to_unix_millis(), ms)
  assert_eq(dt.to_unix_micros(), us)
  assert_eq(@tempo.DateTime::from_unix_millis(ms), dt)
  assert_eq(@tempo.DateTime::from_unix_micros(us), dt)
}

///|
test "checked Unix milliseconds and microseconds floor at both Int64 limits" {
  let min = -9_223_372_036_854_775_808L
  let max = 9_223_372_036_854_775_807L
  for
    (decode, encode, nanos_per_unit) in [
      (
        @tempo.DateTime::from_unix_millis,
        @tempo.DateTime::to_unix_millis_checked,
        1_000_000,
      ),
      (
        @tempo.DateTime::from_unix_micros,
        @tempo.DateTime::to_unix_micros_checked,
        1_000,
      ),
    ] {
    for ts in [min, min + 1L, -1L, 0L, 1L, max - 1L, max] {
      assert_eq(encode(decode(ts)), Some(ts))
    }
    assert_eq(encode(@tempo.DateTime::from_unix_nanos(-1L)), Some(-1L))
    let first = decode(min)
    assert_eq(encode(first.with_nanosecond(first.time.nanosecond - 1)), None)
    let last = decode(max)
    let next_tick = last.time.nanosecond + nanos_per_unit
    assert_eq(encode(last.with_nanosecond(next_tick - 1)), Some(max))
    assert_eq(encode(last.with_nanosecond(next_tick)), None)
  }
}

///|
test "checked Unix conversions reject overflow at the requested precision" {
  let midnight = @tempo.Time::new(0, 0, 0, 0)
  for year in [-300_000, 300_000] {
    let dt = @tempo.DateTime::new(@tempo.Date::new(year, 1, 1), midnight)
    assert_eq(dt.to_unix_micros_checked(), None)
    assert_eq(dt.to_unix_millis_checked(), Some(dt.to_unix_seconds() * 1000L))
  }
  for year in [@int.MIN_VALUE, @int.MAX_VALUE] {
    let dt = @tempo.DateTime::new(@tempo.Date::new(year, 1, 1), midnight)
    assert_eq(dt.to_unix_millis_checked(), None)
    assert_eq(dt.to_unix_micros_checked(), None)
  }
}

///|
test "DateTime::format no sub-second" {
  let dt = @tempo.DateTime::from_unix_seconds(0L)
  assert_eq(dt.format(), "1970-01-01T00:00:00Z")
}

///|
test "DateTime::format known date" {
  let dt = @tempo.DateTime::from_unix_seconds(1710506096L)
  assert_eq(dt.format(), "2024-03-15T12:34:56Z")
}

///|
test "DateTime::format with nanoseconds" {
  let dt = @tempo.DateTime::from_unix_nanos(1710506096_100_000_000L)
  assert_eq(dt.format(), "2024-03-15T12:34:56.1Z")
}

///|
test "DateTime::format nanosecond precision" {
  let dt = @tempo.DateTime::from_unix_nanos(1710506096_123_456_789L)
  assert_eq(dt.format(), "2024-03-15T12:34:56.123456789Z")
}

///|
test "DateTime::format_fixed whole second keeps nanoseconds" {
  let dt = @tempo.DateTime::from_unix_seconds(0L)
  assert_eq(dt.format_fixed(), "1970-01-01T00:00:00.000000000Z")
}

///|
test "DateTime::format_fixed pads parsed fractional seconds" {
  let dt = @tempo.DateTime::parse("2024-07-21T17:11:00.5Z")
  assert_eq(dt.format_fixed(), "2024-07-21T17:11:00.500000000Z")
}

///|
test "DateTime::format_fixed sorts lexicographically for in-range years" {
  let t1 = @tempo.DateTime::parse("2024-07-21T17:11:00.499999999Z")
  let t2 = @tempo.DateTime::parse("2024-07-21T17:11:00.5Z")
  let year_end = @tempo.DateTime::parse("2024-12-31T23:59:59.999999999Z")
  let next_year = @tempo.DateTime::parse("2025-01-01T00:00:00.000000000Z")
  assert_eq(t1 < t2, true)
  assert_eq(t1.format_fixed() < t2.format_fixed(), true)
  assert_eq(year_end < next_year, true)
  assert_eq(year_end.format_fixed() < next_year.format_fixed(), true)
}

///|
test "DateTime::format_fixed in-range outputs share width" {
  let first = @tempo.DateTime::new(
    @tempo.Date::new(0, 1, 1),
    @tempo.Time::new(0, 0, 0, 0),
  ).format_fixed()
  let middle = @tempo.DateTime::parse("2024-07-21T17:11:00.5Z").format_fixed()
  let last = @tempo.DateTime::new(
    @tempo.Date::new(9999, 12, 31),
    @tempo.Time::new(23, 59, 59, 999_999_999),
  ).format_fixed()
  assert_eq(first.length(), middle.length())
  assert_eq(middle.length(), last.length())
}

///|
test "DateTime::format negative year" {
  let d = @tempo.Date::new(-500, 6, 15)
  let t = @tempo.Time::new(12, 0, 0, 0)
  let dt = @tempo.DateTime::new(d, t)
  assert_eq(dt.format(), "-0500-06-15T12:00:00Z")
}

///|
test "DateTime::format negative year -0001" {
  let d = @tempo.Date::new(-1, 1, 1)
  let t = @tempo.Time::new(0, 0, 0, 0)
  let dt = @tempo.DateTime::new(d, t)
  assert_eq(dt.format(), "-0001-01-01T00:00:00Z")
}

///|
test "Date and DateTime negative year formats agree on date portion" {
  let d = @tempo.Date::new(-44, 3, 15)
  let t = @tempo.Time::new(0, 0, 0, 0)
  let formatted = @tempo.DateTime::new(d, t).format()
  assert_eq(formatted[:d.format().length()].to_owned(), d.format())
  assert_eq(formatted, "-0044-03-15T00:00:00Z")
}

///|
test "DateTime::format supports full Int year range" {
  let t = @tempo.Time::new(0, 0, 0, 0)
  assert_eq(
    @tempo.DateTime::new(@tempo.Date::new(@int.MIN_VALUE, 1, 1), t).format(),
    "-2147483648-01-01T00:00:00Z",
  )
  assert_eq(
    @tempo.DateTime::new(@tempo.Date::new(@int.MAX_VALUE, 12, 31), t).format(),
    "2147483647-12-31T00:00:00Z",
  )
}

///|
test "DateTime::format_with tokens and literals" {
  let dt = @tempo.DateTime::parse("2024-03-15T12:34:56.123456789Z")
  assert_eq(dt.format_with("{YYYY}-{MM}-{DD}"), "2024-03-15")
  assert_eq(dt.format_with("{HH}:{mm}:{ss}"), "12:34:56")
  assert_eq(dt.format_with("{YYYY}/{MM}/{DD} {HH}h{mm}"), "2024/03/15 12h34")
  assert_eq(dt.format_with("{fff} {nnnnnnnnn}"), "123 123456789")
  let padded = @tempo.DateTime::parse("2024-03-15T12:34:56.007000009Z")
  assert_eq(padded.format_with("{fff}/{nnnnnnnnn}"), "007/007000009")
  let expanded = @tempo.DateTime::new(
    @tempo.Date::new(-44, 3, 15),
    @tempo.Time::new(0, 0, 0, 0),
  )
  assert_eq(expanded.format_with("{YYYY}-{MM}-{DD}"), "-0044-03-15")
}

///|
test "DateTime::format_with rejects invalid patterns" {
  let dt = @tempo.DateTime::parse("2024-03-15T12:34:56Z")
  assert_raises(() => dt.format_with("{ZZ}"))
  assert_raises(() => dt.format_with("a{YYYY"))
  assert_raises(() => dt.format_with("a{"))
  assert_raises(() => dt.format_with("{YYY}"))
  assert_raises(() => dt.format_with("{}"))
  assert_raises(() => dt.format_with("{nnnnnnnn}"))
  assert_raises(() => dt.format_with("{nnnnnnnnnn}"))
  assert_raises(() => dt.format_with("{Mm}"))
  assert_raises(() => dt.format_with("}"))
  assert_raises(() => dt.format_with("{YYYY}}"))
}

///|
test "DateTime::format_with escapes braces" {
  let dt = @tempo.DateTime::parse("2024-03-15T12:34:56Z")
  assert_eq(dt.format_with("{{x}}"), "{x}")
  assert_eq(dt.format_with("{{{YYYY}}}"), "{2024}")
  assert_eq(dt.format_with("}}"), "}")
}

///|
test "DateTime::format_with preserves non-BMP literals" {
  let dt = @tempo.DateTime::parse("2024-03-15T12:34:56Z")
  assert_eq(dt.format_with("{YYYY} 🎉 {MM}"), "2024 🎉 03")
  assert_eq(dt.format_with("{{🎉}}|{DD}"), "{🎉}|15")
  assert_eq(dt.format_with("héllo{DD}"), "héllo15")
}

///|
test "Time::format no sub-second" {
  let t = @tempo.Time::new(0, 0, 0, 0)
  assert_eq(t.format(), "00:00:00")
}

///|
test "Time::format with nanoseconds trimmed" {
  let t = @tempo.Time::new(12, 34, 56, 100_000_000)
  assert_eq(t.format(), "12:34:56.1")
}

///|
test "Time::format nanosecond precision" {
  let t = @tempo.Time::new(12, 34, 56, 123_456_789)
  assert_eq(t.format(), "12:34:56.123456789")
}

///|
test "Time::parse basic" {
  let t = @tempo.Time::parse("12:34:56")
  assert_eq(t.hour, 12)
  assert_eq(t.minute, 34)
  assert_eq(t.second, 56)
  assert_eq(t.nanosecond, 0)
}

///|
test "Time::parse midnight" {
  let t = @tempo.Time::parse("00:00:00")
  assert_eq(t.hour, 0)
  assert_eq(t.nanosecond, 0)
}

///|
test "Time::parse with fractional seconds" {
  let t = @tempo.Time::parse("12:34:56.123456789")
  assert_eq(t.nanosecond, 123_456_789)
}

///|
test "Time::parse fractional seconds trimmed" {
  let t = @tempo.Time::parse("12:34:56.1")
  assert_eq(t.nanosecond, 100_000_000)
}

///|
test "Time::parse fractional seconds >9 digits truncated" {
  let t = @tempo.Time::parse("12:34:56.123456789999")
  assert_eq(t.nanosecond, 123_456_789)
}

///|
test "Time::parse invalid hour" {
  assert_raises(() => @tempo.Time::parse("24:00:00"))
}

///|
test "Time::parse invalid format" {
  assert_raises(() => @tempo.Time::parse("not-a-time"))
}

///|
test "Time::parse unexpected trailing" {
  assert_raises(() => @tempo.Time::parse("12:34:56Z"))
}

///|
test "Time::parse roundtrip" {
  let s = "12:34:56.123456789"
  let t = @tempo.Time::parse(s)
  assert_eq(t.format(), s)
}

///|
test "DateTime::parse basic" {
  let dt = @tempo.DateTime::parse("1970-01-01T00:00:00Z")
  assert_eq(dt.to_unix_seconds(), 0L)
}

///|
test "DateTime::parse known date" {
  let dt = @tempo.DateTime::parse("2024-03-15T12:34:56Z")
  assert_eq(dt.to_unix_seconds(), 1710506096L)
}

///|
test "DateTime::parse lowercase t" {
  let dt = @tempo.DateTime::parse("2024-03-15t12:34:56Z")
  assert_eq(dt.to_unix_seconds(), 1710506096L)
}

///|
test "DateTime::parse with fractional seconds" {
  let dt = @tempo.DateTime::parse("2024-03-15T12:34:56.123456789Z")
  assert_eq(dt.time.nanosecond, 123_456_789)
}

///|
test "DateTime::parse fractional seconds trimmed" {
  let dt = @tempo.DateTime::parse("2024-03-15T12:34:56.1Z")
  assert_eq(dt.time.nanosecond, 100_000_000)
}

///|
test "DateTime::parse fractional seconds >9 digits truncated" {
  // 12 digits: first 9 significant, rest discarded without overflow
  let dt = @tempo.DateTime::parse("2024-03-15T12:34:56.123456789999Z")
  assert_eq(dt.time.nanosecond, 123_456_789)
}

///|
test "DateTime::parse fractional seconds all nines overflow safe" {
  let dt = @tempo.DateTime::parse("2024-03-15T12:34:56.99999999999Z")
  assert_eq(dt.time.nanosecond, 999_999_999)
}

///|
test "DateTime::parse +00:00 offset" {
  let dt = @tempo.DateTime::parse("2024-03-15T12:34:56+00:00")
  assert_eq(dt.to_unix_seconds(), 1710506096L)
  assert_eq(dt.format(), "2024-03-15T12:34:56Z")
}

///|
test "DateTime::parse -00:00 offset" {
  let dt = @tempo.DateTime::parse("2024-03-15T12:34:56-00:00")
  assert_eq(dt.to_unix_seconds(), 1710506096L)
  assert_eq(dt.format(), "2024-03-15T12:34:56Z")
}

///|
test "DateTime::parse positive offset normalized to UTC" {
  let dt = @tempo.DateTime::parse("2024-07-21T17:11:00+09:00")
  assert_eq(dt.format(), "2024-07-21T08:11:00Z")
}

///|
test "DateTime::parse negative offset normalized to UTC" {
  let dt = @tempo.DateTime::parse("2024-07-21T17:11:00-04:00")
  assert_eq(dt.format(), "2024-07-21T21:11:00Z")
}

///|
test "DateTime::parse offset normalization crosses date forward" {
  let dt = @tempo.DateTime::parse("2024-07-21T23:30:00-04:00")
  assert_eq(dt.format(), "2024-07-22T03:30:00Z")
}

///|
test "DateTime::parse offset normalization crosses date backward" {
  let dt = @tempo.DateTime::parse("2024-07-21T02:30:00+09:00")
  assert_eq(dt.format(), "2024-07-20T17:30:00Z")
}

///|
test "DateTime::parse offset normalization preserves fractional seconds" {
  let dt = @tempo.DateTime::parse("2024-03-28T14:31:43.125-04:00")
  assert_eq(dt.format(), "2024-03-28T18:31:43.125Z")
}

///|
test "DateTime::parse offset normalization future year overflow safe" {
  let dt = @tempo.DateTime::parse("3000-01-01T00:30:00+01:00")
  assert_eq(dt.format(), "2999-12-31T23:30:00Z")
}

///|
test "DateTime::parse offset normalization past year overflow safe" {
  let dt = @tempo.DateTime::parse("1000-01-01T05:00:00-06:00")
  assert_eq(dt.format(), "1000-01-01T11:00:00Z")
}

///|
test "DateTime::parse offset normalization matches Z equivalent" {
  let offset = @tempo.DateTime::parse("3000-06-15T12:00:00+05:00")
  let utc = @tempo.DateTime::parse("3000-06-15T07:00:00Z")
  assert_eq(offset, utc)
}

///|
test "FixedOffsetDateTime::parse retains negative offset" {
  let dt = @tempo.FixedOffsetDateTime::parse("2024-07-21T17:11:00-04:00")
  assert_eq(dt.offset_seconds(), -14400)
  assert_eq(dt.to_utc().format(), "2024-07-21T21:11:00Z")
  assert_eq(dt.format(), "2024-07-21T17:11:00-04:00")
}

///|
test "FixedOffsetDateTime::parse retains positive offset" {
  let dt = @tempo.FixedOffsetDateTime::parse("2024-07-21T17:11:00+05:30")
  assert_eq(dt.offset_seconds(), 19800)
  assert_eq(dt.to_utc().format(), "2024-07-21T11:41:00Z")
  assert_eq(dt.format(), "2024-07-21T17:11:00+05:30")
}

///|
test "FixedOffsetDateTime::parse retains UTC offset" {
  let dt = @tempo.FixedOffsetDateTime::parse("2024-07-21T17:11:00Z")
  assert_eq(dt.offset_seconds(), 0)
  assert_eq(dt.to_utc().format(), "2024-07-21T17:11:00Z")
  assert_eq(dt.format(), "2024-07-21T17:11:00Z")
}

///|
test "FixedOffsetDateTime::parse round-trips offset strings" {
  let negative = "2024-07-21T17:11:00-04:00"
  let positive = "2024-07-21T17:11:00+05:30"
  assert_eq(@tempo.FixedOffsetDateTime::parse(negative).format(), negative)
  assert_eq(@tempo.FixedOffsetDateTime::parse(positive).format(), positive)
}

///|
test "FixedOffsetDateTime::from_datetime_and_offset bundles instant and offset" {
  let utc = @tempo.DateTime::parse("2024-07-21T21:11:00Z")
  let dt = @tempo.FixedOffsetDateTime::from_datetime_and_offset(utc, -14400)
  assert_eq(dt.to_utc(), utc)
  assert_eq(dt.offset_seconds(), -14400)
  assert_eq(dt.format(), "2024-07-21T17:11:00-04:00")
}

///|
test "FixedOffsetDateTime::from_datetime_and_offset rejects invalid offsets" {
  let utc = @tempo.DateTime::parse("2024-07-21T21:11:00Z")
  assert_raises(() => {
    @tempo.FixedOffsetDateTime::from_datetime_and_offset(utc, 61)
  })
  assert_raises(() => {
    @tempo.FixedOffsetDateTime::from_datetime_and_offset(utc, 86400)
  })
  assert_raises(() => {
    @tempo.FixedOffsetDateTime::from_datetime_and_offset(utc, -86400)
  })
}

///|
test "FixedOffsetDateTime::format supports max positive offset" {
  let s = "2024-07-21T00:00:00+23:59"
  let dt = @tempo.FixedOffsetDateTime::parse(s)
  assert_eq(dt.offset_seconds(), 23 * 3600 + 59 * 60)
  assert_eq(dt.to_utc().format(), "2024-07-20T00:01:00Z")
  assert_eq(dt.format(), s)
  assert_eq(
    @tempo.FixedOffsetDateTime::from_datetime_and_offset(
      @tempo.DateTime::parse("2024-07-20T00:01:00Z"),
      23 * 3600 + 59 * 60,
    ).format(),
    s,
  )
}

///|
test "FixedOffsetDateTime::format wraps absolute year boundary" {
  let dt = @tempo.DateTime::new(
    @tempo.Date::new(@int.MAX_VALUE, 12, 31),
    @tempo.Time::new(23, 59, 0, 0),
  )
  assert_eq(
    @tempo.FixedOffsetDateTime::from_datetime_and_offset(dt, 60).format(),
    "-2147483648-01-01T00:00:00+00:01",
  )
}

///|
test "FixedOffsetDateTime Eq and Compare include offset" {
  let utc = @tempo.DateTime::parse("2024-07-21T21:11:00Z")
  let a = @tempo.FixedOffsetDateTime::from_datetime_and_offset(utc, -14400)
  let b = @tempo.FixedOffsetDateTime::from_datetime_and_offset(utc, -14400)
  let c = @tempo.FixedOffsetDateTime::from_datetime_and_offset(utc, 0)
  assert_eq(a == b, true)
  assert_eq(a == c, false)
  assert_eq(a < c, true)
}

///|
test "FixedOffsetDateTime is a hash collection key" {
  let dt = @tempo.FixedOffsetDateTime::parse("2024-07-21T17:11:00-04:00")
  let values : Map[@tempo.FixedOffsetDateTime, String] = Map([])
  values.set(dt, "offset")
  assert_true(values.get(dt) == Some("offset"))
}

///|
test "FixedOffsetDateTime::format carries local date across midnight" {
  let utc = @tempo.DateTime::parse("2024-07-21T23:30:00Z")
  let dt = @tempo.FixedOffsetDateTime::from_datetime_and_offset(utc, 7200)
  assert_eq(dt.format(), "2024-07-22T01:30:00+02:00")
}

///|
test "Show FixedOffsetDateTime writes formatted value" {
  let dt = @tempo.FixedOffsetDateTime::parse("2024-07-21T17:11:00-04:00")
  inspect(dt, content="2024-07-21T17:11:00-04:00")
}

///|
test "DateTime::parse rejects out-of-range offset" {
  assert_raises(() => @tempo.DateTime::parse("2024-03-15T12:34:56+24:00"))
  assert_raises(() => @tempo.DateTime::parse("2024-03-15T12:34:56+05:60"))
}

///|
test "DateTime::parse invalid format" {
  assert_raises(() => @tempo.DateTime::parse("not-a-date"))
}

///|
test "DateTime::parse roundtrip" {
  let s = "2024-03-15T12:34:56.123456789Z"
  let dt = @tempo.DateTime::parse(s)
  assert_eq(dt.format(), s)
}

///|
test "Duration::format_iso canonical components" {
  assert_eq(@tempo.Duration::seconds(7L).format_iso(), "PT7S")
  assert_eq(@tempo.Duration::seconds(-90_061L).format_iso(), "-P1DT1H1M1S")
  assert_eq(
    (@tempo.Duration::hours(2L) + @tempo.Duration::minutes(30L)).format_iso(),
    "PT2H30M",
  )
  assert_eq(
    (@tempo.Duration::days(1L) + @tempo.Duration::hours(2L)).format_iso(),
    "P1DT2H",
  )
  assert_eq(@tempo.Duration::milliseconds(500L).format_iso(), "PT0.5S")
  assert_eq(@tempo.Duration::seconds(0L).format_iso(), "PT0S")
  assert_eq(@tempo.Duration::hours(-1L).format_iso(), "-PT1H")
}

///|
test "Duration::humanize formats elapsed components" {
  assert_eq(
    (@tempo.Duration::hours(2L) + @tempo.Duration::minutes(30L)).humanize(),
    "2 hours 30 minutes",
  )
  assert_eq(@tempo.Duration::seconds(1L).humanize(), "1 second")
  assert_eq(
    (@tempo.Duration::days(1L) +
    @tempo.Duration::hours(1L) +
    @tempo.Duration::minutes(1L) +
    @tempo.Duration::seconds(1L)).humanize(),
    "1 day 1 hour 1 minute 1 second",
  )
  assert_eq(@tempo.Duration::seconds(0L).humanize(), "0 seconds")
  assert_eq(@tempo.Duration::milliseconds(500L).humanize(), "0 seconds")
  assert_eq(@tempo.Duration::seconds(-5L).humanize(), "-5 seconds")
  assert_eq(@tempo.Duration::minutes(-90L).humanize(), "-1 hour 30 minutes")
  assert_eq(
    @tempo.Duration::nanoseconds(-9_223_372_036_854_775_808L).humanize(),
    "-106751 days 23 hours 47 minutes 16 seconds",
  )
}

///|
test "Duration::parse_iso fixed-unit components" {
  assert_eq(
    @tempo.Duration::parse_iso("PT2H30M"),
    @tempo.Duration::minutes(150L),
  )
  assert_eq(
    @tempo.Duration::parse_iso("P1DT2H30M45.5S"),
    @tempo.Duration::days(1L) +
    @tempo.Duration::hours(2L) +
    @tempo.Duration::minutes(30L) +
    @tempo.Duration::seconds(45L) +
    @tempo.Duration::milliseconds(500L),
  )
  assert_eq(@tempo.Duration::parse_iso("-PT1H"), @tempo.Duration::hours(-1L))
  assert_eq(@tempo.Duration::parse_iso("PT0S"), @tempo.Duration::seconds(0L))
}

///|
test "Duration::parse_iso round-trips format_iso" {
  let zero = @tempo.Duration::seconds(0L)
  assert_eq(@tempo.Duration::parse_iso(zero.format_iso()), zero)
  let hours_minutes = @tempo.Duration::hours(2L) + @tempo.Duration::minutes(30L)
  assert_eq(
    @tempo.Duration::parse_iso(hours_minutes.format_iso()),
    hours_minutes,
  )
  let days_hours = @tempo.Duration::days(1L) + @tempo.Duration::hours(2L)
  assert_eq(@tempo.Duration::parse_iso(days_hours.format_iso()), days_hours)
  let fractional = @tempo.Duration::nanoseconds(1_234_567_890L)
  assert_eq(@tempo.Duration::parse_iso(fractional.format_iso()), fractional)
  let negative = @tempo.Duration::nanoseconds(-1_234_567_890L)
  assert_eq(@tempo.Duration::parse_iso(negative.format_iso()), negative)
}

///|
test "Duration::parse_iso rejects calendar units but accepts minutes" {
  assert_raises(() => @tempo.Duration::parse_iso("P1Y"))
  assert_raises(() => @tempo.Duration::parse_iso("P3M"))
  assert_eq(@tempo.Duration::parse_iso("PT3M"), @tempo.Duration::minutes(3L))
}

///|
test "Duration::parse_iso rejects malformed and out-of-order components" {
  for
    input in [
      "", "1D", "P", "PT", "P1DT", "PTT1H", "P1D1D", "PT1D", "P1H", "P1S", "P1.5S",
      "PT1H2H", "PT1M2M", "PT1S2S", "PT1S2.5S", "PT1M2H", "PT1S2M", "PT1.5H", "PT1.S",
      "PT.5S", "PT1.2", "PT1", "PT1X", "PTY", "PT-1S", "PT9223372036854775808S",
    ] {
    assert_raises(() => @tempo.Duration::parse_iso(input))
  }
}

///|
test "Duration::parse_iso truncates toward zero before checking nanosecond bounds" {
  for input in ["PT0.0000000009S", "-PT0.0000000009S"] {
    assert_eq(@tempo.Duration::parse_iso(input).as_nanoseconds(), 0L)
  }
  assert_eq(
    @tempo.Duration::parse_iso("-PT1.23456789999S").as_nanoseconds(),
    -1_234_567_899L,
  )
  let max = @tempo.Duration::nanoseconds(9_223_372_036_854_775_807L)
  let min = @tempo.Duration::nanoseconds(-9_223_372_036_854_775_808L)
  assert_eq(@tempo.Duration::parse_iso("PT9223372036.854775807S"), max)
  assert_eq(@tempo.Duration::parse_iso("+PT9223372036.8547758079S"), max)
  assert_eq(@tempo.Duration::parse_iso("-PT9223372036.854775808S"), min)
  assert_eq(@tempo.Duration::parse_iso("-PT9223372036.8547758089S"), min)
  assert_eq(@tempo.Duration::parse_iso(max.format_iso()), max)
  assert_eq(@tempo.Duration::parse_iso(min.format_iso()), min)
  for
    input in [
      "PT9223372036.854775808S", "-PT9223372036.854775809S", "P106751DT24H", "-P106751DT24H",
    ] {
    assert_raises(() => @tempo.Duration::parse_iso(input))
  }
}

///|
test "Duration::parse_iso raises on component overflow" {
  assert_raises(() => @tempo.Duration::parse_iso("PT9223372036854775807H"))
}

///|
fn assert_json_string(json : Json, expected : String) -> Unit raise {
  match json {
    String(actual) => assert_eq(actual, expected)
    _ => assert_true(false)
  }
}

///|
test "JSON serializes tempo values as canonical strings" {
  let date = @tempo.Date::parse("2024-03-15")
  assert_json_string(date.to_json(), "2024-03-15")
  let bce_date = @tempo.Date::new(-44, 3, 15)
  assert_json_string(bce_date.to_json(), "-0044-03-15")
  let time = @tempo.Time::parse("14:31:43.5")
  assert_json_string(time.to_json(), "14:31:43.5")
  let datetime = @tempo.DateTime::parse("2024-07-21T17:11:00Z")
  assert_json_string(datetime.to_json(), "2024-07-21T17:11:00Z")
  let fractional = @tempo.DateTime::parse("2024-03-15T12:34:56.123456789Z")
  assert_json_string(fractional.to_json(), "2024-03-15T12:34:56.123456789Z")
  let duration = @tempo.Duration::hours(2L) + @tempo.Duration::minutes(30L)
  assert_eq(duration.format_iso(), "PT2H30M")
  assert_json_string(duration.to_json(), duration.format_iso())
}

///|
test "JSON deserializes tempo canonical strings" {
  let date = @tempo.Date::parse("2024-03-15")
  assert_eq((@json.from_json(date.to_json()) : @tempo.Date), date)
  let time = @tempo.Time::parse("14:31:43.5")
  assert_eq((@json.from_json(time.to_json()) : @tempo.Time), time)
  let datetime = @tempo.DateTime::parse("2024-03-15T12:34:56.123456789Z")
  assert_eq((@json.from_json(datetime.to_json()) : @tempo.DateTime), datetime)
  let duration = @tempo.Duration::hours(2L) + @tempo.Duration::minutes(30L)
  assert_eq((@json.from_json(duration.to_json()) : @tempo.Duration), duration)
}

///|
test "JSON deserialization rejects non-strings and invalid strings" {
  assert_raises(() => (@json.from_json(Json::number(1)) : @tempo.Date))
  assert_raises(() => (@json.from_json(Json::number(1)) : @tempo.Time))
  assert_raises(() => (@json.from_json(Json::number(1)) : @tempo.DateTime))
  assert_raises(() => (@json.from_json(Json::number(1)) : @tempo.Duration))
  assert_raises(() => {
    (@json.from_json(Json::string("not-a-date")) : @tempo.Date)
  })
  assert_raises(() => {
    (@json.from_json(Json::string("not-a-time")) : @tempo.Time)
  })
  assert_raises(() => {
    (@json.from_json(Json::string("not-a-datetime")) : @tempo.DateTime)
  })
  assert_raises(() => {
    (@json.from_json(Json::string("not-a-duration")) : @tempo.Duration)
  })
}

///|
test "checked duration constructors accept exactly the whole units that fit" {
  for
    (make, scale, limit) in [
      (@tempo.Duration::checked_microseconds, 1_000L, 9_223_372_036_854_775L),
      (@tempo.Duration::checked_milliseconds, 1_000_000L, 9_223_372_036_854L),
      (@tempo.Duration::checked_seconds, 1_000_000_000L, 9_223_372_036L),
      (@tempo.Duration::checked_minutes, 60_000_000_000L, 153_722_867L),
      (@tempo.Duration::checked_hours, 3_600_000_000_000L, 2_562_047L),
      (@tempo.Duration::checked_days, 86_400_000_000_000L, 106_751L),
      (@tempo.Duration::checked_weeks, 604_800_000_000_000L, 15_250L),
    ] {
    for count in [-limit, -1L, 0L, 1L, limit] {
      assert_eq(make(count), Some(@tempo.Duration::nanoseconds(count * scale)))
    }
    for
      count in [
        -9_223_372_036_854_775_808L,
        -limit - 1L,
        limit + 1L,
        9_223_372_036_854_775_807L,
      ] {
      assert_eq(make(count), None)
    }
  }
}

///|
test "Duration::days" {
  let d = @tempo.Duration::days(1L)
  assert_eq(d.as_seconds(), 86_400L)
  assert_eq(d.as_hours(), 24L)
}

///|
test "Duration::weeks" {
  let w = @tempo.Duration::weeks(2L)
  assert_eq(w.as_nanoseconds(), 2L * 7L * 86_400L * 1_000_000_000L)
  assert_eq(w.as_seconds(), 2L * 7L * 86_400L)
  assert_eq(w.as_weeks(), 2L)
}

///|
test "Duration::as_weeks" {
  assert_eq(@tempo.Duration::days(14L).as_weeks(), 2L)
  assert_eq(@tempo.Duration::days(13L).as_weeks(), 1L)
  assert_eq(@tempo.Duration::days(1L).as_weeks(), 0L)
}

///|
test "Duration::days arithmetic" {
  let dt = @tempo.DateTime::parse("2024-01-31T00:00:00Z")
  let dt2 = dt.add(@tempo.Duration::days(1L))
  assert_eq(dt2.date.month, 2)
  assert_eq(dt2.date.day, 1)
}

///|
test "DateTime::now agrees with the host clock in milliseconds" {
  let before = @env.now().reinterpret_as_int64()
  let now = @tempo.DateTime::now()
  let after = @env.now().reinterpret_as_int64()
  let ms = now.to_unix_millis()
  assert_true(before <= ms && ms <= after)
  assert_eq(now.time.nanosecond % 1_000_000, 0)
}

///|
test "Duration::seconds" {
  let d = @tempo.Duration::seconds(90L)
  assert_eq(d.as_seconds(), 90L)
  assert_eq(d.as_minutes(), 1L)
  assert_eq(d.as_nanoseconds(), 90_000_000_000L)
}

///|
test "Duration::minutes" {
  let d = @tempo.Duration::minutes(2L)
  assert_eq(d.as_seconds(), 120L)
}

///|
test "Duration::hours" {
  let d = @tempo.Duration::hours(1L)
  assert_eq(d.as_minutes(), 60L)
}

///|
test "Duration fractional total accessors" {
  assert_eq(@tempo.Duration::milliseconds(1500L).as_seconds_f64(), 1.5)
  assert_eq(@tempo.Duration::minutes(90L).as_hours_f64(), 1.5)
  assert_eq(@tempo.Duration::seconds(30L).as_minutes_f64(), 0.5)
  assert_eq(@tempo.Duration::milliseconds(-1500L).as_seconds_f64(), -1.5)
  assert_eq(@tempo.Duration::seconds(0L).as_hours_f64(), 0.0)
}

///|
test "Duration op_add" {
  let a = @tempo.Duration::seconds(30L)
  let b = @tempo.Duration::seconds(30L)
  let c = a + b
  assert_eq(c.as_seconds(), 60L)
}

///|
test "Duration op_sub" {
  let a = @tempo.Duration::seconds(60L)
  let b = @tempo.Duration::seconds(10L)
  let c = a - b
  assert_eq(c.as_seconds(), 50L)
}

///|
test "Duration op_neg" {
  let d = @tempo.Duration::seconds(5L)
  let neg = -d
  assert_eq(neg.as_nanoseconds(), -5_000_000_000L)
}

///|
test "Duration::abs" {
  assert_eq(@tempo.Duration::seconds(-5L).abs(), @tempo.Duration::seconds(5L))
  assert_eq(@tempo.Duration::seconds(5L).abs(), @tempo.Duration::seconds(5L))
  assert_eq(@tempo.Duration::seconds(0L).abs(), @tempo.Duration::seconds(0L))
  assert_eq(
    @tempo.Duration::nanoseconds(-9_223_372_036_854_775_808L).abs(),
    @tempo.Duration::nanoseconds(9_223_372_036_854_775_807L),
  )
}

///|
test "Duration::is_positive" {
  assert_eq(@tempo.Duration::seconds(1L).is_positive(), true)
  assert_eq(@tempo.Duration::seconds(0L).is_positive(), false)
  assert_eq(@tempo.Duration::seconds(-1L).is_positive(), false)
}

///|
test "Duration::signum" {
  assert_eq(@tempo.Duration::seconds(-1L).signum(), -1)
  assert_eq(@tempo.Duration::seconds(0L).signum(), 0)
  assert_eq(@tempo.Duration::seconds(1L).signum(), 1)
}

///|
test "Duration::multiply" {
  assert_eq(
    @tempo.Duration::seconds(2L).multiply(3L),
    @tempo.Duration::seconds(6L),
  )
  assert_eq(
    @tempo.Duration::seconds(2L).multiply(-1L),
    @tempo.Duration::seconds(-2L),
  )
  assert_eq(
    @tempo.Duration::seconds(2L).multiply(0L),
    @tempo.Duration::seconds(0L),
  )
  assert_eq(
    @tempo.Duration::nanoseconds(9_223_372_036_854_775_807L).multiply(2L),
    @tempo.Duration::nanoseconds(-2L),
  )
}

///|
test "Duration::checked_multiply" {
  assert_true(
    @tempo.Duration::seconds(2L).checked_multiply(3L) ==
    Some(@tempo.Duration::seconds(6L)),
  )
  assert_true(
    @tempo.Duration::nanoseconds(9_223_372_036_854_775_807L).checked_multiply(
      2L,
    )
    is None,
  )
  assert_true(
    @tempo.Duration::nanoseconds(-9_223_372_036_854_775_808L).checked_multiply(
      -1L,
    )
    is None,
  )
  assert_true(
    @tempo.Duration::nanoseconds(9_223_372_036_854_775_807L).checked_multiply(
      0L,
    ) ==
    Some(@tempo.Duration::nanoseconds(0L)),
  )
}

///|
test "Duration::checked_add and checked_sub" {
  assert_true(
    @tempo.Duration::seconds(2L).checked_add(@tempo.Duration::seconds(3L)) ==
    Some(@tempo.Duration::seconds(5L)),
  )
  assert_true(
    @tempo.Duration::nanoseconds(@tempo.DateTime::max_unix_nanos()).checked_add(
      @tempo.Duration::nanoseconds(1L),
    )
    is None,
  )
  assert_true(
    @tempo.Duration::seconds(5L).checked_sub(@tempo.Duration::seconds(3L)) ==
    Some(@tempo.Duration::seconds(2L)),
  )
  assert_true(
    @tempo.Duration::nanoseconds(@tempo.DateTime::min_unix_nanos()).checked_sub(
      @tempo.Duration::nanoseconds(1L),
    )
    is None,
  )
}

///|
test "Duration::divide" {
  assert_eq(
    @tempo.Duration::seconds(6L).divide(2L),
    @tempo.Duration::seconds(3L),
  )
  assert_eq(
    @tempo.Duration::nanoseconds(7L).divide(2L),
    @tempo.Duration::nanoseconds(3L),
  )
  assert_eq(
    @tempo.Duration::nanoseconds(-7L).divide(2L),
    @tempo.Duration::nanoseconds(-3L),
  )
  assert_eq(
    @tempo.Duration::nanoseconds(7L).divide(-2L),
    @tempo.Duration::nanoseconds(-3L),
  )
  assert_eq(
    @tempo.Duration::nanoseconds(-7L).divide(-2L),
    @tempo.Duration::nanoseconds(3L),
  )
  assert_raises(() => @tempo.Duration::seconds(1L).divide(0L))
  assert_raises(() => {
    @tempo.Duration::nanoseconds(-9_223_372_036_854_775_808L).divide(-1L)
  })
}

///|
test "Duration compare" {
  let a = @tempo.Duration::seconds(1L)
  let b = @tempo.Duration::seconds(2L)
  assert_eq(a < b, true)
  assert_eq(b > a, true)
  assert_eq(a == a, true)
}

///|
test "DateTime::add" {
  let dt = @tempo.DateTime::from_unix_seconds(0L)
  let dt2 = dt.add(@tempo.Duration::hours(1L))
  assert_eq(dt2.time.hour, 1)
  assert_eq(dt2.to_unix_seconds(), 3600L)
}

///|
test "DateTime::sub" {
  let dt = @tempo.DateTime::from_unix_seconds(3600L)
  let dt2 = dt.sub(@tempo.Duration::hours(1L))
  assert_eq(dt2.to_unix_seconds(), 0L)
}

///|
test "DateTime::diff" {
  let a = @tempo.DateTime::from_unix_seconds(0L)
  let b = @tempo.DateTime::from_unix_seconds(3600L)
  let d = b.diff(a)
  assert_eq(d.as_hours(), 1L)
}

///|
test "DateTime::diff negative" {
  let a = @tempo.DateTime::from_unix_seconds(3600L)
  let b = @tempo.DateTime::from_unix_seconds(0L)
  let d = b.diff(a)
  assert_eq(d.as_nanoseconds(), -3_600_000_000_000L)
}

///|
test "DateTime::checked_add and checked_sub" {
  let epoch = @tempo.DateTime::epoch()
  let one_hour = @tempo.Duration::hours(1L)
  assert_true(epoch.checked_add(one_hour) == Some(epoch.add(one_hour)))
  assert_true(epoch.checked_sub(one_hour) == Some(epoch.sub(one_hour)))
  let far_future = @tempo.DateTime::parse("3000-01-01T00:00:00Z")
  assert_true(far_future.checked_add(@tempo.Duration::seconds(1L)) is None)
  assert_true(far_future.checked_sub(@tempo.Duration::seconds(1L)) is None)
  assert_true(
    @tempo.DateTime::from_unix_nanos(@tempo.DateTime::max_unix_nanos()).checked_add(
      @tempo.Duration::nanoseconds(1L),
    )
    is None,
  )
  assert_true(
    @tempo.DateTime::from_unix_nanos(@tempo.DateTime::min_unix_nanos()).checked_sub(
      @tempo.Duration::nanoseconds(1L),
    )
    is None,
  )
}

///|
test "DateTime::checked_diff" {
  let epoch = @tempo.DateTime::epoch()
  let later = epoch.add(@tempo.Duration::hours(1L))
  assert_true(later.checked_diff(epoch) == Some(@tempo.Duration::hours(1L)))
  let far_future = @tempo.DateTime::parse("3000-01-01T00:00:00Z")
  assert_true(far_future.checked_diff(epoch) is None)
  assert_true(epoch.checked_diff(far_future) is None)
}

///|
test "DateTime::checked_diff detects overflow between representable instants" {
  let min = @tempo.DateTime::from_unix_nanos(-9_223_372_036_854_775_808L)
  let max = @tempo.DateTime::from_unix_nanos(9_223_372_036_854_775_807L)
  assert_eq(max.checked_diff(min), None)
  assert_eq(min.checked_diff(max), None)
  assert_eq(max.checked_diff(@tempo.DateTime::from_unix_nanos(-1L)), None)
  assert_eq(min.checked_diff(@tempo.DateTime::from_unix_nanos(1L)), None)
}

///|
test "DateTime::add crosses day boundary" {
  let dt = @tempo.DateTime::parse("2024-03-15T23:00:00Z")
  let dt2 = dt.add(@tempo.Duration::hours(2L))
  assert_eq(dt2.date.day, 16)
  assert_eq(dt2.time.hour, 1)
}

///|
test "DateTime::add crosses month boundary" {
  let dt = @tempo.DateTime::parse("2024-01-31T12:00:00Z")
  let dt2 = dt.add(@tempo.Duration::hours(24L))
  assert_eq(dt2.date.month, 2)
  assert_eq(dt2.date.day, 1)
}

///|
test "DateTime compare" {
  let a = @tempo.DateTime::from_unix_seconds(0L)
  let b = @tempo.DateTime::from_unix_seconds(1L)
  assert_eq(a < b, true)
  assert_eq(b > a, true)
  assert_eq(a == a, true)
}

///|
test "core types are hash collection keys" {
  let dates : Map[@tempo.Date, String] = Map([])
  dates.set(@tempo.Date::new(2024, 1, 1), "new-year")
  dates.set(@tempo.Date::new(2024, 2, 29), "leap")
  assert_true(dates.get(@tempo.Date::new(2024, 1, 1)) == Some("new-year"))
  assert_true(dates.get(@tempo.Date::new(2024, 2, 29)) == Some("leap"))
  let date_set : Set[@tempo.Date] = Set([
    @tempo.Date::new(2024, 1, 1),
    @tempo.Date::new(2024, 2, 29),
  ])
  assert_eq(date_set.contains(@tempo.Date::new(2024, 2, 29)), true)
  let times : Map[@tempo.Time, Int32] = Map([])
  times.set(@tempo.Time::new(9, 30, 0, 0), 1)
  times.set(@tempo.Time::new(17, 45, 30, 123), 2)
  assert_true(times.get(@tempo.Time::new(9, 30, 0, 0)) == Some(1))
  assert_true(times.get(@tempo.Time::new(17, 45, 30, 123)) == Some(2))
  let time_set : Set[@tempo.Time] = Set([
    @tempo.Time::new(9, 30, 0, 0),
    @tempo.Time::new(17, 45, 30, 123),
  ])
  assert_eq(time_set.contains(@tempo.Time::new(17, 45, 30, 123)), true)
  let date_times : Map[@tempo.DateTime, Int32] = Map([])
  date_times.set(@tempo.DateTime::parse("2024-01-01T00:00:00Z"), 1)
  date_times.set(@tempo.DateTime::parse("2024-02-29T12:30:00Z"), 2)
  assert_true(
    date_times.get(@tempo.DateTime::parse("2024-01-01T00:00:00Z")) == Some(1),
  )
  assert_true(
    date_times.get(@tempo.DateTime::parse("2024-02-29T12:30:00Z")) == Some(2),
  )
  let date_time_set : Set[@tempo.DateTime] = Set([
    @tempo.DateTime::parse("2024-01-01T00:00:00Z"),
    @tempo.DateTime::parse("2024-02-29T12:30:00Z"),
  ])
  assert_eq(
    date_time_set.contains(@tempo.DateTime::parse("2024-02-29T12:30:00Z")),
    true,
  )
  let durations : Map[@tempo.Duration, String] = Map([])
  durations.set(@tempo.Duration::seconds(5L), "short")
  durations.set(@tempo.Duration::hours(2L), "long")
  assert_true(durations.get(@tempo.Duration::seconds(5L)) == Some("short"))
  assert_true(durations.get(@tempo.Duration::hours(2L)) == Some("long"))
  let duration_set : Set[@tempo.Duration] = Set([
    @tempo.Duration::seconds(5L),
    @tempo.Duration::hours(2L),
  ])
  assert_eq(duration_set.contains(@tempo.Duration::hours(2L)), true)
}

///|
test "DateTime comparison helpers and elapsed wrappers" {
  let dt = @tempo.DateTime::parse("2024-03-15T12:00:00Z")
  let dt2 = dt.add(@tempo.Duration::hours(2L))
  let dt3 = dt.add(@tempo.Duration::hours(3L))
  assert_eq(dt.is_before(dt2), true)
  assert_eq(dt2.is_before(dt), false)
  assert_eq(dt2.is_after(dt), true)
  assert_eq(dt.is_after(dt2), false)
  assert_eq(dt3.min(dt), dt)
  assert_eq(dt.max(dt3), dt3)
  assert_eq(dt.clamp(dt2, dt3), dt2)
  assert_eq(dt2.clamp(dt, dt3), dt2)
  assert_eq(dt3.clamp(dt, dt2), dt2)
  assert_eq(dt2.since(dt).as_hours(), 2L)
  assert_eq(dt.until(dt2).as_hours(), 2L)
  assert_eq(dt.since(dt2).as_hours(), -2L)
}

///|
test "Show Date" {
  let d = @tempo.Date::new(2024, 3, 5)
  inspect(d, content="2024-03-05")
}

///|
test "Show Date negative year" {
  let d = @tempo.Date::new(-500, 6, 15)
  inspect(d, content="-0500-06-15")
}

///|
test "Show Date negative year -0001" {
  let d = @tempo.Date::new(-1, 1, 1)
  inspect(d, content="-0001-01-01")
}

///|
test "Show Time" {
  let t = @tempo.Time::new(9, 5, 3, 0)
  inspect(t, content="09:05:03")
}

///|
test "Show DateTime" {
  let dt = @tempo.DateTime::from_unix_seconds(1710506096L)
  inspect(dt, content="2024-03-15T12:34:56Z")
}

///|
test "Show DateTime negative year" {
  let d = @tempo.Date::new(-500, 6, 15)
  let t = @tempo.Time::new(12, 0, 0, 0)
  let dt = @tempo.DateTime::new(d, t)
  inspect(dt, content="-0500-06-15T12:00:00Z")
}

///|
test "Show Duration zero" {
  let d = @tempo.Duration::seconds(0L)
  inspect(d, content="0s")
}

///|
test "Show Duration seconds" {
  let d = @tempo.Duration::seconds(5L)
  inspect(d, content="5s")
}

///|
test "Show Duration hours minutes seconds" {
  let d = @tempo.Duration::seconds(3661L)
  inspect(d, content="1h1m1s")
}

///|
test "Show Duration negative" {
  let d = -@tempo.Duration::seconds(5L)
  inspect(d, content="-5s")
}

// ─── Duration constructors/accessors (audit 3.1) ─────────────────────────────

///|
test "Duration::nanoseconds" {
  let d = @tempo.Duration::nanoseconds(42L)
  assert_eq(d.as_nanoseconds(), 42L)
}

///|
test "Duration::microseconds" {
  let d = @tempo.Duration::microseconds(100L)
  assert_eq(d.as_nanoseconds(), 100_000L)
  assert_eq(d.as_microseconds(), 100L)
}

///|
test "Duration::milliseconds" {
  let d = @tempo.Duration::milliseconds(5L)
  assert_eq(d.as_nanoseconds(), 5_000_000L)
  assert_eq(d.as_milliseconds(), 5L)
}

// ─── Time::new validation (audit 3.2) ────────────────────────────────────────

///|
test "Time::new invalid minute" {
  assert_raises(() => @tempo.Time::new(0, 60, 0, 0))
}

///|
test "Time::new invalid second" {
  assert_raises(() => @tempo.Time::new(0, 0, 60, 0))
}

///|
test "Time::new invalid nanosecond negative" {
  assert_raises(() => @tempo.Time::new(0, 0, 0, -1))
}

///|
test "Time::new invalid nanosecond upper" {
  assert_raises(() => @tempo.Time::new(0, 0, 0, 1_000_000_000))
}

// ─── Duration Show branches (audit 3.3) ──────────────────────────────────────

///|
test "Show Duration milliseconds" {
  inspect(@tempo.Duration::milliseconds(500L), content="0s500ms")
}

///|
test "Show Duration microseconds" {
  inspect(@tempo.Duration::microseconds(1L), content="0s1µs")
}

///|
test "Show Duration nanoseconds" {
  inspect(@tempo.Duration::nanoseconds(1L), content="0s1ns")
}

///|
test "Show Duration complex" {
  let d = @tempo.Duration::hours(1L) + @tempo.Duration::milliseconds(500L)
  inspect(d, content="1h500ms")
}

///|
test "Show Duration negative complex" {
  let d = -(@tempo.Duration::hours(1L) + @tempo.Duration::milliseconds(500L))
  inspect(d, content="-1h500ms")
}

///|
test "Show Duration Int64::min_value" {
  // Regression: -ns overflowed back to min_value before divide-first fix.
  let d = @tempo.Duration::nanoseconds(-9_223_372_036_854_775_808L)
  inspect(d, content="-2562047h47m16s854ms775µs808ns")
}

///|
test "Show Duration Int64::max_value" {
  let d = @tempo.Duration::nanoseconds(9_223_372_036_854_775_807L)
  inspect(d, content="2562047h47m16s854ms775µs807ns")
}

// ─── Parsing error paths (audit 3.4) ─────────────────────────────────────────

///|
test "DateTime::parse unexpected EOF in digits" {
  assert_raises(() => @tempo.DateTime::parse("2024-03-1"))
}

///|
test "parsers raise on unpaired surrogates" {
  let high = "\u{1F600}".unsafe_substring(start=0, end=1)
  for input in [high, "0000\{high}0"] {
    assert_raises(() => @tempo.Date::parse(input))
    assert_raises(() => @tempo.Date::parse_ordinal(input))
    assert_raises(() => @tempo.Date::parse_iso_week(input))
    assert_raises(() => @tempo.YearMonth::parse(input))
    assert_raises(() => @tempo.Time::parse(input))
    assert_raises(() => @tempo.DateTime::parse(input))
    assert_raises(() => @tempo.FixedOffsetDateTime::parse(input))
    assert_raises(() => @tempo.Duration::parse_iso(input))
    assert_raises(() => @tempo.Period::parse(input))
  }
}

///|
test "DateTime::parse bad separator" {
  assert_raises(() => @tempo.DateTime::parse("2024-03-15X12:00:00Z"))
}

///|
test "DateTime::parse dot without fraction" {
  assert_raises(() => @tempo.DateTime::parse("2024-03-15T12:00:00.Z"))
}

///|
test "DateTime::parse bad timezone char" {
  assert_raises(() => @tempo.DateTime::parse("2024-03-15T12:00:00Q"))
}

///|
test "DateTime::parse trailing after Z" {
  assert_raises(() => @tempo.DateTime::parse("2024-03-15T12:00:00Zextra"))
}

// ─── Edge cases (audit 3.5) ──────────────────────────────────────────────────

///|
test "Date::add_days zero is identity" {
  let d = @tempo.Date::new(2024, 6, 15)
  let d2 = d.add_days(0)
  assert_eq(d, d2)
}

///|
test "Date::add_days across year boundary" {
  let d = @tempo.Date::new(2024, 12, 31)
  let d2 = d.add_days(1)
  assert_eq(d2.year, 2025)
  assert_eq(d2.month, 1)
  assert_eq(d2.day, 1)
}

///|
test "days_in_month invalid month" {
  assert_eq(@tempo.days_in_month(2024, 0), 0)
  assert_eq(@tempo.days_in_month(2024, 13), 0)
}

///|
test "DateTime::from_unix_nanos negative" {
  let dt = @tempo.DateTime::from_unix_nanos(-1L)
  assert_eq(dt.date.year, 1969)
  assert_eq(dt.date.month, 12)
  assert_eq(dt.date.day, 31)
  assert_eq(dt.time.hour, 23)
  assert_eq(dt.time.minute, 59)
  assert_eq(dt.time.second, 59)
  assert_eq(dt.time.nanosecond, 999_999_999)
}

///|
test "Show TempoError" {
  let err = @tempo.TempoError("test message")
  inspect(err, content="TempoError: test message")
}

// ─── Coverage: pad9 branches (nanosecond widths 1–8 digits) ──────────────────

///|
test "DateTime::format nanosecond 1 ns" {
  let base = 1710506096L * 1_000_000_000L
  let dt = @tempo.DateTime::from_unix_nanos(base + 1L)
  assert_eq(dt.format(), "2024-03-15T12:34:56.000000001Z")
}

///|
test "DateTime::format nanosecond 12 ns" {
  let base = 1710506096L * 1_000_000_000L
  let dt = @tempo.DateTime::from_unix_nanos(base + 12L)
  assert_eq(dt.format(), "2024-03-15T12:34:56.000000012Z")
}

///|
test "DateTime::format nanosecond 123 ns" {
  let base = 1710506096L * 1_000_000_000L
  let dt = @tempo.DateTime::from_unix_nanos(base + 123L)
  assert_eq(dt.format(), "2024-03-15T12:34:56.000000123Z")
}

///|
test "DateTime::format nanosecond 1234 ns" {
  let base = 1710506096L * 1_000_000_000L
  let dt = @tempo.DateTime::from_unix_nanos(base + 1234L)
  assert_eq(dt.format(), "2024-03-15T12:34:56.000001234Z")
}

///|
test "DateTime::format nanosecond 12345 ns" {
  let base = 1710506096L * 1_000_000_000L
  let dt = @tempo.DateTime::from_unix_nanos(base + 12_345L)
  assert_eq(dt.format(), "2024-03-15T12:34:56.000012345Z")
}

///|
test "DateTime::format nanosecond 123456 ns" {
  let base = 1710506096L * 1_000_000_000L
  let dt = @tempo.DateTime::from_unix_nanos(base + 123_456L)
  assert_eq(dt.format(), "2024-03-15T12:34:56.000123456Z")
}

///|
test "DateTime::format nanosecond 1234567 ns" {
  let base = 1710506096L * 1_000_000_000L
  let dt = @tempo.DateTime::from_unix_nanos(base + 1_234_567L)
  assert_eq(dt.format(), "2024-03-15T12:34:56.001234567Z")
}

///|
test "DateTime::format nanosecond 12345678 ns" {
  let base = 1710506096L * 1_000_000_000L
  let dt = @tempo.DateTime::from_unix_nanos(base + 12_345_678L)
  assert_eq(dt.format(), "2024-03-15T12:34:56.012345678Z")
}

// ─── Coverage: pad4 2–3 digit year ───────────────────────────────────────────

///|
test "Date::format 3-digit year" {
  let d = @tempo.Date::new(500, 6, 15)
  assert_eq(d.format(), "0500-06-15")
}

///|
test "Date::format 2-digit year" {
  let d = @tempo.Date::new(50, 1, 1)
  assert_eq(d.format(), "0050-01-01")
}

// ─── Coverage: consume wrong-char branch ─────────────────────────────────────

///|
test "DateTime::parse wrong separator in date" {
  // '/' instead of '-' triggers consume's wrong-char branch
  assert_raises(() => @tempo.DateTime::parse("2024/03-15T12:00:00Z"))
}

// ─── Coverage: EOF-in-parse branches ─────────────────────────────────────────

///|
test "DateTime::parse EOF before T" {
  assert_raises(() => @tempo.DateTime::parse("2024-03-15"))
}

///|
test "DateTime::parse EOF before timezone" {
  assert_raises(() => @tempo.DateTime::parse("2024-03-15T12:00:00"))
}

// ─── New API: Duration::as_days, is_zero, is_negative ────────────────────────

///|
test "Duration::as_days" {
  assert_eq(@tempo.Duration::days(3L).as_days(), 3L)
  assert_eq(@tempo.Duration::hours(48L).as_days(), 2L)
  assert_eq(@tempo.Duration::hours(25L).as_days(), 1L)
}

///|
test "Duration::is_zero" {
  assert_eq(@tempo.Duration::seconds(0L).is_zero(), true)
  assert_eq(@tempo.Duration::seconds(1L).is_zero(), false)
  assert_eq((-@tempo.Duration::seconds(1L)).is_zero(), false)
}

///|
test "Duration::is_negative" {
  assert_eq(@tempo.Duration::seconds(-1L).is_negative(), true)
  assert_eq((-@tempo.Duration::seconds(5L)).is_negative(), true)
  assert_eq(@tempo.Duration::seconds(1L).is_negative(), false)
  assert_eq(@tempo.Duration::seconds(0L).is_negative(), false)
}

// ─── Coverage: consume EOF branch ────────────────────────────────────────────

///|
test "DateTime::parse truncated mid-date separator" {
  // Only year-month, no day separator — consume('-', ...) hits EOF
  assert_raises(() => @tempo.DateTime::parse("2024-03"))
}

// ─── Edge-case tests ─────────────────────────────────────────────────────────

///|
test "DateTime::parse lowercase z" {
  let dt = @tempo.DateTime::parse("2024-03-15T12:34:56z")
  assert_eq(dt.to_unix_seconds(), 1710506096L)
}

///|
test "Date::day_of_week BCE" {
  // Independent equivalents in years 799, 700 and 400 (two Gregorian cycles later).
  assert_eq(@tempo.Date::new(-1, 12, 31).day_of_week(), 5)
  assert_eq(@tempo.Date::new(-100, 2, 28).day_of_week(), 3)
  assert_eq(@tempo.Date::new(-100, 3, 1).day_of_week(), 4)
  assert_eq(@tempo.Date::new(-400, 2, 29).day_of_week(), 2)
  assert_eq(@tempo.Date::new(-400, 3, 1).day_of_week(), 3)
}

///|
test "Date::day_of_year leap Feb 29" {
  assert_eq(@tempo.Date::new(2024, 2, 29).day_of_year(), 60)
}

///|
test "Date::add_days large positive" {
  let d = @tempo.Date::new(2024, 1, 1)
  let d2 = d.add_days(10_000)
  // 10000 days from 2024-01-01 ≈ 2051-05-19
  assert_eq(d2.year, 2051)
  assert_eq(d2.month, 5)
  assert_eq(d2.day, 19)
}

///|
test "Date::add_days large negative" {
  let d = @tempo.Date::new(2024, 1, 1)
  let d2 = d.add_days(-10_000)
  assert_eq(d2.year, 1996)
  assert_eq(d2.month, 8)
  assert_eq(d2.day, 15)
}

///|
test "Date::add_days round-trips beyond old Int overflow boundary" {
  let d = @tempo.Date::new(6_000_000, 2, 28)
  let d2 = d.add_days(367)
  assert_eq(d2, @tempo.Date::new(6_000_001, 3, 1))
  assert_eq(d2.add_days(-367), d)
  let bce = @tempo.Date::new(-6_000_000, 3, 1)
  let bce2 = bce.add_days(-10_000)
  assert_eq(bce2, @tempo.Date::new(-6_000_028, 10, 14))
  assert_eq(bce2.add_days(10_000), bce)
}

///|
test "Date epoch-day round-trips beyond old Int overflow boundary" {
  let t = @tempo.Time::new(0, 0, 0, 0)
  let future = @tempo.Date::new(6_000_000, 2, 29)
  assert_eq(
    @tempo.DateTime::from_unix_seconds(
      @tempo.DateTime::new(future, t).to_unix_seconds(),
    ).date,
    future,
  )
  let past = @tempo.Date::new(-6_000_000, 3, 1)
  assert_eq(
    @tempo.DateTime::from_unix_seconds(
      @tempo.DateTime::new(past, t).to_unix_seconds(),
    ).date,
    past,
  )
}

///|
test "Duration::as_days round-trip" {
  let d = @tempo.Duration::days(365L)
  assert_eq(d.as_days(), 365L)
}

///|
test "Date::parse roundtrip 2-digit year" {
  let d = @tempo.Date::new(50, 3, 5)
  assert_eq(d.format(), "0050-03-05")
}

///|
fn date_interval(start : @tempo.Date, end : @tempo.Date) -> @tempo.DateInterval {
  { start, end, }
}

///|
fn interval(start : @tempo.DateTime, end : @tempo.DateTime) -> @tempo.Interval {
  { start, end, }
}

///|
test "DateInterval::contains includes both date boundaries" {
  let start = @tempo.Date::new(2024, 1, 1)
  let end = @tempo.Date::new(2024, 1, 10)
  let range = date_interval(start, end)
  assert_eq(range.contains(start), true)
  assert_eq(range.contains(@tempo.Date::new(2024, 1, 5)), true)
  assert_eq(range.contains(end), true)
  assert_eq(range.contains(@tempo.Date::new(2023, 12, 31)), false)
  assert_eq(range.contains(@tempo.Date::new(2024, 1, 11)), false)
}

///|
test "DateInterval::overlaps includes touching inclusive ends" {
  let range = date_interval(
    @tempo.Date::new(2024, 1, 1),
    @tempo.Date::new(2024, 1, 10),
  )
  let touching = date_interval(
    @tempo.Date::new(2024, 1, 10),
    @tempo.Date::new(2024, 1, 12),
  )
  let inside = date_interval(
    @tempo.Date::new(2024, 1, 3),
    @tempo.Date::new(2024, 1, 4),
  )
  let disjoint = date_interval(
    @tempo.Date::new(2024, 1, 11),
    @tempo.Date::new(2024, 1, 12),
  )
  assert_eq(range.overlaps(touching), true)
  assert_eq(touching.overlaps(range), true)
  assert_eq(range.overlaps(inside), true)
  assert_eq(range.overlaps(disjoint), false)
}

///|
test "DateInterval::intersection uses inclusive bounds" {
  let range = date_interval(
    @tempo.Date::new(2024, 1, 1),
    @tempo.Date::new(2024, 1, 10),
  )
  let overlapping = date_interval(
    @tempo.Date::new(2024, 1, 5),
    @tempo.Date::new(2024, 1, 12),
  )
  let touching = date_interval(
    @tempo.Date::new(2024, 1, 10),
    @tempo.Date::new(2024, 1, 12),
  )
  let disjoint = date_interval(
    @tempo.Date::new(2024, 1, 11),
    @tempo.Date::new(2024, 1, 12),
  )
  let gap_a = date_interval(
    @tempo.Date::new(2024, 1, 1),
    @tempo.Date::new(2024, 1, 5),
  )
  let gap_b = date_interval(
    @tempo.Date::new(2024, 1, 10),
    @tempo.Date::new(2024, 1, 15),
  )
  assert_true(
    range.intersection(overlapping) ==
    Some(
      date_interval(@tempo.Date::new(2024, 1, 5), @tempo.Date::new(2024, 1, 10)),
    ),
  )
  assert_true(
    range.intersection(touching) ==
    Some(
      date_interval(
        @tempo.Date::new(2024, 1, 10),
        @tempo.Date::new(2024, 1, 10),
      ),
    ),
  )
  assert_true(range.intersection(disjoint) is None)
  assert_true(gap_a.intersection(gap_b) is None)
}

///|
test "DateInterval::length_in_days is inclusive" {
  let ten_days = date_interval(
    @tempo.Date::new(2024, 1, 1),
    @tempo.Date::new(2024, 1, 10),
  )
  let one_day = date_interval(
    @tempo.Date::new(2024, 1, 10),
    @tempo.Date::new(2024, 1, 10),
  )
  assert_eq(ten_days.length_in_days(), 10)
  assert_eq(one_day.length_in_days(), 1)
}

///|
test "Interval::contains includes start and excludes end" {
  let start = @tempo.DateTime::parse("2024-01-01T00:00:00Z")
  let end = start.add(@tempo.Duration::hours(2L))
  let end_minus_one_ns = end.sub(@tempo.Duration::nanoseconds(1L))
  let range = interval(start, end)
  assert_eq(range.contains(start), true)
  assert_eq(range.contains(start.add(@tempo.Duration::hours(1L))), true)
  assert_eq(range.contains(end_minus_one_ns), true)
  assert_eq(range.contains(end), false)
  assert_eq(range.contains(start.sub(@tempo.Duration::nanoseconds(1L))), false)
}

///|
test "Interval::overlaps treats touching half-open bounds as disjoint" {
  let start = @tempo.DateTime::parse("2024-01-01T00:00:00Z")
  let end = start.add(@tempo.Duration::hours(2L))
  let range = interval(start, end)
  let overlapping = interval(
    start.add(@tempo.Duration::hours(1L)),
    start.add(@tempo.Duration::hours(3L)),
  )
  let touching_after = interval(end, end.add(@tempo.Duration::hours(1L)))
  let touching_before = interval(start.sub(@tempo.Duration::hours(1L)), start)
  assert_eq(range.overlaps(overlapping), true)
  assert_eq(range.overlaps(touching_after), false)
  assert_eq(touching_after.overlaps(range), false)
  assert_eq(range.overlaps(touching_before), false)
}

///|
test "Interval::overlaps rejects empty intervals inside a range" {
  let cases = [
    ("1969-12-31T23:59:59Z", "1970-01-01T00:00:00Z", "1970-01-01T00:00:01Z"),
    (
      "2400-02-29T23:59:59.999999998Z", "2400-02-29T23:59:59.999999999Z", "2400-03-01T00:00:00Z",
    ),
  ]
  for (start_text, middle_text, end_text) in cases {
    let start = @tempo.DateTime::parse(start_text)
    let middle = @tempo.DateTime::parse(middle_text)
    let end = @tempo.DateTime::parse(end_text)
    let range = interval(start, end)
    assert_eq(range.overlaps(interval(middle, end)), true)
    for instant in [start, middle, end] {
      let empty = interval(instant, instant)
      assert_eq(empty.contains(instant), false)
      assert_eq(range.intersection(empty), None)
      assert_eq(empty.intersection(range), None)
      assert_eq(range.overlaps(empty), false)
      assert_eq(empty.overlaps(range), false)
      assert_eq(empty.overlaps(empty), false)
    }
  }
}

///|
test "Interval::intersection uses half-open bounds" {
  let start = @tempo.DateTime::parse("2024-01-01T00:00:00Z")
  let end = start.add(@tempo.Duration::hours(2L))
  let range = interval(start, end)
  let overlapping = interval(
    start.add(@tempo.Duration::hours(1L)),
    start.add(@tempo.Duration::hours(3L)),
  )
  let touching = interval(end, end.add(@tempo.Duration::hours(1L)))
  let gap = interval(
    end.add(@tempo.Duration::hours(1L)),
    end.add(@tempo.Duration::hours(2L)),
  )
  assert_true(
    range.intersection(overlapping) ==
    Some(interval(start.add(@tempo.Duration::hours(1L)), end)),
  )
  assert_true(range.intersection(touching) is None)
  assert_true(range.intersection(gap) is None)
}

///|
test "Interval::to_duration returns end minus start" {
  let start = @tempo.DateTime::parse("2024-01-01T00:00:00Z")
  let range = interval(start, start.add(@tempo.Duration::hours(2L)))
  assert_eq(range.to_duration(), @tempo.Duration::hours(2L))
}

///|
test "Interval::to_duration_checked checks elapsed nanoseconds independently of epoch" {
  let start = @tempo.DateTime::parse("1800-01-01T00:00:00Z")
  let end = @tempo.DateTime::parse("2100-01-01T00:00:00Z")
  assert_eq(interval(start, end).to_duration_checked(), None)
  let epoch = @tempo.DateTime::epoch()
  let max = @tempo.DateTime::parse("2262-04-11T23:47:16.854775807Z")
  assert_eq(
    interval(epoch, max).to_duration_checked(),
    Some(@tempo.Duration::nanoseconds(9_223_372_036_854_775_807L)),
  )
  assert_eq(
    interval(epoch, max.with_nanosecond(854_775_808)).to_duration_checked(),
    None,
  )
  let far = @tempo.DateTime::parse("3000-01-01T00:00:00Z")
  assert_eq(
    interval(far, far).to_duration_checked(),
    Some(@tempo.Duration::nanoseconds(0L)),
  )
  let earlier = @tempo.DateTime::parse("2999-12-31T23:59:59.999999999Z")
  assert_eq(
    interval(earlier, far).to_duration_checked(),
    Some(@tempo.Duration::nanoseconds(1L)),
  )
  // The whole seconds alone overflow. Borrowing from the start fraction saves one second.
  let a = @tempo.DateTime::parse("1970-01-01T00:00:00.999999999Z")
  let b = @tempo.DateTime::parse("2262-04-11T23:47:17.854775806Z")
  assert_eq(
    interval(a, b).to_duration_checked(),
    Some(@tempo.Duration::nanoseconds(9_223_372_036_854_775_807L)),
  )
  assert_eq(
    interval(a, b.with_nanosecond(854_775_807)).to_duration_checked(),
    None,
  )
  let first = far.with_year(@int.MIN_VALUE)
  let last = far.with_year(@int.MAX_VALUE)
  assert_eq(interval(first, last).to_duration_checked(), None)
}

///|
test "explicit trait methods remain callable" {
  let date = @tempo.Date::new(2024, 3, 15)
  let tomorrow = date.add_days(1)
  assert_true(date.equal(date))
  assert_true(date.not_equal(tomorrow))
  assert_true(date.compare(tomorrow) < 0)
  assert_true(date.op_lt(tomorrow))
  assert_true(date.op_le(date))
  assert_true(tomorrow.op_gt(date))
  assert_true(date.op_ge(date))
  assert_eq(date.hash(), @tempo.Date::new(2024, 3, 15).hash())
  assert_eq(
    date.to_repr().to_string(),
    @tempo.Date::new(2024, 3, 15).to_repr().to_string(),
  )
  assert_eq(date.to_string(), date.format())
  let _ = @tempo.Date::from_json
  assert_eq((@json.from_json(date.to_json()) : @tempo.Date), date)
  let hour = @tempo.Duration::hours(1L)
  let minute = @tempo.Duration::minutes(1L)
  assert_eq(hour.add(minute), hour + minute)
  assert_eq(hour.sub(minute), hour - minute)
  assert_eq(hour.neg(), -hour)
}
