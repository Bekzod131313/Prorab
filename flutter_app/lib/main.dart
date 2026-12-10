import 'package:solar_icons/solar_icons.dart';
import 'dart:async';
import 'package:firebase_core/firebase_core.dart';
import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_native_splash/flutter_native_splash.dart';
import 'package:intl/date_symbol_data_local.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import 'firebase_options.dart';
import 'l10n/strings.dart';
import 'services/notification_service.dart';
import 'services/currency_service.dart';
import 'services/security_service.dart';
import 'data/session_repository.dart';
import 'theme/app_theme.dart';
import 'screens/auth_screen.dart';
import 'screens/root_shell.dart';
import 'screens/profile_setup_screen.dart';
import 'screens/pin_lock_screen.dart';
import 'services/app_update_service.dart';
import 'widgets/app_update_gate.dart';
import 'utils/haptics.dart';

const supabaseUrl = 'https://djreovvpojsiccndlgzu.supabase.co';
const supabaseAnonKey =
    'eyJhbGciOiJIUzI1NiIsInR5cCI6IkpXVCJ9.eyJpc3MiOiJzdXBhYmFzZSIsInJlZiI6ImRqcmVvdnZwb2pzaWNjbmRsZ3p1Iiwicm9sZSI6ImFub24iLCJpYXQiOjE3Nzk0NzMzOTksImV4cCI6MjA5NTA0OTM5OX0.fgaat8STrBIj6WC_p98zYN3Tfp6kScDKYXuHk1lLDKk';

late final SupabaseClient supabase;
final navigatorKey = GlobalKey<NavigatorState>();

Future<Widget> _determineInitialScreen() async {
  // 2. Auth Session Check
  final session = supabase.auth.currentSession;
  if (session == null) {
    return const AuthScreen();
  }

  // 3. Register current device
  SessionRepository().registerCurrentDevice();

  // 4. Profile completeness check
  String? fullName;
  try {
    final profileData = await supabase
        .from('profiles')
        .select('full_name')
        .eq('id', session.user.id)
        .maybeSingle();
    fullName = profileData?['full_name'] as String?;
  } catch (e) {
    debugPrint('Profile check error: $e');
  }

  if (fullName == null || fullName.trim().isEmpty) {
    return const ProfileSetupScreen();
  }

  // 5. PIN Lock Check
  final pinEnabled = await SecurityService.isPinEnabled();
  if (pinEnabled) {
    return const PinLockScreen(mode: PinLockMode.validation);
  }

  return const RootShell();
}

Future<void> main() async {
  final widgetsBinding = WidgetsFlutterBinding.ensureInitialized();
  FlutterNativeSplash.preserve(widgetsBinding: widgetsBinding);
  PaintingBinding.instance.imageCache.maximumSize = 1000;
  PaintingBinding.instance.imageCache.maximumSizeBytes = 200 * 1024 * 1024;

  await Firebase.initializeApp(
    options: DefaultFirebaseOptions.currentPlatform,
  );
  await initializeDateFormatting();
  await Supabase.initialize(url: supabaseUrl, anonKey: supabaseAnonKey);
  supabase = Supabase.instance.client;
  await loadSavedLocale();
  await CurrencyService().init();
  unawaited(NotificationService.initialize());

  final updateStatus = await AppUpdateService.instance.check();
  final initialScreen = await _determineInitialScreen();

  runApp(MoliyaApp(initialScreen: initialScreen, updateStatus: updateStatus));
}

class MoliyaApp extends StatelessWidget {
  final Widget initialScreen;
  final AppUpdateStatus updateStatus;
  const MoliyaApp(
      {super.key, required this.initialScreen, required this.updateStatus});

  @override
  Widget build(BuildContext context) {
    return ValueListenableBuilder<String>(
      valueListenable: appLocaleNotifier,
      builder: (_, lang, ___) => ValueListenableBuilder<String>(
        valueListenable: CurrencyService().displayCurrencyNotifier,
        builder: (_, __, ___) => MaterialApp(
          navigatorKey: navigatorKey,
          navigatorObservers: [appRouteObserver],
          title: 'Risq',
          debugShowCheckedModeBanner: false,
          theme: AppTheme.light,
          themeMode: ThemeMode.light,
          localizationsDelegates: const [
            GlobalMaterialLocalizations.delegate,
            GlobalWidgetsLocalizations.delegate,
            GlobalCupertinoLocalizations.delegate,
          ],
          supportedLocales: const [
            Locale('uz'),
            Locale('ru'),
            Locale('en'),
          ],
          locale: Locale(lang),
          home: _InitialHost(initialScreen: initialScreen),
          builder: (context, child) {
            final bottomInset = MediaQuery.of(context).viewInsets.bottom;
            final isKeyboardVisible = bottomInset > 80;

            return AppUpdateGate(
              initialStatus: updateStatus,
              child: Stack(
                children: [
                  child ?? const SizedBox(),
                  if (isKeyboardVisible)
                    Positioned(
                      right: 16,
                      bottom: bottomInset + 12,
                      child: Material(
                        color: Colors.transparent,
                        elevation: 6,
                        shape: const CircleBorder(),
                        clipBehavior: Clip.antiAlias,
                        child: InkWell(
                          onTap: () {
                            AppHaptics.light();
                            FocusManager.instance.primaryFocus?.unfocus();
                          },
                          child: Container(
                            width: 44,
                            height: 44,
                            decoration: const BoxDecoration(
                              color: AppColors.accent,
                              shape: BoxShape.circle,
                            ),
                            child: const Icon(
                              SolarIconsOutline.keyboard,
                              color: Colors.white,
                              size: 22,
                            ),
                          ),
                        ),
                      ),
                    ),
                ],
              ),
            );
          },
        ),
      ),
    );
  }
}

class _InitialHost extends StatefulWidget {
  final Widget initialScreen;
  const _InitialHost({required this.initialScreen});

  @override
  State<_InitialHost> createState() => _InitialHostState();
}

class _InitialHostState extends State<_InitialHost> {
  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      FlutterNativeSplash.remove();
    });
  }

  @override
  Widget build(BuildContext context) {
    return widget.initialScreen;
  }
}
