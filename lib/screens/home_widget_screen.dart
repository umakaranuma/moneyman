import 'package:flutter/material.dart';
import 'package:hive_flutter/hive_flutter.dart';

import '../features/home/presentation/widgets/widget_previews.dart';
import '../services/home_widget_service.dart';
import '../services/storage_service.dart';
import '../theme/app_theme.dart';
import '../widgets/ui_kit.dart';

/// Pick a widget design and add it to the home screen.
class HomeWidgetScreen extends StatefulWidget {
  const HomeWidgetScreen({super.key});

  @override
  State<HomeWidgetScreen> createState() => _HomeWidgetScreenState();
}

class _HomeWidgetScreenState extends State<HomeWidgetScreen>
    with WidgetsBindingObserver {
  Map<WidgetDesign, int> _placed = {};
  WidgetDesign? _asking;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    _loadPlaced();
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    // Back from the launcher: it may have added one.
    if (state == AppLifecycleState.resumed) _loadPlaced();
  }

  Future<void> _loadPlaced() async {
    final placed = await HomeWidgetService.placed();
    if (mounted) setState(() => _placed = placed);
  }

  Future<void> _add(WidgetDesign design) async {
    setState(() => _asking = design);
    final result = await HomeWidgetService.pin(design);
    if (!mounted) return;
    setState(() => _asking = null);
    // The launcher draws its own "Add to home screen" sheet. Only a phone
    // without one needs the steps.
    if (result != PinResult.requested) {
      await _showManualSteps();
    }
    await _loadPlaced();
    // Some launchers add it at once, without this app being left.
    await Future<void>.delayed(const Duration(seconds: 2));
    if (mounted) await _loadPlaced();
  }

  Future<void> _showManualSteps() {
    return showDialog<void>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Add it by hand'),
        content: const Text(
          '1. Press and hold an empty spot on your home screen.\n'
          '2. Tap Widgets and search for Finzo.\n'
          '3. Press and hold the design you want and drag it onto the screen.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context),
            child: const Text('Got it'),
          ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final body = AppFonts.body(
      fontSize: 13,
      height: 1.45,
      color: AppColors.textSecondary,
    );
    final passcodeOn = StorageService.getConfigPasscodeEnabled();

    return Scaffold(
      backgroundColor: AppColors.background,
      appBar: AppBar(title: const Text('Home screen widget')),
      body: !HomeWidgetService.isSupported
          ? Padding(
              padding: const EdgeInsets.all(24),
              child: Text(
                'Home screen widgets are available on Android.',
                style: body,
              ),
            )
          // Redraws the previews when figures, counts or the privacy switch change.
          : ValueListenableBuilder<Box>(
              valueListenable: StorageService.widgetSettingsListenable(),
              builder: (context, _, _) => ListView(
                padding: const EdgeInsets.fromLTRB(16, 16, 16, 32),
                children: [
                  Text(
                    'Choose a design and add it to your home screen. Widgets wear '
                    'the light or dark theme you pick in Finzo. The clock keeps '
                    'its own time. Money and counts refresh whenever you use '
                    'Finzo. Stretch a widget taller and it shows more, such as '
                    'your next payments.',
                    style: body,
                  ),
                  const SizedBox(height: 16),
                  _privacyCard(passcodeOn, body),
                  const SizedBox(height: 20),
                  for (final group in _groups) ...[
                    _groupTitle(group.title),
                    for (final design in group.designs) ...[
                      _designCard(design, body),
                      const SizedBox(height: 16),
                    ],
                  ],
                ],
              ),
            ),
    );
  }

  static final _groups = [
    (
      title: 'Wide · 4 × 2',
      designs: WidgetDesign.values.where((d) => d.size == '4 × 2').toList(),
    ),
    (
      title: 'Square · 2 × 2',
      designs: WidgetDesign.values.where((d) => d.isSquare).toList(),
    ),
    (
      title: 'Large · 4 × 3',
      designs: WidgetDesign.values.where((d) => d.size == '4 × 3').toList(),
    ),
  ];

  Widget _groupTitle(String title) {
    return Padding(
      padding: const EdgeInsets.only(left: 4, bottom: 10),
      child: Text(
        title.toUpperCase(),
        style: AppFonts.body(
          fontSize: 11,
          fontWeight: FontWeight.w700,
          letterSpacing: 0.8,
          color: AppColors.textSecondary,
        ),
      ),
    );
  }

  Widget _privacyCard(bool passcodeOn, TextStyle body) {
    final hidden = passcodeOn || StorageService.getWidgetHideAmounts();
    return AppCard(
      padding: const EdgeInsets.fromLTRB(16, 12, 8, 12),
      child: Row(
        children: [
          Icon(
            hidden ? Icons.visibility_off_rounded : Icons.visibility_rounded,
            size: 20,
            color: AppColors.textSecondary,
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  'Hide amounts',
                  style: AppFonts.body(
                    fontSize: 14,
                    fontWeight: FontWeight.w600,
                    color: AppColors.textPrimary,
                  ),
                ),
                const SizedBox(height: 2),
                Text(
                  passcodeOn
                      ? 'Always on while your passcode is on.'
                      : 'Show •••• instead of money on the home screen.',
                  style: body.copyWith(fontSize: 12),
                ),
              ],
            ),
          ),
          Switch(
            value: hidden,
            onChanged: passcodeOn
                ? null
                : (value) => StorageService.setWidgetHideAmounts(value),
          ),
        ],
      ),
    );
  }

  Widget _designCard(WidgetDesign design, TextStyle body) {
    final count = _placed[design] ?? 0;
    final asking = _asking == design;
    return AppCard(
      padding: const EdgeInsets.all(16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Text(
                design.name,
                style: AppFonts.body(
                  fontSize: 16,
                  fontWeight: FontWeight.w700,
                  color: AppColors.textPrimary,
                ),
              ),
              const SizedBox(width: 8),
              _Tag(design.size),
              const Spacer(),
              if (count > 0) _Tag('On home screen: $count', accent: true),
            ],
          ),
          const SizedBox(height: 4),
          Text(design.blurb, style: body),
          const SizedBox(height: 14),
          // The preview sits on a neutral backdrop, as it would on a wallpaper.
          Container(
            width: double.infinity,
            padding: const EdgeInsets.all(14),
            decoration: BoxDecoration(
              color: AppColors.fill,
              borderRadius: BorderRadius.circular(16),
            ),
            child: Align(
              alignment: design.isSquare
                  ? Alignment.centerLeft
                  : Alignment.center,
              child: WidgetPreview(
                design: design,
                data: HomeWidgetService.currentSnapshot(),
              ),
            ),
          ),
          const SizedBox(height: 14),
          SizedBox(
            width: double.infinity,
            child: FilledButton.icon(
              onPressed: _asking != null ? null : () => _add(design),
              icon: asking
                  ? const SizedBox(
                      width: 16,
                      height: 16,
                      child: CircularProgressIndicator(
                        strokeWidth: 2,
                        color: Colors.white,
                      ),
                    )
                  : const Icon(Icons.add_to_home_screen_rounded, size: 18),
              label: Text(
                count > 0 ? 'Add another to home screen' : 'Add to home screen',
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _Tag extends StatelessWidget {
  final String text;
  final bool accent;

  const _Tag(this.text, {this.accent = false});

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
      decoration: BoxDecoration(
        color: accent ? AppColors.brandSoft : AppColors.fill,
        borderRadius: BorderRadius.circular(8),
      ),
      child: Text(
        text,
        style: AppFonts.body(
          fontSize: 11,
          fontWeight: FontWeight.w600,
          color: accent ? AppColors.onBrandSoft : AppColors.textSecondary,
        ),
      ),
    );
  }
}
