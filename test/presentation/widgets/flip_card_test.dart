import 'package:doanmonhoc_hanzi/presentation/widgets/flip_card.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

void main() {
  Widget host(Widget child) => MaterialApp(home: Scaffold(body: child));

  testWidgets('tap flips to the back after the animation', (tester) async {
    var flipped = false;
    await tester.pumpWidget(
      host(
        StatefulBuilder(
          builder: (context, setState) => FlipCard(
            flipped: flipped,
            onTap: () => setState(() => flipped = true),
            front: const Text('学'),
            back: const Text('học'),
          ),
        ),
      ),
    );
    expect(find.text('学'), findsOneWidget);
    expect(find.text('học'), findsNothing);

    await tester.tap(find.byType(FlipCard));
    await tester.pumpAndSettle();
    expect(find.text('học'), findsOneWidget);
    expect(find.text('学'), findsNothing);
  });

  testWidgets('swapping cards in an AnimatedSwitcher works', (tester) async {
    Widget card(String s) => AnimatedSwitcher(
      duration: const Duration(milliseconds: 200),
      child: FlipCard(
        key: ValueKey(s),
        flipped: false,
        onTap: () {},
        front: Text(s),
        back: const Text('back'),
      ),
    );
    await tester.pumpWidget(host(card('一')));
    await tester.pumpWidget(host(card('二')));
    await tester.pumpAndSettle();
    expect(find.text('二'), findsOneWidget);
    expect(find.text('一'), findsNothing);
    expect(tester.takeException(), isNull);
  });
}
