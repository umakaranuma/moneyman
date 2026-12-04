import 'package:flutter/material.dart';
import 'package:permission_handler/permission_handler.dart';

import '../../../../screens/privacy_policy_screen.dart';
import '../../../../theme/app_theme.dart';
import '../../../../widgets/ui_kit.dart';
import '../../data/sms_import_repository.dart';
import '../../domain/sms_senders.dart';
import '../../services/sms_auto_read.dart';
import '../widgets/import_intro_views.dart';

/// Turns automatic reading on, or changes its senders: what will be read and
/// why, then Android's permission, then the choice of senders. Pops with the
/// number of new alerts found, or null if the user backed out.
class SmsAutoReadSetupScreen extends StatefulWidget {
  const SmsAutoReadSetupScreen({super.key});

  @override
  State<SmsAutoReadSetupScreen> createState() => _SmsAutoReadSetupScreenState();
}

enum _Step { explain, refused, senders }

class _SmsAutoReadSetupScreenState extends State<SmsAutoReadSetupScreen>
    with WidgetsBindingObserver {
  final _auto = SmsAutoRead.instance;
  var _step = _Step.explain;
  var _blocked = false;
  var _busy = false;
  var _failed = false;
  List<SmsSender>? _senders;
  final _chosen = <String>{};

  /// What is listed straight away; older months are opened from the month bar.
  static const _recent = Duration(days: 30);

  /// True when reading is already on and only the senders are being changed.
  late final bool _editing = _auto.isOn;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    if (_editing) _resumeIfAllowed();
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    // The user may be back from allowing access in Android settings.
    if (state == AppLifecycleState.resumed && _step == _Step.refused) {
      _resumeIfAllowed();
    }
  }

  Future<void> _resumeIfAllowed() async {
    final allowed = await _auto.source.hasPermission();
    if (!mounted) return;
    if (allowed) {
      await _loadSenders();
    } else if (_editing) {
      // Access was taken away in Android settings since reading was turned on.
      setState(() => _step = _Step.refused);
    }
  }

  /// Runs only from a button the user taps after reading the explanation.
  Future<void> _askPermission() async {
    setState(() => _busy = true);
    final result = await _auto.source.requestPermission();
    if (!mounted) return;
    if (result == SmsPermissionResult.granted) {
      await _loadSenders();
    } else {
      setState(() {
        _busy = false;
        _blocked = result == SmsPermissionResult.blocked;
        _step = _Step.refused;
      });
    }
  }

  Future<void> _loadSenders() async {
    setState(() {
      _step = _Step.senders;
      _senders = null;
      _failed = false;
      _busy = false;
    });
    try {
      final found = await _auto.findSenders();
      if (!mounted) return;
      final before = SmsImportRepository.senders.toSet();
      setState(() {
        _senders = found;
        _chosen
          ..clear()
          ..addAll(
            found
                .where(
                  (s) => _editing ? before.contains(s.address) : s.bank != null,
                )
                .map((s) => s.address),
          );
      });
    } catch (_) {
      if (mounted) setState(() => _failed = true);
    }
  }

  Future<void> _start() async {
    setState(() => _busy = true);
    final found = await _auto.turnOn(_chosen.toList(), _recent);
    if (mounted) Navigator.pop(context, found);
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: AppColors.background,
      appBar: AppBar(
        title: Text(_editing ? 'Bank senders' : 'Automatic reading'),
      ),
      body: switch (_step) {
        _Step.explain => _explain(),
        _Step.refused => _refused(),
        _Step.senders => _chooser(),
      },
      bottomNavigationBar: _step == _Step.senders && (_senders ?? []).isNotEmpty
          ? _startBar()
          : null,
    );
  }

  Widget _explain() {
    if (_editing) return const Center(child: CircularProgressIndicator());
    return ImportPage(
      icon: Icons.sms_outlined,
      title: 'Let Finzo read your bank SMS?',
      message:
          'Finzo can list transactions from your bank alerts, ready for you to '
          'check and add.',
      children: [
        const AppCard(
          padding: EdgeInsets.all(14),
          child: Column(
            children: [
              ImportPoint(
                Icons.mark_chat_read_outlined,
                'What is read',
                'The names of company senders in your inbox, and messages from '
                    'the senders you tick. They include amounts, account digits '
                    'and balances.',
              ),
              ImportPoint(
                Icons.schedule_rounded,
                'When',
                'Recent messages when you open Finzo, and an older month when '
                    'you open it, up to 12 months back. Not in the background.',
              ),
              ImportPoint(
                Icons.phone_android_rounded,
                'Stays on this phone',
                'SMS are not uploaded, shared or used for advertising.',
              ),
              ImportPoint(
                Icons.fact_check_outlined,
                'You stay in control',
                'Nothing is saved until you add it. You can turn this off at any '
                    'time.',
                last: true,
              ),
            ],
          ),
        ),
        const SizedBox(height: 12),
        Text(
          'Android will ask for access to SMS. That permission covers your whole '
          'inbox; Finzo reads only what is described above.',
          style: AppFonts.body(fontSize: 12.5, color: AppColors.textSecondary),
        ),
        TextButton(
          onPressed: () => Navigator.push(
            context,
            MaterialPageRoute<void>(
              builder: (_) => const PrivacyPolicyScreen(),
            ),
          ),
          child: const Text('Privacy Policy'),
        ),
        FilledButton(
          onPressed: _busy ? null : _askPermission,
          child: const Text('Agree and continue'),
        ),
        const SizedBox(height: 8),
        OutlinedButton(
          onPressed: () => Navigator.pop(context),
          child: const Text('Not now'),
        ),
      ],
    );
  }

  Widget _refused() {
    return ImportPage(
      icon: Icons.lock_outline_rounded,
      title: 'SMS access is off',
      message: _blocked
          ? 'Android will not ask again. You can allow SMS under Permissions in '
                'the app settings.'
          : 'Without it Finzo cannot read bank SMS. Pasting and sharing '
                'messages still work.',
      children: [
        FilledButton(
          onPressed: _blocked ? openAppSettings : _askPermission,
          child: Text(_blocked ? 'Open app settings' : 'Ask again'),
        ),
        const SizedBox(height: 8),
        OutlinedButton(
          onPressed: () => Navigator.pop(context),
          child: const Text('Not now'),
        ),
      ],
    );
  }

  Widget _chooser() {
    final senders = _senders;
    if (_failed) {
      return ImportPage(
        icon: Icons.error_outline_rounded,
        title: 'Could not read the inbox',
        message: 'Nothing was changed.',
        children: [
          FilledButton(onPressed: _loadSenders, child: const Text('Try again')),
        ],
      );
    }
    if (senders == null) {
      return const Center(child: CircularProgressIndicator());
    }
    if (senders.isEmpty) {
      return ImportPage(
        icon: Icons.inbox_outlined,
        title: 'No company senders found',
        message:
            'There is no SMS from a named sender in the last 12 months. Phone '
            'numbers are never listed.',
        children: [
          FilledButton(
            onPressed: () => Navigator.pop(context),
            child: const Text('Back'),
          ),
        ],
      );
    }
    return ListView(
      padding: const EdgeInsets.fromLTRB(16, 14, 16, 16),
      children: [
        Text(
          'Tick your banks and wallets',
          style: AppFonts.display(fontSize: 16, color: AppColors.textPrimary),
        ),
        const SizedBox(height: 4),
        Text(
          'Only messages from ticked senders are read. Banks Finzo recognises '
          'are ticked for you.',
          style: AppFonts.body(fontSize: 12.5, color: AppColors.textSecondary),
        ),
        const SizedBox(height: 12),
        for (final sender in senders) _senderTile(sender),
        const SizedBox(height: 4),
        Text(
          'Finzo lists the last 30 days now. You can open older months, up to 12 '
          'months back, from the month bar.',
          style: AppFonts.body(fontSize: 12.5, color: AppColors.textSecondary),
        ),
      ],
    );
  }

  Widget _senderTile(SmsSender sender) {
    final on = _chosen.contains(sender.address);
    return Padding(
      padding: const EdgeInsets.only(bottom: 8),
      child: Material(
        color: AppColors.surface,
        clipBehavior: Clip.antiAlias,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(AppRadius.card),
          side: BorderSide(
            color: on
                ? AppColors.primary.withValues(alpha: 0.55)
                : AppColors.outline,
          ),
        ),
        child: CheckboxListTile(
          value: on,
          checkboxShape: const CircleBorder(),
          secondary: AppIconTile(
            color:
                (sender.bank == null ? AppColors.textMuted : AppColors.primary)
                    .withValues(alpha: 0.14),
            child: Icon(
              sender.bank == null
                  ? Icons.sms_outlined
                  : Icons.account_balance_rounded,
              size: 19,
              color: sender.bank == null
                  ? AppColors.textSecondary
                  : AppColors.primary,
            ),
          ),
          title: Text(
            sender.address,
            style: AppFonts.body(
              fontSize: 14,
              fontWeight: FontWeight.w700,
              color: AppColors.textPrimary,
            ),
          ),
          subtitle: Text(
            [
              ?sender.bank,
              sender.count == 1 ? '1 message' : '${sender.count} messages',
            ].join(' · '),
            style: AppFonts.body(fontSize: 12, color: AppColors.textSecondary),
          ),
          onChanged: (value) => setState(
            () => value!
                ? _chosen.add(sender.address)
                : _chosen.remove(sender.address),
          ),
        ),
      ),
    );
  }

  Widget _startBar() {
    return SafeArea(
      child: Padding(
        padding: const EdgeInsets.fromLTRB(16, 8, 16, 10),
        child: FilledButton(
          onPressed: _chosen.isEmpty || _busy ? null : _start,
          child: Text(_editing ? 'Save and read' : 'Start reading'),
        ),
      ),
    );
  }
}
