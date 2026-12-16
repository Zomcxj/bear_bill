import 'package:flutter/cupertino.dart';
import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../models/models.dart';
import '../../providers/app_provider.dart';
import '../../providers/theme_provider.dart';
import '../../services/category_order_service.dart';
import '../../services/database_service.dart';
import '../../services/image_service.dart';
import '../../services/notification_service.dart';
import '../../theme/app_design_system.dart';
import '../../theme/glass_materials.dart';
import '../../widgets/glass_date_picker.dart';
import '../../widgets/glass_dialog_shell.dart';
import '../../utils/utils.dart' as utils;
import '../../utils/tag_utils.dart';
import 'widgets/bottom_info_card.dart';
import 'widgets/category_selector.dart';
import 'widgets/custom_keyboard.dart';
import 'widgets/location_helper.dart';
import 'widgets/tag_editor_sheet.dart';

/// �Add-record page - expense/income toggle, category selection, mood tags, custom keyboard
class AddRecordPage extends StatefulWidget {
  final String? preselectedCategory; // Category ID passed in from a home shortcut
  final String? initialType; // Initial type: expense | income
  final RecordModel? editRecord; // Edit mode: pass in an existing record
  final RecordModel? prefillRecord; // Prefill mode: from AI recording; a new record with prefilled data

  const AddRecordPage({super.key, this.preselectedCategory, this.initialType, this.editRecord, this.prefillRecord});

  @override
  State<AddRecordPage> createState() => _AddRecordPageState();
}

class _AddRecordPageState extends State<AddRecordPage> with LocationHelper {

  String _type = 'expense'; // expense | income
  String _amount = '';
  CategoryModel? _selectedCategory;
  String _note = '';
  DateTime _selectedDate = DateTime.now();
  MoodModel? _selectedMood;
  List<String> _images = [];
  List<String> _tags = [];
  String? _recordBookId;
  String? _location;
  double? _latitude;
  double? _longitude;
  final TextEditingController _locationController = TextEditingController();

  final TextEditingController _noteController = TextEditingController();
  final FocusNode _noteFocusNode = FocusNode();

  @override
  void initState() {
    super.initState();
    // Use initialType when provided; otherwise default to expense
    if (widget.initialType != null &&
        (widget.initialType == 'expense' || widget.initialType == 'income')) {
      _type = widget.initialType!;
    }

    // Edit or prefill mode: fill the form from the record
    final prefill = widget.editRecord ?? widget.prefillRecord;
    if (prefill != null) {
      _type = prefill.type;
      _amount = prefill.amount.toString();
      _note = prefill.remark ?? '';
      _noteController.text = _note;
      _selectedDate = DateTime.parse(prefill.date);
      _images = List.from(prefill.images);
      _tags = List.from(prefill.tags);
      _location = prefill.location;
      _latitude = prefill.latitude;
      _longitude = prefill.longitude;
      if (_location != null) _locationController.text = _location!;
      if (prefill.mood != null) {
        _selectedMood = getMoodById(prefill.mood!);
      }
    }

    _initCategories();

    // Edit or prefill mode: override the category with the record's category
    if (prefill != null) {
      final categories = _type == 'expense' ? expenseCategories : incomeCategories;
      _selectedCategory = categories.firstWhere(
        (c) => c.id == prefill.categoryId,
        orElse: () => categories.first,
      );
    }
  }

  void _initCategories() {
    final categories =
        _type == 'expense'
            ? CategoryOrderService.instance.expense
            : incomeCategories;

    if (widget.preselectedCategory != null) {
      _selectedCategory = categories.firstWhere(
        (c) => c.id == widget.preselectedCategory,
        orElse: () => categories.first,
      );
    } else {
      _selectedCategory = categories.first;
    }
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    // Keep asynchronous suggestions and saving scoped to the same book.
    final currentBookId = context.watch<AppProvider>().currentBookId;
    _recordBookId ??= resolveTagBookId(widget.editRecord?.bookId, currentBookId);
  }

  void _switchType(String type) {
    if (_type == type) return;

    setState(() {
      _type = type;
      _amount = '';
      _initCategories();
    });
  }

  void _selectCategory(CategoryModel category) {
    setState(() {
      _selectedCategory = category;
    });
  }

  void _handleKeyInput(String key) {
    if (key == '备注') {
      _noteFocusNode.requestFocus();
      return;
    }

    if (key == '完成') {
      _submitRecord();
      return;
    }

    setState(() {
      _amount = utils.FormatUtils.handleAmountInput(_amount, key);
    });
  }

