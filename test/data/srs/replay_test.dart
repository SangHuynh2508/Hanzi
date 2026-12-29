import 'package:doanmonhoc_hanzi/data/srs/replay.dart';
import 'package:doanmonhoc_hanzi/data/srs/srs_scheduler.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  final s = SrsScheduler(desiredRetention: 0.9);
  final start = DateTime.utc(2026, 1, 1, 8);

  ReviewEntry log(int rating, int day, [int minute = 0]) => (
    rating: rating,
    reviewedAt: start.add(Duration(days: day, minutes: minute)),
  );

  void expectSame(SrsState a, SrsState b) {
    expect(
      [a.state, a.step, a.stability, a.difficulty, a.due, a.lastReview],
      [b.state, b.step, b.stability, b.difficulty, b.due, b.lastReview],
    );
  }

  test('no logs give a new card', () {
    expectSame(replayLogs(s, start, []), s.newCard(start));
  });

  test('logs of two devices, mixed up, equal reviewing in time order', () {
    final phone = [log(3, 0), log(3, 1), log(1, 9), log(3, 30)];
    final tablet = [log(3, 0, 10), log(4, 4), log(2, 12)];
    var expected = s.newCard(start);
    for (final l in [
      phone[0], tablet[0], phone[1], tablet[1], //
      phone[2], tablet[2], phone[3],
    ]) {
      expected = s.review(expected, l.rating, l.reviewedAt).next;
    }

    final merged = [...tablet, ...phone];
    expectSame(replayLogs(s, start, merged), expected);
    expectSame(replayLogs(s, start, merged.reversed.toList()), expected);
    expect(merged.first, tablet.first, reason: 'input list is not reordered');
  });

  test('two reviews at the same instant give one result in any order', () {
    final logs = [log(3, 0), log(1, 5), log(4, 5)];
    expectSame(
      replayLogs(s, start, logs),
      replayLogs(s, start, logs.reversed.toList()),
    );
  });
}
