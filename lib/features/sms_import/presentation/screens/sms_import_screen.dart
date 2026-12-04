import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:permission_handler/permission_handler.dart';

import '../../../../core/router/app_router.dart';
import '../../../../services/theme_service.dart';
import '../../../../theme/app_theme.dart';
import '../../../../widgets/ui_kit.dart';
import '../../data/sms_import_repository.dart';
import '../../domain/bank_message.dart';
import '../../domain/import_item.dart';
import '../../services/shared_message_inbox.dart';
import '../../services/sms_auto_read.dart';
import '../../services/sms_import_access.dart';
import '../sms_import_session.dart';
import '../widgets/auto_read_card.dart';
import '../widgets/edit_import_item_sheet.dart';
import '../widgets/import_intro_views.dart';
import '../widgets/import_item_card.dart';
import 'sms_auto_read_setup_screen.dart';

/// Brings bank messages into the user's records after they have checked them.
/// Messages are pasted or shared; builds that allow it can also read bank SMS if
/// the user turns that on.
class SmsImportScreen extends StatefulWidget {
  const SmsImportScreen({super.key});

  @override
  State<SmsImportScreen> createState() => _SmsImportScreenState();
}

class _SmsImportScreenState extends State<SmsImportScreen>
    with WidgetsBindingObserver {
  final _auto = SmsAutoRead.instance;
  final _session = SmsImportSession.instance;
  final _inbox = SharedMessageInbox.instance;
  final _access = SmsImportAccess.instance;
  SavedBatch? _justSaved;

  @override
  void initState() {
    super.initState();
    _inbox.attach(_takeShared);
    WidgetsBinding.instance.addObserver(this);
    WidgetsBinding.instance.addPostFrameCallback((_) {
      _takeShared();
      _auto.check();
    });
  }

  @override
  void dispose() {
    _inbox.detach(_takeShared);
    WidgetsBinding.instance.removeObserver(this);
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed) _auto.check();
  }

  /// Turns automatic reading on, or changes which senders are read.
  Future<void> _setUpAutoRead() async {
    final found = await Navigator.push<int>(
      context,
      MaterialPageRoute(builder: (_) => const SmsAutoReadSetupScreen()),
    );
    if (mounted && found != null) _sayFound(found);
  }

  Future<void> _checkNow() async {
    final found = await _auto.check();
    if (mounted && _auto.problem == null) _sayFound(found);
  }

  void _sayFound(int found) {
    setState(() => _justSaved = null);
    _say(switch (found) {
      0 => 'No new bank messages found.',
      1 => '1 new bank message to check.',
      _ => '$found new bank messages to check.',
    });
  }

  Future<void> _turnAutoReadOff() async {
    await _auto.turnOff();
    if (!mounted) return;
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(
        const SnackBar(
          content: Text('Automatic reading is off.'),
          action: SnackBarAction(
            label: 'Permissions',
            onPressed: openAppSettings,
          ),
          persist: false,
        ),
      );
  }

  void _takeShared() {
    if (!mounted || !_inbox.hasMessages) return;
    if (!_access.isAvailable) {
      _inbox.take(); // Not offered here, so not read either.
      return;
    }
    // Waits for the explanation to be accepted.
    if (!SmsImportRepository.introAccepted) {
      setState(() {});
      return;
    }
    _read(_inbox.take().join('\n\n'));
  }

  void _read(String text) {
    final summary = _session.addText(text);
    setState(() => _justSaved = null);
    if (summary.isNothing) {
      _say('No bank message found in that text.');
    } else if (summary.repeats > 0) {
      _say(
        summary.repeats == 1
            ? 'That message is already in the list.'
            : '${summary.repeats} messages are already in the list.',
      );
    }
  }

  Future<void> _paste() async {
    final data = await Clipboard.getData(Clipboard.kTextPlain);
    if (!mounted) return;
    final text = data?.text?.trim() ?? '';
    if (text.isEmpty) {
      _say('Your clipboard is empty. Copy a bank message first.');
      return;
    }
    _read(text);
  }

  Future<void> _type() async {
    final text = await showModalBottomSheet<String>(
      context: context,
      isScrollControlled: true,
      useSafeArea: true,
      builder: (context) => const _TextSheet(),
    );
    if (mounted && text != null && text.trim().isNotEmpty) _read(text);
  }

  Future<void> _edit(ImportItem item) async {
    final result = await showEditImportItemSheet(
      context,
      item: item,
      suggester: _session.suggester,
    );
    if (result == EditResult.done) _session.edited(item);
    if (result == EditResult.remove) _session.remove(item);
  }

  Future<void> _save() async {
    final batch = await _session.saveSelected();
    if (!mounted || batch.count == 0) return;
    if (_session.items.isEmpty) {
      setState(() => _justSaved = batch);
      return;
    }
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(
        SnackBar(
          content: Text(
            batch.count == 1
                ? '1 transaction added'
                : '${batch.count} transactions added',
          ),
          action: SnackBarAction(
            label: 'Undo',
            onPressed: () => _session.undo(batch),
          ),
          duration: const Duration(seconds: 6),
          persist: false,
        ),
      );
  }

  Future<void> _undo() async {
    final batch = _justSaved;
    if (batch == null) return;
    setState(() => _justSaved = null);
    await _session.undo(batch);
  }

  Future<void> _forgetMemory() async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Forget import memory?'),
        content: const Text(
          'Finzo will forget which messages you have added and your category '
          'and account choices for them. Your transactions stay.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: const Text('Cancel'),
          ),
          TextButton(
            onPressed: () => Navigator.pop(context, true),
            child: const Text('Forget'),
          ),
        ],
      ),
    );
    if (confirmed != true) return;
    await SmsImportRepository.clearMemory();
    _session.clear();
    if (mounted) _say('Import memory cleared.');
  }

  void _showPrivacy() {
    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      builder: (context) => const SafeArea(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            AppSheetHandle(),
            Padding(padding: EdgeInsets.all(16), child: ImportPrivacyCard()),
          ],
        ),
      ),
    );
  }

  void _say(String text) {
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(SnackBar(content: Text(text)));
  }

  void _leave() => Navigator.maybePop(context);

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: Listenable.merge([ThemeService(), _access, _session, _auto]),
      builder: (context, _) {
        final available = _access.isAvailable;
        final accepted = SmsImportRepository.introAccepted;
        final reviewing = available && accepted && !_session.isEmpty;

        return Scaffold(
          backgroundColor: AppColors.background,
          appBar: AppBar(
            title: const Text('Bank message import'),
            actions: [
              if (available && accepted)
                PopupMenuButton<String>(
                  tooltip: 'More options',
                  onSelected: (value) {
                    if (value == 'all') _session.selectAll(true);
                    if (value == 'none') _session.selectAll(false);
                    if (value == 'check') _checkNow();
                    if (value == 'senders') _setUpAutoRead();
                    if (value == 'off') _turnAutoReadOff();
                    if (value == 'privacy') _showPrivacy();
                    if (value == 'clear') _session.clear();
                    if (value == 'forget') _forgetMemory();
                  },
                  itemBuilder: (context) => [
                    if (reviewing) ...const [
                      PopupMenuItem(value: 'all', child: Text('Tick all')),
                      PopupMenuItem(value: 'none', child: Text('Untick all')),
                    ],
                    if (_auto.isOn) ...const [
                      PopupMenuItem(
                        value: 'check',
                        child: Text('Check for new messages'),
                      ),
                      PopupMenuItem(
                        value: 'senders',
                        child: Text('Choose senders'),
                      ),
                      PopupMenuItem(
                        value: 'off',
                        child: Text('Turn off automatic reading'),
                      ),
                    ],
                    const PopupMenuItem(
                      value: 'privacy',
                      child: Text('How your messages are used'),
                    ),
                    if (reviewing)
                      const PopupMenuItem(
                        value: 'clear',
                        child: Text('Clear this list'),
                      ),
                    const PopupMenuItem(
                      value: 'forget',
                      child: Text('Forget import memory'),
                    ),
                  ],
                ),
            ],
          ),
          body: _body(available, accepted),
          bottomNavigationBar: reviewing ? _actionBar() : null,
        );
      },
    );
  }

  Widget _body(bool available, bool accepted) {
    if (!available) {
      return ImportUnavailableView(
        onOpenConfiguration: context.goToConfiguration,
      );
    }
    if (!accepted) {
      return ImportIntroView(
        messageWaiting: _inbox.hasMessages,
        onContinue: () async {
          await SmsImportRepository.acceptIntro();
          if (!mounted) return;
          setState(() {});
          _takeShared();
        },
        onDecline: () {
          _inbox.take();
          _leave();
        },
      );
    }
    if (!_session.isEmpty) return _review();
    final saved = _justSaved;
    if (saved != null) {
      return ImportDoneView(
        count: saved.count,
        onDone: _leave,
        onUndo: _undo,
        onPaste: _paste,
      );
    }
    return ImportStartView(
      onPaste: _paste,
      onType: _type,
      // "No new bank messages" would be untrue if the inbox could not be read.
      autoReadOn: _auto.isOn && _auto.problem == null,
      autoRead: _auto.isSupported
          ? AutoReadCard(
              auto: _auto,
              onSetUp: _setUpAutoRead,
              onCheck: _checkNow,
              onTurnOff: _turnAutoReadOff,
            )
          : null,
    );
  }

  Widget _review() {
    final items = _session.items;
    final skipped = _session.skipped;
    return ListView(
      padding: const EdgeInsets.fromLTRB(16, 14, 16, 16),
      children: [
        Text(
          items.isEmpty
              ? 'Nothing to add from that text'
              : '${items.length} found · ${_session.ready.length} ready to add',
          style: AppFonts.display(fontSize: 16, color: AppColors.textPrimary),
        ),
        const SizedBox(height: 4),
        Text(
          items.isEmpty
              ? 'The reasons are below. Try copying the whole bank message.'
              : 'Tap an entry to check or change it. Nothing is saved until '
                    'you tap Add.',
          style: AppFonts.body(fontSize: 12.5, color: AppColors.textSecondary),
        ),
        if (_auto.isOn && _auto.problem != null) ...[
          const SizedBox(height: 12),
          AutoReadCard(
            auto: _auto,
            onSetUp: _setUpAutoRead,
            onCheck: _checkNow,
            onTurnOff: _turnAutoReadOff,
          ),
        ],
        const SizedBox(height: 12),
        for (final item in items)
          ImportItemCard(
            key: ObjectKey(item),
            item: item,
            onTap: () => _edit(item),
            onSelected: (value) => _session.select(item, value),
          ),
        if (skipped.isNotEmpty) _skippedCard(skipped),
      ],
    );
  }

  Widget _skippedCard(List<ParseOutcome> skipped) {
    return AppCard(
      padding: const EdgeInsets.all(14),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            'Left out (${skipped.length})',
            style: AppFonts.body(
              fontSize: 13.5,
              fontWeight: FontWeight.w700,
              color: AppColors.textPrimary,
            ),
          ),
          for (final outcome in skipped) ...[
            const SizedBox(height: 10),
            Text(
              outcome.skipReason!.label,
              style: AppFonts.body(
                fontSize: 12.5,
                fontWeight: FontWeight.w600,
                color: AppColors.textSecondary,
              ),
            ),
            if (outcome.rawText.isNotEmpty)
              Text(
                outcome.rawText,
                maxLines: 2,
                overflow: TextOverflow.ellipsis,
                style: AppFonts.body(fontSize: 12, color: AppColors.textMuted),
              ),
          ],
          const SizedBox(height: 6),
          TextButton.icon(
            onPressed: () => context.goToAddTransaction(),
            style: TextButton.styleFrom(padding: EdgeInsets.zero),
            icon: const Icon(Icons.add_rounded, size: 18),
            label: const Text('Add a transaction by hand'),
          ),
        ],
      ),
    );
  }

  Widget _actionBar() {
    final count = _session.ready.length;
    return Container(
      decoration: BoxDecoration(
        color: AppColors.surface,
        border: Border(top: BorderSide(color: AppColors.outline)),
      ),
      child: SafeArea(
        top: false,
        child: Padding(
          padding: const EdgeInsets.fromLTRB(16, 10, 16, 10),
          child: Row(
            children: [
              OutlinedButton.icon(
                onPressed: _paste,
                icon: const Icon(Icons.content_paste_go_rounded, size: 18),
                label: const Text('Paste more'),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: FilledButton(
                  onPressed: count == 0 || _session.isSaving ? null : _save,
                  child: Text(count == 0 ? 'Add' : 'Add $count'),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _TextSheet extends StatefulWidget {
  const _TextSheet();

  @override
  State<_TextSheet> createState() => _TextSheetState();
}

class _TextSheetState extends State<_TextSheet> {
  final _controller = TextEditingController();

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: EdgeInsets.fromLTRB(
        16,
        0,
        16,
        12 +
            MediaQuery.viewInsetsOf(context).bottom +
            MediaQuery.paddingOf(context).bottom,
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          const Center(child: AppSheetHandle()),
          const SizedBox(height: 8),
          Text(
            'Bank message',
            style: AppFonts.display(fontSize: 17, color: AppColors.textPrimary),
          ),
          const SizedBox(height: 10),
          TextField(
            controller: _controller,
            autofocus: true,
            minLines: 4,
            maxLines: 8,
            keyboardType: TextInputType.multiline,
            // Keeps account details out of the keyboard's learned words.
            enableSuggestions: false,
            autocorrect: false,
            decoration: const InputDecoration(
              hintText:
                  'Paste one or more messages. Leave a blank line between them.',
              hintMaxLines: 3,
            ),
          ),
          const SizedBox(height: 12),
          FilledButton(
            onPressed: () => Navigator.pop(context, _controller.text),
            child: const Text('Read message'),
          ),
        ],
      ),
    );
  }
}
