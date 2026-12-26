///|
/// A set of UTC instants, represented by disjoint half-open intervals.
/// Equality compares the covered instants regardless of input order or splits.
#derive(Eq, Debug)
struct IntervalSet {
  bounds : Array[DateTime]
}

///|
/// A set of calendar dates, represented by disjoint inclusive date ranges.
/// Equality compares the covered dates regardless of input order or splits.
#derive(Eq, Debug)
struct DateIntervalSet {
  bounds : Array[Int64]
}

///|
// Both sets store strictly increasing pairs of half-open bounds. Calendar
// dates use epoch days so the exclusive end can be one past the last Date.
// Only the private array of pairs is sorted, leaving the caller's input alone.
fn[T : Compare] normalize_bounds(ranges : Array[(T, T)]) -> Array[T] {
  ranges.sort_by_key(pair => pair.0)
  let bounds = []
  for (start, end) in ranges {
    if start >= end {
      continue
    }
    let last = bounds.length() - 1
    if last < 0 || bounds[last] < start {
      bounds.push(start)
      bounds.push(end)
    } else if end > bounds[last] {
      bounds[last] = end
    }
  }
  bounds
}

///|
// Even indices are included starts. Between bounds, an odd number of
// endpoints to the left means the point is inside a range.
fn[T : Compare] bounds_contain(bounds : Array[T], value : T) -> Bool {
  match bounds.binary_search(value) {
    Ok(index) => index % 2 == 0
    Err(index) => index % 2 == 1
  }
}

///|
// Sweep both sets in order. Each endpoint toggles membership in its set.
// Process ties together so a change of owner never leaves a spurious gap.
fn[T : Compare] combine_bounds(
  left : Array[T],
  right : Array[T],
  keep : (Bool, Bool) -> Bool,
) -> Array[T] {
  let result = []
  let mut i = 0
  let mut j = 0
  let mut inside = false
  while i < left.length() || j < right.length() {
    let point = if j == right.length() ||
      (i < left.length() && left[i] < right[j]) {
      left[i]
    } else {
      right[j]
    }
    if i < left.length() && left[i] == point {
      i += 1
    }
    if j < right.length() && right[j] == point {
      j += 1
    }
    let next = keep(i % 2 == 1, j % 2 == 1)
    if next != inside {
      result.push(point)
      inside = next
    }
  }
  result
}

///|
/// Merge overlapping or touching intervals in O(n log n) time without
/// modifying the input. Empty and reversed intervals cover no instants.
pub fn IntervalSet::from_array(intervals : ArrayView[Interval]) -> IntervalSet {
  { bounds: normalize_bounds(intervals.map(r => (r.start, r.end))), }
}

///|
/// Return a fresh array of maximal intervals in chronological order.
pub fn IntervalSet::to_array(self : IntervalSet) -> Array[Interval] {
  Array::makei(self.bounds.length() / 2, i => {
    start: self.bounds[2 * i],
    end: self.bounds[2 * i + 1],
  })
}

///|
/// True when the set covers no instants.
pub fn IntervalSet::is_empty(self : IntervalSet) -> Bool {
  self.bounds.is_empty()
}

///|
/// Test membership in O(log n) time. Each end instant is excluded.
pub fn IntervalSet::contains(self : IntervalSet, instant : DateTime) -> Bool {
  bounds_contain(self.bounds, instant)
}

///|
/// Instants covered by either set.
pub fn IntervalSet::union(
  self : IntervalSet,
  other : IntervalSet,
) -> IntervalSet {
  { bounds: combine_bounds(self.bounds, other.bounds, (a, b) => a || b), }
}

///|
/// Instants covered by both sets.
pub fn IntervalSet::intersection(
  self : IntervalSet,
  other : IntervalSet,
) -> IntervalSet {
  { bounds: combine_bounds(self.bounds, other.bounds, (a, b) => a && b), }
}

///|
/// Remove the instants covered by `other` from this set.
pub fn IntervalSet::difference(
  self : IntervalSet,
  other : IntervalSet,
) -> IntervalSet {
  { bounds: combine_bounds(self.bounds, other.bounds, (a, b) => a && !b), }
}

