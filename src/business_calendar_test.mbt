///|
test "weekly schedules validate and own their Monday-first mask" {
  for n in [0, 6, 8] {
    assert_raises(() => {
      @tempo.BusinessCalendar::new(weekmask=Array::make(n, true))
    })
  }
  assert_raises(() => {
    @tempo.BusinessCalendar::new(weekmask=Array::make(7, false))
  })
  let mask = [true, true, true, true, false, false, true]
  let mask_copy = mask.copy()
  let cal = @tempo.BusinessCalendar::new(weekmask=mask)
  mask.clear()
  let monday = @tempo.Date::new(2026, 11, 2)
  for i in 0..<7 {
    assert_eq(cal.is_open(monday.add_days(i)), mask_copy[i])
  }
  assert_eq(cal.roll(monday.add_days(4), Following), Some(monday.add_days(6)))
}

///|
test "open days are signed and half-open, and advance rolls before moving" {
  let cal = @tempo.BusinessCalendar::new()
  let friday = @tempo.Date::new(2026, 11, 6)
  let saturday = friday.add_days(1)
  let monday = friday.add_days(3)
  assert_eq(cal.open_days_until(friday, saturday), 1L)
  assert_eq(cal.open_days_until(saturday, friday), -1L)
  assert_eq(cal.open_days_until(saturday, monday), 0L)
  assert_eq(cal.open_days_until(monday, monday), 0L)
  assert_eq(cal.open_days_until(friday, friday.add_days(7)), 5L)
  assert_eq(cal.advance(saturday, 0L), Some(monday))
  assert_eq(cal.advance(saturday, 1L), Some(monday.add_days(1)))
  assert_eq(cal.advance(saturday, -1L), Some(friday))
  assert_eq(cal.advance(saturday, 0L, rule=Preceding), Some(friday))
  assert_eq(cal.advance(saturday, 1L, rule=Preceding), Some(monday))
  assert_eq(
    cal.advance(saturday, -1L, rule=Preceding),
    Some(friday.add_days(-1)),
  )
}

///|
test "overlapping, duplicate and adjacent closures exclude each weekday once" {
  let feb28 = @tempo.Date::new(2024, 2, 28)
  let feb29 = feb28.add_days(1)
  let mar1 = feb28.add_days(2)
  let mar4 = feb28.add_days(5)
  let ranges = [
    date_interval(mar1, mar1),
    date_interval(feb29, mar1),
    date_interval(feb29, mar1),
    date_interval(mar4, mar4),
    date_interval(feb29, feb28),
  ]
  let set = @tempo.DateIntervalSet::from_array(ranges)
  let cal = @tempo.BusinessCalendar::new(closures=set)
  ranges.clear()
  set.to_array().clear()
  // Friday and Monday are separate closures with only a weekend between.
  let mar5 = mar4.add_days(1)
  for i in 1..<6 {
    let day = feb28.add_days(i)
    assert_false(cal.is_open(day))
    assert_eq(cal.roll(day, Following), Some(mar5))
    assert_eq(cal.roll(day, Preceding), Some(feb28))
  }
  assert_eq(cal.roll(feb29, ModifiedFollowing), Some(feb28))
  assert_eq(cal.roll(mar1, ModifiedPreceding), Some(mar5))
  assert_eq(cal.open_days_until(feb28, mar5), 1L)
  assert_eq(cal.advance(feb28, 1L), Some(mar5))
  assert_eq(cal.advance(mar5, -1L), Some(feb28))
  let with_weekend = @tempo.BusinessCalendar::new(
    closures=set.union(
      @tempo.DateIntervalSet::from_array([date_interval(mar1.add_days(1), mar4)]),
    ),
  )
  assert_eq(with_weekend.advance(feb28, 1L), Some(mar5))
}

