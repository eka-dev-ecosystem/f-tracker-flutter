import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:get/get.dart';
import '../../../../core/constants/api_endpoints.dart';
import '../../../../core/network/api_client.dart';
import '../../../../core/theme/app_colors.dart';
import '../../../../core/utils/currency_formatter.dart';
import '../../controllers/credit_controller.dart';
import '../../models/credit_model.dart';

class CreditPaySheet extends StatefulWidget {
  final CreditModel credit;
  final VoidCallback? onPaid;

  const CreditPaySheet({super.key, required this.credit, this.onPaid});

  static Future<void> show(
    BuildContext context,
    CreditModel credit, {
    VoidCallback? onPaid,
  }) {
    return showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: AppColors.surface,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
      ),
      builder: (_) => CreditPaySheet(credit: credit, onPaid: onPaid),
    );
  }

  @override
  State<CreditPaySheet> createState() => _CreditPaySheetState();
}

class _CreditPaySheetState extends State<CreditPaySheet> {
  late final TextEditingController _amountController;
  final _noteController = TextEditingController();
  DateTime _paidAt = DateTime.now();
  String? _selectedIncomeId;
  List<Map<String, dynamic>> _incomes = [];
  bool _loadingIncomes = false;
  bool _isSubmitting = false;

  @override
  void initState() {
    super.initState();
    _amountController = TextEditingController(
      text: CurrencyFormatter.formatNumber(widget.credit.installmentAmount.toInt()),
    );
    _paidAt = DateTime(_paidAt.year, _paidAt.month, _paidAt.day);
    _loadAvailableIncomes();
  }

  Future<void> _loadAvailableIncomes() async {
    setState(() => _loadingIncomes = true);
    try {
      final api = Get.find<ApiClient>();
      final response = await api.get(
        ApiEndpoints.availableIncomes,
        queryParameters: {'page': 1, 'limit': 20},
      );
      final data = response.data;
      final payload = data is Map && data['data'] != null ? data['data'] : data;
      final rawList = payload is Map && payload['incomes'] is List
          ? payload['incomes'] as List
          : (payload is List ? payload : []);
      if (mounted) {
        setState(() {
          _incomes = rawList
              .map((e) => Map<String, dynamic>.from(e as Map))
              .toList();
        });
      }
    } catch (_) {
      // Optional funding link
    } finally {
      if (mounted) setState(() => _loadingIncomes = false);
    }
  }

  Future<void> _pickDate() async {
    final picked = await showDatePicker(
      context: context,
      initialDate: _paidAt,
      firstDate: DateTime(2020),
      lastDate: DateTime(2035),
      builder: (context, child) {
        return Theme(
          data: Theme.of(context).copyWith(
            colorScheme: const ColorScheme.dark(
              primary: AppColors.income,
              surface: AppColors.surface,
              onSurface: AppColors.textPrimary,
            ),
          ),
          child: child!,
        );
      },
    );
    if (picked != null) {
      setState(() => _paidAt = DateTime(picked.year, picked.month, picked.day));
    }
  }

  String _toYmd(DateTime dt) {
    final y = dt.year.toString().padLeft(4, '0');
    final m = dt.month.toString().padLeft(2, '0');
    final d = dt.day.toString().padLeft(2, '0');
    return '$y-$m-$d';
  }

