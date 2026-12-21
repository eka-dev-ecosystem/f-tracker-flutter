import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:get/get.dart';
import '../../../../core/network/api_client.dart';
import '../../../../core/theme/app_colors.dart';
import '../../../../core/utils/app_haptics.dart';
import '../../../../core/utils/currency_formatter.dart';
import '../../../categories/controllers/category_controller.dart';
import '../../../categories/models/category_model.dart';
import '../../../categories/repositories/category_repository.dart';
import '../../controllers/credit_controller.dart';
import '../../models/credit_model.dart';

class CreditFormSheet extends StatefulWidget {
  final CreditModel? credit;

  const CreditFormSheet({super.key, this.credit});

  static Future<void> show(BuildContext context, {CreditModel? credit}) {
    return showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: AppColors.surface,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
      ),
      builder: (_) => CreditFormSheet(credit: credit),
    );
  }

  @override
  State<CreditFormSheet> createState() => _CreditFormSheetState();
}

class _CreditFormSheetState extends State<CreditFormSheet> {
  final _formKey = GlobalKey<FormState>();
  late final TextEditingController _titleController;
  late final TextEditingController _providerController;
  late final TextEditingController _monthlyAmountController;
  late final TextEditingController _monthsController;
  late final TextEditingController _paidMonthsController;
  late final TextEditingController _notesController;

  late DateTime _dueDate;
  late int _reminderDaysBefore;
  String? _selectedCategoryId;
  List<CategoryModel> _expenseCategories = [];
  bool _loadingCategories = false;
  bool _isSaving = false;

  bool get _isEdit => widget.credit != null;

  static const List<int> _tenorPresets = [1, 3, 6, 12, 24];
  static const List<int> _reminderPresets = [1, 3, 7];

  @override
  void initState() {
    super.initState();
    final c = widget.credit;
    _titleController = TextEditingController(text: c?.title ?? '');
    _providerController = TextEditingController(text: c?.provider ?? '');
    _monthlyAmountController = TextEditingController(
      text: c != null ? CurrencyFormatter.formatNumber(c.installmentAmount.toInt()) : '',
    );
    _monthsController = TextEditingController(
      text: c != null ? c.totalInstallments.toString() : '1',
    );
    _paidMonthsController = TextEditingController(text: '0');
    _notesController = TextEditingController(text: c?.notes ?? '');

    final now = DateTime.now();
    _dueDate = c?.nextDueDate ?? c?.startDate ?? DateTime(now.year, now.month, now.day);
    _reminderDaysBefore = c?.reminderDaysBefore ?? 3;
    _selectedCategoryId = c?.category?.id;

    _monthlyAmountController.addListener(() => setState(() {}));
    _monthsController.addListener(() => setState(() {}));

    _loadExpenseCategories();
  }

  Future<void> _loadExpenseCategories() async {
    setState(() => _loadingCategories = true);
    try {
      List<CategoryModel> all = [];
      if (Get.isRegistered<CategoryController>()) {
        final catCtrl = Get.find<CategoryController>();
        if (catCtrl.categories.isEmpty) {
          await catCtrl.fetchCategories();
        }
        all = catCtrl.categories.toList();
      } else {
        if (!Get.isRegistered<CategoryRepository>()) {
          Get.lazyPut<CategoryRepository>(
            () => CategoryRepository(apiClient: Get.find<ApiClient>()),
            fenix: true,
          );
        }
        all = await Get.find<CategoryRepository>().getCategories();
      }
      final expenses = all.where((c) => c.type.toLowerCase() == 'expense').toList();
      if (mounted) {
        setState(() {
          _expenseCategories = expenses;
          if (_selectedCategoryId == null && expenses.isNotEmpty) {
            final billCat = expenses.firstWhereOrNull(
              (e) => e.name.toLowerCase().contains('tagihan'),
            );
            _selectedCategoryId = billCat?.id ?? expenses.first.id;
          }
        });
      }
    } catch (_) {
      // Allow saving without category; backend falls back to Tagihan & Utilitas
    } finally {
      if (mounted) setState(() => _loadingCategories = false);
    }
  }

  double get _monthlyAmount =>
      double.tryParse(_monthlyAmountController.text.replaceAll(RegExp(r'\D'), '')) ?? 0;

  int get _months =>
      (int.tryParse(_monthsController.text.replaceAll(RegExp(r'\D'), '')) ?? 1).clamp(1, 360);

  double get _totalCommitment => _monthlyAmount * _months;

