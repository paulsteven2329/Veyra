import '../features/feed/social_page.dart';
import '../core/design_system/theme.dart';

import 'package:veyra/core/design_system/connection_tree.dart';
import 'package:veyra/core/design_system/signal.dart';

import '../core/account_request.dart';
import '../core/design_system/profile_header.dart';
import '../core/design_system/palette.dart';

import 'dart:async';
import 'dart:math' as math;

import 'package:flutter/services.dart';
import 'package:flutter_web_plugins/url_strategy.dart';
import 'package:go_router/go_router.dart';

import 'dart:convert';
import 'dart:math' show Random;

import 'package:crypto/crypto.dart';

import 'auth_feedback.dart';

import 'package:material_ui/material_ui.dart';
import 'package:google_sign_in/google_sign_in.dart';
import 'package:google_sign_in_web/web_only.dart' as google;
import 'package:lucide_icons_flutter/lucide_icons.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import 'package:uuid/uuid.dart';
import 'package:web/web.dart' as web;

import '../core/design_system/brand.dart';
import '../core/models/entities.dart';
import '../features/chat/data/repositories/supabase_chat_repository.dart';
import '../features/groups/work_groups.dart';

part 'dashboard.dart';
part 'chats.dart';

const accent = Palette.inkPrimary;
const muted = Palette.secondaryText;
const edge = Palette.divider;
const tint = Palette.inkTint;
const uuid = Uuid();
typedef Entry = Map<String, dynamic>;
const origin = String.fromEnvironment('NEXT_PUBLIC_SUPABASE_URL');
const publishable = String.fromEnvironment(
  'NEXT_PUBLIC_SUPABASE_PUBLISHABLE_KEY',
);
const clientId = String.fromEnvironment('GOOGLE_WEB_CLIENT_ID');

final appearance = ValueNotifier(ThemeMode.dark);
Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  setUrlStrategy(PathUrlStrategy(BrowserPlatformLocation(), true));
  final router = GoRouter(
    routes: [
      for (final page in socialPages)
        GoRoute(
          path: page.path,
          pageBuilder: (context, state) => NoTransitionPage<void>(
            // Keep one workspace alive across browser history and sidebar navigation.
            key: const ValueKey('workspace'),
            child: WebWorkspace(page),
          ),
        ),
      GoRoute(path: '/', redirect: (_, _) => WebPage.home.path),
      GoRoute(
        path: '/settings/profile',
        redirect: (_, _) => WebPage.profile.path,
      ),
      GoRoute(path: '/pages', redirect: (_, _) => WebPage.connect.path),
      GoRoute(path: '/studio', redirect: (_, _) => WebPage.connect.path),
    ],
    redirect: (_, state) {
      final fragment = state.uri.fragment;
      if (state.uri.path == '/' &&
          WebPage.values.any((p) => p.path == fragment)) {
        return fragment;
      }
      return null;
    },
  );
  try {
    final saved = web.window.localStorage.getItem('veyra.appearance');
    appearance.value =
        ThemeMode.values.where((m) => m.name == saved).firstOrNull ??
        ThemeMode.dark;
  } catch (_) {}
  runApp(
    ValueListenableBuilder<ThemeMode>(
      valueListenable: appearance,
      builder: (context, mode, _) => MaterialApp.router(
        themeMode: mode,
        darkTheme: veyraTheme(Brightness.dark),
        routerConfig: router,
        debugShowCheckedModeBanner: false,
        title: 'Veyra',
        theme: veyraTheme(Brightness.light),
        themeAnimationDuration: Motion.of(context, Motion.standard),
      ),
    ),
  );
}

enum WebPage {
  home('/home', 'Home', LucideIcons.house),
  explore('/explore', 'Explore', LucideIcons.search),
  create('/create', 'Create post', LucideIcons.squarePen),
  alerts('/notifications', 'Notifications', LucideIcons.bell),
  bookmarks('/bookmarks', 'Bookmarks', LucideIcons.bookmark),
  connect('/connect', 'Chats', LucideIcons.messagesSquare),
  connections('/connections', 'Connections', LucideIcons.network),
  settings('/settings', 'Settings', LucideIcons.settings),
  spaces('/spaces', 'Group chats', LucideIcons.users),
  profile('/profile', 'Profile', LucideIcons.user);

