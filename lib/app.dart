import 'dart:ui';
import 'dart:async';

import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_core/firebase_core.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import 'core/router/app_router.dart';
import 'core/theme/app_theme.dart';
import 'data/repositories/auth_repository.dart';
import 'data/db/app_database.dart';
import 'data/db/dictionary_database.dart';
import 'data/repositories/card_repository.dart';
import 'data/repositories/deck_repository.dart';
import 'data/repositories/dictionary_repository.dart';
import 'data/repositories/review_repository.dart';
import 'data/repositories/settings_repository.dart';
import 'data/repositories/sync_repository.dart';
import 'data/repositories/stats_repository.dart';
import 'data/services/notification_service.dart';
import 'data/services/connectivity_service.dart';
import 'data/services/tts_service.dart';
import 'data/srs/srs_scheduler.dart';
import 'data/remote/sync_service.dart';
import 'presentation/screens/splash/splash_screen.dart';
import 'presentation/state/auth/auth_cubit.dart';
import 'presentation/state/settings/settings_cubit.dart';
import 'presentation/state/sync/sync_cubit.dart';

class HanziApp extends StatefulWidget {
  const HanziApp({
    super.key,
    this.openDictionary = DictionaryDatabase.openFromAssets,
    this.openAppDatabase = AppDatabase.open,
    this.authRepository,
    this.syncService,
    this.initialLocation,
  });

  final DictionaryOpener openDictionary;
  final AppDatabase Function() openAppDatabase;
  final AuthRepository? authRepository;
  final SyncService? syncService;
  final String? initialLocation;

  @override
  State<HanziApp> createState() => _HanziAppState();
}

class _HanziAppState extends State<HanziApp> with WidgetsBindingObserver {
  late final AuthRepository _authRepository =
      widget.authRepository ?? AuthRepository(FirebaseAuth.instance);
  late final AuthCubit _authCubit = AuthCubit(_authRepository);
  late final AuthRouterRefresh _authRouterRefresh = AuthRouterRefresh(
    _authCubit.stream,
  );
  late final GoRouter _router = buildRouter(
    _authCubit,
    refreshListenable: _authRouterRefresh,
    initialLocation: widget.initialLocation,
  );
  late final AppDatabase _appDb = widget.openAppDatabase();
  final _messenger = GlobalKey<ScaffoldMessengerState>();
  final _platform = PlatformDispatcher.instance;
  late final ErrorCallback? _previousOnError;
  double _progress = 0;
  bool _dictionaryFailed = false;
  DictionaryDatabase? _dictionary;
  SyncCubit? _syncCubit;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    _previousOnError = _platform.onError;
    _platform.onError = _onUncaughtError;
    _openDictionary();
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    _platform.onError = _previousOnError;
    _router.dispose();
    _authRouterRefresh.dispose();
    _authCubit.close();
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed) {
      unawaited(_syncCubit?.onResume() ?? Future<void>.value());
    }
  }

  /// Database errors no cubit handles end up here, from any screen.
  bool _onUncaughtError(Object error, StackTrace stack) {
    _messenger.currentState
      ?..removeCurrentSnackBar()
      ..showSnackBar(
        const SnackBar(
          content: Text('Có lỗi, thao tác vừa rồi chưa xong. Thử lại sau.'),
        ),
      );
    return false; // still printed to the log
  }

  Future<void> _openDictionary() async {
    try {
      final db = await widget.openDictionary(
        (p) => setState(() => _progress = p),
      );
      setState(() => _dictionary = db);
    } catch (e, stack) {
      // Usually a full disk while copying on the first launch.
      debugPrint('Dictionary: $e\n$stack');
      setState(() => _dictionaryFailed = true);
    }
  }

  void _retryDictionary() {
    setState(() {
      _progress = 0;
      _dictionaryFailed = false;
    });
    _openDictionary();
  }

  @override
  Widget build(BuildContext context) {
    if (_dictionary == null) {
      return MaterialApp(
        debugShowCheckedModeBanner: false,
        theme: AppTheme.light,
        darkTheme: AppTheme.dark,
        home: SplashScreen(
          progress: _progress,
          onRetry: _dictionaryFailed ? _retryDictionary : null,
        ),
      );
    }
    return MultiRepositoryProvider(
      providers: [
        RepositoryProvider.value(value: _authRepository),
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
        RepositoryProvider(
          create: (_) => NotificationService(
            onNotificationTap: () => _router.go(AppRoutes.home),
          ),
        ),
        RepositoryProvider(create: (_) => ConnectivityService()),
        RepositoryProvider(
          create: (c) => DeckRepository(
            _appDb,
            cards: c.read<CardRepository>(),
            dictionary: c.read<DictionaryRepository>(),
          ),
        ),
      ],
      child: MultiBlocProvider(
        providers: [
          BlocProvider.value(value: _authCubit),
          BlocProvider(
            create: (c) {
              final service =
                  widget.syncService ??
                  (Firebase.apps.isEmpty
                      ? null
                      : SyncService(
                          database: _appDb,
                          firestore: FirebaseFirestore.instance,
                          auth: _authRepository.firebaseAuth,
                          connectivity: c.read<ConnectivityService>(),
                          scheduler: c.read<SrsScheduler>(),
                        ));
              final repository = service == null
                  ? null
                  : SyncRepository(service: service, database: _appDb);
              final cubit = SyncCubit(
                repository: repository,
                authRepository: _authRepository,
                connectivity: c.read<ConnectivityService>(),
              );
              _syncCubit = cubit;
              return cubit;
            },
          ),
          BlocProvider(
            create: (c) => SettingsCubit(
              c.read<SettingsRepository>(),
              c.read<NotificationService>(),
            ),
          ),
        ],
        child: BlocConsumer<SettingsCubit, AppSettings>(
          listenWhen: (a, b) => a.desiredRetention != b.desiredRetention,
          listener: (c, s) =>
              c.read<SrsScheduler>().desiredRetention = s.desiredRetention,
          buildWhen: (a, b) => a.themeMode != b.themeMode,
          builder: (_, s) => MaterialApp.router(
            title: 'Hanzi',
            scaffoldMessengerKey: _messenger,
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
