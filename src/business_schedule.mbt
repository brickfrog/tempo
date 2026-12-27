///|
/// How a day-of-month rule handles a shorter month, before business-day
/// adjustment. Clamp selects the last calendar day. Skip omits that month.
#derive(Eq, Debug)
pub(all) enum MissingDayPolicy {
  Clamp
  Skip
}

///|
/// Select a date within each scheduled month. Open-day and weekday ordinals
/// count from one, or from the end of the month when negative.
#derive(Eq, Debug)
pub(all) enum MonthlyRule {
  OpenDay(Int32)
  DayOfMonth(Int32, MissingDayPolicy)
  EndOfMonth
  NthWeekday(Weekday, Int32)
}

///|
/// An immutable monthly schedule created by `BusinessCalendar::monthly`.
/// Each index identifies a nominal month independently of previous dates.
struct BusinessSchedule {
  calendar : BusinessCalendar
  anchor : YearMonth
  rule : MonthlyRule
  roll : BusinessDayConvention
  step : Int64
  first_index : Int64
  last_index : Int64
}

///|
fn YearMonth::first_day(self : YearMonth) -> Date {
  { year: self.year, month: self.month, day: 1, }
}

///|
/// The nth open day within a month, counting from one. Use -1 for the last
/// open day, -2 for the previous one, and so on. Zero and missing occurrences
/// return None, including when the entire month is closed.
pub fn BusinessCalendar::nth_open_day(
  self : BusinessCalendar,
  month : YearMonth,
  n : Int32,
) -> Date? {
  guard n != 0 && n >= -31 && n <= 31 else { return None }
  // A rank counts the open days strictly before its date. Count forward
  // from the start of the month or back from just past its last open day.
  let rank = if n > 0 {
    self.position(month.first_day()).0 + n.to_int64() - 1L
  } else {
    let (before, open) = self.position(month.at_end_of_month())
    before + (if open { 1L } else { 0L }) + n.to_int64()
  }
  match self.at_rank(rank) {
    Some(day) if day.year == month.year && day.month == month.month => Some(day)
    _ => None
  }
}

///|
/// Schedule one date every `every_months` months relative to `anchor`.
/// The step must be positive. Open-day ordinals have magnitude 1 to 31,
/// weekday ordinals 1 to 5, and a day of the month is 1 to 31.
///
/// OpenDay stays in the nominal month. All other rules select a calendar
/// date first, then roll once using the supplied convention (default Following).
pub fn BusinessCalendar::monthly(
  self : BusinessCalendar,
  anchor : YearMonth,
  rule : MonthlyRule,
  every_months~ : Int32 = 1,
  roll~ : BusinessDayConvention = Following,
) -> BusinessSchedule raise TempoError {
  guard every_months > 0 else {
    raise TempoError("month step must be positive")
  }
  match rule {
    OpenDay(n) if n == 0 || n < -31 || n > 31 =>
      raise TempoError("invalid open-day ordinal")
    DayOfMonth(day, _) if day < 1 || day > 31 =>
      raise TempoError("invalid day of month")
    NthWeekday(_, n) if n == 0 || n < -5 || n > 5 =>
      raise TempoError("invalid weekday ordinal")
    _ => ()
  }
  // Bound indices before multiplying. Both distances fit in Int64 and the
  // lower distance is nonpositive, so truncation rounds that bound up.
  let origin = anchor.first_day().proleptic_month()
  let step = every_months.to_int64()
  {
    calendar: self,
    anchor,
    rule,
    roll,
    step,
    first_index: (@int.MIN_VALUE.to_int64() * 12L - origin) / step,
    last_index: (@int.MAX_VALUE.to_int64() * 12L + 11L - origin) / step,
  }
}

///|
// Both callers restrict the index to the representable month range.
fn BusinessSchedule::month_at(
  self : BusinessSchedule,
  index : Int64,
) -> YearMonth {
  self.anchor.plus_months64(index * self.step)
}

///|
fn BusinessSchedule::resolve(
  self : BusinessSchedule,
  month : YearMonth,
) -> Date? {
  let candidate = match self.rule {
    OpenDay(n) => return self.calendar.nth_open_day(month, n)
    DayOfMonth(day, missing) => {
      let last = month.at_end_of_month()
      if day > last.day && missing is Skip {
        return None
      }
      { ..last, day: day.min(last.day), }
    }
    EndOfMonth => month.at_end_of_month()
    NthWeekday(wd, n) =>
      Date::nth_weekday_of_month(month.year, month.month, wd, n) catch {
        TempoError(_) => return None
      }
  }
  self.calendar.roll(candidate, self.roll)
}

///|
/// The adjusted date at a signed period index. Zero selects the anchor
/// month. A missing date, impossible adjustment or calendar overflow returns
/// None without affecting any other period.
pub fn BusinessSchedule::date_at(
  self : BusinessSchedule,
  index : Int64,
) -> Date? {
  guard index >= self.first_index && index <= self.last_index else {
    return None
  }
  self.resolve(self.month_at(index))
}

///|
// A closure can hide an otherwise valid open-day ordinal. A Preceding
// adjustment can also fail until the first open date in the calendar.
// Other missing dates either repeat with the Gregorian cycle or, for a
// failed Following adjustment, have no open day left to roll to.
fn BusinessSchedule::blocked_by_calendar(
  self : BusinessSchedule,
  first : Date,
) -> Bool {
  if self.rule is OpenDay(_) {
    let last = first.end_of_month().epoch_day()
    let closure = self.calendar.last_closure(last, c => c.start)
    closure is Some(c) && c.end_exclusive > first.epoch_day()
  } else {
    self.roll is Preceding &&
    self.calendar.position(first).0 == self.calendar.first_rank
  }
}

///|
/// Lazily visit up to `periods` consecutive scheduled months, starting at
/// index `start` (default zero). Return (nominal month, adjusted date) pairs
/// in period order. Missing dates are skipped and consume one period.
/// Two months that roll onto the same date produce separate pairs.
/// A nonpositive period count gives an empty iterator.
pub fn BusinessSchedule::occurrences(
  self : BusinessSchedule,
  periods : Int32,
  start~ : Int64 = 0L,
) -> Iter[(YearMonth, Date)] {
  if periods <= 0 || self.calendar.first_rank == self.calendar.past_last_rank {
    return Iter::empty()
  }
  let stop = checked_i64_add(start, periods.to_int64()).unwrap_or(
    int64_max_value,
  )
  let end = stop.min(self.last_index + 1L)
  let mut index = start.max(self.first_index)
  Iter(() => {
    let mut misses = 0
    while index < end {
      let month = self.month_at(index)
      index += 1L
      if self.resolve(month) is Some(date) {
        return Some((month, date))
      }
      let first = month.first_day()
      if self.blocked_by_calendar(first) {
        // Jump over a shutdown without skipping the month in which it ends.
        // Roll from the start in case the month contains a partial closure.
        misses = 0
        guard self.calendar.roll(first, Following) is Some(next) else {
          index = end
          break
        }
        let gap = next.proleptic_month() - first.proleptic_month()
        if gap > 0L {
          index += (gap - 1L) / self.step
        }
      } else {
        // Advancing by any whole number of months 4,800 times repeats the
        // same Gregorian month and weekdays. Closures cannot add open days.
        misses += 1
        if misses == 4800 {
          index = end
          break
        }
      }
    }
    None
  })
}
