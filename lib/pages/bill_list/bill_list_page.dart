import 'package:flutter/material.dart';
import 'package:liquid_glass_widgets/liquid_glass_widgets.dart'
    show GlassButton, GlassButtonStyle, LiquidRoundedSuperellipse;
import 'package:provider/provider.dart';

import '../../models/models.dart';
import '../../providers/app_provider.dart';
import '../../providers/theme_provider.dart';
import '../../services/category_order_service.dart';
import '../../services/database_service.dart';
import '../../services/notification_service.dart';
import '../../theme/app_design_system.dart';
import '../../theme/glass_materials.dart';
import '../../utils/utils.dart' as utils;
import '../../widgets/glass_dialog_shell.dart';
import 'widgets/bill_filter_mixin.dart';
import 'widgets/record_detail_dialog.dart';
import 'widgets/record_group_list.dart';

/// Bill list page — Luminous Finance style
class BillListPage extends StatefulWidget {
  final String? initialCategoryId;
  final String? initialType;

  const BillListPage({super.key, this.initialCategoryId, this.initialType});

  @override
  State<BillListPage> createState() => _BillListPageState();
}

class _BillListPageState extends State<BillListPage> with BillFilterMixin {
  String _currentMonth = '';
  List<Map<String, dynamic>> _groupedRecords = [];
  double _totalExpense = 0.0;
  double _totalIncome = 0.0;
  bool _loading = true;

