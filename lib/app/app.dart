import '../core/design_system/theme.dart';
import '../core/design_system/palette.dart';
import '../features/groups/work_groups.dart';
import '../features/feed/social_page.dart';

import 'privacy.dart';

import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart'
    show
        DefaultMaterialLocalizations,
        MaterialApp,
        Badge,
        Theme,
        ThemeMode,
        NavigationRail,
        NavigationRailLabelType,
        NavigationRailDestination,
        NavigationDestination,
        NavigationBar,
        Scaffold;

import 'package:veyra/core/design_system/ui.dart';
import 'package:veyra/features/auth/presentation/screens/auth_screens.dart';
import 'package:veyra/features/chat/presentation/screens/chat_screens.dart';
import 'package:veyra/features/settings/presentation/screens/settings_screens.dart';
import 'package:veyra/app/providers.dart';

final routerProvider = Provider<GoRouter>((ref) {
  final router = GoRouter(
    initialLocation: '/splash',
    redirect: (c, s) {
      final active = ref.read(sessionProvider), path = s.uri.path;
      final public = [
        '/splash',
        '/onboarding',
        '/login',
        '/register',
        '/forgot',
        '/setup',
      ].contains(path);
      if (!active && !public) {
        return Uri(
          path: '/onboarding',
          queryParameters: {'next': s.uri.toString()},
        ).toString();
      }
      if (active && public && path != '/splash' && path != '/setup') {
        return s.uri.queryParameters['next'] ?? '/home';
      }
      return null;
    },
    routes: [
      GoRoute(path: '/splash', builder: (_, _) => const SplashScreen()),
      GoRoute(path: '/onboarding', builder: (_, _) => const WelcomeScreen()),
      for (final mode in ['login', 'register', 'forgot', 'setup'])
        GoRoute(path: '/$mode', builder: (_, _) => AuthScreen(mode)),
      StatefulShellRoute.indexedStack(
        builder: (c, s, shell) => AppTabBar(
          shell,
          conversation: s.pathParameters.containsKey('roomId'),
        ),
        branches: [
          for (final page in [
            'home',
            'explore',
            'create',
            'notifications',
            'bookmarks',
            'profile',
          ])
            StatefulShellBranch(
              routes: [
                GoRoute(
                  path: '/$page',
                  builder: (_, _) => Consumer(
                    builder: (c, ref, _) => SocialPage(
                      page,
                      db: ref.watch(liveProvider),
                      key: ValueKey(
                        ref.watch(liveProvider)?.auth.currentUser?.id,
                      ),
                      onProfile: () => c.go("/settings"),
                    ),
                  ),
                ),
              ],
            ),
          StatefulShellBranch(
            initialLocation: '/settings',
            routes: [
              GoRoute(
                path: '/settings',
                builder: (_, _) => const SettingsScreen(),
                routes: [
                  for (final page in [
                    'profile',
                    'preferences',
                    'appearance',
                    'privacy',
                    'notifications',
                    'storage',
                    'about',
                    'licenses',
                  ])
                    GoRoute(
                      path: page,
                      builder: (_, _) => SettingsScreen(page: page),
                    ),
                ],
              ),
            ],
          ),
          StatefulShellBranch(
            routes: [
              GoRoute(
                path: '/chats',
                builder: (c, s) =>
                    ChatHome(archive: s.uri.queryParameters['archive'] == '1'),
                routes: [
                  GoRoute(
                    path: 'new',
                    builder: (_, s) => NewChatScreen(
                      connected: s.uri.queryParameters['filter'] == 'connected',
                    ),
                  ),
                  GoRoute(
                    path: ':roomId',
                    builder: (_, s) => ChatHome(id: s.pathParameters['roomId']),
                    routes: [
                      GoRoute(
                        path: 'details',
                        builder: (_, s) =>
                            ChatDetails(s.pathParameters['roomId']!),
                      ),
                    ],
                  ),
                ],
              ),
            ],
          ),
          StatefulShellBranch(
            routes: [
              GoRoute(
                path: '/spaces',
                builder: (_, _) => Consumer(
                  builder: (c, ref, _) {
                    final repo = ref.watch(supabaseChatRepositoryProvider);
                    return AppPageScaffold(
                      child: repo == null
                          ? const Center(
                              child: Text('Sign in to use group chat.'),
                            )
                          : WorkGroups(repo),
                    );
                  },
                ),
              ),
            ],
          ),
        ],
      ),
    ],
    errorBuilder: (c, s) => AppPageScaffold(
      child: Center(child: AppButton('Return to chats', () => c.go('/chats'))),
    ),
  );
  ref.onDispose(router.dispose);
  return router;
});

