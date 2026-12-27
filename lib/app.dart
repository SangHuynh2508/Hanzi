import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import 'core/router/app_router.dart';
import 'core/theme/app_theme.dart';
import 'data/db/app_database.dart';
import 'data/db/dictionary_database.dart';
import 'data/repositories/card_repository.dart';
import 'data/repositories/deck_repository.dart';
import 'data/repositories/dictionary_repository.dart';
import 'data/repositories/review_repository.dart';
import 'data/repositories/settings_repository.dart';
import 'data/repositories/stats_repository.dart';
import 'data/services/notification_service.dart';
import 'data/services/tts_service.dart';
import 'data/srs/srs_scheduler.dart';
import 'presentation/screens/splash/splash_screen.dart';
import 'presentation/state/settings/settings_cubit.dart';

class HanziApp extends StatefulWidget {
  const HanziApp({
    super.key,
    this.openDictionary = DictionaryDatabase.openFromAssets,
    this.openAppDatabase = AppDatabase.open,
  });

  final DictionaryOpener openDictionary;
  final AppDatabase Function() openAppDatabase;

  @override
  State<HanziApp> createState() => _HanziAppState();
}

class _HanziAppState extends State<HanziApp> {
  final GoRouter _router = buildRouter();
  late final AppDatabase _appDb = widget.openAppDatabase();
  double _progress = 0;
  DictionaryDatabase? _dictionary;

  @override
  void initState() {
    super.initState();
    widget
        .openDictionary((p) => setState(() => _progress = p))
        .then((db) => setState(() => _dictionary = db));
  }

  @override
  Widget build(BuildContext context) {
    if (_dictionary == null) {
      return MaterialApp(
        debugShowCheckedModeBanner: false,
        theme: AppTheme.light,
        darkTheme: AppTheme.dark,
        home: SplashScreen(progress: _progress),
      );
    }
    return MultiRepositoryProvider(
      providers: [
        RepositoryProvider(create: (_) => DictionaryRepository(_dictionary!)),
        RepositoryProvider(create: (_) => TtsService()),
        // SettingsCubit below keeps its retention up to date.
        RepositoryProvider(create: (_) => SrsScheduler(desiredRetention: 0.9)),
        RepositoryProvider(
          create: (c) =>
              CardRepository(_appDb, scheduler: c.read<SrsScheduler>()),
        ),
        RepositoryProvider(
          create: (c) =>
              ReviewRepository(_appDb, scheduler: c.read<SrsScheduler>()),
        ),
        RepositoryProvider(create: (_) => SettingsRepository(_appDb)),
        RepositoryProvider(
          create: (c) => StatsRepository(
            _appDb,
            dictionary: c.read<DictionaryRepository>(),
          ),
        ),
        RepositoryProvider(create: (_) => NotificationService()),
        RepositoryProvider(
          create: (c) => DeckRepository(
            _appDb,
            cards: c.read<CardRepository>(),
            dictionary: c.read<DictionaryRepository>(),
          ),
        ),
      ],
      child: BlocProvider(
        create: (c) => SettingsCubit(
          c.read<SettingsRepository>(),
          c.read<NotificationService>(),
        ),
        child: BlocConsumer<SettingsCubit, AppSettings>(
          listenWhen: (a, b) => a.desiredRetention != b.desiredRetention,
          listener: (c, s) =>
              c.read<SrsScheduler>().desiredRetention = s.desiredRetention,
          buildWhen: (a, b) => a.themeMode != b.themeMode,
          builder: (_, s) => MaterialApp.router(
            title: 'Hanzi',
            debugShowCheckedModeBanner: false,
            theme: AppTheme.light,
            darkTheme: AppTheme.dark,
            themeMode: s.themeMode,
            routerConfig: _router,
          ),
        ),
      ),
    );
  }
}
