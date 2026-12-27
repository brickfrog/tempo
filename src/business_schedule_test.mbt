///|
test "a whole month closed has no last business day" {
  let june = @tempo.YearMonth::new(2026, 6)
  let cal = @tempo.BusinessCalendar::new(
    closures=@tempo.DateIntervalSet::from_array([
      { start: june.at_day(1), end: june.at_end_of_month(), },
    ]),
  )
  assert_eq(
    cal.roll(june.at_end_of_month(), Preceding),
    Some(@tempo.Date::new(2026, 5, 29)),
  )
  assert_eq(cal.nth_open_day(june, -1), None)
  assert_eq(cal.nth_open_day(june, 1), None)
  let schedule = cal.monthly(june, OpenDay(-1))
  assert_eq(schedule.date_at(0L), None)
  assert_eq(schedule.occurrences(2, start=-1L).collect(), [
    (@tempo.YearMonth::new(2026, 5), @tempo.Date::new(2026, 5, 29)),
  ])
  assert_eq(schedule.date_at(1L), Some(@tempo.Date::new(2026, 7, 31)))
  assert_eq(
    cal.nth_open_day(@tempo.YearMonth::new(2026, 7), 3),
    Some(@tempo.Date::new(2026, 7, 3)),
  )
  assert_eq(
    cal.nth_open_day(@tempo.YearMonth::new(2026, 5), -1),
    Some(@tempo.Date::new(2026, 5, 29)),
  )
}

///|
test "monthly open dates agree with a daily scan over a Gregorian cycle" {
  let cal = @tempo.BusinessCalendar::new(
    closures=@tempo.DateIntervalSet::from_array([
      {
        start: @tempo.Date::new(2024, 2, 28),
        end: @tempo.Date::new(2024, 3, 5),
      },
      {
        start: @tempo.Date::new(2026, 6, 1),
        end: @tempo.Date::new(2026, 6, 30),
      },
    ]),
  )
  for y in 2000..<2400 {
    for m in 1..<=12 {
      let month = @tempo.YearMonth::new(y, m)
      let days = []
      for d in 1..<=month.length() {
        let date = month.at_day(d)
        if cal.is_open(date) {
          days.push(date)
        }
      }
      let count = days.length()
      for i in 0..<count {
        assert_eq(cal.nth_open_day(month, i + 1), Some(days[i]))
        assert_eq(cal.nth_open_day(month, i - count), Some(days[i]))
      }
      assert_eq(cal.nth_open_day(month, 0), None)
      assert_eq(cal.nth_open_day(month, count + 1), None)
      assert_eq(cal.nth_open_day(month, -count - 1), None)
    }
  }
}

///|
test "every nonempty weekmask works at both calendar limits" {
  let first = @tempo.YearMonth::new(@int.MIN_VALUE, 1)
  let last = @tempo.YearMonth::new(@int.MAX_VALUE, 12)
  for bits in 1..<128 {
    let mask = Array::makei(7, i => (bits & (1 << i)) != 0)
    let cal = @tempo.BusinessCalendar::new(weekmask=mask)
    for month in [first, last] {
      let days = []
      for d in 1..<=month.length() {
        let date = month.at_day(d)
        if mask[date.weekday().number_from_monday() - 1] {
          days.push(date)
        }
      }
      let count = days.length()
      for i in 0..<count {
        assert_eq(cal.nth_open_day(month, i + 1), Some(days[i]))
        assert_eq(cal.nth_open_day(month, i - count), Some(days[i]))
      }
      assert_eq(cal.nth_open_day(month, count + 1), None)
      assert_eq(cal.nth_open_day(month, -count - 1), None)
      assert_eq(cal.nth_open_day(month, @int.MIN_VALUE), None)
      assert_eq(cal.nth_open_day(month, @int.MAX_VALUE), None)
    }
  }
}

