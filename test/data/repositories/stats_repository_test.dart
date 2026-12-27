import 'package:doanmonhoc_hanzi/data/repositories/review_repository.dart';
import 'package:flutter_test/flutter_test.dart';

import '../../helpers/repos.dart';

void main() {
  late TestRepos r;
  late String cardId;
  setUp(() async {
    r = await TestRepos.open();
    await r.decks.addHskDeck(1);
    cardId = (await r.reviews.todayQueue()).first.id;
  });
  tearDown(() => r.close());

  Future<void> reviewAt(DateTime local) {
    r.clock.now = local.toUtc();
    return r.reviews.answer(
      cardId,
      3,
      ReviewMode.flip,
      const Duration(seconds: 1),
    );
  }

  test('no reviews: 0', () async => expect(await r.stats.streak(), 0));

  test('23:59 and 00:01 local time are two days', () async {
    await reviewAt(DateTime(2026, 11, 21, 23, 59));
    await reviewAt(DateTime(2026, 11, 22, 0, 1));
    expect(await r.stats.streak(), 2);
  });

  test('not reviewed yet today: the streak up to yesterday stands', () async {
    await reviewAt(DateTime(2026, 11, 20, 8));
    await reviewAt(DateTime(2026, 11, 21, 8));
    r.clock.now = DateTime(2026, 11, 22, 9).toUtc();
    expect(await r.stats.streak(), 2);
  });

  test('a missed day resets it', () async {
    await reviewAt(DateTime(2026, 11, 19, 8));
    await reviewAt(DateTime(2026, 11, 21, 8));
    expect(await r.stats.streak(), 1);
    r.clock.now = DateTime(2026, 11, 23, 9).toUtc();
    expect(await r.stats.streak(), 0);
  });
}
