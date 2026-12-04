import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';
import '../features/sms_import/services/sms_auto_read.dart';
import '../theme/app_theme.dart';

/// How bank messages reach Finzo. Only builds made to read SMS say that it can.
const _bankMessageAccess = kSmsReadingBuild
    ? '• You can paste a message (the clipboard is read only when you tap Paste), type it in, or share it to "Finzo bank message".\n'
          '• You can also turn on automatic reading. It is off until you do. Finzo explains it first, then Android asks you to allow SMS access.\n'
          '• When it is on, Finzo reads the names of company senders in your inbox, so that you can choose from them, and the messages from the senders you tick. It checks the messages of recent weeks when you open Finzo, and the messages of an older month when you open that month, up to 12 months back. It reads only while you are using Finzo, never in the background. The SMS permission in Android covers the whole inbox, but Finzo does not read messages from phone numbers or from senders you have not ticked.\n'
          '• You can turn it off on the import screen and remove the permission in Android settings. Finzo does not send SMS and does not read your notifications.\n'
    : '• Finzo has no SMS permission. It cannot open your inbox or read your notifications.\n'
          '• It receives a message only when you tap Paste, type it in, or share it to "Finzo bank message". The clipboard is read only when you tap Paste.\n';

const _bankMessageMemory = kSmsReadingBuild
    ? ' With automatic reading it also keeps the senders you chose and a coded fingerprint of each message you remove from the list.'
    : '';

const _permissionsAsked = kSmsReadingBuild
    ? 'It asks for permission to read SMS only if you turn on automatic reading of bank messages. It does not ask for contacts or call log access.'
    : 'It does not ask for SMS, contacts or call log access.';

