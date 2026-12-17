import 'dart:async';

import 'package:device_preview/device_preview.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:provider/provider.dart';

import 'screens/main_shell.dart';
import 'screens/onboarding_screen.dart';
import 'screens/location_setup_screen.dart';
import 'services/ad_service.dart';
import 'services/ad_nav_observer.dart';
import 'services/ayah_notification_service.dart';
import 'services/adhkar_service.dart';
import 'services/azkar_audio_provider.dart';
import 'services/deep_link_service.dart';
import 'services/firebase_auth_service.dart';
import 'services/notification_router.dart';
import 'services/prayer_notification_service.dart';
import 'services/garden_progression_service.dart';
import 'services/quran_translation_provider.dart';
import 'services/sajda_stats_service.dart';
import 'services/tafsir_provider.dart';
import 'services/auth_service.dart';
import 'screens/group_preview_screen.dart';
import 'screens/update_gate_screen.dart';
import 'state/app_state.dart';
import 'state/audio_player_state.dart';
import 'state/streak_state.dart';
import 'services/version_check_service.dart';
import 'theme/app_theme.dart';
import 'config.dart';
import 'widgets/splash_screen.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  SystemChrome.setEnabledSystemUIMode(SystemUiMode.edgeToEdge);
  SystemChrome.setSystemUIOverlayStyle(
    const SystemUiOverlayStyle(
      statusBarColor: Colors.transparent,
      statusBarIconBrightness: Brightness.light,
      statusBarBrightness: Brightness.dark,
      systemNavigationBarColor: Colors.transparent,
      systemNavigationBarIconBrightness: Brightness.dark,
      systemNavigationBarDividerColor: Colors.transparent,
    ),
  );
  // ONE initialize() for the shared FlutterLocalNotificationsPlugin singleton
  // â€” every notification service routes taps through NotificationRouter.
  // A per-service initialize() stole the tap callback from the others.
  await NotificationRouter.instance.ensureInitialized();
  await PrayerNotificationService.instance.init();
  await AyahNotificationService.instance.init();
  // Firebase powers passwordless (magic link) auth for the Streak system.
  // Failure must never block the rest of the app.
  try {
    await FirebaseAuthService.instance.ensureInitialized();
  } catch (_) {}
  // Ads (AdMob mediation + Meta Audience Network bidding). Non-blocking: if
  // the SDK or Play Services is unavailable the app continues normally.
  unawaited(AdService.instance.init());
  runApp(
    DevicePreview(
      enabled: !kReleaseMode,
      builder: (context) => MultiProvider(
        providers: [
          ChangeNotifierProvider(create: (_) => AppState()..load()),
          ChangeNotifierProvider(
            create: (_) => SajdaStatsService.instance..load(),
          ),
          ChangeNotifierProvider(
            create: (_) => GardenProgressionService.instance..load(),
          ),
          ChangeNotifierProvider(create: (_) => StreakState()),
          ChangeNotifierProvider(create: (_) => AudioPlayerState()),
          ChangeNotifierProvider(create: (_) => AzkarAudioProvider()),
          ChangeNotifierProvider(
            create: (_) => AdhkarService.instance..ensureTranslations(),
          ),
          ChangeNotifierProvider(create: (_) => QuranTranslationProvider()),
          ChangeNotifierProvider(create: (_) => TafsirProvider()),
          Provider(create: (_) => AuthService.instance),
        ],
        child: const SajdaApp(),
      ),
    ),
  );
}

class SajdaApp extends StatelessWidget {
  const SajdaApp({super.key});

