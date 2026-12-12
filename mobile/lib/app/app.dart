import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter/services.dart';
import 'package:go_router/go_router.dart';

import '../core/api.dart';
import '../core/models.dart';
import '../features/screens.dart';

const forest = Color(0xff254a37),
    deepForest = Color(0xff173d2b),
    sage = Color(0xff71886e),
    paper = Color(0xfffbfbf6),
    canvas = Color(0xfff7f7f0),
    ink = Color(0xff263b31),
    line = Color(0xffe2e6dc),
    muted = Color(0xff7d897e),
    terra = Color(0xffae684b);
final authProvider = AsyncNotifierProvider<AuthController, User?>(
  AuthController.new,
);

final cameraCaptureActiveProvider =
    NotifierProvider<CameraCaptureActiveController, bool>(
      CameraCaptureActiveController.new,
    );

class CameraCaptureActiveController extends Notifier<bool> {
  @override
  bool build() => false;

  void setActive(bool active) => state = active;
}

class AuthController extends AsyncNotifier<User?> {
  Api get api => ref.read(apiProvider);
  @override
  Future<User?> build() async {
    final subscription = authExpiredEvents.stream.listen(
      (_) => state = const AsyncData(null),
    );
    ref.onDispose(subscription.cancel);
    final store = ref.read(secureStoreProvider);
    final token = await store.read(key: 'dravya_token');
    if (token == null) return null;
    try {
      return await api.me();
    } catch (_) {
      return null;
    }
  }

  Future<void> signIn(String email, String password) async {
    state = const AsyncLoading();
    state = await AsyncValue.guard(() async {
      await api.login(email, password);
      return api.me();
    });
  }

  Future<void> signOut() async {
    try {
      await api.logout();
    } finally {
      state = const AsyncData(null);
    }
  }
}

class RouterRefresh extends ChangeNotifier {
  void refresh() => notifyListeners();
}

final _routerRefresh = RouterRefresh();
final routerProvider = Provider<GoRouter>((ref) {
  ref.listen(authProvider, (prev, next) => _routerRefresh.refresh());
  final router = GoRouter(
    initialLocation: '/splash',
    refreshListenable: _routerRefresh,
    redirect: (context, state) {
      final auth = ref.read(authProvider);
      final isAuth = auth.value != null;
      // Match the landing route exactly. Treating '/' as a prefix would mark
      // every protected route as public and send signed-in users back to home.
      const publicRoutes = {
        '/',
        '/about',
        '/splash',
        '/login',
        '/register',
        '/verify',
        '/forgot',
        '/reset',
      };
      final onPublic = publicRoutes.contains(state.matchedLocation);
      if (auth.isLoading) return null;
      if (!isAuth && !onPublic) return '/login';
      if (isAuth && onPublic) return '/home';
      if (state.matchedLocation == '/splash') return isAuth ? '/home' : '/';
      return null;
    },
    routes: [
      GoRoute(path: '/', builder: (c, s) => const LandingScreen()),
      GoRoute(path: '/about', builder: (c, s) => const AboutScreen()),
      GoRoute(path: '/splash', builder: (c, s) => const SplashScreen()),
      GoRoute(path: '/login', builder: (c, s) => const LoginScreen()),
      GoRoute(path: '/register', builder: (c, s) => const RegisterScreen()),
      GoRoute(
        path: '/verify',
        builder: (c, s) =>
            VerifyScreen(email: s.uri.queryParameters['email'] ?? ''),
      ),
      GoRoute(
        path: '/forgot',
        builder: (c, s) => ForgotScreen(
          initialEmail: s.uri.queryParameters['email'] ?? '',
          codeSent: s.uri.queryParameters['codeSent'] == 'true',
        ),
      ),
      GoRoute(
        path: '/reset',
        builder: (c, s) =>
            ResetScreen(ticket: s.uri.queryParameters['ticket'] ?? ''),
      ),
      ShellRoute(
        builder: (c, s, child) => AppShell(child: child),
        routes: [
          GoRoute(path: '/home', builder: (c, s) => const HomeScreen()),
          GoRoute(path: '/identify', builder: (c, s) => const IdentifyScreen()),
          GoRoute(path: '/plants', builder: (c, s) => const PlantsScreen()),
          GoRoute(
            path: '/assistant',
            builder: (c, s) =>
                AssistantScreen(initialPlant: s.uri.queryParameters['plant']),
          ),
          GoRoute(path: '/history', builder: (c, s) => const HistoryScreen()),
          GoRoute(path: '/profile', builder: (c, s) => const ProfileScreen()),
          GoRoute(
            path: '/plant/:id',
            builder: (c, s) => PlantDetailScreen(id: s.pathParameters['id']!),
          ),
          GoRoute(
            path: '/result',
            builder: (c, s) => ResultScreen(result: s.extra as Identification),
          ),
          GoRoute(
            path: '/saved/:id',
            builder: (c, s) =>
                SavedResultScreen(id: int.parse(s.pathParameters['id']!)),
          ),
        ],
      ),
    ],
  );
  ref.onDispose(router.dispose);
  return router;
});