class VeyraApp extends ConsumerWidget {
  const VeyraApp({super.key});
  @override
  Widget build(BuildContext c, WidgetRef ref) {
    final appearance = ref.watch(appThemeProvider);
    final seed =
        accents[ref.watch(settingsProvider.select((v) => v.accent))] ??
        accents.values.first;
    final scale = ref.watch(settingsProvider.select((v) => v.textScale));
    final router = ref.watch(routerProvider);
    final child = isApplePlatform
        ? CupertinoApp.router(
            localizationsDelegates: const [
              DefaultMaterialLocalizations.delegate,
            ],
            title: 'Veyra',
            debugShowCheckedModeBanner: false,
            routerConfig: router,
            theme: CupertinoThemeData(
              brightness: switch (appearance) {
                'Light' => Brightness.light,
                'Dark' => Brightness.dark,
                _ => null,
              },
              primaryColor: CupertinoDynamicColor.withBrightness(
                color: seed,
                darkColor: seed == Palette.deep
                    ? Palette.emerald
                    : Palette.bright,
              ),
              scaffoldBackgroundColor: bg,
              barBackgroundColor: surface,
              textTheme: const CupertinoTextThemeData(
                textStyle: TextStyle(
                  fontFamily: 'Inter',
                  fontSize: 16,
                  color: ink,
                ),
                actionTextStyle: TextStyle(
                  fontFamily: 'Inter',
                  fontSize: 16,
                  color: blue,
                ),
                navTitleTextStyle: TextStyle(
                  fontFamily: 'Inter',
                  fontSize: 17,
                  fontWeight: FontWeight.w600,
                  color: ink,
                ),
              ),
            ),
            builder: (c, appChild) {
              final media = MediaQuery.of(c);
              final brightness = CupertinoTheme.brightnessOf(c);
              return Theme(
                data: veyraTheme(brightness, seed: seed),
                child: MediaQuery(
                  data: media.copyWith(
                    textScaler: _TextScale(media.textScaler, scale),
                  ),
                  child: Consumer(
                    builder: (context, ref, _) {
                      final db = ref.watch(liveProvider);
                      return db == null
                          ? appChild!
                          : DeviceGate(
                              appChild!,
                              db,
                              key: ValueKey(db.auth.currentUser!.id),
                            );
                    },
                  ),
                ),
              );
            },
          )
        : MaterialApp.router(
            title: 'Veyra',
            debugShowCheckedModeBanner: false,
            routerConfig: router,
            theme: veyraTheme(Brightness.light, seed: seed),
            darkTheme: veyraTheme(Brightness.dark, seed: seed),
            themeAnimationDuration: Motion.of(c, Motion.standard),
            themeMode: switch (appearance) {
              'Light' => ThemeMode.light,
              'Dark' => ThemeMode.dark,
              _ => ThemeMode.system,
            },
            builder: (c, appChild) {
              final media = MediaQuery.of(c);
              return MediaQuery(
                data: media.copyWith(
                  textScaler: _TextScale(media.textScaler, scale),
                ),
                child: Consumer(
                  builder: (context, ref, _) {
                    final db = ref.watch(liveProvider);
                    return db == null
                        ? appChild!
                        : DeviceGate(
                            appChild!,
                            db,
                            key: ValueKey(db.auth.currentUser!.id),
                          );
                  },
                ),
              );
            },
          );
    return child;
  }
}

