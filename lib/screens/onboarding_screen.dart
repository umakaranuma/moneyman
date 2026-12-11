import 'dart:async';

import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';

import '../services/storage_service.dart';
import '../theme/app_theme.dart';

/// Shown once to someone opening Finzo for the first time.
class OnboardingScreen extends StatefulWidget {
  const OnboardingScreen({super.key});

  @override
  State<OnboardingScreen> createState() => _OnboardingScreenState();
}

class _OnboardingScreenState extends State<OnboardingScreen> {
  static const _pages = [
    (
      Icons.account_balance_wallet_rounded,
      'Track your money',
      'Add income and expenses in a few taps, and see where the month went in '
          'Analytics.',
    ),
    (
      Icons.autorenew_rounded,
      'Stay ahead of renewals',
      'Add subscriptions and free trials. Finzo reminds you before you are '
          'charged and shows what they cost per month and per year.',
    ),
    (
      Icons.notifications_active_rounded,
      'Remember what matters',
      'Set reminders for bills and loans, and keep notes and to-do lists next '
          'to your records.',
    ),
    (
      Icons.lock_rounded,
      'Private by design',
      'Your records stay on your phone. Make a backup file from More › Backup '
          'whenever you want a copy.',
    ),
  ];

  final _controller = PageController();
  int _page = 0;

  bool get _onLast => _page == _pages.length - 1;

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  void _finish() {
    unawaited(StorageService.setOnboardingDone());
    context.go('/');
  }

  void _next() {
    if (_onLast) {
      _finish();
      return;
    }
    _controller.nextPage(
      duration: const Duration(milliseconds: 250),
      curve: Curves.easeOut,
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: AppColors.background,
      body: SafeArea(
        child: Column(
          children: [
            Align(
              alignment: Alignment.centerRight,
              child: TextButton(onPressed: _finish, child: const Text('Skip')),
            ),
            Expanded(
              child: PageView(
                controller: _controller,
                onPageChanged: (page) => setState(() => _page = page),
                children: [
                  for (final (icon, title, text) in _pages)
                    _buildPage(icon, title, text),
                ],
              ),
            ),
            Row(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                for (var i = 0; i < _pages.length; i++)
                  AnimatedContainer(
                    duration: const Duration(milliseconds: 200),
                    margin: const EdgeInsets.symmetric(horizontal: 4),
                    width: i == _page ? 22 : 8,
                    height: 8,
                    decoration: BoxDecoration(
                      color: i == _page ? AppColors.primary : AppColors.outline,
                      borderRadius: BorderRadius.circular(4),
                    ),
                  ),
              ],
            ),
            Padding(
              padding: const EdgeInsets.all(24),
              child: SizedBox(
                width: double.infinity,
                height: AppSizes.button,
                child: FilledButton(
                  onPressed: _next,
                  child: Text(_onLast ? 'Get started' : 'Next'),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  /// Scrolls rather than overflows with large text or a short screen.
  Widget _buildPage(IconData icon, String title, String text) => Center(
    child: SingleChildScrollView(
      padding: const EdgeInsets.symmetric(horizontal: 32),
      child: Column(
        children: [
          Container(
            width: 112,
            height: 112,
            decoration: BoxDecoration(
              color: AppColors.primary.withValues(alpha: 0.14),
              borderRadius: BorderRadius.circular(36),
            ),
            child: Icon(icon, size: 54, color: AppColors.primary),
          ),
          const SizedBox(height: 28),
          Text(
            title,
            textAlign: TextAlign.center,
            style: AppFonts.body(
              fontSize: 24,
              fontWeight: FontWeight.w700,
              color: AppColors.textPrimary,
            ),
          ),
          const SizedBox(height: 12),
          Text(
            text,
            textAlign: TextAlign.center,
            style: AppFonts.body(
              fontSize: 15,
              color: AppColors.textSecondary,
            ),
          ),
        ],
      ),
    ),
  );
}