  @override
  void initState() {
    super.initState();
    _currentMonth = utils.DateUtils.getCurrentMonth();
    if (widget.initialCategoryId != null) {
      filterCategories.add(widget.initialCategoryId!);
    }
    if (widget.initialType != null) {
      filterType = widget.initialType!;
    }
    _loadRecords();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      final appProvider = Provider.of<AppProvider>(context, listen: false);
      appProvider.addListener(_onAppProviderChange);
    });
  }

  void _onAppProviderChange() {
    _loadRecords();
  }

  Future<void> _loadRecords() async {
    setState(() => _loading = true);

    final appProvider = context.read<AppProvider>();
    final records = await DatabaseService.instance.getMonthRecords(
      _currentMonth,
      bookId: appProvider.currentBookId,
    );

    final filteredRecords = records.where((r) => matchesFilter(r)).toList();
    final grouped = _groupByDate(filteredRecords);

    setState(() {
      _groupedRecords = grouped;
      _loading = false;
    });
  }

  List<Map<String, dynamic>> _groupByDate(List<RecordModel> records) {
    final Map<String, Map<String, dynamic>> dateMap = {};
    double totalExpense = 0.0;
    double totalIncome = 0.0;

    final today = utils.DateUtils.getToday();
    final yesterday = utils.DateUtils.getYesterday();

    for (final record in records) {
      if (!dateMap.containsKey(record.date)) {
        String label;
        if (record.date == today) {
          label = '今天';
        } else if (record.date == yesterday) {
          label = '昨天';
        } else {
          label = utils.DateUtils.formatDayCN(record.date);
        }

        dateMap[record.date] = {
          'date': record.date,
          'label': label,
          'weekday': utils.DateUtils.getWeekday(DateTime.parse(record.date)),
          'dayExpense': 0.0,
          'dayIncome': 0.0,
          'records': <RecordModel>[],
        };
      }

      dateMap[record.date]!['records'].add(record);

      if (record.type == 'expense') {
        dateMap[record.date]!['dayExpense'] += record.amount;
        totalExpense += record.amount;
      } else {
        dateMap[record.date]!['dayIncome'] += record.amount;
        totalIncome += record.amount;
      }
    }

    final grouped = dateMap.values.toList();
    grouped.sort((a, b) => b['date'].compareTo(a['date']));

    _totalExpense = totalExpense;
    _totalIncome = totalIncome;

    return grouped;
  }

  void _prevMonth() {
    final parts = _currentMonth.split('-');
    int year = int.parse(parts[0]);
    int month = int.parse(parts[1]);
    month--;
    if (month < 1) { month = 12; year--; }
    setState(() => _currentMonth = '$year-${month.toString().padLeft(2, '0')}');
    _loadRecords();
  }

  void _nextMonth() {
    final parts = _currentMonth.split('-');
    int year = int.parse(parts[0]);
    int month = int.parse(parts[1]);
    month++;
    if (month > 12) { month = 1; year++; }
    setState(() => _currentMonth = '$year-${month.toString().padLeft(2, '0')}');
    _loadRecords();
  }

  List<Map<String, dynamic>> _getAllCategories() {
    final allCategories = <Map<String, dynamic>>[];
    // Expense categories follow the user-defined order
    for (final cat in CategoryOrderService.instance.expense) {
      allCategories.add({'id': cat.id, 'name': cat.name, 'emoji': cat.icon});
    }
    for (final cat in incomeCategories) {
      allCategories.add({'id': cat.id, 'name': cat.name, 'emoji': cat.icon});
    }
    return allCategories;
  }

  @override
  Widget build(BuildContext context) {
    context.watch<ThemeProvider>();
    return Scaffold(
      backgroundColor: DS.background,
      body: SafeArea(
        top: false,
        child: Column(
          children: [
            GlassSurface(
              borderRadius: DS.radiusLg,
              fallbackDecoration: BoxDecoration(
                gradient: DS.heroGradientBlueCurrent,
                borderRadius: const BorderRadius.only(
                  bottomLeft: const Radius.circular(DS.radiusLg),
                  bottomRight: const Radius.circular(DS.radiusLg),
                ),
              ),
              padding: EdgeInsets.fromLTRB(DS.containerMargin, MediaQuery.of(context).padding.top + DS.gutter, DS.containerMargin, DS.base),
              child: Column(
                children: [
                  Row(
                    children: [
                      Icon(Icons.receipt_long, size: 22, color: DS.onSurface),
                      const SizedBox(width: DS.sm),
                      const Text('我的账单', style: DS.headlineMd),
                    ],
                  ),
                  const SizedBox(height: DS.sm),
                  GlassSurface(
                    padding: const EdgeInsets.symmetric(vertical: DS.gutter),
                    fallbackDecoration: BoxDecoration(
                      color: DS.heroCardBg,
                      borderRadius: BorderRadius.circular(DS.radiusMd),
                      border: Border.all(color: DS.heroCardBorder),
                    ),
                    child: IntrinsicHeight(
                      child: Row(
                        children: [
                          Expanded(
                            child: Column(
                              children: [
                                const Text('本月支出', style: DS.labelSm),
                                const SizedBox(height: DS.xs),
                                Text(
                                  '¥${utils.FormatUtils.formatAmount(_totalExpense)}',
                                  style: const TextStyle(
                                    fontFamily: DS.fontDisplay,
                                    fontSize: 20,
                                    fontWeight: FontWeight.w800,
                                    color: DS.error,
                                  ),
                                ),
                              ],
                            ),
                          ),
                          Container(width: 1, color: DS.outlineVariant),
                          Expanded(
                            child: Column(
                              children: [
                                const Text('本月收入', style: DS.labelSm),
                                const SizedBox(height: DS.xs),
                                Text(
                                  '¥${utils.FormatUtils.formatAmount(_totalIncome)}',
                                  style: const TextStyle(
                                    fontFamily: DS.fontDisplay,
                                    fontSize: 20,
                                    fontWeight: FontWeight.w800,
                                    color: DS.secondary,
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                  const SizedBox(height: DS.sm),
                  // Glass mode: the whole date bar uses the same glass bar as the bottom nav (unified with the statistics page);
                  // kept as-is when disabled (zero drift)
                  GlassBarWrap(
                    child: Row(
                      children: [
                        _monthArrow(context, icon: Icons.chevron_left, onTap: _prevMonth),
                        const SizedBox(width: DS.xs),
                        Expanded(
                          child: GestureDetector(
                            onTap: () => _pickYearMonth(context),
                            child: Container(
                              padding: const EdgeInsets.symmetric(horizontal: DS.sm, vertical: DS.xs + 2),
                              decoration: BoxDecoration(
                                // The glass bar is itself a glass surface, so the pill no longer fills
                                color: shouldUseLiquidGlass(context)
                                    ? Colors.transparent
                                    : DS.heroCardBg,
                                borderRadius: BorderRadius.circular(DS.radiusFull),
                                // No border in glass theme; kept as-is when disabled
                                border: shouldUseLiquidGlass(context)
                                    ? null
                                    : Border.all(color: DS.heroCardBorder),
                              ),
                              child: Row(
                                mainAxisAlignment: MainAxisAlignment.center,
                                children: [
                                  Text(
                                    utils.DateUtils.formatMonthCN(_currentMonth),
                                    style: DS.labelMd.copyWith(color: DS.onSurface),
                                  ),
                                  const SizedBox(width: DS.xs),
                                  Icon(Icons.unfold_more, size: 14, color: DS.outline),
                                ],
                              ),
                            ),
                          ),
                        ),
                        const SizedBox(width: DS.xs),
                        _monthArrow(context, icon: Icons.chevron_right, onTap: _nextMonth),
                      ],
                    ),
                  ),
                  const SizedBox(height: DS.sm),
                  GlassSurface(
                    padding: const EdgeInsets.symmetric(horizontal: DS.sm),
                    fallbackDecoration: BoxDecoration(
                      color: DS.heroCardBg,
                      borderRadius: BorderRadius.circular(DS.radiusFull),
                      border: Border.all(color: DS.heroCardBorder),
                    ),
                    child: Row(
                      children: [
                        Icon(Icons.search, size: 18, color: DS.outline),
                        const SizedBox(width: DS.sm),
                        Expanded(
                          child: TextField(
                            decoration: InputDecoration(
                              // The theme's global filled + solid fillColor(surfaceContainerLow)
                              // would fill the whole glass frame black — glass mode must set it transparent for the glass to show through
                              filled: true,
                              fillColor: shouldUseLiquidGlass(context)
                                  ? Colors.transparent
                                  : null,
                              hintText: '搜索分类、备注、标签、金额',
                              border: InputBorder.none,
                              isDense: true,
                              contentPadding:
                                  const EdgeInsets.symmetric(vertical: 10),
                            ),
                            style: DS.labelMd,
                            onChanged: (value) {
                              setState(() => keyword = value);
                              _loadRecords();
                            },
                          ),
                        ),
                        GestureDetector(
                          onTap: () => showFilterDialog(
                            getAllCategories: _getAllCategories,
                            onApply: _loadRecords,
                          ),
                          child: Icon(Icons.tune, size: 18, color: DS.onSurface),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            ),

          // Match the spacing of daily groups (groups are also DS.sm apart) to avoid the first group sticking to the top
          const SizedBox(height: DS.sm),
          Expanded(
            child: _loading
                ? const Center(child: CircularProgressIndicator(color: DS.secondaryContainer))
                : _groupedRecords.isEmpty
                    ? _buildEmptyState()
                    : RecordGroupList(
                        groupedRecords: _groupedRecords,
                        onDelete: _deleteRecord,
                        onRecordTap: _showRecordDetail,
                      ),
          ),
        ],
        ),
      ),
    );
  }

  Widget _buildEmptyState() {
    return Center(
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          Icon(Icons.search_off, size: 64, color: DS.outlineVariant),
          const SizedBox(height: DS.md),
          Text('本月还没有账单', style: DS.bodyMd.copyWith(color: DS.onSurfaceVariant)),
          const SizedBox(height: DS.sm),
          Text('快去记第一笔吧', style: DS.labelSm.copyWith(color: DS.outline)),
        ],
      ),
    );
  }

  /// Glass mode: transparent glass round button (the bar is already glass, so no nested glass);
  /// disabled mode: the original filled round button (zero drift)
  Widget _monthArrow(
    BuildContext context, {
    required IconData icon,
    required VoidCallback onTap,
  }) {
    if (shouldUseLiquidGlass(context)) {
      return GlassButton.custom(
        style: GlassButtonStyle.transparent,
        onTap: onTap,
        interactionScale: 1.12,
        stretch: 0.2,
        shape: const LiquidRoundedSuperellipse(borderRadius: 999),
        child: SizedBox(
          width: 32,
          height: 32,
          child: Icon(icon, size: 18, color: DS.onSurface),
        ),
      );
    }
    return GestureDetector(
      onTap: onTap,
      child: Container(
        width: 32,
        height: 32,
        decoration: BoxDecoration(
          color: DS.heroCardBg,
          shape: BoxShape.circle,
        ),
        child: Icon(icon, size: 18, color: DS.onSurface),
      ),
    );
  }

  void _pickYearMonth(BuildContext context) {
    // Glass year-month picker sheet (a unified component for the three date switchers, see glass_dialog_shell)
    showGlassYearMonthPicker(
      context: context,
      currentMonth: _currentMonth,
      onPicked: (m) {
        setState(() => _currentMonth = m);
        _loadRecords();
      },
    );
  }

  Future<void> _deleteRecord(String recordId) async {
    // Use the glass dialog (real glass material) when liquid glass is enabled; otherwise fall back to the standard AlertDialog
    final confirmed = await showGlassConfirmDialog(
      context: context,
      title: '确认删除',
      message: '确定要删除这条账单吗？',
      confirmText: '删除',
      destructive: true,
    );

    if (confirmed == true) {
      await DatabaseService.instance.deleteRecord(recordId);
      if (!mounted) return;
      context.read<AppProvider>().onRecordDeleted();
      NotificationService.instance.refreshTodaySummary();
      _loadRecords();

      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('已删除'), duration: Duration(seconds: 1)),
        );
      }
    }
  }

  void _showRecordDetail(RecordModel record) {
    // In glass mode, use the centered sheet shell (showDialog's tight constraints would stretch the glass shell to full screen)
    showGlassContentDialog(
      context: context,
      builder: (context) => RecordDetailDialog(record: record),
    );
  }

  @override
  void dispose() {
    try {
      final appProvider = Provider.of<AppProvider>(context, listen: false);
      appProvider.removeListener(_onAppProviderChange);
    } catch (_) {}
    super.dispose();
  }
}
