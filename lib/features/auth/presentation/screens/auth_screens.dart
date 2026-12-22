import 'package:veyra/core/design_system/signal.dart';
import 'package:go_router/go_router.dart';
import 'package:google_sign_in/google_sign_in.dart';

import 'package:veyra/core/design_system/ui.dart';
import 'package:veyra/app/providers.dart';

class WelcomeScreen extends StatefulWidget {
  const WelcomeScreen({super.key});
  @override
  State<WelcomeScreen> createState() => _WelcomeScreenState();
}

class _WelcomeScreenState extends State<WelcomeScreen> {
  int page = 0;
  static const titles = [
    'Express. Connect.\nDiscover.',
    'Find your\ncommunity.',
    'Keep in touch.',
  ];
  static const descriptions = [
    'Choose who you connect with. Conversations start when you both say yes.',
    'Follow people, discover conversations and share what matters.',
    'Connect with people you trust and talk in private conversations.',
  ];
  @override
  Widget build(BuildContext c) {
    final next = GoRouterState.of(c).uri.queryParameters['next'];
    return AppPageScaffold(
      child: SafeArea(
        child: LayoutBuilder(
          builder: (c, box) {
            final art = ClipRRect(
              borderRadius: BorderRadius.circular(28),
              child: AspectRatio(
                aspectRatio: box.maxWidth >= 840 ? 1 : 1.65,
                child: AnimatedSwitcher(
                  duration: Duration(
                    milliseconds: MediaQuery.disableAnimationsOf(c) ? 0 : 280,
                  ),
                  child: SizedBox.expand(
                    key: ValueKey(page),
                    child: SignalArt(variant: page),
                  ),
                ),
              ),
            );
            final copy = Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              mainAxisSize: MainAxisSize.min,
              children: [
                Row(
                  children: [
                    for (int i = 0; i < 3; i++)
                      Semantics(
                        label: 'Introduction ${i + 1}',
                        selected: page == i,
                        child: GestureDetector(
                          behavior: HitTestBehavior.opaque,
                          onTap: () => setState(() => page = i),
                          child: SizedBox(
                            width: 32,
                            height: 48,
                            child: Center(
                              child: AnimatedContainer(
                                duration: const Duration(milliseconds: 180),
                                height: 4,
                                width: page == i ? 24 : 8,
                                decoration: BoxDecoration(
                                  color: page == i
                                      ? resolve(c, blue)
                                      : resolve(c, line),
                                  borderRadius: BorderRadius.circular(10),
                                ),
                              ),
                            ),
                          ),
                        ),
                      ),
                  ],
                ),
                Text(
                  titles[page],
                  style: type(
                    c,
                    box.maxWidth >= 840 ? 50 : 39,
                    weight: FontWeight.w700,
                  ).copyWith(height: 1.08),
                ),
                const SizedBox(height: 16),
                Text(descriptions[page], style: type(c, 16, color: sub)),
                const SizedBox(height: 28),
                Consumer(
                  builder: (c, ref, _) => Padding(
                    padding: const EdgeInsets.only(top: 12),
                    child: AppButton(
                      'Continue with Google',
                      () => c.push(
                        Uri(
                          path: '/login',
                          queryParameters: next == null ? null : {'next': next},
                        ).toString(),
                      ),
                    ),
                  ),
                ),
                Consumer(
                  builder: (c, ref, _) => AppListTile(
                    'Explore demo',
                    leading: const Icon(LucideIcons.sparkles),
                    onTap: () async {
                      await ref.read(sessionProvider.notifier).setActive(true);
                      if (c.mounted) c.go(next ?? '/home');
                    },
                  ),
                ),
              ],
            );
            return Center(
              child: SingleChildScrollView(
                padding: EdgeInsets.all(box.maxWidth < 600 ? 24 : 48),
                child: ConstrainedBox(
                  constraints: const BoxConstraints(maxWidth: 1040),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        children: [
                          const BrandMark(size: 38),
                          const SizedBox(width: 10),
                          Text(
                            'Veyra',
                            style: type(c, 26, weight: FontWeight.w700),
                          ),
                        ],
                      ),
                      const SizedBox(height: 32),
                      if (box.maxWidth >= 840)
                        Row(
                          children: [
                            Expanded(child: art),
                            const SizedBox(width: 48),
                            Expanded(child: copy),
                          ],
                        )
                      else ...[
                        GestureDetector(
                          onHorizontalDragEnd: (d) => setState(
                            () => page =
                                (page + (d.primaryVelocity! < 0 ? 1 : 2)) % 3,
                          ),
                          child: art,
                        ),
                        copy,
                      ],
                    ],
                  ),
                ),
              ),
            );
          },
        ),
      ),
    );
  }
}

