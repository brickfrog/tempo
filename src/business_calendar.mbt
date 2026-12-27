///|
/// How to adjust a closed date. Modified conventions try the opposite
/// direction from the original date if the first result changes year or month.
#derive(Eq, Debug)
pub(all) enum BusinessDayConvention {
  Following
  Preceding
  ModifiedFollowing
  ModifiedPreceding
}

///|
/// A weekly schedule with whole-day closures. Construct with
/// `BusinessCalendar::new`. No holiday or time-zone rules are implicit.
struct BusinessCalendar {
  week : BusinessWeek
  closures : Array[BusinessClosure]
  first_rank : Int64
  past_last_rank : Int64
}

///|
// Prefix counts and their inverse, indexed from Monday. A rank counts
// enabled days before a date, relative to a fixed week origin.
priv struct BusinessWeek {
  before : FixedArray[Int64]
  weekdays : Array[Int64]
}

///|
// Each closed range removes a block of ranks. The first open day after
// it has the same rank as its start. The cumulative total lets us undo
// that removal when converting an open-day rank back to a calendar date.
priv struct BusinessClosure {
  start : Int64
  end_exclusive : Int64
  rank : Int64
  removed_through : Int64
}

///|
/// Create a calendar. The seven entries of `weekmask` run from Monday
/// through Sunday. The default opens Monday through Friday. A mask with
/// the wrong length or no enabled weekday raises `TempoError`.
///
/// `closures` consists of inclusive date ranges. The calendar retains no
/// caller-owned arrays and builds its index in linear time in the number
/// of normalized ranges.
pub fn BusinessCalendar::new(
  weekmask~ : ArrayView[Bool] = [true, true, true, true, true, false, false],
  closures~ : DateIntervalSet = DateIntervalSet::from_array([]),
) -> BusinessCalendar raise TempoError {
  guard weekmask.length() == 7 else {
    raise TempoError("business week requires seven weekdays")
  }
  let before = FixedArray::make(8, 0L)
  let weekdays : Array[Int64] = []
  for i in 0..<7 {
    if weekmask[i] {
      weekdays.push(i.to_int64())
    }
    before[i + 1] = weekdays.length().to_int64()
  }
  guard !weekdays.is_empty() else {
    raise TempoError("business week requires an open weekday")
  }
  let week = BusinessWeek::{ before, weekdays, }
  let index : Array[BusinessClosure] = []
  let mut removed = 0L
  for i = 0; i < closures.bounds.length(); i = i + 2 {
    let start = closures.bounds[i]
    let end_exclusive = closures.bounds[i + 1]
    let first = week.position(start).0
    let after = week.position(end_exclusive).0
    if first == after {
      continue
    }
    let rank = first - removed
    removed += after - first
    index.push({ start, end_exclusive, rank, removed_through: removed, })
  }
  {
    week,
    closures: index,
    first_rank: week.position(days_from_civil(@int.MIN_VALUE, 1, 1)).0,
    past_last_rank: week.position(days_from_civil(@int.MAX_VALUE, 12, 31) + 1L).0 -
    removed,
  }
}

///|
// 1970-01-05 (epoch day 4) was a Monday. Floor division keeps the weekday
// index in 0..6 for dates before that Monday too.
fn BusinessWeek::position(self : BusinessWeek, day : Int64) -> (Int64, Bool) {
  let offset = day - 4L
  let weeks = floor_div64(offset, 7L)
  let i = (offset - weeks * 7L).to_int()
  (
    weeks * self.before[7] + self.before[i],
    self.before[i + 1] != self.before[i],
  )
}

///|
fn BusinessWeek::day_at(self : BusinessWeek, rank : Int64) -> Int64 {
  let per_week = self.before[7]
  let weeks = floor_div64(rank, per_week)
  let i = (rank - weeks * per_week).to_int()
  4L + weeks * 7L + self.weekdays[i]
}

///|
// Search by date or rank. Take the last equal rank when two closures
// have only disabled weekdays between them.
fn BusinessCalendar::last_closure(
  self : BusinessCalendar,
  value : Int64,
  key : (BusinessClosure) -> Int64,
) -> BusinessClosure? {
  let mut lo = 0
  let mut hi = self.closures.length()
  while lo < hi {
    let mid = lo + (hi - lo) / 2
    if key(self.closures[mid]) <= value {
      lo = mid + 1
    } else {
      hi = mid
    }
  }
  if lo > 0 {
    Some(self.closures[lo - 1])
  } else {
    None
  }
}

///|
// All dates in a closure map to the same rank, including closed weekends.
fn BusinessCalendar::position(
  self : BusinessCalendar,
  day : Date,
) -> (Int64, Bool) {
  let d = day.epoch_day()
  let removed = match self.last_closure(d, c => c.start) {
    Some(c) if d < c.end_exclusive => return (c.rank, false)
    Some(c) => c.removed_through
    None => 0L
  }
  let (rank, enabled) = self.week.position(d)
  (rank - removed, enabled)
}

///|
fn BusinessCalendar::at_rank(self : BusinessCalendar, rank : Int64) -> Date? {
  guard rank >= self.first_rank && rank < self.past_last_rank else {
    return None
  }
  let removed = match self.last_closure(rank, c => c.rank) {
    Some(c) => c.removed_through
    None => 0L
  }
  Some(date_at_day(self.week.day_at(rank + removed)))
}

///|
/// True for an enabled weekday outside all closures.
pub fn BusinessCalendar::is_open(self : BusinessCalendar, day : Date) -> Bool {
  self.position(day).1
}

///|
/// Count open dates in [start, end). Reversing the endpoints negates the
/// result. The count fits in Int64 across the full calendar.
pub fn BusinessCalendar::open_days_until(
  self : BusinessCalendar,
  start : Date,
  end : Date,
) -> Int64 {
  self.position(end).0 - self.position(start).0
}

///|
/// Return an open date unchanged. On a closed date, follow the convention.
/// A modified convention also reverses direction if the calendar ends before
/// a candidate can be found. Return `None` if the adjustment is impossible.
pub fn BusinessCalendar::roll(
  self : BusinessCalendar,
  day : Date,
  rule : BusinessDayConvention,
) -> Date? {
  let (rank, open) = self.position(day)
  if open {
    return Some(day)
  }
  let forward = rule is (Following | ModifiedFollowing)
  let primary = self.at_rank(if forward { rank } else { rank - 1L })
  if rule is (ModifiedFollowing | ModifiedPreceding) {
    match primary {
      Some(d) if d.year == day.year && d.month == day.month => primary
      _ => self.at_rank(if forward { rank - 1L } else { rank })
    }
  } else {
    primary
  }
}

///|
/// Roll once using `rule`, then move by the signed number of open days.
/// Zero returns the rolled date. Return `None` if either step crosses the
/// calendar boundary.
pub fn BusinessCalendar::advance(
  self : BusinessCalendar,
  day : Date,
  days : Int64,
  rule~ : BusinessDayConvention = Following,
) -> Date? {
  guard self.roll(day, rule) is Some(start) else { return None }
  if days == 0L {
    return Some(start)
  }
  guard checked_i64_add(self.position(start).0, days) is Some(rank) else {
    return None
  }
  self.at_rank(rank)
}
