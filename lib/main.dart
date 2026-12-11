import 'dart:async';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'screens/passcode_lock_screen.dart';
import 'services/storage_service.dart';
import 'services/category_service.dart';
import 'services/budget_service.dart';
import 'services/account_service.dart';
import 'features/sms_import/data/sms_import_repository.dart';
import 'features/sms_import/services/sms_import_access.dart';
import 'services/notification_service.dart';
import 'services/ad_service.dart';
import 'services/app_lock.dart';
import 'services/home_widget_service.dart';
import 'services/theme_service.dart';
import 'theme/app_theme.dart';
import 'core/router/app_router.dart';
import 'features/subscriptions/services/subscription_service.dart';

void main() async {
  WidgetsFlutterBinding.ensureInitialized();

  await StorageService.init();
  await CategoryService.init();
  await BudgetService.init();
  await AccountService.init();
  await SmsImportRepository.init();
  await SmsImportAccess.instance.init();
  await NotificationService.init();
  await SubscriptionService.init();
  unawaited(SubscriptionService.refresh());
  HomeWidgetService.start();

  // Set preferred orientations
  await SystemChrome.setPreferredOrientations([
    DeviceOrientation.portraitUp,
    DeviceOrientation.portraitDown,
  ]);

  runApp(const MyApp());
}

class MyApp extends StatefulWidget {
  const MyApp({super.key});

  @override
  State<MyApp> createState() => _MyAppState();
}

class _MyAppState extends State<MyApp> with WidgetsBindingObserver {
  bool _requiresPasscode = false;
  bool _isUnlocked = false;
  String? _expectedPin;
  final ThemeService _themeService = ThemeService();

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    _syncPasscodeState();
    // After the first frame, so that ads never delay the app opening.
    WidgetsBinding.instance.addPostFrameCallback(
      (_) => unawaited(AdService.instance.start()),
    );
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed) {
      _syncPasscodeState(lockOnRequire: !AppLock.consumePickerReturn());
      // Tops up alerts and follows date or time zone changes.
      unawaited(_followTimeZone());
      unawaited(SubscriptionService.refresh());
      // The month may have changed since it was last drawn.
      HomeWidgetService.update();
      AdService.instance.resume();
    }
  }

  /// Daily reminders are tied to the zone they were scheduled in.
  Future<void> _followTimeZone() async {
    if (await NotificationService.syncTimeZone() &&
        await NotificationService.hasNotificationPermission()) {
      await NotificationService.scheduleDefaultNotifications();
    }
  }

  void _syncPasscodeState({bool lockOnRequire = false}) {
    final passcodeEnabled = StorageService.getConfigPasscodeEnabled();
    final pin = StorageService.getConfigPin();
    final requires = passcodeEnabled && pin != null && pin.trim().length == 4;

    setState(() {
      _requiresPasscode = requires;
      _expectedPin = requires ? pin : null;
      if (!requires) {
        _isUnlocked = true;
      } else if (lockOnRequire || !_isUnlocked) {
        _isUnlocked = false;
      }
    });
  }

  void _updateSystemUI(ThemeMode themeMode) {
    final brightness = themeMode == ThemeMode.dark
        ? Brightness.dark
        : (themeMode == ThemeMode.light
            ? Brightness.light
            : WidgetsBinding.instance.platformDispatcher.platformBrightness);

    SystemChrome.setSystemUIOverlayStyle(
      SystemUiOverlayStyle(
        statusBarColor: Colors.transparent,
        statusBarIconBrightness:
            brightness == Brightness.dark ? Brightness.light : Brightness.dark,
        systemNavigationBarColor: AppColors.getSurface(brightness),
        systemNavigationBarIconBrightness:
            brightness == Brightness.dark ? Brightness.light : Brightness.dark,
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: _themeService,
      builder: (context, _) {
        _updateSystemUI(_themeService.themeMode);
        
        return MaterialApp.router(
          title: 'Finzo',
          theme: AppTheme.lightTheme,
          darkTheme: AppTheme.darkTheme,
          themeMode: _themeService.themeMode,
          routerConfig: AppRouter.router,
          debugShowCheckedModeBanner: false,
          builder: (context, child) {
            if (_requiresPasscode && !_isUnlocked && _expectedPin != null) {
              return PasscodeLockScreen(
                expectedPin: _expectedPin!,
                onUnlocked: () {
                  setState(() => _isUnlocked = true);
                },
              );
            }
            return child ?? const SizedBox.shrink();
          },
        );
      },
    );
  }
}

