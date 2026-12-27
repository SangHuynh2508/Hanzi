import 'package:doanmonhoc_hanzi/data/repositories/review_repository.dart';
import 'package:doanmonhoc_hanzi/data/repositories/settings_repository.dart';
import 'package:doanmonhoc_hanzi/presentation/state/home/home_cubit.dart';
import 'package:flutter_test/flutter_test.dart';

import '../../helpers/repos.dart';

void main() {
  late TestRepos r;
  late HomeCubit cubit;
  setUp(() async {
    r = await TestRepos.open();
    cubit = HomeCubit(r.decks, r.reviews, r.stats);
  });
  tearDown(() async {
    await cubit.close();
    await r.close();
  });

  Future<HomeState> loaded() async {
    cubit.load();
    return cubit.stream.firstWhere((s) => s.ready);
  }

  test('3 due + 2 new cards, then all done', () async {
    await r.decks.addHskDeck(1);
    await r.settings.save(const AppSettings(newPerDay: 3));
    for (final c in await r.reviews.todayQueue()) {
      await r.reviews.answer(c.id, 3, ReviewMode.flip, Duration.zero);
    }
    var s = await loaded();
    expect((s.due, s.fresh, s.done, s.streak), (0, 0, true, 1));

    r.clock.now = r.clock.now.add(const Duration(days: 1));
    await r.settings.save(const AppSettings(newPerDay: 2));
    s = await loaded();
    expect((s.due, s.fresh, s.done), (3, 2, false));
  });
}
