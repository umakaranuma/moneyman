import 'package:flutter/material.dart';
import '../theme/app_theme.dart';
import '../widgets/ui_kit.dart';
import '../core/router/app_router.dart';
import '../services/theme_service.dart';
import '../services/ad_service.dart';
import '../widgets/ad_free_card.dart';
import '../utils/app_utils.dart';
import '../features/sms_import/services/sms_import_access.dart';
import 'package:package_info_plus/package_info_plus.dart';

class MoreScreen extends StatelessWidget {
  const MoreScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final themeService = ThemeService();
    final smsImport = SmsImportAccess.instance;
    return ListenableBuilder(
      listenable: Listenable.merge([themeService, smsImport, AdService.instance]),
      builder: (context, _) {
        final items = <_MoreItem>[
          // Offered to Sri Lankan users only for now.
          if (smsImport.isAvailable)
            _MoreItem(
              Icons.sms_outlined,
              'Bank SMS',
              () => context.goToSmsImport(),
            ),
          _MoreItem(
            Icons.autorenew_rounded,
            'Subscriptions',
            () => context.goToSubscriptions(),
          ),
          _MoreItem(
            Icons.category_outlined,
            'Categories',
            () => context.goToCategories(),
          ),
          _MoreItem(
            Icons.calculate_outlined,
            'Calculator',
            () => context.goToCalculator(),
          ),
          _MoreItem(
            Icons.notifications_none_rounded,
            'Reminders',
            () => context.goToReminders(),
          ),
          _MoreItem(
            Icons.check_box_outlined,
            'Todos',
            () => context.goToTodos(),
          ),
          _MoreItem(
            Icons.sticky_note_2_outlined,
            'Notes',
            () => context.goToNotes(),
          ),
          _MoreItem(
            Icons.settings_outlined,
            'Configuration',
            () => context.goToConfiguration(),
          ),
          _MoreItem(
            Icons.settings_backup_restore_rounded,
            'Backup',
            () => context.goToBackup(),
          ),
          // Settings, Security and Sync are not implemented yet.
          _MoreItem(
            Icons.feedback_outlined,
            'Feedback',
            () => context.goToFeedback(),
          ),
          _MoreItem(
            Icons.help_outline_rounded,
            'Help',
            () => context.goToHelp(),
          ),
        ];

        return Scaffold(
          backgroundColor: AppColors.background,
          appBar: AppBar(
            titleSpacing: 16,
            title: const Text('More'),
            actions: [
              Padding(
                padding: const EdgeInsets.only(right: 16),
                child: Center(child: _buildVersionChip()),
              ),
            ],
          ),
          body: ListView(
            padding: const EdgeInsets.fromLTRB(16, 16, 16, 24),
            children: [
              GridView.builder(
                shrinkWrap: true,
                physics: const NeverScrollableScrollPhysics(),
                padding: EdgeInsets.zero,
                gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
                  crossAxisCount: 3,
                  mainAxisSpacing: 10,
                  crossAxisSpacing: 10,
                  mainAxisExtent: 84,
                ),
                itemCount: items.length,
                itemBuilder: (context, index) =>
                    _buildSettingsItem(items[index]),
              ),
              const AdFreeCard(margin: EdgeInsets.only(top: 16)),
              const SizedBox(height: 16),
              _buildAboutSection(context),
            ],
          ),
        );
      },
    );
  }

  Widget _buildVersionChip() {
    return FutureBuilder<PackageInfo>(
      future: PackageInfo.fromPlatform(),
      builder: (context, snapshot) {
        final version = snapshot.hasData
            ? "Version ${snapshot.data!.version}"
            : "Version 1.0.0";
        return Container(
          padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
          decoration: appCardDecoration(
            radius: AppRadius.chip,
            color: AppColors.fill,
          ),
          child: Text(
            version,
            style: AppFonts.body(fontSize: 11, color: AppColors.textMuted),
          ),
        );
      },
    );
  }

  Widget _buildSettingsItem(_MoreItem item) {
    return AppCard(
      radius: 12,
      onTap: item.onTap,
      padding: const EdgeInsets.symmetric(horizontal: 4),
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          Icon(item.icon, size: 24, color: AppColors.primary),
          const SizedBox(height: 9),
          FittedBox(
            fit: BoxFit.scaleDown,
            child: Text(
              item.label,
              style: AppFonts.body(
                fontSize: 12,
                fontWeight: FontWeight.w600,
                color: AppColors.textPrimary,
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildAboutSection(BuildContext context) {
    return AppCard(
      child: Column(
        children: [
          _buildAboutRow(
            icon: Icons.star_border_rounded,
            title: "Rate Finzo",
            onTap: () => AppUtils.rateApp(),
          ),
          _divider(),
          _buildAboutRow(
            icon: Icons.share_outlined,
            title: "Share App",
            onTap: () => AppUtils.shareApp(),
          ),
          _divider(),
          _buildAboutRow(
            icon: Icons.shield_outlined,
            title: "Privacy Policy",
            onTap: () => context.goToPrivacyPolicy(),
          ),
          _divider(),
          _buildAboutRow(
            icon: Icons.article_outlined,
            title: "Terms of Service",
            onTap: () => context.goToTermsOfService(),
          ),
          // Required where users must be able to change their consent.
          if (AdService.instance.privacyOptionsRequired) ...[
            _divider(),
            _buildAboutRow(
              icon: Icons.tune_rounded,
              title: "Ad privacy choices",
              onTap: () => AdService.instance.showPrivacyOptions(),
            ),
          ],
        ],
      ),
    );
  }

  Widget _buildAboutRow({
    required IconData icon,
    required String title,
    required VoidCallback onTap,
  }) {
    return InkWell(
      onTap: onTap,
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 14),
        child: Row(
          children: [
            Icon(icon, size: 19, color: AppColors.textSecondary),
            const SizedBox(width: 12),
            Expanded(
              child: Text(
                title,
                style: AppFonts.body(
                  fontSize: 13.5,
                  fontWeight: FontWeight.w600,
                  color: AppColors.textPrimary,
                ),
              ),
            ),
            Icon(
              Icons.chevron_right_rounded,
              size: 18,
              color: AppColors.textMuted,
            ),
          ],
        ),
      ),
    );
  }

  Widget _divider() {
    return Divider(height: 1, color: AppColors.outline);
  }
}

class _MoreItem {
  final IconData icon;
  final String label;
  final VoidCallback onTap;

  const _MoreItem(this.icon, this.label, this.onTap);
}