class AuthScreen extends ConsumerStatefulWidget {
  const AuthScreen(this.mode, {super.key});
  final String mode;
  @override
  ConsumerState<AuthScreen> createState() => _AuthState();
}

class _AuthState extends ConsumerState<AuthScreen> {
  final email = TextEditingController(),
      password = TextEditingController(),
      name = TextEditingController();
  bool show = false, busy = false;
  String error = '';
  @override
  void dispose() {
    email.dispose();
    password.dispose();
    name.dispose();
    super.dispose();
  }

  Future<void> submit() async {
    setState(() {
      busy = true;
      error = '';
    });
    try {
      if (!mounted) return;
      final auth = ref.read(authRepositoryProvider);
      if (!auth.configured) {
        setState(
          () => error = 'Google sign-in is unavailable until Supabase is configured. You can still use Explore Demo.',
        );
        return;
      }
      final next =
          GoRouterState.of(context).uri.queryParameters['next'] ?? '/home';
      await auth.signInWithGoogle(ref.read(googleWebClientIdProvider));
      await ref.read(sessionProvider.notifier).refresh();
      if (mounted) context.go(next);
    } catch (e) {
      if (mounted) {
        final message = switch (e) {
          GoogleSignInException(code: GoogleSignInExceptionCode.canceled) => 'Google sign-in was canceled or Android could not find a matching Google account configuration. Check the Android package name, signing SHA-1, and Web client ID.',
          GoogleSignInException(
            code: GoogleSignInExceptionCode.clientConfigurationError,
          ) =>
            'Google sign-in is misconfigured. Verify the Web client ID and Android OAuth client in Google Cloud.',
          GoogleSignInException(description: final description) =>
            description ??
                'Google sign-in failed. Check your Google OAuth settings.',
          _ => e.toString(),
        };
        setState(() => error = message);
      }
    } finally {
      if (mounted) setState(() => busy = false);
    }
  }

  @override
  Widget build(BuildContext c) {
    final mode = widget.mode;
    final title = mode == 'setup' ? 'Set up profile' : 'Welcome to Veyra';
    return AppPageScaffold(
      navigationBar: const AppTopBar(title: Text('Sign in')),
      child: SafeArea(
        child: Center(
          child: SingleChildScrollView(
            padding: const EdgeInsets.all(24),
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 420),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  const SizedBox(height: 126, child: SignalArt()),
                  const SizedBox(height: 24),
                  Text(title, style: type(c, 34, weight: FontWeight.bold)),
                  const SizedBox(height: 8),
                  Text(
                    mode == 'setup' ? 'Your profile for Veyra.' : 'Sign in or create an account with your Google account.',
                    style: type(c, 14, color: sub),
                  ),
                  const SizedBox(height: 24),
                  if (mode == 'setup')
                    CupertinoTextField(
                      controller: name,
                      placeholder: 'Display name',
                      padding: const EdgeInsets.all(16),
                    ),
                  if (error.isNotEmpty) ...[
                    const SizedBox(height: 16),
                    Text(
                      error,
                      style: type(c, 14, color: CupertinoColors.systemRed),
                    ),
                  ],
                  const SizedBox(height: 20),
                  if (busy)
                    const AppLoadingIndicator()
                  else
                    AppButton(
                      mode == 'setup' ? 'Save profile' : 'Continue with Google',
                      mode == 'setup' ? null : submit,
                    ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}
