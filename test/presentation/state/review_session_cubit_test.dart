import 'package:doanmonhoc_hanzi/data/repositories/card_repository.dart';
import 'package:doanmonhoc_hanzi/presentation/state/review/review_session_cubit.dart';
import 'package:doanmonhoc_hanzi/presentation/state/review/review_session_state.dart';
import 'package:flutter_test/flutter_test.dart';

import '../../helpers/repos.dart';

void main() {
  late TestRepos r;
  late String deck;

  setUp(() async {
    r = await TestRepos.open();
    deck = await r.decks.create('A', '');
  });
  tearDown(() => r.close());

  Future<void> addCards(int n) async {
    for (var i = 0; i < n; i++) {
      await r.cards.create(deck, CardDraft(hanzi: '字$i', meaning: 'm$i'));
    }
  }

  Future<ReviewSessionCubit> started() async {
    final c = ReviewSessionCubit(r.reviews, r.scheduler, clock: r.clock);
    addTearDown(c.close);
    await c.start();
    return c;
  }

  test('empty queue ends in empty', () async {
    expect((await started()).state.status, ReviewStatus.empty);
  });

  test(
    'front, flip to back with 4 intervals, rate moves on, then finished',
    () async {
      await addCards(2);
      final c = await started();
      expect(c.state.status, ReviewStatus.front);
      expect(c.state.card!.hanzi, '字0');
      expect((c.state.done, c.state.total), (0, 2));

      c.flip();
      expect(c.state.status, ReviewStatus.back);
      expect(c.state.intervals, hasLength(4));
      final iv = c.state.intervals;
      expect(iv[0] <= iv[1] && iv[1] <= iv[2] && iv[2] <= iv[3], isTrue);

      await c.rate(1);
      expect(c.state.status, ReviewStatus.front);
      expect(c.state.card!.hanzi, '字1');

      c.flip();
      await c.rate(3);
      expect(c.state.status, ReviewStatus.finished);
      expect((c.state.correct, c.state.wrong), (1, 1));
    },
  );

  test('answers survive a restart: a new session has only the rest', () async {
    await addCards(5);
    final first = await started();
    for (var i = 0; i < 2; i++) {
      first.flip();
      await first.rate(3);
    }
    await first.close();

    final again = await started();
    expect(again.state.total, 3);
    expect(again.state.card!.hanzi, '字2');
  });
}