///|
test "modified rolls reverse once from the original date even for a closed month" {
  let june = @tempo.Date::new(2026, 6, 1)
  let july = @tempo.Date::new(2026, 7, 1)
  let may29 = @tempo.Date::new(2026, 5, 29)
  let cal = @tempo.BusinessCalendar::new(
    closures=@tempo.DateIntervalSet::from_array([
      date_interval(june, july.add_days(-1)),
    ]),
  )
  assert_eq(cal.open_days_until(june, july), 0L)
  for
    (rule, expected) in [
      (@tempo.Following, july),
      (Preceding, may29),
      (ModifiedFollowing, may29),
      (ModifiedPreceding, july),
    ] {
    assert_eq(cal.roll(june.add_days(14), rule), Some(expected))
    assert_eq(cal.roll(may29, rule), Some(may29))
    assert_eq(cal.roll(july, rule), Some(july))
    assert_eq(cal.advance(june, 0L, rule~), Some(expected))
  }
  // A candidate in the same named month of a different year still reverses.
  let next_june = @tempo.Date::new(2027, 6, 1)
  let year_off = @tempo.BusinessCalendar::new(
    closures=@tempo.DateIntervalSet::from_array([
      date_interval(june, next_june.add_days(-1)),
    ]),
  )
  assert_eq(year_off.roll(june, Following), Some(next_june))
  assert_eq(year_off.roll(june, ModifiedFollowing), Some(may29))
}

///|
test "modified rolls adjust December and January on opposite sides of a year" {
  let jan1 = @tempo.Date::new(2027, 1, 1)
  let dec31 = jan1.add_days(-1)
  let cal = @tempo.BusinessCalendar::new(
    closures=@tempo.DateIntervalSet::from_array([date_interval(dec31, jan1)]),
  )
  assert_eq(cal.roll(dec31, ModifiedFollowing), Some(dec31.add_days(-1)))
  assert_eq(cal.roll(jan1, ModifiedPreceding), Some(jan1.add_days(3)))
  assert_eq(
    cal.advance(dec31, 1L, rule=ModifiedFollowing),
    Some(jan1.add_days(3)),
  )
}

///|
test "business calendars navigate the full date range without wrapping" {
  let first = @tempo.Date::new(@int.MIN_VALUE, 1, 1)
  let last = @tempo.Date::new(@int.MAX_VALUE, 12, 31)
  let mask = Array::make(7, true)
  let all = @tempo.BusinessCalendar::new(weekmask=mask)
  let count = first.days_until_i64(last)
  assert_eq(all.open_days_until(first, last), count)
  assert_eq(all.advance(first, count), Some(last))
  assert_eq(all.advance(last, -count), Some(first))
  assert_eq(all.advance(first, -1L), None)
  assert_eq(all.advance(last, 1L), None)
  for days in [9_223_372_036_854_775_807L, -9_223_372_036_854_775_808L] {
    assert_eq(all.advance(first, days), None)
    assert_eq(all.advance(last, days), None)
  }
  let ends = @tempo.DateIntervalSet::from_array([
    date_interval(first, first),
    date_interval(last, last),
  ])
  let interior = @tempo.BusinessCalendar::new(weekmask=mask, closures=ends)
  assert_eq(interior.roll(first, Preceding), None)
  assert_eq(interior.roll(last, Following), None)
  assert_eq(interior.roll(first, ModifiedPreceding), Some(first.add_days(1)))
  assert_eq(interior.roll(last, ModifiedFollowing), Some(last.add_days(-1)))
  let only_ends = @tempo.BusinessCalendar::new(
    weekmask=mask,
    closures=ends.gaps(date_interval(first, last)),
  )
  assert_eq(only_ends.open_days_until(first, last), 1L)
  assert_eq(only_ends.advance(first, 1L), Some(last))
  assert_eq(only_ends.advance(last, -1L), Some(first))
  let none = @tempo.BusinessCalendar::new(
    closures=@tempo.DateIntervalSet::from_array([date_interval(first, last)]),
  )
  assert_eq(none.open_days_until(first, last), 0L)
  assert_false(none.is_open(first))
  assert_false(none.is_open(last))
  for
    rule in [@tempo.Following, Preceding, ModifiedFollowing, ModifiedPreceding] {
    assert_eq(none.roll(first, rule), None)
    assert_eq(none.roll(last, rule), None)
    assert_eq(none.advance(first, 0L, rule~), None)
  }
}

