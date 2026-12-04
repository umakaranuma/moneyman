import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import '../theme/app_theme.dart';
import '../services/theme_service.dart';
import '../features/sms_import/services/shared_message_inbox.dart';
import '../features/sms_import/services/sms_import_access.dart';
import '../features/sms_import/services/sms_auto_read.dart';
import '../features/home/presentation/screens/home_screen.dart';
import '../features/stats/presentation/screens/stats_screen.dart';
import '../services/notification_navigation_handler.dart';
import '../widgets/adaptive_banner_ad_slot.dart';
import 'accounts_screen.dart';
import 'more_screen.dart';

class MainNavigation extends StatefulWidget {
  const MainNavigation({super.key});

  @override
  State<MainNavigation> createState() => _MainNavigationState();
}

class _MainNavigationState extends State<MainNavigation>
    with WidgetsBindingObserver {
  int _currentIndex = 0;
  late final PageController _pageController;

  final List<Widget> _screens = [
    const HomeScreen(),
    const StatsScreen(),
    const AccountsScreen(),
    const MoreScreen(),
  ];

  final List<_NavItem> _navItems = [
    _NavItem(
      icon: Icons.receipt_long_outlined,
      activeIcon: Icons.receipt_long_rounded,
      label: 'Transactions',
    ),
    _NavItem(
      icon: Icons.bar_chart_rounded,
      activeIcon: Icons.bar_chart_rounded,
      label: 'Analytics',
    ),
    _NavItem(
      icon: Icons.account_balance_wallet_outlined,
      activeIcon: Icons.account_balance_wallet_rounded,
      label: 'Accounts',
    ),
    _NavItem(
      icon: Icons.apps_outlined,
      activeIcon: Icons.apps_rounded,
      label: 'More',
    ),
  ];

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    _pageController = PageController(initialPage: _currentIndex);
    WidgetsBinding.instance.addPostFrameCallback((_) {
      _applyPendingNotificationRoute();
      _openSharedMessages().then((_) => _checkBankSms());
    });
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    super.didChangeAppLifecycleState(state);
    if (state == AppLifecycleState.resumed) {
      _applyPendingNotificationRoute();
      // The SIM, network or phone region may have changed.
      SmsImportAccess.instance.refresh();
      _openSharedMessages().then((_) => _checkBankSms());
    }
  }

  /// With automatic reading on, looks for new bank SMS and says if there are
  /// any to review. Nothing is saved here.
  Future<void> _checkBankSms() async {
    final found = await SmsAutoRead.instance.check();
    // A screen opened over this one (the import screen included) is left alone.
    if (!mounted || found == 0 || ModalRoute.of(context)?.isCurrent != true) {
      return;
    }
    final router = GoRouter.of(context);
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(
        SnackBar(
          content: Text(
            found == 1
                ? '1 new bank message to check'
                : '$found new bank messages to check',
          ),
          action: SnackBarAction(
            label: 'Review',
            onPressed: () => router.push('/sms-import'),
          ),
          duration: const Duration(seconds: 8),
          persist: false,
        ),
      );
  }

  /// Text shared to Finzo from a messaging app is reviewed on the import screen.
  Future<void> _openSharedMessages() async {
    if (!mounted) return;
    final router = GoRouter.of(context);
    final inbox = SharedMessageInbox.instance;
    await inbox.collect();
    // An import screen that is already open takes the messages itself.
    if (mounted && inbox.claimOpen()) router.push('/sms-import');
  }

  /// When app was opened from a notification tap, navigate to the right screen.
  /// Ensures we're at home first so that back from the target screen returns to home.
  Future<void> _applyPendingNotificationRoute() async {
    if (!mounted) return;
    final router = GoRouter.of(context);
    final route = await NotificationNavigationHandler.takePendingRoute();
    if (route == null || route.isEmpty || !mounted) return;
    // Go to home first so that back from the target screen returns to home.
    router.go('/');
    if (!mounted) return;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      if (route == NotificationNavigationHandler.routeTodos) {
        router.push('/todos');
      } else if (route == NotificationNavigationHandler.routeHome) {
        // Already on home
      } else if (route.startsWith(
        NotificationNavigationHandler.subscriptionPrefix,
      )) {
        // List first, so back from the detail screen returns to it.
        router.push('/subscriptions');
        router.push('/subscriptions/detail', extra: route.split('|')[1]);
      } else if (route.startsWith('reminders|')) {
        final parts = route.split('|');
        if (parts.length == 2) {
          final notificationId = int.tryParse(parts[1]);
          if (notificationId != null) {
            router.push(
              '/reminders',
              extra: {'highlightNotificationId': notificationId},
            );
          } else {
            router.push('/reminders');
          }
        } else {
          router.push('/reminders');
        }
      }
    });
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    _pageController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return PopScope(
      canPop: _currentIndex == 0,
      onPopInvokedWithResult: (bool didPop, dynamic result) async {
        if (didPop) return;
        if (_currentIndex != 0) {
          _pageController.jumpToPage(0);
          setState(() {
            _currentIndex = 0;
          });
        }
      },
      child: ListenableBuilder(
        listenable: ThemeService(),
        builder: (context, _) {
          return Scaffold(
            body: PageView(
              controller: _pageController,
              physics:
                  const NeverScrollableScrollPhysics(), // Disable swipe to prevent loading screens
              onPageChanged: (index) {
                setState(() {
                  _currentIndex = index;
                });
              },
              children: _screens,
            ),
            // The banner sits above the navigation bar so screens never
            // draw underneath either of them.
            bottomNavigationBar: Column(
              mainAxisSize: MainAxisSize.min,
              children: [const AdaptiveBannerAdSlot(), _buildBottomNavBar()],
            ),
          );
        },
      ),
    );
  }

  Widget _buildBottomNavBar() {
    return Material(
      color: AppColors.surface,
      shape: Border(top: BorderSide(color: AppColors.outline)),
      child: SafeArea(
        top: false,
        child: SizedBox(
          height: 62,
          child: Row(
            children: List.generate(
              _navItems.length,
              (index) => Expanded(child: _buildNavItem(index)),
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildNavItem(int index) {
    final isSelected = _currentIndex == index;
    final item = _navItems[index];
    final color = isSelected ? AppColors.primary : AppColors.navUnselected;

    return Semantics(
      selected: isSelected,
      button: true,
      child: InkWell(
        onTap: () {
          if (_currentIndex == index) {
            return;
          }
          setState(() {
            _currentIndex = index;
          });
          _pageController.jumpToPage(index);
        },
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Icon(
              isSelected ? item.activeIcon : item.icon,
              color: color,
              size: 23,
            ),
            const SizedBox(height: 3),
            Text(
              item.label,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: AppFonts.body(
                color: color,
                fontSize: 10.5,
                fontWeight: isSelected ? FontWeight.w700 : FontWeight.w500,
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _NavItem {
  final IconData icon;
  final IconData activeIcon;
  final String label;

  const _NavItem({
    required this.icon,
    required this.activeIcon,
    required this.label,
  });
}