///|
test "schedule rules and month steps reject invalid ordinals without overflow" {
  let anchor = @tempo.YearMonth::new(2026, 1)
  let cal = @tempo.BusinessCalendar::new()
  for n in [@int.MIN_VALUE, -32, 0, 32, @int.MAX_VALUE] {
    assert_raises(() => cal.monthly(anchor, OpenDay(n)))
    assert_eq(cal.nth_open_day(anchor, n), None)
  }
  for n in [@int.MIN_VALUE, -6, 0, 6, @int.MAX_VALUE] {
    assert_raises(() => cal.monthly(anchor, NthWeekday(Friday, n)))
  }
  for day in [@int.MIN_VALUE, -1, 0, 32, @int.MAX_VALUE] {
    assert_raises(() => cal.monthly(anchor, DayOfMonth(day, Clamp)))
  }
  for step in [@int.MIN_VALUE, -1, 0] {
    assert_raises(() => cal.monthly(anchor, EndOfMonth, every_months=step))
  }
}

///|
test "short months clamp or skip without changing the anchor" {
  let cal = @tempo.BusinessCalendar::new()
  let jan = @tempo.YearMonth::new(2023, 1)
  let clamped = cal.monthly(jan, DayOfMonth(31, Clamp))
  let skipped = cal.monthly(jan, DayOfMonth(31, Skip))
  let january = @tempo.Date::new(2023, 1, 31)
  let march = @tempo.Date::new(2023, 3, 31)
  assert_eq(clamped.occurrences(3).collect(), [
    (jan, january),
    (jan.plus_months(1), @tempo.Date::new(2023, 2, 28)),
    (jan.plus_months(2), march),
  ])
  assert_eq(skipped.date_at(1L), None)
  assert_eq(skipped.date_at(2L), Some(march))
  assert_eq(skipped.occurrences(3).collect(), [
    (jan, january),
    (jan.plus_months(2), march),
  ])
  assert_eq(skipped.occurrences(2, start=1L).collect(), [
    (jan.plus_months(2), march),
  ])
  let leap = cal.monthly(
    @tempo.YearMonth::new(2023, 2),
    DayOfMonth(29, Skip),
    every_months=12,
  )
  assert_eq(leap.date_at(0L), None)
  assert_eq(leap.date_at(1L), Some(@tempo.Date::new(2024, 2, 29)))
  assert_eq(leap.date_at(2L), None)
  assert_eq(leap.date_at(-3L), Some(@tempo.Date::new(2020, 3, 2)))
}

///|
test "monthly dates roll after selection and can share one adjusted date" {
  let august = @tempo.YearMonth::new(2024, 8)
  let september = august.plus_months(1)
  let next = @tempo.Date::new(2024, 9, 2)
  let weekdays = @tempo.BusinessCalendar::new()
  let regular = weekdays.monthly(august, EndOfMonth)
  assert_eq(regular.date_at(0L), Some(next))
  assert_eq(regular.date_at(1L), Some(@tempo.Date::new(2024, 9, 30)))
  let adjusted = weekdays.monthly(august, EndOfMonth, roll=ModifiedFollowing)
  assert_eq(adjusted.date_at(0L), Some(@tempo.Date::new(2024, 8, 30)))
  let closure = date_interval(next, @tempo.Date::new(2024, 9, 30))
  let cal = @tempo.BusinessCalendar::new(
    closures=@tempo.DateIntervalSet::from_array([closure]),
  )
  let october = @tempo.Date::new(2024, 10, 1)
  let schedule = cal.monthly(august, EndOfMonth)
  assert_eq(schedule.occurrences(2).collect(), [
    (august, october),
    (september, october),
  ])
  assert_eq(cal.monthly(september, OpenDay(1)).date_at(0L), None)
  assert_eq(
    cal
    .monthly(september, DayOfMonth(1, Skip), roll=ModifiedPreceding)
    .date_at(0L),
    Some(october),
  )
  assert_eq(
    cal.monthly(september, DayOfMonth(1, Clamp), roll=Preceding).date_at(0L),
    Some(@tempo.Date::new(2024, 8, 30)),
  )
}

