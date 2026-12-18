import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import 'package:provider/provider.dart';
import 'core/stores.dart';
import 'core/local_reminders.dart';
import 'screens/auth.dart';
import 'screens/home.dart';
import 'screens/infaq.dart';
import 'screens/kajian.dart';
import 'screens/more.dart';
import 'screens/shop.dart';
import 'screens/merchant.dart';
import 'theme/tokens.dart';
import 'widgets/shell.dart';

class MasjidApp extends StatefulWidget {
  const MasjidApp({super.key});
  @override
  State<MasjidApp> createState() => _MasjidAppState();
}

class _MasjidAppState extends State<MasjidApp> {
  late final GoRouter _router;

  @override
  void initState() {
    super.initState();
    final auth = context.read<AuthStore>();
    const open = {'/', '/masuk', '/daftar', '/verifikasi'};
    _router = GoRouter(
      initialLocation: '/',
      refreshListenable: auth,
      redirect: (ctx, state) {
        final path = state.uri.path;
        if (!auth.loggedIn && !open.contains(path)) return '/';
        if (auth.loggedIn && (path == '/' || path == '/masuk' || path == '/daftar')) return '/beranda';
        return null;
      },
      routes: [
        GoRoute(path: '/', builder: (_, __) => const SplashScreen()),
        GoRoute(path: '/masuk', builder: (_, __) => const LoginScreen()),
        GoRoute(path: '/daftar', builder: (_, __) => const RegisterScreen()),
        GoRoute(path: '/verifikasi', builder: (_, s) => VerifyScreen(args: (s.extra as Map?)?.cast<String, dynamic>() ?? const {})),
        StatefulShellRoute.indexedStack(
          builder: (_, __, shell) => AppShell(shell: shell),
          branches: [
            StatefulShellBranch(routes: [GoRoute(path: '/beranda', builder: (_, __) => const HomeScreen())]),
            StatefulShellBranch(routes: [GoRoute(path: '/infaq', builder: (_, __) => const InfaqScreen())]),
            StatefulShellBranch(routes: [GoRoute(path: '/toko', builder: (_, __) => const ShopScreen())]),
            StatefulShellBranch(routes: [GoRoute(path: '/kajian', builder: (_, __) => const KajianScreen())]),
            StatefulShellBranch(routes: [GoRoute(path: '/akun', builder: (_, __) => const AccountScreen())]),
          ],
        ),
        GoRoute(path: '/notifikasi', builder: (_, __) => const NotificationsScreen()),
        GoRoute(path: '/kajian/:id', builder: (_, s) => KajianDetailScreen(id: s.pathParameters['id']!)),
        GoRoute(path: '/infaq/bayar', builder: (_, s) => InfaqPayScreen(args: (s.extra as Map?)?.cast<String, dynamic>() ?? const {})),
        GoRoute(path: '/infaq/rutin', builder: (_, __) => const RecurringScreen()),
        GoRoute(path: '/infaq/zakat', builder: (_, __) => const ZakatScreen()),
        GoRoute(path: '/infaq/sukses/:id', builder: (_, s) => InfaqSuccessScreen(id: s.pathParameters['id']!)),
        GoRoute(path: '/riwayat', builder: (_, __) => const HistoryScreen()),
        GoRoute(path: '/cctv', builder: (_, __) => const CctvScreen()),
        GoRoute(path: '/laporan', builder: (_, __) => const ReportScreen()),
        GoRoute(path: '/kiblat', builder: (_, __) => const QiblaScreen()),
        GoRoute(path: '/kegiatan', builder: (_, __) => const ActivitiesScreen()),
        GoRoute(path: '/bantuan', builder: (_, __) => const HelpScreen()),
        GoRoute(path: '/pengaturan', builder: (_, __) => const SettingsScreen()),
        GoRoute(path: '/produk/:id', builder: (_, s) => ProductScreen(id: s.pathParameters['id']!)),
        GoRoute(path: '/keranjang', builder: (_, __) => const CartScreen()),
        GoRoute(path: '/pesanan', builder: (_, __) => const MyOrdersScreen()),
        GoRoute(path: '/merchant', builder: (_, __) => const MerchantScreen()),
        GoRoute(path: '/merchant/produk', builder: (_, s) => AddProductScreen(existing: (s.extra as Map?)?.cast<String, dynamic>())),
      ],
    );
    context.read<LocalReminders>().onOpenRoute(_router.go);
  }

  @override
  Widget build(BuildContext context) {
    final dark = context.select<AuthStore, bool>((a) => a.dark);
    return MaterialApp.router(
      title: 'Masjid Saifillah',
      debugShowCheckedModeBanner: false,
      theme: buildTheme(Brightness.light),
      darkTheme: buildTheme(Brightness.dark),
      themeMode: dark ? ThemeMode.dark : ThemeMode.light,
      routerConfig: _router,
      builder: (context, child) {
        // Di layar lebar (web/tablet) tampilan dibatasi selebar ponsel.
        return ColoredBox(
          color: Theme.of(context).extension<AppColors>()!.surfaceRaised,
          child: Center(
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 480),
              child: ClipRect(child: child),
            ),
          ),
        );
      },
    );
  }
}