class _TextScale extends TextScaler {
  const _TextScale(this.base, this.factor);
  final TextScaler base;
  final double factor;
  @override
  double scale(double fontSize) => base.scale(fontSize) * factor;
  @override
  double get textScaleFactor => scale(14) / 14;
}

class SplashScreen extends ConsumerStatefulWidget {
  const SplashScreen({super.key});
  @override
  ConsumerState<SplashScreen> createState() => _SplashState();
}

class _SplashState extends ConsumerState<SplashScreen> {
  void finish() {
    if (mounted) {
      context.go(ref.read(sessionProvider) ? '/home' : '/onboarding');
    }
  }

  @override
  Widget build(BuildContext c) {
    return AppPageScaffold(
      backgroundColor: Palette.night,
      child: Center(
        child: TweenAnimationBuilder<double>(
          duration: Motion.of(c, const Duration(milliseconds: 1450)),
          curve: Curves.easeInOutCubic,
          tween: Tween(begin: 0, end: 1),
          onEnd: () =>
              WidgetsBinding.instance.addPostFrameCallback((_) => finish()),
          child: Container(
            decoration: BoxDecoration(
              shape: BoxShape.circle,
              boxShadow: [
                BoxShadow(
                  color: Palette.emerald.withValues(alpha: .16),
                  blurRadius: 56,
                  spreadRadius: 4,
                ),
              ],
            ),
            child: SizedBox(
              width: 168,
              height: 168,
              child: Stack(
                alignment: Alignment.center,
                children: [
                  for (var ring = 0; ring < 3; ring++)
                    Container(
                      width: 104 + ring * 24,
                      height: 104 + ring * 24,
                      decoration: BoxDecoration(
                        shape: BoxShape.circle,
                        border: Border.all(
                          color: Palette.mint.withValues(
                            alpha: .34 - ring * .08,
                          ),
                          width: 1.2,
                        ),
                      ),
                    ),
                  const Positioned(
                    bottom: 13,
                    child: VeyraWave(
                      width: 96,
                      active: true,
                      color: Palette.mint,
                    ),
                  ),
                  const BrandMark(size: 82),
                ],
              ),
            ),
          ),
          builder: (_, v, mark) => Opacity(
            opacity: v,
            child: Transform.scale(
              scale: .72 + .28 * v,
              child: Transform.rotate(angle: (1 - v) * -.10, child: mark),
            ),
          ),
        ),
      ),
    );
  }
}

