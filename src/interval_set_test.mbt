///|
fn nanos_range(start : Int64, end : Int64) -> @tempo.Interval {
  interval(
    @tempo.DateTime::from_unix_nanos(start),
    @tempo.DateTime::from_unix_nanos(end),
  )
}

///|
test "IntervalSet merges touching ranges, drops empty ranges and owns its bounds" {
  let input = [
    nanos_range(4L, 9L),
    nanos_range(2L, 2L),
    nanos_range(-3L, 0L),
    nanos_range(5L, 7L),
    nanos_range(0L, 4L),
    nanos_range(4L, 9L),
    nanos_range(20L, 11L),
    nanos_range(11L, 13L),
  ]
  let original = input.copy()
  let set = @tempo.IntervalSet::from_array(input)
  let expected = [nanos_range(-3L, 9L), nanos_range(11L, 13L)]
  assert_eq(input, original)
  assert_eq(set.to_array(), expected)
  input.clear()
  let result = set.to_array()
  result.clear()
  assert_eq(set.to_array(), expected)
  assert_eq(
    set.total_duration_checked(),
    Some(@tempo.Duration::nanoseconds(14L)),
  )
  for
    (n, inside) in [
      (-4L, false),
      (-3L, true),
      (-1L, true),
      (9L, false),
      (10L, false),
      (11L, true),
      (13L, false),
      (15L, false),
    ] {
    assert_eq(set.contains(@tempo.DateTime::from_unix_nanos(n)), inside)
  }
}

///|
test "IntervalSet counts concurrent work once and clips gaps to the window" {
  let calls = @tempo.IntervalSet::from_array([
    nanos_range(30L, 80L),
    nanos_range(0L, 50L),
  ])
  let window = nanos_range(0L, 100L)
  assert_eq(
    calls.total_duration_checked(),
    Some(@tempo.Duration::nanoseconds(80L)),
  )
  assert_eq(calls.gaps(window).to_array(), [nanos_range(80L, 100L)])
  let busy = @tempo.IntervalSet::from_array([
    nanos_range(-5L, 7L),
    nanos_range(20L, 23L),
    nanos_range(96L, 150L),
  ])
  assert_eq(busy.gaps(window).to_array(), [
    nanos_range(7L, 20L),
    nanos_range(23L, 96L),
  ])
  assert_true(busy.gaps(nanos_range(2L, 2L)).is_empty())
  assert_true(busy.gaps(nanos_range(5L, -2L)).is_empty())
  assert_eq(@tempo.IntervalSet::from_array([]).gaps(window).to_array(), [window])
}

///|
test "IntervalSet checks each span and the total, even outside the Unix nanosecond range" {
  let max = 9_223_372_036_854_775_807L
  let full = nanos_range(0L, max)
  let far = @tempo.DateTime::epoch().with_year(@int.MAX_VALUE)
  let one = interval(far, far.with_nanosecond(1))
  let first = far.with_year(@int.MIN_VALUE)
  let wide = @tempo.IntervalSet::from_array([interval(first, far)])
  assert_eq(wide.total_duration_checked(), None)
  assert_eq(
    @tempo.IntervalSet::from_array([full, full]).total_duration_checked(),
    Some(@tempo.Duration::nanoseconds(max)),
  )
  assert_eq(
    @tempo.IntervalSet::from_array([full, one]).total_duration_checked(),
    None,
  )
  let exact = @tempo.IntervalSet::from_array([nanos_range(0L, max - 1L), one])
  assert_eq(
    exact.total_duration_checked(),
    Some(@tempo.Duration::nanoseconds(max)),
  )
  assert_eq(exact.difference(wide).to_array(), [one])
  assert_eq(
    exact.difference(wide).total_duration_checked(),
    Some(@tempo.Duration::nanoseconds(1L)),
  )
}