///|
// Independently enumerate ten weeks across the Unix epoch. Each supported
// weekly schedule is tested against the same irregularly placed closures.
test "all 127 nonempty weekmasks agree with a day-by-day model" {
  let monday = @tempo.Date::new(1969, 12, 1)
  let holidays = @tempo.DateIntervalSet::from_array([
    date_interval(monday.add_days(13), monday.add_days(18)),
    date_interval(monday.add_days(21), monday.add_days(21)),
    date_interval(monday.add_days(28), monday.add_days(36)),
    date_interval(monday.add_days(37), monday.add_days(38)),
  ])
  for bits in 1..<128 {
    let mask = Array::makei(7, i => (bits & (1 << i)) != 0)
    let cal = @tempo.BusinessCalendar::new(weekmask=mask, closures=holidays)
    let open = []
    for i in 0..<70 {
      let day = monday.add_days(i)
      let closed = (i >= 13 && i <= 18) || i == 21 || (i >= 28 && i <= 38)
      let enabled = mask[i % 7] && !closed
      assert_eq(cal.is_open(day), enabled)
      assert_eq(cal.open_days_until(monday, day), open.length().to_int64())
      if enabled {
        open.push(day)
      }
    }
    for i, day in open {
      assert_eq(cal.advance(open[0], i.to_int64()), Some(day))
      assert_eq(cal.advance(day, -i.to_int64()), Some(open[0]))
      if i > 0 {
        let before = open[i - 1]
        for j in 1..<before.days_until(day) {
          let gap = before.add_days(j)
          assert_eq(cal.roll(gap, Following), Some(day))
          assert_eq(cal.roll(gap, Preceding), Some(before))
          let forward = if gap.month == day.month { day } else { before }
          let backward = if gap.month == before.month { before } else { day }
          assert_eq(cal.roll(gap, ModifiedFollowing), Some(forward))
          assert_eq(cal.roll(gap, ModifiedPreceding), Some(backward))
        }
      }
    }
  }
}

///|
test "property: business day counts and advances agree over the full calendar" {
  let holidays = [
    @tempo.Date::new(0, 2, 29),
    @tempo.Date::new(1969, 12, 31),
    @tempo.Date::new(1970, 1, 1),
    @tempo.Date::new(2000, 2, 29),
  ]
  let closed = @tempo.DateIntervalSet::from_array(
    holidays.map(day => date_interval(day, day)),
  )
  check_property((input : (WideDate, WideDate, Int32)) => {
    let a = input.0.date()
    let b = input.1.date()
    let bits = (input.2 & 127).max(1)
    let mask = Array::makei(7, i => (bits & (1 << i)) != 0)
    let cal = @tempo.BusinessCalendar::new(weekmask=mask, closures=closed)
    // Count complete weeks, then check the tail and each holiday explicitly.
    let (first, last) = if a < b { (a, b) } else { (b, a) }
    let days = first.days_until_i64(last)
    let per_week = mask.filter(enabled => enabled).length()
    let mut expected = days / 7L * per_week.to_int64()
    for i in 0..<(days % 7L).to_int() {
      if mask[first.add_days(i).day_of_week() - 1] {
        expected += 1L
      }
    }
    for day in holidays {
      if first <= day && day < last && mask[day.day_of_week() - 1] {
        expected -= 1L
      }
    }
    let count = cal.open_days_until(a, b)
    assert_eq(count, if a > b { -expected } else { expected })
    assert_eq(cal.open_days_until(b, a), -count)
    if cal.roll(a, Following) is Some(left) &&
      cal.roll(b, Following) is Some(right) {
      assert_eq(cal.advance(a, count), Some(right))
      assert_eq(cal.advance(b, -count), Some(left))
    }
    [
      ("before year zero", first.year < 0),
      ("sparse week", per_week == 1),
      ("reverse", count < 0L),
      ("count exceeds Int32", expected > @int.MAX_VALUE.to_int64()),
    ]
  })
}