class PrivacyPolicyScreen extends StatelessWidget {
  const PrivacyPolicyScreen({super.key});

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: AppColors.background,
      appBar: AppBar(
        backgroundColor: AppColors.background,
        leading: GestureDetector(
          onTap: () => Navigator.pop(context),
          child: Container(
            margin: const EdgeInsets.all(8),
            decoration: BoxDecoration(color: AppColors.surface, borderRadius: BorderRadius.circular(12), border: Border.all(color: AppColors.outline),),
            child: Icon(
              Icons.arrow_back_rounded,
              color: AppColors.textPrimary,
            ),
          ),
        ),
        title: Text(
          'Privacy Policy',
          style: GoogleFonts.inter(
            color: AppColors.textPrimary,
            fontSize: 20,
            fontWeight: FontWeight.w600,
          ),
        ),
      ),
      body: CustomScrollView(
        slivers: [
          SliverPadding(
            padding: const EdgeInsets.all(16),
            sliver: SliverList(
              delegate: SliverChildListDelegate([
                _buildSection(
                  'Introduction',
                  'This Privacy Policy explains what Finzo, a money manager app published by Fynux, does with your information.',
                ),
                const SizedBox(height: 24),
                _buildSection(
                  'What You Enter Stays On Your Phone',
                  'Finzo has no user accounts, and we run no server that receives your records. These are stored on your device:\n'
                      '\n'
                      '• Transactions (amounts, categories, dates, notes and attached photos)\n'
                      '• Accounts, budgets and categories\n'
                      '• Memos, todos and reminders\n'
                      '• Subscription and package details\n'
                      '• App settings\n'
                      '\n'
                      'We cannot see this information.',
                ),
                const SizedBox(height: 24),
                _buildSection(
                  'Bank Message Import (Sri Lanka)',
                  'This optional feature turns bank and mobile wallet alerts into transactions.\n'
                      '\n'
                      '$_bankMessageAccess'
                      '• Messages are read on your phone. They are not uploaded, shared or used for advertising.\n'
                      '• Messages recognised as one-time codes are left out.\n'
                      '• Nothing becomes a transaction until you check it and tap Add.\n'
                      '• A saved entry holds the details you confirm, which can include a reference number. The message text is kept only if you turn on "Keep the message text".\n'
                      '• To avoid double entries and improve suggestions, Finzo keeps on your phone a coded fingerprint of each saved message, the category you chose for a shop or payee, and the account type you chose for the last digits of an account number.$_bankMessageMemory "Forget import memory" on the import screen erases what it has learned.\n'
                      '• Messages waiting for review are held in memory and dropped when the app closes.\n'
                      '\n'
                      'To decide whether to offer the feature, Finzo checks on your phone the country of your SIM and mobile network, your phone\'s region setting and your main currency. This needs no permission and is not sent anywhere.',
                ),
                const SizedBox(height: 24),
                _buildSection(
                  'Advertising',
                  'Finzo shows ads using Google AdMob. Google\'s advertising software collects and shares information from your device, such as the advertising ID, IP address (which indicates your approximate location), device details, how you interact with ads and diagnostic data. It is used to show and measure ads and to prevent fraud.\n'
                      '\n'
                      'Finzo does not give your financial records or bank messages to AdMob.\n'
                      '\n'
                      'Where the law requires it, for example in the European Economic Area, the United Kingdom and Switzerland, Finzo asks for your choice before showing ads. You can change it later under More, "Ad privacy choices".\n'
                      '\n'
                      'You can choose to watch a video ad to remove ads for 24 hours. It plays only if you ask for it.\n'
                      '\n'
                      'You can reset or delete your advertising ID in your Android settings. How Google uses this data: https://policies.google.com/technologies/partner-sites',
                ),
                const SizedBox(height: 24),
                _buildSection(
                  'Other Times Information Leaves Your Phone',
                  '• Fonts are downloaded from Google Fonts when needed, which shows Google your IP address.\n'
                      '• Opening a link, such as a store page or a billing page, hands it to your browser or another app.\n'
                      '• Feedback is sent through your email app or the app you choose to share it with. We receive what you send and use it to reply and to improve Finzo.\n'
                      '• Backups and exported files are created when you ask. They are not encrypted by Finzo, so take care where you keep or send them.\n'
                      '• If backup is turned on in your Android settings, Android may copy app data to your Google account.',
                ),
                const SizedBox(height: 24),
                _buildSection(
                  'Permissions',
                  'Finzo asks for notification and alarm permissions for reminders, and may use storage, camera or photo access when you export files or attach a picture. $_permissionsAsked',
                ),
                const SizedBox(height: 24),
                _buildSection(
                  'Keeping And Deleting Your Data',
                  'Your records stay on your phone until you delete them, clear Finzo\'s storage in Android settings, or uninstall the app. Files you exported and copies held by Android backup are separate and must be deleted where they are kept. Delete feedback you sent us by writing to the email address below.',
                ),
                const SizedBox(height: 24),
                _buildSection(
                  'Data Security',
                  'Records are kept in the app\'s private storage, and you can lock Finzo with a passcode. Finzo does not add its own encryption to the stored data, and no method of storage or transmission is completely secure.',
                ),
                const SizedBox(height: 24),
                _buildSection(
                  'Children\'s Privacy',
                  'Our service is not intended for children under the age of 13. We do not knowingly collect personal information from children under 13.',
                ),
                const SizedBox(height: 24),
                _buildSection(
                  'Changes to This Privacy Policy',
                  'We may update this Privacy Policy. We will post the new version on this page and change the "Last updated" date.',
                ),
                const SizedBox(height: 24),
                _buildSection(
                  'Contact Us',
                  'If you have any questions about this Privacy Policy, please contact us at:\n'
                      '\n'
                      'Email: fynux.bussiness@gmail.com\n'
                      'Or through the Feedback section in the app.',
                ),
                const SizedBox(height: 24),
                Container(
                  padding: const EdgeInsets.all(16),
                  decoration: BoxDecoration(color: AppColors.surface, borderRadius: BorderRadius.circular(12), border: Border.all(
                      color: AppColors.surfaceVariant,
                      width: 1,
                    ),),
                  child: Text(
                    'Last updated: 4 December 2026',
                    style: GoogleFonts.inter(
                      color: AppColors.textMuted,
                      fontSize: 12,
                      fontStyle: FontStyle.italic,
                    ),
                  ),
                ),
                const SizedBox(height: 100),
              ]),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildSection(String title, String content) {
    return Container(
      padding: const EdgeInsets.all(20),
      decoration: BoxDecoration(color: AppColors.surface, borderRadius: BorderRadius.circular(14), border: Border.all(color: AppColors.surfaceVariant, width: 1),),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            title,
            style: GoogleFonts.inter(
              color: AppColors.textPrimary,
              fontSize: 18,
              fontWeight: FontWeight.w700,
            ),
          ),
          const SizedBox(height: 12),
          Text(
            content,
            style: GoogleFonts.inter(
              color: AppColors.textSecondary,
              fontSize: 14,
              height: 1.6,
            ),
          ),
        ],
      ),
    );
  }
}
