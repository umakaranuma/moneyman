import 'dart:async';

import 'package:flutter/material.dart';
import 'package:intl/intl.dart';

import '../../../../services/home_widget_service.dart';
import '../../../../theme/app_theme.dart';

/// The widget colours. The same two palettes as the Android layouts, which
/// wear the app's light or dark theme (not the phone's).
class _Palette {
  final Color bg, stroke, surface, text, muted, accent, accentSoft;
  final Color income, incomeSoft, expense;
  final Color heroA, heroB;

  const _Palette({
    required this.bg,
    required this.stroke,
    required this.surface,
    required this.text,
    required this.muted,
    required this.accent,
    required this.accentSoft,
    required this.income,
    required this.incomeSoft,
    required this.expense,
    required this.heroA,
    required this.heroB,
  });

  static const day = _Palette(
    bg: Color(0xFFFFFFFF),
    stroke: Color(0xFFE2E8F0),
    surface: Color(0xFFF1F5F9),
    text: Color(0xFF0F172A),
    muted: Color(0xFF64748B),
    accent: Color(0xFFEA580C),
    accentSoft: Color(0xFFFFEDD5),
    income: Color(0xFF059669),
    incomeSoft: Color(0xFFD1FAE5),
    expense: Color(0xFFDC2626),
    heroA: Color(0xFFFB923C),
    heroB: Color(0xFFEA580C),
  );

  static const night = _Palette(
    bg: Color(0xFF121826),
    stroke: Color(0xFF263248),
    surface: Color(0xFF1B2438),
    text: Color(0xFFF8FAFC),
    muted: Color(0xFF94A3B8),
    accent: Color(0xFFF97316),
    accentSoft: Color(0xFF431407),
    income: Color(0xFF34D399),
    incomeSoft: Color(0xFF064E3B),
    expense: Color(0xFFFB7185),
    heroA: Color(0xFFEA580C),
    heroB: Color(0xFF9A3412),
  );
}

/// A drawing of one widget design with the person's own figures, kept the same
/// as the Android layouts.
class WidgetPreview extends StatefulWidget {
  final WidgetDesign design;
  final Map<String, String> data;

  const WidgetPreview({super.key, required this.design, required this.data});

  @override
  State<WidgetPreview> createState() => _WidgetPreviewState();
}

class _WidgetPreviewState extends State<WidgetPreview> {
  Timer? _tick;
  DateTime _now = DateTime.now();

  @override
  void initState() {
    super.initState();
    _tick = Timer.periodic(const Duration(seconds: 15), (_) {
      if (mounted) setState(() => _now = DateTime.now());
    });
  }

  @override
  void dispose() {
    _tick?.cancel();
    super.dispose();
  }

  String _d(String key, [String fallback = '']) {
    final value = widget.data[key];
    return value == null || value.isEmpty ? fallback : value;
  }

  @override
  Widget build(BuildContext context) {
    // The same choice the widgets on the home screen are drawn with.
    final p = widget.data['dark'] == '0' ? _Palette.day : _Palette.night;
    final use24 = MediaQuery.alwaysUse24HourFormatOf(context);
    final time = DateFormat(use24 ? 'HH:mm' : 'h:mm').format(_now);
    final suffix = use24 ? '' : DateFormat('a').format(_now);

    return switch (widget.design) {
      WidgetDesign.overview => _overview(p, time, suffix),
      WidgetDesign.payments => _payments(p, time, suffix),
      WidgetDesign.cashflow => _cashflow(p, time, suffix),
      WidgetDesign.clock => _clockDesign(p, time, suffix),
      WidgetDesign.balance => _balance(p, time),
      WidgetDesign.ring => _ring(p),
      WidgetDesign.next => _next(p),
      WidgetDesign.today => _today(p),
      WidgetDesign.dashboard => _dashboard(p, time, suffix),
    };
  }

