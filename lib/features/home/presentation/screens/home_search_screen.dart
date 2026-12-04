// ignore_for_file: deprecated_member_use

import 'package:flutter/material.dart';
import '../../../../models/transaction.dart';
import '../../../../services/storage_service.dart';
import '../../../../theme/app_theme.dart';
import '../../../../widgets/ui_kit.dart';
import '../widgets/transaction_item.dart';
import '../../../../core/router/app_router.dart';

class HomeSearchScreen extends StatefulWidget {
  final String initialQuery;

  const HomeSearchScreen({super.key, required this.initialQuery});

  @override
  State<HomeSearchScreen> createState() => _HomeSearchScreenState();
}

class _HomeSearchScreenState extends State<HomeSearchScreen> {
  late TextEditingController _controller;
  List<Transaction> _all = [];
  List<Transaction> _filtered = [];
  bool _loading = true;

  @override
  void initState() {
    super.initState();
    _controller = TextEditingController(text: widget.initialQuery);
    _controller.addListener(_applyFilter);
    _load();
  }

  @override
  void dispose() {
    _controller.removeListener(_applyFilter);
    _controller.dispose();
    super.dispose();
  }

  Future<void> _load() async {
    final list = StorageService.getAllTransactions();
    setState(() {
      _all = list;
      _loading = false;
    });
    _applyFilter();
  }

  void _applyFilter() {
    final q = _controller.text.trim().toLowerCase();
    setState(() {
      _filtered = q.isEmpty
          ? List.from(_all)
          : _all
                .where(
                  (t) =>
                      t.title.toLowerCase().contains(q) ||
                      (t.category?.toLowerCase().contains(q) ?? false) ||
                      (t.note?.toLowerCase().contains(q) ?? false),
                )
                .toList();
    });
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: TextField(
          controller: _controller,
          autofocus: true,
          style: TextStyle(color: AppColors.textPrimary),
          decoration: InputDecoration(
            hintText: 'Search by title, category, note...',
            hintStyle: TextStyle(color: AppColors.textMuted),
            filled: false,
            border: InputBorder.none,
            enabledBorder: InputBorder.none,
            focusedBorder: InputBorder.none,
            suffixIcon: _controller.text.isNotEmpty
                ? IconButton(
                    icon: Icon(
                      Icons.clear_rounded,
                      color: AppColors.textMuted,
                    ),
                    onPressed: () => _controller.clear(),
                  )
                : null,
          ),
        ),
      ),
      body: _loading
          ? const Center(child: CircularProgressIndicator())
          : _filtered.isEmpty
          ? Center(
              child: Text(
                _controller.text.isEmpty ? 'No transactions' : 'No results',
                style: TextStyle(color: AppColors.textMuted),
              ),
            )
          : ListView.separated(
              padding: const EdgeInsets.all(16),
              itemCount: _filtered.length,
              separatorBuilder: (_, __) => const SizedBox(height: 8),
              itemBuilder: (context, i) {
                final t = _filtered[i];
                return AppCard(
                  padding: const EdgeInsets.symmetric(vertical: 2),
                  child: TransactionItem(
                    transaction: t,
                    onTap: () async {
                      final result = await context.goToEditTransaction<bool>(t);
                      if (result == true) _load();
                    },
                  ),
                );
              },
            ),
    );
  }
}
