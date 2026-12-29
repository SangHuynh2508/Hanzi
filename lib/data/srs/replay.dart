import 'srs_scheduler.dart';

typedef ReviewEntry = ({int rating, DateTime reviewedAt});

/// State of a card after all its [logs], given in any order (e.g. merged from
/// two devices during sync). Always the same for the same set of logs.
///
/// Uses the retention [s] has now: if the user changed it after a review, the
/// due date can differ from the one shown back then.
SrsState replayLogs(
  SrsScheduler s,
  DateTime createdAt,
  List<ReviewEntry> logs,
) {
  final ordered = [...logs]
    ..sort((a, b) {
      final byTime = a.reviewedAt.compareTo(b.reviewedAt);
      return byTime != 0 ? byTime : a.rating.compareTo(b.rating);
    });
  return ordered.fold(
    s.newCard(createdAt),
    (state, log) => s.review(state, log.rating, log.reviewedAt).next,
  );
}