///|
test "weekday selection and open-day selection respect custom weeks and closures" {
  let jan = @tempo.YearMonth::new(2026, 1)
  let holiday = @tempo.Date::new(2026, 1, 1)
  let cal = @tempo.BusinessCalendar::new(
    weekmask=[true, true, true, true, false, false, true],
    closures=@tempo.DateIntervalSet::from_array([
      date_interval(holiday, holiday),
    ]),
  )
  assert_eq(
    cal.monthly(jan, OpenDay(1)).date_at(0L),
    Some(@tempo.Date::new(2026, 1, 4)),
  )
  assert_eq(
    cal.monthly(jan, OpenDay(3)).date_at(0L),
    Some(@tempo.Date::new(2026, 1, 6)),
  )
  assert_eq(
    cal.monthly(jan, OpenDay(-1)).date_at(0L),
    Some(@tempo.Date::new(2026, 1, 29)),
  )
  let third_friday = cal.monthly(jan, NthWeekday(Friday, 3))
  assert_eq(third_friday.date_at(0L), Some(@tempo.Date::new(2026, 1, 18)))
  let final_sunday = cal.monthly(jan, NthWeekday(Sunday, -1))
  assert_eq(final_sunday.date_at(0L), Some(@tempo.Date::new(2026, 1, 25)))
  let fifth_friday = cal.monthly(jan, NthWeekday(Friday, 5), roll=Preceding)
  assert_eq(fifth_friday.date_at(0L), Some(@tempo.Date::new(2026, 1, 29)))
  assert_eq(fifth_friday.date_at(1L), None)
  assert_eq(fifth_friday.date_at(2L), None)
}

///|
test "signed indices cross year zero and extreme month steps never wrap" {
  let cal = @tempo.BusinessCalendar::new(weekmask=Array::make(7, true))
  let january = @tempo.YearMonth::new(0, 1)
  let q = cal.monthly(january, OpenDay(-1), every_months=3)
  assert_eq(q.date_at(-1L), Some(@tempo.Date::new(-1, 10, 31)))
  assert_eq(q.date_at(0L), Some(@tempo.Date::new(0, 1, 31)))
  assert_eq(q.date_at(1L), Some(@tempo.Date::new(0, 4, 30)))
  let large = cal.monthly(
    january,
    DayOfMonth(1, Skip),
    every_months=@int.MAX_VALUE,
  )
  assert_eq(large.date_at(12L), Some(@tempo.Date::new(@int.MAX_VALUE, 1, 1)))
  assert_eq(large.date_at(-12L), Some(@tempo.Date::new(-@int.MAX_VALUE, 1, 1)))
  assert_eq(large.date_at(13L), None)
  assert_eq(large.date_at(-13L), None)
  assert_eq(large.occurrences(7, start=-15L).count(), 4)
  assert_eq(large.occurrences(11, start=10L).count(), 3)
  for index in [-9_223_372_036_854_775_808L, 9_223_372_036_854_775_807L] {
    assert_eq(large.date_at(index), None)
    assert_eq(large.occurrences(@int.MAX_VALUE, start=index).next(), None)
  }
  assert_eq(q.occurrences(-1).count(), 0)
  assert_eq(q.occurrences(0).count(), 0)
  let bounded = q.occurrences(@int.MAX_VALUE)
  assert_eq(bounded.take(3).count(), 3)
  assert_eq(bounded.next().unwrap().0, @tempo.YearMonth::new(0, 10))
}

