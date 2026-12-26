// Preserve the existing trait methods as explicit public methods.
// Keep callers working as implicit trait promotion is phased out.

///|
pub extend Date with @debug.Debug::{to_repr}

///|
pub extend Date with @json.FromJson::{from_json}

///|
pub extend Date with @json.ToJson::{to_json}

///|
pub extend Date with Compare::{compare}

///|
pub extend Date with Eq::{not_equal, equal}

///|
pub extend Date with Hash::{hash, hash_combine}

///|
pub extend Date with Show::{to_string, output}

///|
pub extend DateInterval with @debug.Debug::{to_repr}

///|
pub extend DateInterval with Eq::{not_equal, equal}

///|
pub extend DateTime with @debug.Debug::{to_repr}

///|
pub extend DateTime with @json.FromJson::{from_json}

///|
pub extend DateTime with @json.ToJson::{to_json}

///|
pub extend DateTime with Compare::{compare}

///|
pub extend DateTime with Eq::{not_equal, equal}

///|
pub extend DateTime with Hash::{hash, hash_combine}

///|
pub extend DateTime with Show::{to_string, output}

///|
pub extend Duration with @debug.Debug::{to_repr}

///|
pub extend Duration with @json.FromJson::{from_json}

///|
pub extend Duration with @json.ToJson::{to_json}

///|
pub extend Duration with Add::{add}

///|
pub extend Duration with Compare::{compare}

///|
pub extend Duration with Eq::{not_equal, equal}

///|
pub extend Duration with Hash::{hash, hash_combine}

///|
pub extend Duration with Neg::{neg}

///|
pub extend Duration with Show::{to_string, output}

///|
pub extend Duration with Sub::{sub}

///|
pub extend FixedOffsetDateTime with @debug.Debug::{to_repr}

///|
pub extend FixedOffsetDateTime with Compare::{compare}

///|
pub extend FixedOffsetDateTime with Eq::{not_equal, equal}

///|
pub extend FixedOffsetDateTime with Hash::{hash, hash_combine}

///|
pub extend FixedOffsetDateTime with Show::{to_string, output}

///|
pub extend Interval with @debug.Debug::{to_repr}

///|
pub extend Interval with Eq::{not_equal, equal}

///|
pub extend Month with @debug.Debug::{to_repr}

///|
pub extend Month with Compare::{compare}

///|
pub extend Month with Eq::{not_equal, equal}

///|
pub extend Month with Hash::{hash, hash_combine}

///|
pub extend Month with Show::{to_string, output}

///|
pub extend Period with @debug.Debug::{to_repr}

///|
pub extend Period with Eq::{not_equal, equal}

///|
pub extend Period with Hash::{hash, hash_combine}

///|
pub extend Period with Show::{to_string, output}

///|
pub extend RoundMode with @debug.Debug::{to_repr}

///|
pub extend RoundMode with Compare::{compare}

///|
pub extend RoundMode with Eq::{not_equal, equal}

///|
pub extend RoundMode with Hash::{hash, hash_combine}

///|
pub extend RoundMode with Show::{to_string, output}

///|
pub extend TempoError with Show::{to_string, output}

///|
pub extend Time with @debug.Debug::{to_repr}

///|
pub extend Time with @json.FromJson::{from_json}

///|
pub extend Time with @json.ToJson::{to_json}

///|
pub extend Time with Compare::{compare}

///|
pub extend Time with Eq::{not_equal, equal}

///|
pub extend Time with Hash::{hash, hash_combine}

///|
pub extend Time with Show::{to_string, output}

///|
pub extend TimeUnit with @debug.Debug::{to_repr}

///|
pub extend TimeUnit with Compare::{compare}

///|
pub extend TimeUnit with Eq::{not_equal, equal}

///|
pub extend TimeUnit with Hash::{hash, hash_combine}

///|
pub extend TimeUnit with Show::{to_string, output}

///|
pub extend Weekday with @debug.Debug::{to_repr}

///|
pub extend Weekday with Compare::{compare}

///|
pub extend Weekday with Eq::{not_equal, equal}

///|
pub extend Weekday with Hash::{hash, hash_combine}

///|
pub extend Weekday with Show::{to_string, output}

///|
pub extend YearMonth with @debug.Debug::{to_repr}

///|
pub extend YearMonth with Compare::{compare}

///|
pub extend YearMonth with Eq::{not_equal, equal}

///|
pub extend YearMonth with Hash::{hash, hash_combine}

///|
pub extend YearMonth with Show::{to_string, output}

// Core deprecated the `op_*` comparison methods in favour of `lt`, `le`, `gt`
// and `ge`. Forward them here so existing callers of tempo keep compiling.