  @override
  Widget build(BuildContext context) {
    // context.select isolates MaterialApp to ONLY the fields it consumes.
    // The old blanket watch<AppState>() rebuilt the entire app tree
    // (every mounted screen, dialogs, routes) on every AppState tick â€”
    // quran position saves, streak refreshes, audio state, etc.
    final loaded = context.select<AppState, bool>((s) => s.loaded);
    final themeMode = context.select<AppState, ThemeMode>((s) => s.themeMode);
    final lang = context.select<AppState, String>((s) => s.language);
    final isUrdu = lang == 'ur';

    if (!loaded) {
      return MaterialApp(
        debugShowCheckedModeBanner: false,
        theme: AppTheme.light(),
        darkTheme: AppTheme.dark(),
        themeMode: themeMode,
        home: const Scaffold(body: Center(child: CircularProgressIndicator())),
      );
    }

    return MaterialApp(
      debugShowCheckedModeBanner: false,
      title: 'Sajda: Daily Athan & Qibla',
      // Notification taps route through this key (NotificationRouter).
      navigatorKey: NotificationRouter.navigatorKey,
      // Entry-based interstitials: one observer covers every screen push.
      navigatorObservers: [AdNavObserver()],
      theme: AppTheme.light(),
      darkTheme: AppTheme.dark(),
      themeMode: themeMode,
      locale: lang == 'en' ? const Locale('en') : Locale(lang),
      supportedLocales: AppStrings.supportedLanguages
          .map((l) => Locale(l.code))
          .toList(),
      localizationsDelegates: const [
        GlobalMaterialLocalizations.delegate,
        GlobalWidgetsLocalizations.delegate,
        GlobalCupertinoLocalizations.delegate,
      ],
      builder: (context, child) {
        // Keep status / nav bar icons readable as the theme switches
        // (including system-default mode, which can flip mid-session).
        final isDark = Theme.of(context).brightness == Brightness.dark;
        return MediaQuery.withClampedTextScaling(
          maxScaleFactor: 1.25,
          child: AnnotatedRegion<SystemUiOverlayStyle>(
            value: SystemUiOverlayStyle(
              statusBarColor: Colors.transparent,
              statusBarIconBrightness: isDark
                  ? Brightness.light
                  : Brightness.dark,
              statusBarBrightness: isDark ? Brightness.dark : Brightness.light,
              systemNavigationBarColor: Colors.transparent,
              systemNavigationBarIconBrightness: isDark
                  ? Brightness.light
                  : Brightness.dark,
              systemNavigationBarDividerColor: Colors.transparent,
            ),
            child: SafeArea(
              // Edge-to-edge is on, so keep the WHOLE app above the system
              // navigation bar: devices with a navbar get their content
              // lifted above it (padding.bottom > 0), devices without one
              // have padding.bottom == 0 and stay truly full screen. Top is
              // left to each screen's AppBar/SafeArea.
              top: false,
              bottom: true,
              child: Directionality(
                textDirection: isUrdu ? TextDirection.rtl : TextDirection.ltr,
                child: child ?? const SizedBox.shrink(),
              ),
            ),
          ),
        );
      },
      home: const _Root(),
    );
  }
}

class _Root extends StatefulWidget {
  const _Root();

  @override
  State<_Root> createState() => _RootState();
}