///|
test "property: signed schedule indices reach independently counted open days" {
  check_property((input : (WideDate, WideDate, Int32)) => {
    let (start, target, bits) = input
    let origin = @tempo.YearMonth::new(start.year, start.month)
    let month = @tempo.YearMonth::new(target.year, target.month)
    let delta = (target.year.to_int64() - start.year.to_int64()) * 12L +
      (target.month - start.month).to_int64()
    let step = if delta % 12L == 0L {
      12
    } else if delta % 3L == 0L {
      3
    } else {
      1
    }
    let index = delta / step.to_int64()
    let n = if bits < 0 { -start.day } else { start.day }
    let mask = Array::makei(7, i => ((bits & 127).max(1) & (1 << i)) != 0)
    let closed = target.date()
    let cal = @tempo.BusinessCalendar::new(
      weekmask=mask,
      closures=@tempo.DateIntervalSet::from_array([
        date_interval(closed, closed),
      ]),
    )
    let schedule = cal.monthly(origin, OpenDay(n), every_months=step)
    let open = []
    for d in 1..<=model_days_in_month(target.year, target.month) {
      let epoch = model_epoch_day(target.year, target.month, d)
      let weekday = ((epoch + 3L) % 7L + 7L) % 7L
      if mask[weekday.to_int()] && d != target.day {
        open.push(@tempo.Date::new(target.year, target.month, d))
      }
    }
    let pos = if n < 0 { open.length() + n } else { n - 1 }
    let expected = if pos < 0 || pos >= open.length() {
      None
    } else {
      Some(open[pos])
    }
    assert_eq(schedule.date_at(index), expected)
    let occurrences = schedule.occurrences(1, start=index).collect()
    match expected {
      Some(date) => assert_eq(occurrences, [(month, date)])
      None => assert_true(occurrences.is_empty())
    }
    [
      ("negative period", index < 0L),
      ("farther than Int32 months", delta > @int.MAX_VALUE.to_int64()),
      ("from end of month", n < 0),
      ("non-monthly cadence", step > 1),
      ("missing", expected is None),
      ("found", expected is Some(_)),
    ]
  })
}

///|
test "calendar limits clip periods without rolling back around the year range" {
  let first = @tempo.YearMonth::new(@int.MIN_VALUE, 1)
  let last = @tempo.YearMonth::new(@int.MAX_VALUE, 12)
  let low = first.at_day(1)
  let high = last.at_end_of_month()
  let cal = @tempo.BusinessCalendar::new(
    weekmask=Array::make(7, true),
    closures=@tempo.DateIntervalSet::from_array([
      date_interval(low, low),
      date_interval(high, high),
    ]),
  )
  let months = 51_539_607_551L
  let back = cal.monthly(last, DayOfMonth(1, Clamp), roll=Preceding)
  let ahead = cal.monthly(first, EndOfMonth)
  assert_eq(back.date_at(-months), None)
  assert_eq(ahead.date_at(months), None)
  let open = cal.monthly(first, OpenDay(-1))
  assert_eq(open.date_at(months), Some(high.add_days(-1)))
  assert_eq(open.date_at(months + 1L), None)
  assert_eq(open.occurrences(3, start=months).collect(), [
    (last, high.add_days(-1)),
  ])
  let reverse = cal.monthly(last, OpenDay(1))
  assert_eq(reverse.date_at(-months), Some(low.add_days(1)))
  assert_eq(reverse.date_at(-months - 1L), None)
  assert_eq(reverse.occurrences(3, start=-months - 2L).collect(), [
    (first, low.add_days(1)),
  ])
  for
    rule in [
      @tempo.OpenDay(-1),
      EndOfMonth,
      DayOfMonth(31, Skip),
      NthWeekday(Friday, 3),
    ] {
    let all_closed = @tempo.BusinessCalendar::new(
      closures=@tempo.DateIntervalSet::from_array([date_interval(low, high)]),
    )
    assert_eq(
      all_closed.monthly(last, rule).occurrences(6, start=-5L).next(),
      None,
    )
  }
}