  const WebPage(this.path, this.label, this.icon);
  final String path, label;
  final IconData icon;
}

const socialPages = [
  WebPage.home,
  WebPage.explore,
  WebPage.alerts,
  WebPage.connect,
  WebPage.connections,
  WebPage.spaces,
  WebPage.bookmarks,
  WebPage.profile,
  WebPage.settings,
  WebPage.create,
];
const gap = SizedBox(height: 16);
Text title(String s, [double size = 26]) => Text(
  s,
  style: TextStyle(
    fontWeight: FontWeight.w700,
    fontSize: size,
    letterSpacing: -.55,
  ),
);
Text hint(String s) =>
    Text(s, style: const TextStyle(fontSize: 14, height: 1.5));
Widget card(Widget child) => Builder(
  builder: (context) => Container(
    width: double.infinity,
    padding: const EdgeInsets.all(20),
    decoration: BoxDecoration(
      border: Border.all(color: Theme.of(context).colorScheme.outlineVariant),
      borderRadius: BorderRadius.circular(16),
      color: Theme.of(context).colorScheme.surface,
    ),
    child: Material(color: Colors.transparent, child: child),
  ),
);
void notice(BuildContext c, String msg) {
  if (c.mounted) {
    ScaffoldMessenger.of(c)
      ..clearSnackBars()
      ..showSnackBar(SnackBar(content: Text(msg)));
  }
}

Future<bool> confirm(BuildContext c, String heading, String detail) async =>
    await showDialog<bool>(
      context: c,
      builder: (d) => AlertDialog(
        title: Text(heading),
        content: Text(detail),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(d, false),
            child: const Text('Cancel'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(d, true),
            child: const Text('Continue'),
          ),
        ],
      ),
    ) ??
    false;

class WebWorkspace extends StatefulWidget {
  const WebWorkspace(this.page, {super.key});
  final WebPage page;
  @override
  State<WebWorkspace> createState() => Desk();
}

class Desk extends State<WebWorkspace> {
  WebPage get tab => widget.page;
  bool working = false;
  final scaffold = GlobalKey<ScaffoldState>();
  final visited = <WebPage>{};
  final chatKey = GlobalKey<_Chats>();
  SupabaseClient? db;
  GoogleSignInAccount? account;
  SupabaseChatRepository? repo;
  Stream<List<DiscoverableUser>>? network;
  StreamSubscription? events;
  Future<void>? googleReady;
  final loginError = ValueNotifier<String>('');
  // Google Sign-In Web initializes once per page, including its nonce.
  late final rawNonce = base64Url.encode(
    List<int>.generate(32, (_) => random.nextInt(256)),
  );
  final random = Random.secure();
  String? get uid => db?.auth.currentUser?.id;
  @override
  void dispose() {
    events?.cancel();
    loginError.dispose();
    repo?.changes.close();

    super.dispose();
  }

  Future<void> guard(Future<void> Function() fn) async {
    if (working) return;
    setState(() => working = true);
    try {
      await fn();
    } catch (e) {
      if (mounted) {
        notice(
          context,
          e is PostgrestException
              ? 'Supabase could not save or load data. Check your connection and account permissions.'
              : 'Could not complete this action. Check Google settings and your connection.',
        );
      }
    } finally {
      if (mounted) setState(() => working = false);
    }
  }

