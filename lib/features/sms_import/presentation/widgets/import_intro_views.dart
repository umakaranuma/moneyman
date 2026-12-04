import 'package:flutter/material.dart';

import '../../../../theme/app_theme.dart';
import '../../../../widgets/ui_kit.dart';
import '../../services/sms_auto_read.dart';

/// Shown to users who are not detected as being in Sri Lanka.
class ImportUnavailableView extends StatelessWidget {
  final VoidCallback onOpenConfiguration;

  const ImportUnavailableView({super.key, required this.onOpenConfiguration});

  @override
  Widget build(BuildContext context) {
    return ImportPage(
      icon: Icons.public_off_rounded,
      title: 'Available in Sri Lanka only',
      message:
          'Bank message import currently reads alerts from Sri Lankan banks and '
          'wallets. Finzo offers it when your main currency is LKR, or, before '
          'you choose a currency, when your phone is set up for Sri Lanka.',
      children: [
        const _Note(
          'Bank in Sri Lankan rupees? In Configuration, open Main Currency and '
          'select LKR (Rs.), even if it is already shown. The import then '
          'appears under More.',
        ),
        const SizedBox(height: 20),
        FilledButton(
          onPressed: onOpenConfiguration,
          child: const Text('Open Configuration'),
        ),
      ],
    );
  }
}

/// What happens to a message, shown before Finzo reads any.
class ImportIntroView extends StatelessWidget {
  final bool messageWaiting;
  final VoidCallback onContinue;
  final VoidCallback onDecline;

  const ImportIntroView({
    super.key,
    required this.messageWaiting,
    required this.onContinue,
    required this.onDecline,
  });

  @override
  Widget build(BuildContext context) {
    return ImportPage(
      icon: Icons.mark_email_read_outlined,
      title: 'Add transactions from bank messages',
      message:
          'Copy or share an alert from your bank. Finzo fills in the amount, '
          'date and category for you to check.',
      children: [
        if (messageWaiting) ...[
          const _Note(
            'The message you shared is waiting. It is read only after you tap '
            'Continue.',
          ),
          const SizedBox(height: 12),
        ],
        const ImportPrivacyCard(),
        const SizedBox(height: 20),
        FilledButton(onPressed: onContinue, child: const Text('Continue')),
        const SizedBox(height: 8),
        OutlinedButton(onPressed: onDecline, child: const Text('Not now')),
      ],
    );
  }
}

class ImportPrivacyCard extends StatelessWidget {
  const ImportPrivacyCard({super.key});

  @override
  Widget build(BuildContext context) {
    return const AppCard(
      padding: EdgeInsets.all(14),
      child: Column(
        children: [
          if (kSmsReadingBuild)
            ImportPoint(
              Icons.sms_outlined,
              'Reading SMS is your choice',
              'You can paste or share messages. Finzo reads bank SMS itself only '
                  'if you turn that on, and asks first.',
            )
          else
            ImportPoint(
              Icons.do_not_disturb_on_outlined,
              'No SMS permission',
              'Finzo cannot open your inbox. It sees only what you paste or '
                  'share.',
            ),
          ImportPoint(
            Icons.phone_android_rounded,
            'Read on this phone',
            'Messages are not uploaded and are not used for ads.',
          ),
          ImportPoint(
            Icons.fact_check_outlined,
            'You decide what is saved',
            'Check and edit every entry. The message text is not kept unless '
                'you turn that on.',
          ),
          ImportPoint(
            Icons.fingerprint_rounded,
            'No double entries',
            'Finzo remembers a coded fingerprint of each saved message, and '
                'your category and account choices.',
            last: true,
          ),
        ],
      ),
    );
  }
}

/// Nothing to review yet: how to get a message in.
class ImportStartView extends StatelessWidget {
  final VoidCallback onPaste;
  final VoidCallback onType;

  /// The automatic reading card, in builds that can read SMS.
  final Widget? autoRead;
  final bool autoReadOn;

  const ImportStartView({
    super.key,
    required this.onPaste,
    required this.onType,
    this.autoRead,
    this.autoReadOn = false,
  });