class _RootState extends State<_Root> with WidgetsBindingObserver {
  final VersionCheckService _versionCheck = VersionCheckService.instance;
  bool _showSplash = true;
  bool _softUpdateShown = false;
  StreamSubscription<String>? _linkSub;
  bool _handlingLink = false;
  bool _handlingAuthLink = false;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    _versionCheck.addListener(_onVersionCheckChanged);
    unawaited(_versionCheck.initialize());
    WidgetsBinding.instance.addPostFrameCallback((_) => _initDeepLinks());
  }

  void _onVersionCheckChanged() {
    if (!mounted) return;
    if (!_showSplash && !_versionCheck.canEnterApp) {
      // A background policy refresh can flip an already-open app into the
      // gate. Pop every pushed screen/dialog so no normal route remains above
      // the blocking home screen.
      final navigator = Navigator.maybeOf(context, rootNavigator: true);
      if (navigator != null) {
        navigator.popUntil((route) => route.isFirst);
      }
    }
    setState(() {});
    _maybeShowSoftUpdate();
  }

  void _maybeShowSoftUpdate() {
    if (_showSplash || _softUpdateShown || !mounted) return;
    if (!_versionCheck.canEnterApp || !_versionCheck.offersOptionalUpdate) {
      return;
    }
    _softUpdateShown = true;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted ||
          !_versionCheck.canEnterApp ||
          !_versionCheck.offersOptionalUpdate) {
        return;
      }
      unawaited(_versionCheck.showSoftUpdateDialog(context));
    });
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed) {
      unawaited(_versionCheck.refreshOnResume());
    }
  }

  void _initDeepLinks() {
    DeepLinkService.instance.start();
    _linkSub = DeepLinkService.instance.links.listen(_handleLink);
  }

  void _handleLink(String link) {
    // Firebase magic link (passwordless sign-in) takes priority â€” it can
    // arrive while the user is anywhere in the app.
    // Read the gate state once so every branch behaves consistently: while a
    // mandatory update gate is active, no normal navigation may start.
    final gated = !_versionCheck.canEnterApp;
    if (FirebaseAuthService.instance.isSignInLink(link)) {
      // Magic-link sign-in may complete while gated — it only establishes
      // identity state and never pushes routes above the gate.
      _handleMagicLink(link, gated: gated);
      return;
    }
    // Restore links and group invites are dropped while gated: normal app
    // navigation must not start above an active mandatory policy.
    if (gated) return;
    final restore = DeepLinkService.instance.restoreFromLink(link);
    if (restore != null) {
      _handleRestoreLink(restore);
      return;
    }
    if (_handlingLink) return;
    _handlingLink = true;
    try {
      final code = DeepLinkService.instance.codeFromLink(link);
      if (code == null) return;
      final app = context.read<AppState>();
      if (!app.isAuthenticated) return; // gate handled in Streak tab
      final navigator = Navigator.of(context, rootNavigator: true);
      navigator.push(
        MaterialPageRoute(builder: (_) => GroupPreviewScreen(inviteCode: code)),
      );
    } finally {
      _handlingLink = false;
    }
  }

  /// Completes magic-link sign-in, exchanges the Firebase ID token on our
  /// backend (binding streak data to the verified identity) and boots the
  /// streak state. Never navigates: while [gated] (or if the gate activates
  /// during the exchange) only the session persists — the root keeps showing
  /// UpdateGateScreen and no normal route is pushed.
  Future<void> _handleMagicLink(String link, {required bool gated}) async {
    if (_handlingAuthLink) return;
    _handlingAuthLink = true;
    String? error;
    try {
      error = await FirebaseAuthService.instance.tryCompleteSignIn(link);
      if (error == null) {
        final token = await FirebaseAuthService.instance.idToken;
        final name = await FirebaseAuthService.takePendingName();
        if (token == null) {
          error = 'session_missing';
        } else {
          error = await AuthService.instance.exchangeFirebaseToken(
            idToken: token,
            displayName: name,
          );
        }
      }
    } finally {
      _handlingAuthLink = false;
    }
    await FirebaseAuthService.clearPending();
    if (!mounted) return;
    final app = context.read<AppState>();
    if (error == null) {
      app.adoptFirebaseSession();
      unawaited(context.read<StreakState>().initialize());
    }
    if (mounted) {
      // While the mandatory gate owns the root, never claim full access —
      // the sign-in persists only for after the update.
      if (error == null && (gated || !_versionCheck.canEnterApp)) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(
              app.t(
                'Signed in — update the app to continue.',
                'ڈاکھل ہو گیا — جاری رکھنے کے لیے ایپ اپ ڈیٹ کریں۔',
              ),
            ),
          ),
        );
        return;
      }
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            error == null
                ? app.t(
                    'Signed in â€” welcome!',
                    'Ø¯Ø§Ø®Ù„ ÛÙˆ Ú¯ÛŒØ§ â€” Ø®ÙˆØ´ Ø¢Ù…Ø¯ÛŒØ¯!',
                  )
                : '${app.t('Sign-in failed', 'Ø¯Ø§Ø®Ù„Û Ù†Ø§Ú©Ø§Ù…')}: $error',
          ),
        ),
      );
    }
  }

  Future<void> _handleRestoreLink(RestoreLink link) async {
    final app = context.read<AppState>();
    final error = await AuthService.instance.restoreWithToken(
      token: link.token,
      userId: link.userId,
      displayName: link.displayName,
    );
    // A restored account can be a DIFFERENT user than the one whose stats
    // are cached on this device — re-scope them or the heatmap keeps
    // showing the previous account's namaz.
    if (error == null) {
      unawaited(SajdaStatsService.instance.ensureOwner(link.userId));
    }
    if (!mounted) return;
    final isUrdu = app.isUrdu;
    await showDialog<void>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text(
          error == null
              ? app.t('Account restored', 'Ø§Ú©Ø§Ø¤Ù†Ù¹ Ø¨Ø­Ø§Ù„ ÛÙˆ Ú¯ÛŒØ§')
              : app.t('Restore failed', 'Ø¨Ø­Ø§Ù„ÛŒ Ù†Ø§Ú©Ø§Ù…'),
        ),
        content: Text(
          error ??
              app
                  .t(
                    'Signed in as {name}. Please close and reopen the app.',
                    '{name} Ú©Û’ Ø·ÙˆØ± Ù¾Ø± Ø¯Ø§Ø®Ù„ ÛÙˆ Ú¯Ø¦Û’Û” Ø¨Ø±Ø§Û Ú©Ø±Ù… Ø§ÛŒÙ¾ Ø¨Ù†Ø¯ Ú©Ø± Ú©Û’ Ø¯ÙˆØ¨Ø§Ø±Û Ú©Ú¾ÙˆÙ„ÛŒÚºÛ”',
                  )
                  .replaceAll('{name}', link.displayName),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(ctx).pop(),
            child: Text(isUrdu ? 'Ù¹Ú¾ÛŒÚ© ÛÛ’' : 'OK'),
          ),
        ],
      ),
    );
  }

  @override
  void dispose() {
    _linkSub?.cancel();
    WidgetsBinding.instance.removeObserver(this);
    _versionCheck.removeListener(_onVersionCheckChanged);
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    // Select only the boot-phase flags; a blanket watch here would
    // rebuild the shell on every unrelated AppState tick.
    final loaded = context.select<AppState, bool>((s) => s.loaded);
    final onboardingDone = context.select<AppState, bool>(
      (s) => s.onboardingDone,
    );
    final locationConfigured = context.select<AppState, bool>(
      (s) => s.locationConfigured,
    );
    if (!loaded) {
      return const Scaffold(body: Center(child: CircularProgressIndicator()));
    }
    if (_showSplash) {
      return PopScope(
        canPop: false,
        child: SplashScreen(
          onDone: () {
            setState(() => _showSplash = false);
            _maybeShowSoftUpdate();
          },
        ),
      );
    }
    if (!_versionCheck.canEnterApp) {
      return PopScope(
        canPop: false,
        child: UpdateGateScreen(service: _versionCheck),
      );
    }
    if (!onboardingDone) {
      return const PopScope(canPop: false, child: OnboardingScreen());
    }
    if (!locationConfigured) {
      return const PopScope(canPop: false, child: LocationSetupScreen());
    }
    return const PopScope(canPop: true, child: MainShell());
  }
}
