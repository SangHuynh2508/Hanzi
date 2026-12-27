import 'package:doanmonhoc_hanzi/data/repositories/settings_repository.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import '../../helpers/repos.dart';

void main() {
  late TestRepos r;
  setUp(() async => r = await TestRepos.open());
  tearDown(() => r.close());

  test('defaults: 0.90, 10, no reminder, system theme', () async {
    expect(await r.settings.current(), const AppSettings());
  });

  test('save keeps every field and marks the row for sync', () async {
    const s = AppSettings(
      desiredRetention: 0.85,
      newPerDay: 25,
      reminderMinutes: 1230,
      themeMode: ThemeMode.dark,
    );
    await r.settings.save(s);
    expect(await r.settings.current(), s);
    final row = await r.app.select(r.app.settings).getSingle();
    expect(row.dirty, isTrue);
    expect(row.updatedAt, r.clock.now);
    await r.settings.save(s.withReminder(null));
    expect((await r.settings.current()).reminderMinutes, isNull);
  });

  test('save clamps retention to 0.80–0.95 and newPerDay to 1–100', () async {
    await r.settings.save(
      const AppSettings(desiredRetention: 0.99, newPerDay: 0),
    );
    var s = await r.settings.current();
    expect((s.desiredRetention, s.newPerDay), (0.95, 1));
    await r.settings.save(
      const AppSettings(desiredRetention: 0.1, newPerDay: 999),
    );
    s = await r.settings.current();
    expect((s.desiredRetention, s.newPerDay), (0.80, 100));
  });

  test('newPerDay changes how many new cards today offers', () async {
    await r.decks.addHskDeck(1);
    await r.settings.save(const AppSettings(newPerDay: 3));
    expect((await r.reviews.todayCounts()).fresh, 3);
  });
}