///|
pub fn Date::op_lt(self : Date, other : Date) -> Bool {
  self < other
}

///|
pub fn Date::op_le(self : Date, other : Date) -> Bool {
  self <= other
}

///|
pub fn Date::op_gt(self : Date, other : Date) -> Bool {
  self > other
}

///|
pub fn Date::op_ge(self : Date, other : Date) -> Bool {
  self >= other
}

///|
pub fn DateTime::op_lt(self : DateTime, other : DateTime) -> Bool {
  self < other
}

///|
pub fn DateTime::op_le(self : DateTime, other : DateTime) -> Bool {
  self <= other
}

///|
pub fn DateTime::op_gt(self : DateTime, other : DateTime) -> Bool {
  self > other
}

///|
pub fn DateTime::op_ge(self : DateTime, other : DateTime) -> Bool {
  self >= other
}

///|
pub fn Duration::op_lt(self : Duration, other : Duration) -> Bool {
  self < other
}

///|
pub fn Duration::op_le(self : Duration, other : Duration) -> Bool {
  self <= other
}

///|
pub fn Duration::op_gt(self : Duration, other : Duration) -> Bool {
  self > other
}

///|
pub fn Duration::op_ge(self : Duration, other : Duration) -> Bool {
  self >= other
}

///|
pub fn FixedOffsetDateTime::op_lt(
  self : FixedOffsetDateTime,
  other : FixedOffsetDateTime,
) -> Bool {
  self < other
}

///|
pub fn FixedOffsetDateTime::op_le(
  self : FixedOffsetDateTime,
  other : FixedOffsetDateTime,
) -> Bool {
  self <= other
}

///|
pub fn FixedOffsetDateTime::op_gt(
  self : FixedOffsetDateTime,
  other : FixedOffsetDateTime,
) -> Bool {
  self > other
}

///|
pub fn FixedOffsetDateTime::op_ge(
  self : FixedOffsetDateTime,
  other : FixedOffsetDateTime,
) -> Bool {
  self >= other
}

///|
pub fn Month::op_lt(self : Month, other : Month) -> Bool {
  self < other
}

///|
pub fn Month::op_le(self : Month, other : Month) -> Bool {
  self <= other
}

///|
pub fn Month::op_gt(self : Month, other : Month) -> Bool {
  self > other
}

///|
pub fn Month::op_ge(self : Month, other : Month) -> Bool {
  self >= other
}

///|
pub fn RoundMode::op_lt(self : RoundMode, other : RoundMode) -> Bool {
  self < other
}

///|
pub fn RoundMode::op_le(self : RoundMode, other : RoundMode) -> Bool {
  self <= other
}

///|
pub fn RoundMode::op_gt(self : RoundMode, other : RoundMode) -> Bool {
  self > other
}

///|
pub fn RoundMode::op_ge(self : RoundMode, other : RoundMode) -> Bool {
  self >= other
}

///|
pub fn Time::op_lt(self : Time, other : Time) -> Bool {
  self < other
}

///|
pub fn Time::op_le(self : Time, other : Time) -> Bool {
  self <= other
}

///|
pub fn Time::op_gt(self : Time, other : Time) -> Bool {
  self > other
}

///|
pub fn Time::op_ge(self : Time, other : Time) -> Bool {
  self >= other
}

///|
pub fn TimeUnit::op_lt(self : TimeUnit, other : TimeUnit) -> Bool {
  self < other
}

///|
pub fn TimeUnit::op_le(self : TimeUnit, other : TimeUnit) -> Bool {
  self <= other
}

///|
pub fn TimeUnit::op_gt(self : TimeUnit, other : TimeUnit) -> Bool {
  self > other
}

///|
pub fn TimeUnit::op_ge(self : TimeUnit, other : TimeUnit) -> Bool {
  self >= other
}

///|
pub fn Weekday::op_lt(self : Weekday, other : Weekday) -> Bool {
  self < other
}

///|
pub fn Weekday::op_le(self : Weekday, other : Weekday) -> Bool {
  self <= other
}

///|
pub fn Weekday::op_gt(self : Weekday, other : Weekday) -> Bool {
  self > other
}

///|
pub fn Weekday::op_ge(self : Weekday, other : Weekday) -> Bool {
  self >= other
}

///|
pub fn YearMonth::op_lt(self : YearMonth, other : YearMonth) -> Bool {
  self < other
}

///|
pub fn YearMonth::op_le(self : YearMonth, other : YearMonth) -> Bool {
  self <= other
}

///|
pub fn YearMonth::op_gt(self : YearMonth, other : YearMonth) -> Bool {
  self > other
}

///|
pub fn YearMonth::op_ge(self : YearMonth, other : YearMonth) -> Bool {
  self >= other
}
