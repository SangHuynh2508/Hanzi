import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../data/repositories/card_repository.dart';
import '../../data/repositories/dictionary_repository.dart';
import '../../presentation/screens/decks/card_editor_screen.dart';
import '../../presentation/screens/decks/deck_detail_screen.dart';
import '../../presentation/screens/decks/deck_list_screen.dart';
import '../../presentation/screens/dictionary/dictionary_screen.dart';
import '../../presentation/screens/dictionary/word_detail_screen.dart';
import '../../presentation/screens/home/home_screen.dart';
import '../../presentation/screens/review/review_screen.dart';
import '../../presentation/screens/settings/licenses_screen.dart';
import '../../presentation/screens/settings/settings_screen.dart';
import '../../presentation/screens/shell/main_shell.dart';
import '../../presentation/screens/stats/stats_screen.dart';

class AppRoutes {
  static const home = '/home';
  static const decks = '/decks';
  static const dictionary = '/dictionary';
  static const stats = '/stats';

  /// Full screen, above the tabs. Query `deck` limits it to one deck.
  static const review = '/review';
  static const settings = '/settings';
  static const licenses = '/settings/licenses';
}

/// A pushed screen fades in while sliding a little from the right. Instant
/// when the phone asks for no animations.
Page<void> _page(BuildContext context, GoRouterState state, Widget child) {
  final time = MediaQuery.disableAnimationsOf(context)
      ? Duration.zero
      : const Duration(milliseconds: 250);
  return CustomTransitionPage(
    key: state.pageKey,
    transitionDuration: time,
    reverseTransitionDuration: time,
    transitionsBuilder: (_, animation, _, child) {
      final a = animation.drive(CurveTween(curve: Curves.easeOutCubic));
      return FadeTransition(
        opacity: a,
        child: SlideTransition(
          position: Tween(
            begin: const Offset(0.08, 0),
            end: Offset.zero,
          ).animate(a),
          child: child,
        ),
      );
    },
    child: child,
  );
}

GoRouter buildRouter() {
  StatefulShellBranch branch(
    String path,
    GoRouterWidgetBuilder builder, [
    List<RouteBase> routes = const [],
  ]) => StatefulShellBranch(
    routes: [GoRoute(path: path, builder: builder, routes: routes)],
  );

  return GoRouter(
    initialLocation: AppRoutes.home,
    routes: [
      StatefulShellRoute.indexedStack(
        builder: (context, state, shell) => MainShell(navigationShell: shell),
        branches: [
          branch(AppRoutes.home, (_, _) => const HomeScreen()),
          branch(AppRoutes.decks, (_, _) => const DeckListScreen(), [
            GoRoute(
              path: ':deckId',
              pageBuilder: (c, s) => _page(
                c,
                s,
                DeckDetailScreen(deckId: s.pathParameters['deckId']!),
              ),
              routes: [
                // extra: the CardItem to edit; absent = new card.
                GoRoute(
                  path: 'card',
                  pageBuilder: (c, s) => _page(
                    c,
                    s,
                    CardEditorScreen(
                      deckId: s.pathParameters['deckId']!,
                      existing: s.extra as CardItem?,
                    ),
                  ),
                ),
              ],
            ),
          ]),
          branch(AppRoutes.dictionary, (_, _) => const DictionaryScreen(), [
            GoRoute(
              path: 'word/:id',
              pageBuilder: (c, s) => _page(
                c,
                s,
                WordDetailScreen(
                  id: int.parse(s.pathParameters['id']!),
                  preview: s.extra as DictEntry?,
                ),
              ),
            ),
          ]),
          branch(AppRoutes.stats, (_, _) => const StatsScreen()),
        ],
      ),
      GoRoute(
        path: AppRoutes.review,
        pageBuilder: (c, s) =>
            _page(c, s, ReviewScreen(deckId: s.uri.queryParameters['deck'])),
      ),
      GoRoute(
        path: AppRoutes.settings,
        pageBuilder: (c, s) => _page(c, s, const SettingsScreen()),
      ),
      GoRoute(
        path: AppRoutes.licenses,
        pageBuilder: (c, s) => _page(c, s, const LicensesScreen()),
      ),
    ],
  );
}