  Future<void> _pickImages() async {
    try {
      final newImages = await ImageService.instance.pickAndCopyImages();
      if (newImages.isNotEmpty) {
        setState(() {
          _images.addAll(newImages);
        });
      }
    } catch (e) {
      // ignore
    }
  }

  Future<void> _captureImage() async {
    try {
      final newImage = await ImageService.instance.captureFromCamera();
      if (newImage != null) {
        setState(() {
          _images.add(newImage);
        });
      }
    } catch (e) {
      // ignore
    }
  }

  void _removeImageAt(int index) {
    setState(() {
      _images.removeAt(index);
    });
  }

  Future<void> _submitRecord() async {
    if (_amount.isEmpty || double.tryParse(_amount) == null) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('请输入有效金额')),
      );
      return;
    }
    final amount = double.parse(_amount);
    if (amount > 99999999) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('金额不能超过 99,999,999')),
      );
      return;
    }

    if (_selectedCategory == null) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('请选择分类')),
      );
      return;
    }

    final appProvider = context.read<AppProvider>();

    if (_recordBookId == null) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('请先选择账本')),
      );
      return;
    }

    // Use DateUtils from utils to avoid clashing with Flutter's DateUtils
    final dateStr = utils.DateUtils.formatDate(_selectedDate);
    final monthStr = dateStr.substring(0, 7); // 'YYYY-MM'
    final dateTs = _selectedDate.millisecondsSinceEpoch;

    final isEdit = widget.editRecord != null;

    final record = RecordModel(
      id: isEdit ? widget.editRecord!.id : DateTime.now().millisecondsSinceEpoch.toString(),
      bookId: _recordBookId!,
      type: _type,
      amount: amount,
      categoryId: _selectedCategory!.id,
      categoryName: _selectedCategory!.name,
      categoryIcon: _selectedCategory!.icon,
      categoryColor: _selectedCategory!.color,
      remark: _note,
      date: dateStr,
      month: monthStr,
      dateTs: dateTs,
      mood: _selectedMood?.id,
      moodEmoji: _selectedMood?.emoji,
      images: _images,
      location: _location,
      latitude: _latitude,
      longitude: _longitude,
      tags: _tags,
      createdAt: isEdit ? widget.editRecord!.createdAt : DateTime.now(),
    );

    if (isEdit) {
      await DatabaseService.instance.updateRecord(record);
    } else {
      await DatabaseService.instance.insertRecord(record);
    }

    // Save to favorite locations
    if (_location != null && _location!.isNotEmpty && _latitude != null && _longitude != null) {
      await DatabaseService.instance.upsertFavoriteLocation(
        name: _location!,
        address: _location!,
        latitude: _latitude!,
        longitude: _longitude!,
      );
    }

    // Refresh today's expense summary (shown in notifications)
    NotificationService.instance.refreshTodaySummary();

    // Show the success message
    if (mounted) {
      if (!isEdit) {
        // Check-in and achievement checks only run for new records
        final achievements = await appProvider.onRecordAdded(
          type: _type,
          amount: amount,
        );
        // Automatic check-in (idempotent when already checked in)
        final checkInAchievements = await appProvider.recordCheckIn();
        if (!mounted) return;
        achievements.addAll(checkInAchievements);
        if (achievements.isNotEmpty) {
          _showAchievementDialog(achievements);
        } else {
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(
              content: Text(
                  '记账成功！${_type == 'expense' ? '-' : '+'}¥${utils.FormatUtils.formatAmount(amount)}'),
              backgroundColor: DS.secondary,
              duration: const Duration(seconds: 1),
            ),
          );
        }

        // New record: reset the form state so the user can keep adding records
        setState(() {
          _amount = '';
          _note = '';
          _noteController.clear();
          _selectedMood = null;
          _selectedDate = DateTime.now();
          _images = [];
          _tags = [];
          _location = null;
          _latitude = null;
          _longitude = null;
          _locationController.clear();
        });
      } else {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text('修改成功！'),
            backgroundColor: DS.secondary,
            duration: Duration(seconds: 1),
          ),
        );
      }

      // Pop after a short delay
      Future.delayed(const Duration(milliseconds: 800), () {
        if (mounted) {
          Navigator.pop(context, true);
        }
      });
    }
  }

  void _showAchievementDialog(List<dynamic> achievements) {
    showGlassDialog(
      context: context,
      title: '🎉 解锁新成就！',
      maxWidth: 320,
      content: Column(
        mainAxisSize: MainAxisSize.min,
        children: achievements.map((a) {
          return ListTile(
            leading: Text(a.emoji, style: const TextStyle(fontSize: 32)),
            title: Text(a.title),
            subtitle: Text(a.description),
          );
        }).toList(),
      ),
      buildActions: (ctx) => [
        GlassDialogButton(
          label: '太棒了！',
          isPrimary: true,
          onPressed: () {
            context.read<AppProvider>().clearNewAchievements();
            Navigator.pop(ctx);
          },
        ),
      ],
    );
  }

  @override
  Widget build(BuildContext context) {
    context.watch<ThemeProvider>(); // theme rebuild
    final categories =
        _type == 'expense'
            ? CategoryOrderService.instance.expense
            : incomeCategories;
    return Scaffold(
      backgroundColor: DS.background,
      body: SafeArea(
        top: false,
        bottom: false,
        child: Column(
          children: [
            // Glassy: the whole hero block uses shader glass (same as Profile); disabled state keeps the original blue gradient (zero drift)
            GlassSurface(
              borderRadius: DS.radiusLg,
              fallbackDecoration: BoxDecoration(
                gradient: DS.heroGradientBlueCurrent,
                borderRadius: const BorderRadius.only(
                  bottomLeft: const Radius.circular(DS.radiusLg),
                  bottomRight: const Radius.circular(DS.radiusLg),
                ),
              ),
              padding: EdgeInsets.fromLTRB(
                DS.containerMargin,
                MediaQuery.of(context).padding.top + DS.gutter,
                DS.containerMargin,
                DS.base,
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  // Title + back
                  Row(
                    children: [
                      GestureDetector(
                        onTap: () => Navigator.pop(context),
                        child: Icon(Icons.arrow_back_ios, size: 20, color: DS.onSurface),
                      ),
                      const SizedBox(width: DS.sm),
                      Icon(Icons.edit, size: 20, color: DS.onSurface),
                      const SizedBox(width: DS.xs),
                      const Text('记一笔', style: DS.headlineMd),
                    ],
                  ),
                  const SizedBox(height: DS.base),
                  // Expense/income toggle
                  if (!shouldUseLiquidGlass(context))
                    Container(
                      padding: const EdgeInsets.all(3),
                      decoration: BoxDecoration(
                        color: DS.heroCardBg,
                        borderRadius: BorderRadius.circular(DS.radiusFull),
                      ),
                      child: Row(
                        children: [
                          Expanded(
                            child: GestureDetector(
                              onTap: () => _switchType('expense'),
                              child: Container(
                                padding: const EdgeInsets.symmetric(vertical: DS.sm),
                                decoration: BoxDecoration(
                                  color: _type == 'expense' ? DS.emphasis : Colors.transparent,
                                  borderRadius: BorderRadius.circular(DS.radiusFull),
                                ),
                                child: Center(
                                  child: Text('支出', style: DS.labelMd.copyWith(
                                    color: _type == 'expense'
                                        ? (DS.isDark ? DS.background : Colors.white)
                                        : DS.onSurface,
                                  )),
                                ),
                              ),
                            ),
                          ),
                          Expanded(
                            child: GestureDetector(
                              onTap: () => _switchType('income'),
                              child: Container(
                                padding: const EdgeInsets.symmetric(vertical: DS.sm),
                                decoration: BoxDecoration(
                                  color: _type == 'income' ? DS.emphasis : Colors.transparent,
                                  borderRadius: BorderRadius.circular(DS.radiusFull),
                                ),
                                child: Center(
                                  child: Text('收入', style: DS.labelMd.copyWith(
                                    color: _type == 'income'
                                        ? (DS.isDark ? DS.background : Colors.white)
                                        : DS.onSurface,
                                  )),
                                ),
                              ),
                            ),
                          ),
                        ],
                      ),
                    )
                  else
                    // Custom single-piece glass strip, same as Statistics/Wishes (sliding animation + press-and-drag + press scale)
                    GlassSegmented(
                      labels: const ['支出', '收入'],
                      selectedIndex: _type == 'expense' ? 0 : 1,
                      onSelected: (i) =>
                          _switchType(i == 0 ? 'expense' : 'income'),
                      height: 40,
                    ),
                  const SizedBox(height: DS.base),
                  // Amount + date
                  _buildAmountRow(),
                  const SizedBox(height: DS.base),
                  // Category selector
                  CategorySelector(
                    categories: categories,
                    selectedCategory: _selectedCategory,
                    onSelect: _selectCategory,
                  ),
                ],
              ),
            ),

          // Bottom info section
          Expanded(
            child: SingleChildScrollView(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const SizedBox(height: DS.base),
                  BottomInfoCard(
                    selectedMood: _selectedMood,
                    onMoodChanged: (mood) => setState(() => _selectedMood = mood),
                    noteController: _noteController,
                    noteFocusNode: _noteFocusNode,
                    onNoteChanged: (v) => _note = v,
                    images: _images,
                    onPickImages: _pickImages,
                    onCaptureImage: _captureImage,
                    onRemoveImage: _removeImageAt,
                    location: _location,
                    onLocationChanged: (v) {
                      setState(() {
                        _location = v.isEmpty ? null : v;
                        if (v.isEmpty) _locationController.clear();
                      });
                    },
                    locationController: _locationController,
                    onLocationDialog: _handleLocationDialog,
                    tags: _tags,
                    onEditTags: _editTags,
                  ),

                  const SizedBox(height: DS.gutter),
                ],
              ),
            ),
          ),
        ],
      ),
      ),
      bottomNavigationBar: SafeArea(
        child: CustomKeyboard(onKeyTap: _handleKeyInput),
      ),
    );
  }

  Widget _buildAmountRow() {
    // Glassy: amount block = shader glass card; disabled state keeps the original solid heroCardBg card (zero drift)
    return GlassSurface(
      borderRadius: DS.radiusMd,
      fallbackDecoration: BoxDecoration(
        color: DS.heroCardBg,
        borderRadius: BorderRadius.circular(DS.radiusMd),
        border: Border.all(color: DS.heroCardBorder),
      ),
      padding: const EdgeInsets.all(DS.gutter),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          // Category + date chips
          Row(
            children: [
              Container(
                padding: const EdgeInsets.symmetric(horizontal: DS.sm, vertical: DS.xs + 2),
                decoration: BoxDecoration(
                  color: DS.emphasis,
                  borderRadius: BorderRadius.circular(DS.radiusFull),
                ),
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Text(_selectedCategory?.icon ?? '🍜', style: const TextStyle(fontSize: 14)),
                    const SizedBox(width: DS.xs),
                    Text(
                      _selectedCategory?.name ?? '餐饮',
                      style: DS.labelSm.copyWith(
                          color: DS.isDark ? DS.background : Colors.white),
                    ),
                  ],
                ),
              ),
              const SizedBox(width: DS.sm),
              GestureDetector(
                onTap: _selectDate,
                child: Container(
                  padding: const EdgeInsets.symmetric(horizontal: DS.sm, vertical: DS.xs + 2),
                  decoration: BoxDecoration(
                    // Glassy: white tint floats on the glass card; disabled state unchanged
                    color: shouldUseLiquidGlass(context)
                        ? Colors.white.withValues(alpha: 0.18)
                        : DS.heroCardBg,
                    borderRadius: BorderRadius.circular(DS.radiusFull),
                    border: shouldUseLiquidGlass(context)
                        ? null
                        : Border.all(color: DS.heroCardBorder),
                  ),
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Icon(Icons.calendar_today, size: 14, color: DS.onSurface),
                      const SizedBox(width: DS.xs),
                      Text(
                        '${_selectedDate.month.toString().padLeft(2, '0')}-${_selectedDate.day.toString().padLeft(2, '0')}',
                        style: DS.labelSm.copyWith(color: DS.onSurface),
                      ),
                      const SizedBox(width: 2),
                      Icon(Icons.chevron_right, size: 14, color: DS.outline),
                    ],
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: DS.sm),
          // Amount
          Text(
            _amount.isEmpty ? '¥0' : '¥$_amount',
            style: TextStyle(
              fontFamily: DS.fontDisplay,
              fontSize: 36,
              fontWeight: FontWeight.w800,
              color: DS.onSurface,
              letterSpacing: -1.5,
            ),
          ),
        ],
      ),
    );
  }

  Future<void> _selectDate() async {
    final picked = await showGlassDatePicker(
      context: context,
      initialDate: _selectedDate,
      minimumDate: DateTime(2020),
      maximumDate: DateTime.now().add(const Duration(days: 365)),
    );

    if (picked != null && picked != _selectedDate) {
      setState(() {
        _selectedDate = picked;
      });
    }
  }

  @override
  void dispose() {
    _locationController.dispose();
    _noteController.dispose();
    _noteFocusNode.dispose();
    super.dispose();
  }

  Future<void> _handleLocationDialog() async {
    final result = await showLocationDialog();
    if (result != null && mounted) {
      setState(() {
        if (result.name != null) {
          _location = result.name;
          _locationController.text = _location ?? '';
        }
        if (result.latitude != null) _latitude = result.latitude;
        if (result.longitude != null) _longitude = result.longitude;
      });
    }
  }

  Future<void> _editTags() async {
    final bookId = _recordBookId;
    final result = await showTagEditorSheet(
      context: context,
      initialTags: _tags,
      loadSuggestions: () async => bookId == null
          ? <String>[]
          : await DatabaseService.instance.getAllTags(bookId: bookId),
    );
    if (mounted && result != null) setState(() => _tags = result);
  }
}