  TextStyle _t(
    double size,
    Color color, {
    FontWeight weight = FontWeight.w400,
    double? height,
  }) => AppFonts.body(
    fontSize: size,
    color: color,
    fontWeight: weight,
    height: height ?? 1.15,
  );

  Widget _frame(
    _Palette p,
    double height,
    Widget child, {
    double? width,
    double padding = 14,
  }) {
    return Container(
      width: width,
      height: height,
      padding: EdgeInsets.all(padding),
      decoration: BoxDecoration(
        color: p.bg,
        borderRadius: BorderRadius.circular(24),
        border: Border.all(color: p.stroke),
      ),
      child: child,
    );
  }

  Widget _clock(_Palette p, String time, String suffix, double size) {
    return Row(
      crossAxisAlignment: CrossAxisAlignment.end,
      mainAxisSize: MainAxisSize.min,
      children: [
        Text(time, style: _t(size, p.text, weight: FontWeight.w300, height: 1)),
        if (suffix.isNotEmpty)
          Padding(
            padding: const EdgeInsets.only(left: 3, bottom: 4),
            child: Text(
              suffix,
              style: _t(11, p.muted, weight: FontWeight.w600, height: 1),
            ),
          ),
      ],
    );
  }

  /// A small circle holding an icon, as on the count tiles.
  Widget _badgeIcon(IconData icon, Color color, Color soft, double size) {
    return Container(
      width: size,
      height: size,
      decoration: BoxDecoration(color: soft, shape: BoxShape.circle),
      child: Icon(icon, size: size * 0.58, color: color),
    );
  }

  Widget _counts(_Palette p) {
    Widget tile(IconData icon, Color color, Color soft, String key, String caption) {
      final value = _d(key, '—');
      return Expanded(
        child: Container(
          padding: const EdgeInsets.all(6),
          decoration: BoxDecoration(
            color: p.surface,
            borderRadius: BorderRadius.circular(14),
          ),
          child: Row(
            children: [
              _badgeIcon(icon, color, soft, 24),
              const SizedBox(width: 7),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      value,
                      style: _t(
                        15,
                        value == '0' ? p.muted : p.text,
                        weight: FontWeight.w700,
                        height: 1.1,
                      ),
                    ),
                    Text(
                      caption,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: _t(10, p.muted, height: 1.1),
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
      );
    }

    return Row(
      children: [
        tile(Icons.autorenew_rounded, p.accent, p.accentSoft, 'payments', 'Payments'),
        const SizedBox(width: 6),
        tile(Icons.check_circle_rounded, p.income, p.incomeSoft, 'tasks', 'Tasks'),
        const SizedBox(width: 6),
        tile(
          Icons.notifications_rounded,
          p.accent,
          p.accentSoft,
          'reminders',
          'Reminders',
        ),
      ],
    );
  }

  /// The attention count, a pill with a bell. Nothing when nothing waits.
  Widget _pill(_Palette p) {
    final waiting = _d('attention', '0');
    if (waiting == '0') return const SizedBox.shrink();
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 3),
      decoration: BoxDecoration(
        color: p.accentSoft,
        borderRadius: BorderRadius.circular(12),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(Icons.notifications_rounded, size: 12, color: p.accent),
          const SizedBox(width: 3),
          Text(
            waiting,
            style: _t(11, p.accent, weight: FontWeight.w700, height: 1),
          ),
        ],
      ),
    );
  }