///|
test "long closures preserve the anchor and do not hide rolled deadlines" {
  let anchor = @tempo.YearMonth::new(-100_000_000, 1)
  let april = @tempo.YearMonth::new(2026, 4)
  let first = @tempo.Date::new(2026, 4, 16)
  let periods = 400_008_105
  let cal = @tempo.BusinessCalendar::new(
    closures=@tempo.DateIntervalSet::from_array([
      date_interval(anchor.at_day(1), first.add_days(-1)),
    ]),
  )
  // The reopening month is itself scheduled. Neither the long jump nor a
  // window that ends just before it should change the quarterly phase.
  let quarterly = cal.monthly(anchor, OpenDay(1), every_months=3)
  assert_eq(quarterly.date_at(periods.to_int64()), Some(first))
  assert_eq(quarterly.occurrences(periods).next(), None)
  let dates = quarterly.occurrences(periods + 2)
  assert_eq(dates.next(), Some((april, first)))
  assert_eq(
    dates.next(),
    Some((april.plus_months(3), @tempo.Date::new(2026, 7, 1))),
  )
  assert_eq(dates.next(), None)
  // Here reopening is between two scheduled months.
  let yearly = cal.monthly(anchor, OpenDay(-1), every_months=12)
  assert_eq(
    yearly.occurrences(@int.MAX_VALUE).next(),
    Some((@tempo.YearMonth::new(2027, 1), @tempo.Date::new(2027, 1, 29))),
  )
  // EndOfMonth still has one deadline per month during a shutdown.
  let deadlines = cal.monthly(anchor, EndOfMonth)
  assert_eq(deadlines.occurrences(2).collect(), [
    (anchor, first),
    (anchor.plus_months(1), first),
  ])
}

///|
test "a full cycle of missing dates stops only when closures cannot explain the gap" {
  let feb = @tempo.YearMonth::new(2001, 2)
  let cal = @tempo.BusinessCalendar::new()
  let never = [
    cal.monthly(feb, DayOfMonth(31, Skip), every_months=12),
    cal.monthly(feb, OpenDay(24)),
    cal.monthly(feb, NthWeekday(Monday, 5), every_months=4800),
  ]
  for schedule in never {
    let dates = schedule.occurrences(@int.MAX_VALUE)
    assert_eq(dates.next(), None)
    assert_eq(dates.next(), None)
  }
  // Each month has an open day, but removing its first day prevents a
  // 31st open day for 400 years. The following January is valid.
  let shutdowns = []
  for year in 2000..<2400 {
    for month in [1, 3, 5, 7, 8, 10, 12] {
      let day = @tempo.Date::new(year, month, 1)
      shutdowns.push(date_interval(day, day))
    }
  }
  let limited = @tempo.BusinessCalendar::new(
    weekmask=Array::make(7, true),
    closures=@tempo.DateIntervalSet::from_array(shutdowns),
  )
  let schedule = limited.monthly(@tempo.YearMonth::new(2000, 1), OpenDay(-31))
  assert_eq(schedule.occurrences(4800).next(), None)
  assert_eq(
    schedule.occurrences(4801).next(),
    Some((@tempo.YearMonth::new(2400, 1), @tempo.Date::new(2400, 1, 1))),
  )
}

///|
test "preceding rolls resume at the first available month and following rolls can run out" {
  let low = @tempo.Date::new(@int.MIN_VALUE, 1, 1)
  let high = @tempo.Date::new(@int.MAX_VALUE, 12, 31)
  let only = @tempo.Date::new(2026, 4, 16)
  let cal = @tempo.BusinessCalendar::new(
    closures=@tempo.DateIntervalSet::from_array([
      date_interval(low, only.add_days(-1)),
      date_interval(only.add_days(1), high),
    ]),
  )
  let april = @tempo.YearMonth::new(2026, 4)
  let before = cal.monthly(april, DayOfMonth(1, Skip), roll=Preceding)
  assert_eq(before.occurrences(100_000_003, start=-100_000_000L).collect(), [
    (april.plus_months(1), only),
    (april.plus_months(2), only),
  ])
  let end = cal.monthly(april, EndOfMonth, roll=Preceding)
  assert_eq(
    end.occurrences(100_000_001, start=-100_000_000L).next(),
    Some((april, only)),
  )
  let after = cal.monthly(april, EndOfMonth)
  assert_eq(after.occurrences(@int.MAX_VALUE).next(), None)
  let open = cal.monthly(april, OpenDay(1))
  assert_eq(open.occurrences(@int.MAX_VALUE).collect(), [(april, only)])
}