///|
test "DateIntervalSet keeps inclusive leap days and groups consecutive dates" {
  let feb28 = @tempo.Date::new(2024, 2, 28)
  let leap = @tempo.Date::new(2024, 2, 29)
  let mar1 = @tempo.Date::new(2024, 3, 1)
  let days = @tempo.DateIntervalSet::from_array([
    date_interval(mar1, mar1),
    date_interval(feb28, leap),
    date_interval(leap, leap),
    date_interval(mar1, feb28),
  ])
  let span = date_interval(feb28, mar1)
  assert_eq(days.to_array(), [span])
  assert_eq(days.total_days(), 3L)
  let busy = @tempo.DateIntervalSet::from_array([date_interval(leap, leap)])
  let edges = [date_interval(feb28, feb28), date_interval(mar1, mar1)]
  assert_eq(days.difference(busy).to_array(), edges)
  assert_eq(busy.gaps(span).to_array(), edges)
  assert_true(busy.gaps(date_interval(mar1, feb28)).is_empty())
}

///|
test "DateIntervalSet can split and rejoin both absolute limits" {
  let first = @tempo.Date::new(@int.MIN_VALUE, 1, 1)
  let last = @tempo.Date::new(@int.MAX_VALUE, 12, 31)
  let span = date_interval(first, last)
  let calendar = @tempo.DateIntervalSet::from_array([span])
  let ends = @tempo.DateIntervalSet::from_array([
    date_interval(first, first),
    date_interval(last, last),
  ])
  assert_true(ends.contains(first))
  assert_true(ends.contains(last))
  assert_eq(calendar.total_days(), span.length_in_days_i64())
  assert_eq(ends.total_days(), 2L)
  let middle = ends.gaps(span)
  assert_eq(middle.to_array(), [
    date_interval(first.add_days(1), last.add_days(-1)),
  ])
  assert_eq(middle.total_days(), span.length_in_days_i64() - 2L)
  assert_eq(middle.union(ends).to_array(), [span])
}

///|
// Every subset of five consecutive nanoseconds and five consecutive dates.
// Bitwise operations are an independent oracle for all 1,024 pairs of sets.
test "interval algebra agrees with finite sets for every endpoint ordering" {
  let start = @tempo.Date::new(1999, 12, 30)
  let instants : Array[@tempo.IntervalSet] = []
  let dates : Array[@tempo.DateIntervalSet] = []
  for mask in 0..<32 {
    let ticks = []
    let days = []
    for i in 0..<5 {
      if (mask & (1 << i)) != 0 {
        ticks.push(nanos_range(i.to_int64(), i.to_int64() + 1L))
        days.push(date_interval(start.add_days(i), start.add_days(i)))
      }
    }
    let times = @tempo.IntervalSet::from_array(ticks)
    let calendar = @tempo.DateIntervalSet::from_array(days)
    for i in 0..<6 {
      let expected = (mask & (1 << i)) != 0
      assert_eq(
        times.contains(@tempo.DateTime::from_unix_nanos(i.to_int64())),
        expected,
      )
      assert_eq(calendar.contains(start.add_days(i)), expected)
    }
    assert_eq(times.is_empty(), mask == 0)
    assert_eq(calendar.is_empty(), mask == 0)
    assert_eq(
      times.total_duration_checked(),
      Some(@tempo.Duration::nanoseconds(ticks.length().to_int64())),
    )
    assert_eq(calendar.total_days(), days.length().to_int64())
    instants.push(times)
    dates.push(calendar)
  }
  for a in 0..<32 {
    for b in 0..<32 {
      let difference = a & (31 ^ b)
      assert_eq(instants[a].union(instants[b]), instants[a | b])
      assert_eq(instants[a].intersection(instants[b]), instants[a & b])
      assert_eq(instants[a].difference(instants[b]), instants[difference])
      assert_eq(instants[a].symmetric_difference(instants[b]), instants[a ^ b])
      assert_eq(dates[a].union(dates[b]), dates[a | b])
      assert_eq(dates[a].intersection(dates[b]), dates[a & b])
      assert_eq(dates[a].difference(dates[b]), dates[difference])
      assert_eq(dates[a].symmetric_difference(dates[b]), dates[a ^ b])
    }
  }
}