  Widget _bar(_Palette p, {bool light = false, Color? labelColor}) {
    final pct = (int.tryParse(_d('pct', '0')) ?? 0).clamp(0, 100) / 100;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        ClipRRect(
          borderRadius: BorderRadius.circular(3),
          child: LinearProgressIndicator(
            value: pct,
            minHeight: 6,
            backgroundColor: light
                ? Colors.white.withValues(alpha: 0.25)
                : p.stroke,
            valueColor: AlwaysStoppedAnimation(light ? Colors.white : p.accent),
          ),
        ),
        const SizedBox(height: 3),
        Text(
          _d('pctLabel'),
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
          style: _t(10, labelColor ?? p.muted, height: 1.1),
        ),
      ],
    );
  }

  /// The next payments, as the widget lists them once it is tall enough.
  List<Widget> _coming(
    _Palette p,
    int rows, {
    bool title = true,
    double top = 10,
  }) {
    final list = <Widget>[
      SizedBox(height: top),
      if (title)
        Text(
          'COMING UP',
          style: _t(10, p.muted, weight: FontWeight.w700, height: 1),
        ),
    ];
    var shown = 0;
    for (var n = 1; n <= rows; n++) {
      final name = _d('up${n}_name');
      if (name.isEmpty) continue;
      shown++;
      list.add(
        Padding(
          padding: EdgeInsets.only(top: shown == 1 && !title ? 0 : 5),
          child: Row(
            children: [
              Container(
                width: 52,
                padding: const EdgeInsets.symmetric(vertical: 3),
                alignment: Alignment.center,
                decoration: BoxDecoration(
                  color: p.accentSoft,
                  borderRadius: BorderRadius.circular(8),
                ),
                child: Text(
                  _d('up${n}_date'),
                  style: _t(11, p.accent, weight: FontWeight.w700, height: 1),
                ),
              ),
              const SizedBox(width: 8),
              Expanded(
                child: Text(
                  name,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: _t(12, p.text),
                ),
              ),
              const SizedBox(width: 8),
              Text(
                _d('up${n}_amount'),
                maxLines: 1,
                style: _t(12, p.text, weight: FontWeight.w700),
              ),
            ],
          ),
        ),
      );
    }
    if (shown == 0) {
      list.add(
        Padding(
          padding: const EdgeInsets.only(top: 6),
          child: Text(_d('upEmpty'), style: _t(12, p.muted)),
        ),
      );
    }
    return list;
  }

  Widget _overview(_Palette p, String time, String suffix) {
    return _frame(
      p,
      226,
      Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    _clock(p, time, suffix, 34),
                    const SizedBox(height: 2),
                    Text(
                      DateFormat('EEE, d MMM').format(_now),
                      style: _t(12, p.muted),
                    ),
                  ],
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.end,
                  children: [
                    Text(
                      _d('spentLabel', 'Spent this month'),
                      maxLines: 1,
                      style: _t(11, p.muted),
                    ),
                    FittedBox(
                      fit: BoxFit.scaleDown,
                      child: Text(
                        _d('spent', '—'),
                        style: _t(22, p.text, weight: FontWeight.w700),
                      ),
                    ),
                    const SizedBox(height: 5),
                    _bar(p),
                  ],
                ),
              ),
            ],
          ),
          const Spacer(),
          _counts(p),
          ..._coming(p, 2),
        ],
      ),
    );
  }

  Widget _payments(_Palette p, String time, String suffix) {
    final due = _d('payments', '0');
    return _frame(
      p,
      196,
      Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      'Coming up',
                      style: _t(14, p.text, weight: FontWeight.w700),
                    ),
                    const SizedBox(height: 1),
                    Text(
                      due == '0' ? 'Nothing due this week' : '$due due this week',
                      maxLines: 1,
                      style: _t(11, p.muted),
                    ),
                  ],
                ),
              ),
              Column(
                crossAxisAlignment: CrossAxisAlignment.end,
                children: [
                  _clock(p, time, suffix, 20),
                  const SizedBox(height: 1),
                  Text(
                    DateFormat('EEE, d MMM').format(_now),
                    style: _t(11, p.muted),
                  ),
                ],
              ),
            ],
          ),
          ..._coming(p, 4, title: false, top: 6),
        ],
      ),
    );
  }

  Widget _flow(_Palette p, String caption, String barKey, String amountKey, Color color) {
    final value = (int.tryParse(_d(barKey, '0')) ?? 0).clamp(0, 100) / 100;
    return Padding(
      padding: const EdgeInsets.only(top: 7),
      child: Row(
        children: [
          SizedBox(width: 46, child: Text(caption, style: _t(11, p.muted))),
          Expanded(
            child: ClipRRect(
              borderRadius: BorderRadius.circular(4),
              child: LinearProgressIndicator(
                value: value,
                minHeight: 8,
                backgroundColor: p.stroke,
                valueColor: AlwaysStoppedAnimation(color),
              ),
            ),
          ),
          const SizedBox(width: 8),
          SizedBox(
            width: 82,
            child: Align(
              alignment: Alignment.centerRight,
              child: FittedBox(
                fit: BoxFit.scaleDown,
                child: Text(
                  _d(amountKey, '—'),
                  style: _t(11, color, weight: FontWeight.w700),
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _cashflow(_Palette p, String time, String suffix) {
    return _frame(
      p,
      200,
      Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      _d('balanceLabel', 'Balance this month'),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: _t(11, p.muted),
                    ),
                    const SizedBox(height: 1),
                    FittedBox(
                      fit: BoxFit.scaleDown,
                      alignment: Alignment.centerLeft,
                      child: Text(
                        _d('balance', '—'),
                        style: _t(22, p.text, weight: FontWeight.w700),
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(width: 10),
              Column(
                crossAxisAlignment: CrossAxisAlignment.end,
                children: [
                  _clock(p, time, suffix, 18),
                  const SizedBox(height: 1),
                  Text(
                    DateFormat('EEE, d MMM').format(_now),
                    style: _t(11, p.muted),
                  ),
                ],
              ),
            ],
          ),
          const Spacer(),
          _flow(p, 'Income', 'barIncome', 'income', p.income),
          _flow(p, 'Spent', 'barSpent', 'spent', p.expense),
          const Spacer(),
          _counts(p),
        ],
      ),
    );
  }

  Widget _clockDesign(_Palette p, String time, String suffix) {
    return _frame(
      p,
      190,
      Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    _clock(p, time, suffix, 48),
                    const SizedBox(height: 3),
                    Text(
                      DateFormat('EEEE, d MMMM').format(_now),
                      style: _t(13, p.muted),
                    ),
                  ],
                ),
              ),
              _pill(p),
            ],
          ),
          const Spacer(),
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
            decoration: BoxDecoration(
              color: p.surface,
              borderRadius: BorderRadius.circular(14),
            ),
            child: Row(
              children: [
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        _d('spentLabel', 'Spent this month'),
                        maxLines: 1,
                        style: _t(10, p.muted),
                      ),
                      FittedBox(
                        fit: BoxFit.scaleDown,
                        alignment: Alignment.centerLeft,
                        child: Text(
                          _d('spent', '—'),
                          style: _t(18, p.text, weight: FontWeight.w700),
                        ),
                      ),
                    ],
                  ),
                ),
                const SizedBox(width: 8),
                Expanded(
                  child: Text(
                    _d('pctLabel'),
                    maxLines: 1,
                    textAlign: TextAlign.right,
                    overflow: TextOverflow.ellipsis,
                    style: _t(11, p.muted),
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _balance(_Palette p, String time) {
    const white = Colors.white;
    final waiting = _d('attention', '0');
    return Container(
      width: 160,
      height: 200,
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(24),
        gradient: LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [p.heroA, p.heroB],
        ),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Text(
                time,
                style: _t(20, white, weight: FontWeight.w600, height: 1),
              ),
              const Spacer(),
              if (waiting != '0')
                Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 7,
                    vertical: 3,
                  ),
                  decoration: BoxDecoration(
                    color: white.withValues(alpha: 0.2),
                    borderRadius: BorderRadius.circular(12),
                  ),
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      const Icon(
                        Icons.notifications_rounded,
                        size: 12,
                        color: white,
                      ),
                      const SizedBox(width: 3),
                      Text(
                        waiting,
                        style: _t(11, white, weight: FontWeight.w700, height: 1),
                      ),
                    ],
                  ),
                ),
            ],
          ),
          const SizedBox(height: 2),
          Text(
            DateFormat('EEE, d MMM').format(_now),
            style: _t(11, white.withValues(alpha: 0.8)),
          ),
          const Spacer(),
          Text(
            _d('balanceLabel', 'Balance this month'),
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: _t(11, white.withValues(alpha: 0.8)),
          ),
          FittedBox(
            fit: BoxFit.scaleDown,
            alignment: Alignment.centerLeft,
            child: Text(
              _d('balance', '—'),
              style: _t(24, white, weight: FontWeight.w700),
            ),
          ),
          const SizedBox(height: 2),
          Text(
            _d('spentLine'),
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: _t(11, white.withValues(alpha: 0.9)),
          ),
          const SizedBox(height: 8),
          _bar(p, light: true, labelColor: white.withValues(alpha: 0.8)),
        ],
      ),
    );
  }

  Widget _ring(_Palette p) {
    final pct = (int.tryParse(_d('pct', '0')) ?? 0).clamp(0, 100) / 100;
    return _frame(
      p,
      200,
      width: 160,
      padding: 12,
      Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              Text(
                DateFormat('EEE, d MMM').format(_now),
                style: _t(11, p.muted),
              ),
              const Spacer(),
              _pill(p),
            ],
          ),
          const Spacer(),
          Center(
            child: SizedBox(
              width: 76,
              height: 76,
              child: Stack(
                alignment: Alignment.center,
                fit: StackFit.expand,
                children: [
                  CircularProgressIndicator(
                    value: pct,
                    strokeWidth: 8,
                    backgroundColor: p.stroke,
                    valueColor: AlwaysStoppedAnimation(p.accent),
                  ),
                  Center(
                    child: Text(
                      _d('pctText', '—'),
                      style: _t(16, p.text, weight: FontWeight.w700, height: 1),
                    ),
                  ),
                ],
              ),
            ),
          ),
          const SizedBox(height: 6),
          FittedBox(
            fit: BoxFit.scaleDown,
            child: Text(
              _d('spent', '—'),
              style: _t(15, p.text, weight: FontWeight.w700),
            ),
          ),
          const SizedBox(height: 1),
          Text(
            _d('spentLabel', 'Spent this month'),
            maxLines: 1,
            textAlign: TextAlign.center,
            overflow: TextOverflow.ellipsis,
            style: _t(10, p.muted),
          ),
          const Spacer(),
        ],
      ),
    );
  }

  Widget _next(_Palette p) {
    final name = _d('up1_name');
    final more = [
      for (var n = 2; n <= 5; n++)
        if (_d('up${n}_name').isNotEmpty) n,
    ].length;
    return _frame(
      p,
      200,
      width: 160,
      Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text(
            'NEXT PAYMENT',
            style: _t(10, p.muted, weight: FontWeight.w700, height: 1),
          ),
          if (name.isEmpty)
            Expanded(
              child: Align(
                alignment: Alignment.centerLeft,
                child: Text(_d('upEmpty'), style: _t(12, p.muted)),
              ),
            )
          else ...[
            const SizedBox(height: 8),
            FittedBox(
              fit: BoxFit.scaleDown,
              alignment: Alignment.centerLeft,
              child: Text(
                _d('up1_date'),
                style: _t(34, p.accent, weight: FontWeight.w700, height: 1.1),
              ),
            ),
            const SizedBox(height: 2),
            Text(
              name,
              maxLines: 2,
              overflow: TextOverflow.ellipsis,
              style: _t(14, p.text, weight: FontWeight.w600),
            ),
            const Spacer(),
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 7),
              decoration: BoxDecoration(
                color: p.surface,
                borderRadius: BorderRadius.circular(14),
              ),
              child: Row(
                children: [
                  Expanded(
                    child: FittedBox(
                      fit: BoxFit.scaleDown,
                      alignment: Alignment.centerLeft,
                      child: Text(
                        _d('up1_amount'),
                        style: _t(14, p.text, weight: FontWeight.w700),
                      ),
                    ),
                  ),
                  if (more > 0) ...[
                    const SizedBox(width: 6),
                    Text('+$more more', style: _t(10, p.muted)),
                  ],
                ],
              ),
            ),
          ],
        ],
      ),
    );
  }

  Widget _today(_Palette p) {
    Widget line(IconData icon, Color color, Color soft, String key, String caption) {
      final value = _d(key, '—');
      return Padding(
        padding: const EdgeInsets.only(top: 5),
        child: Row(
          children: [
            _badgeIcon(icon, color, soft, 22),
            const SizedBox(width: 8),
            Expanded(child: Text(caption, maxLines: 1, style: _t(12, p.text))),
            Text(
              value,
              style: _t(
                15,
                value == '0' ? p.muted : p.text,
                weight: FontWeight.w700,
              ),
            ),
          ],
        ),
      );
    }

    final waiting = _d('attention', '0');
    return _frame(
      p,
      200,
      width: 160,
      padding: 12,
      Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              Text(
                DateFormat('EEE, d MMM').format(_now),
                style: _t(11, p.muted),
              ),
              const Spacer(),
              _pill(p),
            ],
          ),
          const Spacer(),
          Text(
            waiting,
            textAlign: TextAlign.center,
            style: _t(40, p.accent, weight: FontWeight.w700, height: 1.05),
          ),
          Text(
            waiting == '0' ? 'Nothing waiting' : 'waiting for you',
            textAlign: TextAlign.center,
            style: _t(11, p.muted),
          ),
          const Spacer(),
          line(Icons.autorenew_rounded, p.accent, p.accentSoft, 'payments', 'Payments due'),
          line(Icons.check_circle_rounded, p.income, p.incomeSoft, 'tasks', 'Tasks today'),
          line(
            Icons.notifications_rounded,
            p.accent,
            p.accentSoft,
            'reminders',
            'Reminders',
          ),
        ],
      ),
    );
  }

  Widget _dashboard(_Palette p, String time, String suffix) {
    return _frame(
      p,
      352,
      Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    _clock(p, time, suffix, 32),
                    const SizedBox(height: 2),
                    Text(
                      DateFormat('EEEE, d MMMM').format(_now),
                      style: _t(12, p.muted),
                    ),
                  ],
                ),
              ),
              ClipRRect(
                borderRadius: BorderRadius.circular(6),
                child: Image.asset(
                  'assets/icon/app_icon.png',
                  width: 26,
                  height: 26,
                  errorBuilder: (_, _, _) => Icon(
                    Icons.account_balance_wallet_rounded,
                    size: 26,
                    color: p.accent,
                  ),
                ),
              ),
            ],
          ),
          const Spacer(),
          Container(
            padding: const EdgeInsets.all(12),
            decoration: BoxDecoration(
              color: p.surface,
              borderRadius: BorderRadius.circular(14),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Row(
                  children: [
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            _d('balanceLabel', 'Balance this month'),
                            maxLines: 1,
                            style: _t(11, p.muted),
                          ),
                          const SizedBox(height: 2),
                          FittedBox(
                            fit: BoxFit.scaleDown,
                            alignment: Alignment.centerLeft,
                            child: Text(
                              _d('balance', '—'),
                              style: _t(22, p.text, weight: FontWeight.w700),
                            ),
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(width: 8),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.end,
                        children: [
                          Text(
                            _d('incomeLine'),
                            maxLines: 1,
                            style: _t(11, p.income),
                          ),
                          const SizedBox(height: 4),
                          Text(
                            _d('spentLine'),
                            maxLines: 1,
                            style: _t(11, p.expense),
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 9),
                _bar(p),
              ],
            ),
          ),
          const Spacer(),
          _counts(p),
          ..._coming(p, 4),
        ],
      ),
    );
  }
}