  Future<void> login() async {
    if (clientId.isEmpty || origin.isEmpty || publishable.isEmpty) {
      notice(context, 'Add public Flutter settings to .env and rebuild.');
      return;
    }
    final sign = GoogleSignIn.instance;
    loginError.value = '';
    googleReady ??= sign.initialize(
      clientId: clientId,
      nonce: sha256.convert(utf8.encode(rawNonce)).toString(),
    );
    try {
      await googleReady!.timeout(const Duration(seconds: 10));
    } catch (_) {
      if (mounted) {
        notice(
          context,
          'Google could not load. Check your network and browser permissions.',
        );
      }
      return;
    }
    if (!mounted) return;
    events ??= sign.authenticationEvents.listen(
      (event) {
        if (event is GoogleSignInAuthenticationEventSignIn && uid == null) {
          guard(() async {
            if (!mounted) return;
            loginError.value = '';
            final user = event.user;
            final token = user.authentication.idToken;
            if (token == null || token.isEmpty) {
              loginError.value = 'Google did not return an ID token. Close this window and try again.';
              return;
            }
            final client = SupabaseClient(origin, publishable);
            try {
              await client.auth.signInWithIdToken(
                provider: OAuthProvider.google,
                idToken: token,
                nonce: rawNonce,
              );
              final id = client.auth.currentUser!.id;
              await client
                  .from('profiles')
                  .upsert(
                    {
                      'id': id,
                      'display_name': user.displayName ?? 'Veyra user',
                      'username': 'user_${id.substring(0, 12)}',
                    },
                    onConflict: 'id',
                    ignoreDuplicates: true,
                  );
              repo = SupabaseChatRepository(
                client,
                await SharedPreferences.getInstance(),
              );
            } catch (e) {
              final message = switch (e) {
                AuthException() => webAuthFeedback(e.message, e.code),
                PostgrestException() => 'Google sign-in succeeded but profile setup failed. Check the profiles table and permissions.',
                _ =>
                  'Could not reach Supabase. Check your network and try again.',
              };
              await client.dispose();
              if (mounted) {
                loginError.value = message;
                if (!Navigator.canPop(context)) notice(context, message);
              }
              return;
            }
            if (!mounted) {
              await client.dispose();
              return;
            }
            setState(() {
              db = client;
              account = user;
              network = repo!.watchDiscoverableUsers();
            });
            if (Navigator.canPop(context)) Navigator.pop(context);
          });
        }
      },
      onError: (_) {
        if (!mounted) return;
        loginError.value =
            'Google sign-in failed. Check the allowed localhost origin.';
      },
    );
    await showDialog<void>(
      context: context,
      builder: (d) => AlertDialog(
        title: const Text('Connect your account'),
        content: SingleChildScrollView(
          child: SizedBox(
            width: 340,
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                const SizedBox(
                  width: 340,
                  child: Text(
                    'Sign in to share posts, connect with people and chat. Your session ends on reload.',
                  ),
                ),
                gap,
                google.renderButton(),
                gap,
                ValueListenableBuilder<String>(
                  valueListenable: loginError,
                  builder: (c, error, _) => error.isEmpty
                      ? hint('Use the same Google account as on your phone.')
                      : Semantics(
                          liveRegion: true,
                          child: Text(
                            error,
                            style: TextStyle(
                              color: Theme.of(c).colorScheme.error,
                            ),
                          ),
                        ),
                ),
              ],
            ),
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(d),
            child: const Text('Close'),
          ),
        ],
      ),
    );
  }

  Future<void> logout() async {
    if (!await confirm(
      context,
      'Sign out?',
      'Your session and drafts will close.',
    )) {
      return;
    }
    final old = db;
    setState(() {
      db = null;
      account = null;

      repo?.changes.close();
      repo = null;
      network = null;
    });
    go(WebPage.connect);
    try {
      await old?.auth.signOut(scope: SignOutScope.local);
    } finally {
      await old?.dispose();
      await GoogleSignIn.instance.signOut();
    }
  }

  void go(WebPage page) {
    scaffold.currentState?.closeDrawer();
    FocusScope.of(context).unfocus();
    if (page != tab) context.go(page.path);
  }

  Widget destination(WebPage i) => ListTile(
    leading: Icon(i.icon),
    title: Text(i.label),
    trailing: const Icon(LucideIcons.chevronRight),
    onTap: () => go(i),
  );
  void openContact(String id) {
    go(WebPage.connect);
    WidgetsBinding.instance.addPostFrameCallback(
      (_) => chatKey.currentState?.open(id),
    );
  }

  Widget panel(
    WebPage page,
    AsyncSnapshot<List<DiscoverableUser>> people,
  ) => switch (page) {
    WebPage.home ||
    WebPage.explore ||
    WebPage.create ||
    WebPage.alerts ||
    WebPage.bookmarks =>
      db == null
          ? Center(
              child: FilledButton(
                onPressed: login,
                child: const Text("Sign in with Google"),
              ),
            )
          : SocialPage(
              page == WebPage.alerts ? 'notifications' : page.name,
              db: db,
              key: ValueKey((uid, page)),
            ),
    WebPage.connect =>
      repo == null
          ? LayoutBuilder(
              builder: (c, b) {
                final wide = b.maxWidth >= 740;
                final art = SizedBox(
                  height: wide ? 320 : 165,
                  child: const SignalArt(),
                );
                final welcome = Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        const BrandMark(size: 36),
                        const SizedBox(width: 10),
                        title('Veyra', 19),
                      ],
                    ),
                    const SizedBox(height: 26),
                    title('Express. Connect. Discover.', 30),
                    gap,
                    hint(
                      'Sign in to connect with people and open your conversations.',
                    ),
                    gap,
                    FilledButton(
                      onPressed: login,
                      child: const Text('Connect Google account'),
                    ),
                  ],
                );
                return Center(
                  child: SingleChildScrollView(
                    padding: const EdgeInsets.all(28),
                    child: ConstrainedBox(
                      constraints: BoxConstraints(maxWidth: wide ? 920 : 420),
                      child: wide
                          ? Row(
                              children: [
                                Expanded(child: welcome),
                                const SizedBox(width: 30),
                                Expanded(child: art),
                              ],
                            )
                          : Column(children: [art, gap, welcome]),
                    ),
                  ),
                );
              },
            )
          : Chats(key: chatKey, desk: this),
    WebPage.settings => storage(),
    WebPage.spaces =>
      repo == null
          ? sheet([
              title('Group chats'),
              gap,
              hint(
                'Start a group and invite connections to discuss work, decisions and next steps.',
              ),
              gap,
              FilledButton(
                onPressed: login,
                child: const Text('Sign in with Google'),
              ),
            ])
          : TickerMode(
              enabled: tab == WebPage.spaces,
              child: WorkGroups(repo!, key: ValueKey(uid)),
            ),
    WebPage.connections => sheet([
      title('Your connections'),
      gap,
      if (uid == null)
        FilledButton(onPressed: login, child: const Text('Sign in with Google'))
      else if (people.hasError)
        hint('Connections could not be loaded')
      else if (!people.hasData)
        const LinearProgressIndicator()
      else ...[
        ConnectionTree(
          name: account?.displayName ?? 'You',
          nodes: [
            for (final p in people.data!)
              if (p.connectionState == UserConnectionStatus.connected &&
                  p.connectionId != null)
                TreeNode(
                  p.name,
                  () => openContact(p.connectionId!),
                  match: p.match,
                ),
          ],
        ),
        gap,
        for (final p in people.data!)
          if (p.connectionState == UserConnectionStatus.connected)
            ListTile(
              title: Text(p.name),
              subtitle: const Text('Connected'),
              onTap: () => openContact(p.connectionId!),
            ),
        OutlinedButton(
          onPressed: () => go(WebPage.connect),
          child: const Text('Manage requests and connections'),
        ),
      ],
    ]),
    WebPage.profile => sheet([
      ProfileHeader(
        name: account?.displayName ?? 'Your profile',
        detail:
            account?.email ??
            'Sign in to see your connections and account settings.',
        accent: Theme.of(context).colorScheme.primary,
        foreground: Theme.of(context).colorScheme.onSurface,
        secondary: Theme.of(context).colorScheme.onSurfaceVariant,
        base: Theme.of(context).colorScheme.surface,
        avatar: CircleAvatar(
          radius: 43,
          backgroundColor: Theme.of(context).colorScheme.primaryContainer,
          child: account == null
              ? const Icon(LucideIcons.userRound, size: 34)
              : title(
                  (account?.displayName ?? '')
                          .trim()
                          .characters
                          .firstOrNull
                          ?.toUpperCase() ??
                      'V',
                  30,
                ),
        ),
      ),
      gap,
      if (uid == null)
        FilledButton(onPressed: login, child: const Text('Sign in with Google'))
      else ...[
        if (people.hasData)
          ConnectionTree(
            name: account?.displayName ?? 'You',
            nodes: [
              for (final p in people.data!)
                if (p.connectionState == UserConnectionStatus.connected &&
                    p.connectionId != null)
                  TreeNode(
                    p.name,
                    () => openContact(p.connectionId!),
                    match: p.match,
                  ),
            ],
          ),
        gap,
        SizedBox(height: 400, child: SocialPage("profile", db: db)),
        TextButton(
          onPressed: () => accountRequest(context, db!),
          child: const Text('Account deletion'),
        ),
      ],
      gap,
      DropdownButtonFormField<ThemeMode>(
        decoration: const InputDecoration(labelText: 'Appearance'),
        initialValue: appearance.value,
        items: [
          for (final mode in ThemeMode.values)
            DropdownMenuItem(value: mode, child: Text(mode.name)),
        ],
        onChanged: (mode) {
          if (mode == null) return;
          appearance.value = mode;
          try {
            web.window.localStorage.setItem('veyra.appearance', mode.name);
          } catch (_) {
            notice(context, 'Appearance applies to this tab only.');
          }
        },
      ),
      destination(WebPage.settings),
    ]),
  };
  bool collapsed = false;
  static const primary = [
    WebPage.home,
    WebPage.explore,
    WebPage.alerts,
    WebPage.connect,
    WebPage.connections,
    WebPage.spaces,
    WebPage.bookmarks,
    WebPage.profile,
    WebPage.create,
  ];
  bool selectedPage(WebPage page) => tab == page;
  Widget rail(bool compact) => Material(
    color: Theme.of(context).extension<VeyraSurfaces>()!.navigation,
    child: ListView(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 22),
      children: [
        const Center(child: BrandMark(size: 38)),
        const SizedBox(height: 28),
        for (final page in [...primary, WebPage.settings])
          Padding(
            padding: const EdgeInsets.only(bottom: 10),
            child: IconButton(
              tooltip: page.label,
              onPressed: () => go(page),
              style: IconButton.styleFrom(
                minimumSize: const Size(48, 48),
                backgroundColor: selectedPage(page)
                    ? Theme.of(context).colorScheme.primaryContainer
                    : null,
                foregroundColor: selectedPage(page)
                    ? Theme.of(context).colorScheme.primary
                    : null,
              ),
              icon: Icon(page.icon, size: 21),
            ),
          ),
        if (!compact)
          IconButton(
            tooltip: 'Expand navigation',
            onPressed: () => setState(() => collapsed = false),
            icon: const Icon(LucideIcons.panelLeftOpen),
          ),
      ],
    ),
  );
  Widget menu() => Material(
    color: Theme.of(context).extension<VeyraSurfaces>()!.navigation,
    child: ListView(
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 22),
      children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(10, 0, 0, 24),
          child: Row(
            children: [
              const BrandMark(size: 34, intro: true),
              const SizedBox(width: 12),
              Expanded(child: title('Veyra', 21)),
              if (MediaQuery.sizeOf(context).width >= Metrics.desktop)
                IconButton(
                  tooltip: 'Collapse navigation',
                  onPressed: () => setState(() => collapsed = true),
                  icon: const Icon(LucideIcons.panelLeftClose, size: 18),
                ),
            ],
          ),
        ),
        for (final i in [...primary, WebPage.settings]) ...[
          if (i == WebPage.profile) const Divider(height: 32),
          Padding(
            padding: const EdgeInsets.only(bottom: 3),
            child: ListTile(
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(11),
              ),
              dense: true,
              selected: selectedPage(i),
              selectedTileColor: Theme.of(context).colorScheme.primaryContainer,
              selectedColor: Theme.of(context).colorScheme.primary,
              leading: Icon(i.icon, size: 18),
              title: Text(
                i.label,
                style: TextStyle(
                  fontSize: 14,
                  fontWeight: tab == i ? FontWeight.w600 : FontWeight.w500,
                ),
              ),
              onTap: () => go(i),
            ),
          ),
        ],
      ],
    ),
  );
  Widget sheet(List<Widget> children) => ListView(
    padding: const EdgeInsets.fromLTRB(22, 28, 22, 55),
    children: [
      Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 930),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: children,
          ),
        ),
      ),
    ],
  );
  Widget storage() => sheet([
    title('Settings'),
    gap,
    title('Your account', 18),
    hint(account?.email ?? 'Sign in to manage your account'),
    if (db != null)
      TextButton(
        onPressed: () => accountRequest(context, db!),
        child: const Text('Request account deletion'),
      ),
    const Divider(),
    title('Display', 18),
    DropdownButtonFormField<ThemeMode>(
      initialValue: appearance.value,
      items: [
        for (final m in ThemeMode.values)
          DropdownMenuItem(value: m, child: Text(m.name)),
      ],
      onChanged: (m) {
        if (m != null) {
          appearance.value = m;
          web.window.localStorage.setItem('veyra.appearance', m.name);
        }
      },
    ),
    gap,
    FilledButton(
      onPressed: uid == null ? login : () => guard(logout),
      child: Text(uid == null ? 'Sign in with Google' : 'Sign out'),
    ),
  ]);
  @override
  Widget build(BuildContext c) {
    visited.add(tab);
    final width = MediaQuery.sizeOf(c).width;
    final wide = width >= Metrics.tablet;
    final compact = width < Metrics.desktop;
    final narrow = compact || collapsed;
    return CallbackShortcuts(
      bindings: {
        const SingleActivator(LogicalKeyboardKey.keyK, control: true):
            findAnything,
        const SingleActivator(LogicalKeyboardKey.keyK, meta: true):
            findAnything,
      },
      child: Focus(
        autofocus: true,
        child: Scaffold(
          key: scaffold,
          drawer: wide ? null : Drawer(child: menu()),
          body: SafeArea(
            child: Row(
              children: [
                if (wide)
                  AnimatedContainer(
                    duration: Motion.of(c, Motion.standard),
                    curve: Curves.easeOutCubic,
                    width: narrow ? 88 : 228,
                    child: ClipRect(
                      child: OverflowBox(
                        alignment: Alignment.centerLeft,
                        minWidth: narrow ? 88 : 228,
                        maxWidth: narrow ? 88 : 228,
                        child: narrow ? rail(compact) : menu(),
                      ),
                    ),
                  ),
                if (wide) const VerticalDivider(width: 1),
                Expanded(
                  child: Column(
                    children: [
                      Container(
                        height: 64,
                        padding: EdgeInsets.symmetric(
                          horizontal: wide ? 26 : 10,
                        ),
                        decoration: BoxDecoration(
                          border: Border(
                            bottom: BorderSide(
                              color: Theme.of(c).colorScheme.outlineVariant,
                            ),
                          ),
                        ),
                        child: Row(
                          children: [
                            if (!wide)
                              IconButton(
                                tooltip: 'Menu',
                                onPressed: () =>
                                    scaffold.currentState!.openDrawer(),
                                icon: const Icon(LucideIcons.menu),
                              ),
                            Expanded(
                              child: Text(
                                wide ? 'Express. Connect. Discover.' : 'Veyra',
                                overflow: TextOverflow.ellipsis,
                                style: const TextStyle(
                                  fontWeight: FontWeight.w600,
                                ),
                              ),
                            ),
                            if (wide)
                              TextButton.icon(
                                onPressed: findAnything,
                                icon: const Icon(LucideIcons.search, size: 16),
                                label: const Text('Search   Ctrl K'),
                              )
                            else
                              IconButton(
                                tooltip: 'Search',
                                onPressed: findAnything,
                                icon: const Icon(LucideIcons.search, size: 19),
                              ),
                            if (working)
                              const VeyraWave(active: true)
                            else if (uid == null)
                              OutlinedButton(
                                onPressed: login,
                                child: const Text('Sign in'),
                              )
                            else
                              Flexible(
                                child: TextButton.icon(
                                  onPressed: () => go(WebPage.profile),
                                  icon: const Icon(
                                    LucideIcons.userRound,
                                    size: 16,
                                  ),
                                  label: Text(
                                    wide
                                        ? account!.displayName ?? 'Account'
                                        : 'Account',
                                    maxLines: 1,
                                    overflow: TextOverflow.ellipsis,
                                  ),
                                ),
                              ),
                          ],
                        ),
                      ),
                      Expanded(
                        child: StreamBuilder<List<DiscoverableUser>>(
                          key: ValueKey(uid),
                          stream: network,
                          builder: (c, people) {
                            return IndexedStack(
                              index: tab.index,
                              children: [
                                for (final page in WebPage.values)
                                  if (visited.contains(page))
                                    panel(page, people)
                                  else
                                    const SizedBox.shrink(),
                              ],
                            );
                          },
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