  @override
  Widget build(BuildContext context) {
    return ImportPage(
      icon: autoReadOn ? Icons.inbox_outlined : Icons.content_paste_rounded,
      title: autoReadOn ? 'No new bank messages' : 'Bring in a bank message',
      message: autoReadOn
          ? 'New alerts from the senders you chose appear here for you to check.'
          : 'Works with English alerts from Sri Lankan banks and mobile wallets.',
      children: [
        if (autoRead != null) ...[autoRead!, const SizedBox(height: 16)],
        FilledButton.icon(
          onPressed: onPaste,
          icon: const Icon(Icons.content_paste_go_rounded, size: 18),
          label: const Text('Paste from clipboard'),
        ),
        const SizedBox(height: 8),
        OutlinedButton.icon(
          onPressed: onType,
          icon: const Icon(Icons.edit_note_rounded, size: 20),
          label: const Text('Type or paste into a box'),
        ),
        const SizedBox(height: 20),
        const AppCard(
          padding: EdgeInsets.all(14),
          child: Column(
            children: [
              ImportPoint(
                Icons.copy_rounded,
                'Copy',
                'In your messaging app, press and hold the bank message and tap '
                    'Copy. Come back and tap Paste.',
              ),
              ImportPoint(
                Icons.ios_share_rounded,
                'Or share',
                'If your messaging app can share a message, choose "Finzo bank '
                    'message".',
                last: true,
              ),
            ],
          ),
        ),
      ],
    );
  }
}

class ImportDoneView extends StatelessWidget {
  final int count;
  final VoidCallback onDone;
  final VoidCallback onUndo;
  final VoidCallback onPaste;

  const ImportDoneView({
    super.key,
    required this.count,
    required this.onDone,
    required this.onUndo,
    required this.onPaste,
  });

  @override
  Widget build(BuildContext context) {
    return ImportPage(
      icon: Icons.check_circle_outline_rounded,
      iconColor: AppColors.income,
      title: count == 1 ? '1 transaction added' : '$count transactions added',
      message: 'You can find and edit them in your Transactions list.',
      children: [
        FilledButton(onPressed: onDone, child: const Text('Done')),
        const SizedBox(height: 8),
        OutlinedButton.icon(
          onPressed: onPaste,
          icon: const Icon(Icons.content_paste_go_rounded, size: 18),
          label: const Text('Paste another message'),
        ),
        const SizedBox(height: 8),
        TextButton(onPressed: onUndo, child: const Text('Undo')),
      ],
    );
  }
}

/// A centred icon, title and message above some actions.
class ImportPage extends StatelessWidget {
  final IconData icon;
  final Color? iconColor;
  final String title;
  final String message;
  final List<Widget> children;

  const ImportPage({
    super.key,
    required this.icon,
    required this.title,
    required this.message,
    required this.children,
    this.iconColor,
  });

  @override
  Widget build(BuildContext context) {
    final accent = iconColor ?? AppColors.primary;
    return ListView(
      padding: EdgeInsets.fromLTRB(
        20,
        28,
        20,
        24 + MediaQuery.paddingOf(context).bottom,
      ),
      children: [
        Center(
          child: AppIconTile(
            size: 64,
            color: accent.withValues(alpha: 0.14),
            child: Icon(icon, size: 30, color: accent),
          ),
        ),
        const SizedBox(height: 16),
        Text(
          title,
          textAlign: TextAlign.center,
          style: AppFonts.display(fontSize: 20, color: AppColors.textPrimary),
        ),
        const SizedBox(height: 8),
        Text(
          message,
          textAlign: TextAlign.center,
          style: AppFonts.body(
            fontSize: 13.5,
            color: AppColors.textSecondary,
            height: 1.45,
          ),
        ),
        const SizedBox(height: 20),
        ...children.map(
          (child) => SizedBox(width: double.infinity, child: child),
        ),
      ],
    );
  }
}

class ImportPoint extends StatelessWidget {
  final IconData icon;
  final String title;
  final String body;
  final bool last;

  const ImportPoint(
    this.icon,
    this.title,
    this.body, {
    super.key,
    this.last = false,
  });

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: EdgeInsets.only(bottom: last ? 0 : 14),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Icon(icon, size: 20, color: AppColors.primary),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  title,
                  style: AppFonts.body(
                    fontSize: 13.5,
                    fontWeight: FontWeight.w700,
                    color: AppColors.textPrimary,
                  ),
                ),
                const SizedBox(height: 2),
                Text(
                  body,
                  style: AppFonts.body(
                    fontSize: 12.5,
                    color: AppColors.textSecondary,
                    height: 1.4,
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _Note extends StatelessWidget {
  final String text;

  const _Note(this.text);

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: AppColors.brandSoft,
        borderRadius: BorderRadius.circular(AppRadius.button),
      ),
      child: Text(
        text,
        style: AppFonts.body(
          fontSize: 12.5,
          color: AppColors.onBrandSoft,
          height: 1.4,
        ),
      ),
    );
  }
}
