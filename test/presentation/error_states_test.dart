import 'dart:ui';

import 'package:doanmonhoc_hanzi/data/repositories/dictionary_repository.dart';
import 'package:doanmonhoc_hanzi/presentation/screens/dictionary/word_detail_screen.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:mocktail/mocktail.dart';

import '../helpers/test_app.dart';

class _MockDictionary extends Mock implements DictionaryRepository {}

void main() {
  testAppWidgets('an error nobody caught (e.g. the DB) shows a SnackBar', (
    tester,
  ) async {
    final previous = PlatformDispatcher.instance.onError;
    await tester.pumpWidget(testApp());
    await tester.pumpAndSettle();

    final handler = PlatformDispatcher.instance.onError!;
    // Not swallowed: false lets the engine still print it to the log.
    expect(handler(Exception('disk I/O error'), StackTrace.empty), isFalse);
    handler(Exception('again'), StackTrace.empty);
    await tester.pumpAndSettle();
    expect(find.textContaining('Có lỗi'), findsOneWidget);

    // Also above a screen that covers the tabs.
    await tester.pump(const Duration(seconds: 5));
    await tester.pumpAndSettle();
    await tester.tap(find.byTooltip('Cài đặt'));
    await tester.pumpAndSettle();
    handler(Exception('x'), StackTrace.empty);
    await tester.pumpAndSettle();
    expect(find.textContaining('Có lỗi').hitTestable(), findsOneWidget);

    await tester.pumpWidget(const SizedBox());
    expect(PlatformDispatcher.instance.onError, previous);
  });

  testWidgets('a word that cannot be read says so instead of spinning', (
    tester,
  ) async {
    final dictionary = _MockDictionary();
    when(() => dictionary.byId(1)).thenThrow(Exception('disk I/O error'));
    await tester.pumpWidget(
      RepositoryProvider<DictionaryRepository>.value(
        value: dictionary,
        child: const MaterialApp(home: WordDetailScreen(id: 1)),
      ),
    );
    await tester.pumpAndSettle();
    expect(find.text('Không mở được từ này, thử lại sau.'), findsOneWidget);
  });
}
