import '../../core/utils/clock.dart';
import '../db/app_database.dart';

/// Learning statistics from review logs. L10 adds the charts' data.
class StatsRepository {
  StatsRepository(this._db, {this._clock = const Clock()});

  final AppDatabase _db;
  final Clock _clock;

  /// Consecutive local days with at least one review, counted back from
  /// today, or from yesterday while today has none yet.
  // ponytail: reads every log's date; limit to recent rows if it gets slow.
  Future<int> streak() async {
    final reviewedAt = _db.reviewLogs.reviewedAt;
    final rows = await (_db.selectOnly(
      _db.reviewLogs,
    )..addColumns([reviewedAt])).get();
    final days = {for (final r in rows) _day(r.read(reviewedAt)!)};

    var day = _day(_clock.nowUtc());
    if (!days.contains(day)) day = _before(day);
    var n = 0;
    for (; days.contains(day); day = _before(day)) {
      n++;
    }
    return n;
  }

  static DateTime _day(DateTime t) {
    final l = t.toLocal();
    return DateTime(l.year, l.month, l.day);
  }

  // Not subtract(1 day): a day is not always 24 hours long.
  static DateTime _before(DateTime day) =>
      DateTime(day.year, day.month, day.day - 1);
}