class AppTabBar extends ConsumerWidget {
  const AppTabBar(this.shell, {this.conversation = false, super.key});
  final bool conversation;
  final StatefulNavigationShell shell;
  static const labels = ['Home', 'Create', 'Chats', 'Profile'];
  static const paths = ['/home', '/create', '/chats', '/settings'];
  static const icons = [
    LucideIcons.house,
    LucideIcons.squarePen,
    LucideIcons.messagesSquare,
    LucideIcons.userRound,
  ];
  @override
  Widget build(BuildContext c, WidgetRef ref) {
    final wide = MediaQuery.sizeOf(c).width >= Metrics.tablet;
    final path = GoRouterState.of(c).uri.path;
    final selected = path.startsWith('/chats') || path == '/spaces'
        ? 2
        : path.startsWith('/settings') ||
              path == '/profile' ||
              path == '/bookmarks'
        ? 3
        : path == '/create'
        ? 1
        : 0;
    final muted = ref.watch(muteProvider).value ?? {};
    final badge = ref.watch(settingsProvider.select((s) => s.notifications))
        ? (ref.watch(chatRoomsProvider).value ?? [])
              .where((r) => !r.archived && !r.muted && !muted.contains(r.id))
              .fold<int>(0, (n, r) => n + r.unread)
        : 0;
    Widget destinationIcon(int i) => i == 2 && badge > 0
        ? Badge.count(count: badge, child: Icon(icons[i]))
        : Icon(icons[i]);
    Widget tab(int i) {
      final active = i == selected;
      final icon = Stack(
        clipBehavior: Clip.none,
        children: [
          Icon(icons[i], size: 22, color: resolve(c, active ? blue : sub)),
          if (i == 3 && badge > 0)
            Positioned(
              right: -7,
              top: -5,
              child: Container(
                padding: const EdgeInsets.symmetric(horizontal: 3),
                decoration: BoxDecoration(
                  color: resolve(c, blue),
                  borderRadius: BorderRadius.circular(8),
                ),
                child: Text(
                  '$badge',
                  style: const TextStyle(
                    color: CupertinoColors.white,
                    fontSize: 9,
                  ),
                ),
              ),
            ),
        ],
      );
      return Semantics(
        selected: active,
        button: true,
        child: CupertinoButton(
          onPressed: () => c.go(paths[i]),
          padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 8),
          child: wide
              ? Row(
                  children: [
                    icon,
                    const SizedBox(width: 12),
                    Text(
                      labels[i],
                      style: type(
                        c,
                        16,
                        weight: active ? FontWeight.bold : FontWeight.normal,
                        color: active ? blue : sub,
                      ),
                    ),
                  ],
                )
              : Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    icon,
                    const SizedBox(height: 3),
                    Text(
                      labels[i],
                      style: type(c, 12, color: active ? blue : sub),
                    ),
                  ],
                ),
        ),
      );
    }

    final hideTabs = conversation || (MediaQuery.viewInsetsOf(c).bottom > 0);
    if (wide) {
      if (!isApplePlatform) {
        return Row(
          children: [
            NavigationRail(
              leading: const Padding(
                padding: EdgeInsets.symmetric(vertical: 16),
                child: BrandMark(size: 38),
              ),
              selectedIndex: selected,
              labelType: NavigationRailLabelType.all,
              onDestinationSelected: (i) => c.go(paths[i]),
              destinations: [
                for (var i = 0; i < labels.length; i++)
                  NavigationRailDestination(
                    icon: destinationIcon(i),
                    selectedIcon: destinationIcon(i),
                    label: Text(labels[i]),
                  ),
              ],
            ),
            Expanded(child: shell),
          ],
        );
      }
      return Row(
        children: [
          Container(
            width: MediaQuery.sizeOf(c).width >= 1100 ? 200 : 142,
            color: resolve(c, surface),
            child: SafeArea(
              child: Padding(
                padding: const EdgeInsets.symmetric(
                  horizontal: 12,
                  vertical: 24,
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        const BrandMark(size: 30),
                        const SizedBox(width: 8),
                        Text(
                          'Veyra',
                          style: type(c, 20, weight: FontWeight.bold),
                        ),
                      ],
                    ),
                    const SizedBox(height: 32),
                    for (var i = 0; i < labels.length; i++) tab(i),
                  ],
                ),
              ),
            ),
          ),
          Container(width: 1, color: resolve(c, line)),
          Expanded(child: shell),
        ],
      );
    }
    if (!isApplePlatform) {
      return PopScope(
        canPop: c.canPop() || path == '/home',
        onPopInvokedWithResult: (didPop, _) {
          if (!didPop && !c.canPop() && path != '/home') c.go('/home');
        },
        child: Scaffold(
          body: shell,
          resizeToAvoidBottomInset: false,
          bottomNavigationBar: hideTabs
              ? null
              : NavigationBar(
                  animationDuration: Motion.of(c, Motion.standard),
                  selectedIndex: selected,
                  onDestinationSelected: (i) => c.go(paths[i]),
                  destinations: [
                    for (var i = 0; i < labels.length; i++)
                      NavigationDestination(
                        icon: destinationIcon(i),
                        selectedIcon: destinationIcon(i),
                        label: labels[i],
                      ),
                  ],
                ),
        ),
      );
    }
    return Column(
      children: [
        Expanded(child: shell),
        if (!hideTabs)
          Container(
            decoration: BoxDecoration(
              color: resolve(c, surface),
              border: Border(
                top: BorderSide(color: resolve(c, line), width: .6),
              ),
            ),
            child: SafeArea(
              top: false,
              child: Row(
                children: [
                  for (var i = 0; i < labels.length; i++)
                    Expanded(child: tab(i)),
                ],
              ),
            ),
          ),
      ],
    );
  }
}