///|
/// Instants covered by exactly one of the two sets.
pub fn IntervalSet::symmetric_difference(
  self : IntervalSet,
  other : IntervalSet,
) -> IntervalSet {
  { bounds: combine_bounds(self.bounds, other.bounds, (a, b) => a != b), }
}

///|
/// The uncovered portions of `window`, including leading and trailing gaps.
pub fn IntervalSet::gaps(self : IntervalSet, window : Interval) -> IntervalSet {
  IntervalSet::from_array([window]).difference(self)
}

///|
/// Sum the time covered, counting overlapping intervals once. Return `None`
/// if the total exceeds the signed nanosecond range. Endpoints may be distant
/// from the Unix epoch.
pub fn IntervalSet::total_duration_checked(self : IntervalSet) -> Duration? {
  let mut total = Duration::nanoseconds(0L)
  for i = 0; i < self.bounds.length(); i = i + 2 {
    let span : Interval = { start: self.bounds[i], end: self.bounds[i + 1], }
    guard span.to_duration_checked() is Some(duration) else { return None }
    guard total.checked_add(duration) is Some(sum) else { return None }
    total = sum
  }
  Some(total)
}

///|
/// Merge overlapping and consecutive date ranges in O(n log n) time without
/// modifying the input. Equal endpoints cover one day. Reversed ranges cover none.
pub fn DateIntervalSet::from_array(
  intervals : ArrayView[DateInterval],
) -> DateIntervalSet {
  {
    bounds: normalize_bounds(
      intervals.map(r => (r.start.epoch_day(), r.end.epoch_day() + 1L)),
    ),
  }
}

///|
fn date_at_day(day : Int64) -> Date {
  let (year, month, day) = civil_from_days(day)
  { year, month, day, }
}

///|
/// Return a fresh chronological array of maximal inclusive date ranges.
pub fn DateIntervalSet::to_array(self : DateIntervalSet) -> Array[DateInterval] {
  Array::makei(self.bounds.length() / 2, i => {
    start: date_at_day(self.bounds[2 * i]),
    end: date_at_day(self.bounds[2 * i + 1] - 1L),
  })
}

///|
/// True when the set covers no dates.
pub fn DateIntervalSet::is_empty(self : DateIntervalSet) -> Bool {
  self.bounds.is_empty()
}

///|
/// Test membership in O(log n) time. Both endpoint dates are included.
pub fn DateIntervalSet::contains(self : DateIntervalSet, date : Date) -> Bool {
  bounds_contain(self.bounds, date.epoch_day())
}

///|
/// Dates covered by either set.
pub fn DateIntervalSet::union(
  self : DateIntervalSet,
  other : DateIntervalSet,
) -> DateIntervalSet {
  { bounds: combine_bounds(self.bounds, other.bounds, (a, b) => a || b), }
}

///|
/// Dates covered by both sets.
pub fn DateIntervalSet::intersection(
  self : DateIntervalSet,
  other : DateIntervalSet,
) -> DateIntervalSet {
  { bounds: combine_bounds(self.bounds, other.bounds, (a, b) => a && b), }
}

///|
/// Remove the dates covered by `other` from this set.
pub fn DateIntervalSet::difference(
  self : DateIntervalSet,
  other : DateIntervalSet,
) -> DateIntervalSet {
  { bounds: combine_bounds(self.bounds, other.bounds, (a, b) => a && !b), }
}

///|
/// Dates covered by exactly one of the two sets.
pub fn DateIntervalSet::symmetric_difference(
  self : DateIntervalSet,
  other : DateIntervalSet,
) -> DateIntervalSet {
  { bounds: combine_bounds(self.bounds, other.bounds, (a, b) => a != b), }
}

///|
/// Dates inside the inclusive `window` that this set does not cover.
pub fn DateIntervalSet::gaps(
  self : DateIntervalSet,
  window : DateInterval,
) -> DateIntervalSet {
  DateIntervalSet::from_array([window]).difference(self)
}

///|
/// Exact number of distinct days covered, even across the full calendar.
pub fn DateIntervalSet::total_days(self : DateIntervalSet) -> Int64 {
  let mut total = 0L
  for i = 0; i < self.bounds.length(); i = i + 2 {
    total += self.bounds[i + 1] - self.bounds[i]
  }
  total
}