  Future<void> _pickDueDate() async {
    final picked = await showDatePicker(
      context: context,
      initialDate: _dueDate,
      firstDate: DateTime(2020),
      lastDate: DateTime(2035),
      builder: (context, child) {
        return Theme(
          data: Theme.of(context).copyWith(
            colorScheme: const ColorScheme.dark(
              primary: AppColors.primary,
              surface: AppColors.surface,
              onSurface: AppColors.textPrimary,
            ),
          ),
          child: child!,
        );
      },
    );
    if (picked != null) {
      setState(() => _dueDate = DateTime(picked.year, picked.month, picked.day));
    }
  }

  String _toYmd(DateTime dt) {
    final y = dt.year.toString().padLeft(4, '0');
    final m = dt.month.toString().padLeft(2, '0');
    final d = dt.day.toString().padLeft(2, '0');
    return '$y-$m-$d';
  }

  Future<void> _submit() async {
    if (!(_formKey.currentState?.validate() ?? false)) return;

    final monthly = _monthlyAmount;
    final months = _months;
    final paidMonths = int.tryParse(_paidMonthsController.text.trim()) ?? 0;

    if (!_isEdit && paidMonths >= months) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Already paid months must be less than total duration'),
          backgroundColor: AppColors.error,
        ),
      );
      return;
    }

    setState(() => _isSaving = true);
    final controller = Get.find<CreditController>();
    final dateStr = _toYmd(_dueDate);

    final body = <String, dynamic>{
      'title': _titleController.text.trim(),
      'provider': _providerController.text.trim(),
      'installmentAmount': monthly,
      'totalInstallments': months,
      'nextDueDate': dateStr,
      'dueDay': _dueDate.day,
      'reminderDaysBefore': _reminderDaysBefore,
      'category': _selectedCategoryId,
      'notes': _notesController.text.trim(),
    };

    bool ok;
    if (_isEdit) {
      ok = await controller.updateCredit(widget.credit!.id, body);
    } else {
      body['startDate'] = dateStr;
      body['paidInstallments'] = paidMonths;
      ok = await controller.createCredit(body);
    }

    if (mounted) {
      setState(() => _isSaving = false);
      if (ok) Navigator.pop(context);
    }
  }

  @override
  void dispose() {
    _titleController.dispose();
    _providerController.dispose();
    _monthlyAmountController.dispose();
    _monthsController.dispose();
    _paidMonthsController.dispose();
    _notesController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final bottomInset = MediaQuery.of(context).viewInsets.bottom;

    return SafeArea(
      child: Padding(
        padding: EdgeInsets.only(bottom: bottomInset),
        child: ConstrainedBox(
          constraints: BoxConstraints(
            maxHeight: MediaQuery.of(context).size.height * 0.9,
          ),
          child: SingleChildScrollView(
            padding: const EdgeInsets.fromLTRB(20, 12, 20, 24),
            child: Form(
              key: _formKey,
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  // Drag handle
                  Center(
                    child: Container(
                      width: 40,
                      height: 4,
                      decoration: BoxDecoration(
                        color: AppColors.borderLight,
                        borderRadius: BorderRadius.circular(2),
                      ),
                    ),
                  ),
                  const SizedBox(height: 16),

                  Row(
                    children: [
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              _isEdit ? 'Edit Credit Plan' : 'Add Credit / Installment',
                              style: const TextStyle(
                                color: AppColors.textPrimary,
                                fontSize: 18,
                                fontWeight: FontWeight.bold,
                              ),
                            ),
                            const SizedBox(height: 2),
                            const Text(
                              'Enter monthly payment & duration. Balance updates when paid.',
                              style: TextStyle(color: AppColors.textMuted, fontSize: 12),
                            ),
                          ],
                        ),
                      ),
                      IconButton(
                        icon: const Icon(Icons.close_rounded, color: AppColors.textMuted),
                        onPressed: () => Navigator.pop(context),
                      ),
                    ],
                  ),
                  const SizedBox(height: 16),

                  // Title
                  TextFormField(
                    controller: _titleController,
                    style: const TextStyle(color: AppColors.textPrimary),
                    decoration: const InputDecoration(
                      labelText: 'Title',
                      hintText: 'e.g. Phone Installment, SPayLater',
                      prefixIcon: Icon(Icons.credit_card_rounded, size: 20),
                    ),
                    validator: (v) =>
                        (v == null || v.trim().isEmpty) ? 'Title is required' : null,
                  ),
                  const SizedBox(height: 12),

                  // Provider
                  TextFormField(
                    controller: _providerController,
                    style: const TextStyle(color: AppColors.textPrimary),
                    decoration: const InputDecoration(
                      labelText: 'Provider (Optional)',
                      hintText: 'e.g. BCA, Kredivo, SPayLater',
                      prefixIcon: Icon(Icons.account_balance_rounded, size: 20),
                    ),
                  ),
                  const SizedBox(height: 12),

                  // Monthly payment + Duration
                  Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Expanded(
                        flex: 3,
                        child: TextFormField(
                          controller: _monthlyAmountController,
                          keyboardType: TextInputType.number,
                          inputFormatters: [
                            FilteringTextInputFormatter.digitsOnly,
                            const ThousandsSeparatorInputFormatter(),
                          ],
                          style: const TextStyle(
                            color: AppColors.textPrimary,
                            fontWeight: FontWeight.bold,
                          ),
                          decoration: const InputDecoration(
                            labelText: 'Monthly Payment',
                            prefixText: 'Rp ',
                            hintText: '500.000',
                          ),
                          validator: (v) {
                            final val = double.tryParse((v ?? '').replaceAll(RegExp(r'\D'), '')) ?? 0;
                            if (val < 1) return 'Required';
                            return null;
                          },
                        ),
                      ),
                      const SizedBox(width: 10),
                      Expanded(
                        flex: 2,
                        child: TextFormField(
                          controller: _monthsController,
                          keyboardType: TextInputType.number,
                          inputFormatters: [FilteringTextInputFormatter.digitsOnly],
                          style: const TextStyle(
                            color: AppColors.textPrimary,
                            fontWeight: FontWeight.bold,
                          ),
                          decoration: const InputDecoration(
                            labelText: 'Months',
                            hintText: '6',
                          ),
                          validator: (v) {
                            final m = int.tryParse(v ?? '') ?? 0;
                            if (m < 1 || m > 360) return '1-360';
                            if (_isEdit && m < widget.credit!.paidInstallments) {
                              return '>= ${widget.credit!.paidInstallments}';
                            }
                            return null;
                          },
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 10),

                  // Quick tenor chips
                  Wrap(
                    spacing: 8,
                    runSpacing: 6,
                    children: _tenorPresets.map((m) {
                      final isSelected = _months == m;
                      return ChoiceChip(
                        label: Text(m == 1 ? '1 mo (Bill)' : '$m mo'),
                        selected: isSelected,
                        selectedColor: AppColors.primary,
                        backgroundColor: AppColors.surfaceVariant,
                        labelStyle: TextStyle(
                          color: isSelected ? Colors.white : AppColors.textSecondary,
                          fontSize: 12,
                          fontWeight: isSelected ? FontWeight.bold : FontWeight.normal,
                        ),
                        onSelected: (_) {
                          AppHaptics.selection();
                          _monthsController.text = m.toString();
                        },
                      );
                    }).toList(),
                  ),
                  const SizedBox(height: 12),

                  // Auto-calculated Total Commitment preview
                  Container(
                    padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
                    decoration: BoxDecoration(
                      color: AppColors.secondary.withValues(alpha: 0.12),
                      borderRadius: BorderRadius.circular(14),
                      border: Border.all(
                        color: AppColors.secondary.withValues(alpha: 0.35),
                      ),
                    ),
                    child: Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            const Text(
                              'Total Commitment (Auto)',
                              style: TextStyle(
                                color: AppColors.textSecondary,
                                fontSize: 11,
                                fontWeight: FontWeight.w600,
                              ),
                            ),
                            Text(
                              '${CurrencyFormatter.format(_monthlyAmount)} × $_months mo',
                              style: const TextStyle(color: AppColors.textMuted, fontSize: 11),
                            ),
                          ],
                        ),
                        Text(
                          CurrencyFormatter.format(_totalCommitment),
                          style: const TextStyle(
                            color: AppColors.textPrimary,
                            fontSize: 15,
                            fontWeight: FontWeight.bold,
                          ),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(height: 12),

                  // Due Date picker
                  Material(
                    color: AppColors.surfaceVariant,
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(14),
                      side: const BorderSide(color: AppColors.border),
                    ),
                    clipBehavior: Clip.antiAlias,
                    child: InkWell(
                      onTap: _pickDueDate,
                      child: Padding(
                        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
                        child: Row(
                          children: [
                            const Icon(
                              Icons.calendar_today_rounded,
                              size: 18,
                              color: AppColors.primaryLight,
                            ),
                            const SizedBox(width: 12),
                            Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                  _isEdit ? 'Next Due Date' : 'First Due Date',
                                  style: const TextStyle(
                                    color: AppColors.textMuted,
                                    fontSize: 10,
                                  ),
                                ),
                                Text(
                                  CurrencyFormatter.formatDisplayDate(
                                    _toYmd(_dueDate),
                                  ),
                                  style: const TextStyle(
                                    color: AppColors.textPrimary,
                                    fontSize: 13,
                                    fontWeight: FontWeight.w600,
                                  ),
                                ),
                              ],
                            ),
                            const Spacer(),
                            const Icon(
                              Icons.edit_calendar_rounded,
                              size: 18,
                              color: AppColors.textMuted,
                            ),
                          ],
                        ),
                      ),
                    ),
                  ),
                  const SizedBox(height: 12),

                  // Reminder lead time + Already paid months
                  Row(
                    children: [
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            const Text(
                              'Remind Before Due',
                              style: TextStyle(
                                color: AppColors.textMuted,
                                fontSize: 11,
                                fontWeight: FontWeight.w500,
                              ),
                            ),
                            const SizedBox(height: 6),
                            Row(
                              children: _reminderPresets.map((d) {
                                final isSelected = _reminderDaysBefore == d;
                                return Expanded(
                                  child: Padding(
                                    padding: const EdgeInsets.only(right: 6),
                                    child: GestureDetector(
                                      onTap: () {
                                        AppHaptics.selection();
                                        setState(() => _reminderDaysBefore = d);
                                      },
                                      child: Container(
                                        padding: const EdgeInsets.symmetric(vertical: 10),
                                        decoration: BoxDecoration(
                                          color: isSelected
                                              ? AppColors.warning
                                              : AppColors.surfaceVariant,
                                          borderRadius: BorderRadius.circular(10),
                                          border: Border.all(
                                            color: isSelected
                                                ? AppColors.warning
                                                : AppColors.border,
                                          ),
                                        ),
                                        alignment: Alignment.center,
                                        child: Text(
                                          '${d}d',
                                          style: TextStyle(
                                            color: isSelected
                                                ? Colors.black
                                                : AppColors.textSecondary,
                                            fontWeight: FontWeight.bold,
                                            fontSize: 12,
                                          ),
                                        ),
                                      ),
                                    ),
                                  ),
                                );
                              }).toList(),
                            ),
                          ],
                        ),
                      ),
                      if (!_isEdit) ...[
                        const SizedBox(width: 10),
                        SizedBox(
                          width: 115,
                          child: TextFormField(
                            controller: _paidMonthsController,
                            keyboardType: TextInputType.number,
                            inputFormatters: [FilteringTextInputFormatter.digitsOnly],
                            style: const TextStyle(color: AppColors.textPrimary),
                            decoration: const InputDecoration(
                              labelText: 'Already Paid',
                              hintText: '0',
                            ),
                          ),
                        ),
                      ],
                    ],
                  ),
                  const SizedBox(height: 12),

                  // Expense Category Dropdown
                  if (!_loadingCategories && _expenseCategories.isNotEmpty) ...[
                    DropdownButtonFormField<String>(
                      initialValue: _expenseCategories.any((c) => c.id == _selectedCategoryId)
                          ? _selectedCategoryId
                          : _expenseCategories.first.id,
                      dropdownColor: AppColors.surfaceVariant,
                      style: const TextStyle(color: AppColors.textPrimary, fontSize: 14),
                      decoration: const InputDecoration(
                        labelText: 'Expense Category',
                        prefixIcon: Icon(Icons.category_rounded, size: 18),
                      ),
                      items: _expenseCategories
                          .map(
                            (cat) => DropdownMenuItem(
                              value: cat.id,
                              child: Text(cat.name),
                            ),
                          )
                          .toList(),
                      onChanged: (val) => setState(() => _selectedCategoryId = val),
                    ),
                    const SizedBox(height: 12),
                  ],

                  // Notes
                  TextFormField(
                    controller: _notesController,
                    maxLines: 2,
                    style: const TextStyle(color: AppColors.textPrimary, fontSize: 13),
                    decoration: const InputDecoration(
                      labelText: 'Notes (Optional)',
                      hintText: 'Account number, promo info, etc.',
                    ),
                  ),
                  const SizedBox(height: 20),

                  SizedBox(
                    width: double.infinity,
                    child: ElevatedButton(
                      style: ElevatedButton.styleFrom(
                        backgroundColor: AppColors.primary,
                        padding: const EdgeInsets.symmetric(vertical: 14),
                      ),
                      onPressed: _isSaving ? null : _submit,
                      child: _isSaving
                          ? const SizedBox(
                              width: 20,
                              height: 20,
                              child: CircularProgressIndicator(
                                strokeWidth: 2,
                                color: Colors.white,
                              ),
                            )
                          : Text(_isEdit ? 'Save Changes' : 'Create Credit Plan'),
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}