  Future<void> _confirmPay() async {
    final amount = double.tryParse(_amountController.text.replaceAll(RegExp(r'\D'), '')) ?? 0;
    if (amount < 1) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Please enter a valid payment amount'),
          backgroundColor: AppColors.error,
        ),
      );
      return;
    }

    setState(() => _isSubmitting = true);
    final controller = Get.find<CreditController>();
    final ok = await controller.payInstallment(widget.credit, {
      'amount': amount,
      'paidAt': _toYmd(_paidAt),
      if (_selectedIncomeId != null) 'linkedIncomeId': _selectedIncomeId,
      if (_noteController.text.trim().isNotEmpty) 'note': _noteController.text.trim(),
    });

    if (mounted) {
      setState(() => _isSubmitting = false);
      if (ok) {
        widget.onPaid?.call();
        Navigator.pop(context);
      }
    }
  }

  @override
  void dispose() {
    _amountController.dispose();
    _noteController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final bottomInset = MediaQuery.of(context).viewInsets.bottom;
    final nextInstallment = widget.credit.paidInstallments + 1;
    final badgeText = widget.credit.totalInstallments == 1
        ? 'Single Payment'
        : 'Installment $nextInstallment of ${widget.credit.totalInstallments}';

    return SafeArea(
      child: Padding(
        padding: EdgeInsets.only(bottom: bottomInset),
        child: SingleChildScrollView(
          padding: const EdgeInsets.fromLTRB(20, 12, 20, 24),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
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

              Container(
                padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                decoration: BoxDecoration(
                  color: AppColors.income.withValues(alpha: 0.15),
                  borderRadius: BorderRadius.circular(8),
                ),
                child: Text(
                  badgeText.toUpperCase(),
                  style: const TextStyle(
                    color: AppColors.income,
                    fontSize: 10,
                    fontWeight: FontWeight.bold,
                    letterSpacing: 0.5,
                  ),
                ),
              ),
              const SizedBox(height: 8),

              Text(
                widget.credit.title,
                style: const TextStyle(
                  color: AppColors.textPrimary,
                  fontSize: 20,
                  fontWeight: FontWeight.bold,
                ),
              ),
              if (widget.credit.provider.isNotEmpty) ...[
                const SizedBox(height: 2),
                Text(
                  widget.credit.provider,
                  style: const TextStyle(color: AppColors.textMuted, fontSize: 12),
                ),
              ],
              const SizedBox(height: 16),

              TextField(
                controller: _amountController,
                keyboardType: TextInputType.number,
                inputFormatters: [
                  FilteringTextInputFormatter.digitsOnly,
                  const ThousandsSeparatorInputFormatter(),
                ],
                style: const TextStyle(
                  color: AppColors.textPrimary,
                  fontSize: 18,
                  fontWeight: FontWeight.bold,
                ),
                decoration: const InputDecoration(
                  labelText: 'Payment Amount',
                  prefixText: 'Rp ',
                  hintText: '500.000',
                  helperText: 'Creates an Expense transaction and deducts your balance.',
                ),
              ),
              const SizedBox(height: 12),

              // Payment Date
              Material(
                color: AppColors.surfaceVariant,
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(14),
                  side: const BorderSide(color: AppColors.border),
                ),
                clipBehavior: Clip.antiAlias,
                child: InkWell(
                  onTap: _pickDate,
                  child: Padding(
                    padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
                    child: Row(
                      children: [
                        const Icon(Icons.calendar_today_rounded, size: 18, color: AppColors.income),
                        const SizedBox(width: 12),
                        Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            const Text(
                              'Payment Date',
                              style: TextStyle(color: AppColors.textMuted, fontSize: 10),
                            ),
                            Text(
                              CurrencyFormatter.formatDisplayDate(
                                _toYmd(_paidAt),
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
                        const Icon(Icons.edit_calendar_rounded, size: 18, color: AppColors.textMuted),
                      ],
                    ),
                  ),
                ),
              ),
              const SizedBox(height: 12),

              // Optional Linked Income Dropdown
              DropdownButtonFormField<String?>(
                initialValue: _selectedIncomeId,
                dropdownColor: AppColors.surfaceVariant,
                style: const TextStyle(color: AppColors.textPrimary, fontSize: 13),
                isExpanded: true,
                decoration: InputDecoration(
                  labelText: 'Funded By (Optional Linked Income)',
                  prefixIcon: const Icon(Icons.link_rounded, size: 18),
                  suffixIcon: _loadingIncomes
                      ? const Padding(
                          padding: EdgeInsets.all(12),
                          child: SizedBox(
                            width: 16,
                            height: 16,
                            child: CircularProgressIndicator(strokeWidth: 2),
                          ),
                        )
                      : null,
                ),
                items: [
                  const DropdownMenuItem<String?>(
                    value: null,
                    child: Text('General Balance (No link)'),
                  ),
                  ..._incomes.map((inc) {
                    final id = inc['_id']?.toString() ?? inc['id']?.toString() ?? '';
                    final desc = inc['description']?.toString() ?? 'Income';
                    final rem = (inc['remainingAmount'] as num?)?.toDouble() ??
                        (inc['amount'] as num?)?.toDouble() ??
                        0.0;
                    return DropdownMenuItem<String?>(
                      value: id,
                      child: Text(
                        '$desc (Rem: ${CurrencyFormatter.formatCompact(rem)})',
                        overflow: TextOverflow.ellipsis,
                      ),
                    );
                  }),
                ],
                onChanged: (val) => setState(() => _selectedIncomeId = val),
              ),
              const SizedBox(height: 12),

              TextField(
                controller: _noteController,
                style: const TextStyle(color: AppColors.textPrimary, fontSize: 13),
                decoration: const InputDecoration(
                  labelText: 'Note (Optional)',
                  hintText: 'e.g. Paid via m-banking',
                ),
              ),
              const SizedBox(height: 20),

              SizedBox(
                width: double.infinity,
                child: ElevatedButton.icon(
                  style: ElevatedButton.styleFrom(
                    backgroundColor: AppColors.income,
                    padding: const EdgeInsets.symmetric(vertical: 14),
                  ),
                  icon: _isSubmitting
                      ? const SizedBox.shrink()
                      : const Icon(Icons.check_circle_rounded, color: Colors.white),
                  onPressed: _isSubmitting ? null : _confirmPay,
                  label: _isSubmitting
                      ? const SizedBox(
                          width: 20,
                          height: 20,
                          child: CircularProgressIndicator(
                            strokeWidth: 2,
                            color: Colors.white,
                          ),
                        )
                      : const Text('Confirm Payment'),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