class DravyaSetuApp extends ConsumerWidget {
  const DravyaSetuApp({super.key});
  @override
  Widget build(BuildContext context, WidgetRef ref) => MaterialApp.router(
    title: 'DravyaSetu',
    debugShowCheckedModeBanner: false,
    theme: ThemeData(
      useMaterial3: true,
      scaffoldBackgroundColor: canvas,
      colorScheme: ColorScheme.fromSeed(
        seedColor: forest,
        primary: forest,
        surface: paper,
      ),
      fontFamily: 'DM Sans',
      textTheme: const TextTheme(
        headlineMedium: TextStyle(
          fontFamily: 'Georgia',
          color: ink,
          height: 1.12,
        ),
        titleLarge: TextStyle(fontFamily: 'Georgia', color: ink),
        bodyMedium: TextStyle(color: ink),
      ),
    ),
    routerConfig: ref.watch(routerProvider),
  );
}

class AppShell extends ConsumerStatefulWidget {
  const AppShell({super.key, required this.child});
  final Widget child;
  static const tabs = [
    ('/home', 'Home', Icons.home_outlined),
    ('/identify', 'Identify', Icons.center_focus_weak),
    ('/plants', 'Library', Icons.menu_book_outlined),
    ('/assistant', 'Ask', Icons.chat_bubble_outline),
    ('/history', 'History', Icons.history),
  ];

  @override
  ConsumerState<AppShell> createState() => _AppShellState();
}

class _AppShellState extends ConsumerState<AppShell> {
  static const _navigationChannel = MethodChannel(
    'com.dravyasetu.mobile/navigation',
  );
  late final GoRouter _router;
  String? _lastNativeRoute;

  @override
  void initState() {
    super.initState();
    _router = ref.read(routerProvider);
  }

  Future<void> _updateNativeRoute(String route) async {
    try {
      await _navigationChannel.invokeMethod<void>(
        'setCurrentRoute',
        route,
      );
    } catch (_) {
      // The channel exists on Android; ignore it on other Flutter platforms.
    }
  }

  @override
  Widget build(BuildContext context) {
    final cameraActive = ref.watch(cameraCaptureActiveProvider);
    return ValueListenableBuilder<RouteInformation>(
      valueListenable: _router.routeInformationProvider,
      builder: (context, routeInformation, _) {
        final activeLocation = routeInformation.uri.path;
        if (_lastNativeRoute != activeLocation) {
          _lastNativeRoute = activeLocation;
          unawaited(_updateNativeRoute(activeLocation));
        }
        final current = AppShell.tabs.indexWhere((t) => activeLocation == t.$1);
        final selectedIndex = current >= 0
            ? current
            : activeLocation == '/result'
            ? 1
            : activeLocation.startsWith('/plant/')
            ? 2
            : activeLocation.startsWith('/saved/')
            ? 4
            : 0;
        return Scaffold(
          body: SafeArea(child: widget.child),
          floatingActionButton: activeLocation == '/assistant' || cameraActive
              ? null
              : FloatingActionButton(
                  tooltip: 'Open chatbot',
                  onPressed: () => showModalBottomSheet<void>(
                    context: context,
                    isScrollControlled: true,
                    useSafeArea: true,
                    backgroundColor: canvas,
                    builder: (sheetContext) => QuickAssistantSheet(
                      onOpenFullAssistant: () {
                        Navigator.of(sheetContext).pop();
                        context.push('/assistant');
                      },
                    ),
                  ),
                  child: const Icon(Icons.chat_bubble_outline),
                ),
          bottomNavigationBar: NavigationBar(
            height: 66,
            selectedIndex: selectedIndex,
            onDestinationSelected: (i) {
              final target = AppShell.tabs[i].$1;
              if (activeLocation != target) context.push(target);
            },
            destinations: [
              for (final t in AppShell.tabs)
                NavigationDestination(icon: Icon(t.$3), label: t.$2),
            ],
          ),
        );
      },
    );
  }
}
