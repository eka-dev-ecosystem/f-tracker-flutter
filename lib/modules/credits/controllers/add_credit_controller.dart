import 'package:flutter/material.dart';
import 'package:get/get.dart';
import '../../../core/network/api_client.dart';
import '../../../core/services/storage_service.dart';
import '../../../core/utils/app_haptics.dart';
import '../../../core/utils/currency_formatter.dart';
import '../../categories/controllers/category_controller.dart';
import '../../categories/models/category_model.dart';
import '../../categories/repositories/category_repository.dart';
import '../models/credit_model.dart';
import 'credit_controller.dart';

class AddCreditController extends GetxController {
  final CreditModel? editingCredit;

  AddCreditController({this.editingCredit});

  final rawAmount = '0'.obs;
  final totalInstallments = 1.obs;
  final paidInstallments = 0.obs;
  final selectedDate = Rx<DateTime>(DateTime.now());
  final reminderDaysBefore = 3.obs;
  final selectedCategoryId = RxnString();
  final expenseCategories = <CategoryModel>[].obs;
  final showExtraFields = false.obs;
  final isLoadingCategories = false.obs;
  final isSubmitting = false.obs;

  // Inline field-level validation errors
  final titleError = RxnString();
  final amountError = RxnString();
  final tenorError = RxnString();
  final paidMonthsError = RxnString();

  final TextEditingController titleController = TextEditingController();
  final TextEditingController providerController = TextEditingController();
  final TextEditingController notesController = TextEditingController();

  bool get isEdit => editingCredit != null;
  double get amountValue => double.tryParse(rawAmount.value) ?? 0.0;
  double get totalCommitment => amountValue * totalInstallments.value;

  static const List<int> tenorPresets = [1, 3, 6, 12, 24];
  static const List<int> reminderPresets = [1, 3, 7];

  @override
  void onInit() {
    super.onInit();
    final c = editingCredit;
    final storage = Get.isRegistered<StorageService>() ? Get.find<StorageService>() : null;
    final userTz = storage?.user?['timezone']?.toString();
    final today = CurrencyFormatter.nowInTimezone(userTz);

    if (c != null) {
      titleController.text = c.title;
      providerController.text = c.provider;
      notesController.text = c.notes;
      rawAmount.value = c.installmentAmount.round().toString();
      totalInstallments.value = c.totalInstallments.clamp(1, 360);
      paidInstallments.value = c.paidInstallments.clamp(0, c.totalInstallments);
      selectedDate.value = c.nextDueDate ?? c.startDate;
      reminderDaysBefore.value = c.reminderDaysBefore;
      selectedCategoryId.value = c.category?.id;
      showExtraFields.value = c.provider.trim().isNotEmpty || c.notes.trim().isNotEmpty;
    } else {
      selectedDate.value = DateTime(today.year, today.month, today.day);
    }

    titleController.addListener(() {
      if (titleError.value != null) titleError.value = null;
    });

    _loadExpenseCategories();
  }

  Future<void> _loadExpenseCategories() async {
    isLoadingCategories.value = true;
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
      expenseCategories.assignAll(expenses);

      if (selectedCategoryId.value == null && expenses.isNotEmpty) {
        final billCat = expenses.firstWhereOrNull(
          (e) => e.name.toLowerCase().contains('tagihan'),
        );
        selectedCategoryId.value = billCat?.id ?? expenses.first.id;
      }
    } catch (_) {
      // Allow saving without category; backend falls back to Tagihan & Utilitas
    } finally {
      isLoadingCategories.value = false;
    }
  }

  void onNumpadPress(String key) {
    AppHaptics.light();
    amountError.value = null;
    if (key == 'back') {
      if (rawAmount.value.length > 1) {
        rawAmount.value = rawAmount.value.substring(0, rawAmount.value.length - 1);
      } else {
        rawAmount.value = '0';
      }
    } else if (key == '000') {
      if (rawAmount.value != '0' && rawAmount.value.length < 12) {
        rawAmount.value += '000';
      }
    } else {
      if (rawAmount.value == '0') {
        rawAmount.value = key;
      } else if (rawAmount.value.length < 12) {
        rawAmount.value += key;
      }
    }
  }

  void setTenor(int months) {
    AppHaptics.selection();
    tenorError.value = null;
    paidMonthsError.value = null;
    final minMonths = isEdit ? (editingCredit!.paidInstallments.clamp(1, 360)) : 1;
    final clamped = months.clamp(minMonths, 360);
    totalInstallments.value = clamped;
    if (!isEdit && paidInstallments.value >= clamped) {
      paidInstallments.value = (clamped - 1).clamp(0, 359);
    }
  }

  void incrementPaidMonths() {
    if (isEdit) return;
    paidMonthsError.value = null;
    if (paidInstallments.value < totalInstallments.value - 1) {
      AppHaptics.selection();
      paidInstallments.value++;
    }
  }

  void decrementPaidMonths() {
    if (isEdit) return;
    paidMonthsError.value = null;
    if (paidInstallments.value > 0) {
      AppHaptics.selection();
      paidInstallments.value--;
    }
  }

  void setReminderDays(int days) {
    AppHaptics.selection();
    reminderDaysBefore.value = days;
  }

  void selectCategory(String? categoryId) {
    AppHaptics.selection();
    if (selectedCategoryId.value == categoryId) {
      selectedCategoryId.value = null;
    } else {
      selectedCategoryId.value = categoryId;
    }
  }

  void toggleExtraFields() {
    AppHaptics.selection();
    showExtraFields.value = !showExtraFields.value;
  }

  Future<void> pickDate(BuildContext context) async {
    final picked = await showDatePicker(
      context: context,
      initialDate: selectedDate.value,
      firstDate: DateTime(2020),
      lastDate: DateTime(2035),
      builder: (context, child) {
        return Theme(
          data: ThemeData.dark().copyWith(
            colorScheme: const ColorScheme.dark(
              primary: Color(0xFF6366F1),
              surface: Color(0xFF1E293B),
              onSurface: Colors.white,
            ),
          ),
          child: child!,
        );
      },
    );
    if (picked != null) {
      selectedDate.value = DateTime(picked.year, picked.month, picked.day);
    }
  }

  String _toYmd(DateTime dt) {
    final y = dt.year.toString().padLeft(4, '0');
    final m = dt.month.toString().padLeft(2, '0');
    final d = dt.day.toString().padLeft(2, '0');
    return '$y-$m-$d';
  }

  Future<void> submit() async {
    final title = titleController.text.trim();
    final monthly = amountValue;
    final months = totalInstallments.value;
    final paid = paidInstallments.value;

    bool hasError = false;
    if (title.isEmpty) {
      titleError.value = 'Please enter a credit title';
      hasError = true;
    } else {
      titleError.value = null;
    }
    if (monthly < 1) {
      amountError.value = 'Monthly payment must be greater than 0';
      hasError = true;
    } else {
      amountError.value = null;
    }
    if (months < 1 || months > 360) {
      tenorError.value = 'Duration must be between 1 and 360 months';
      hasError = true;
    } else if (isEdit && months < editingCredit!.paidInstallments) {
      tenorError.value =
          'Duration must be at least ${editingCredit!.paidInstallments} months';
      hasError = true;
    } else {
      tenorError.value = null;
    }
    if (!isEdit && paid >= months) {
      paidMonthsError.value = 'Already paid must be less than total duration';
      hasError = true;
    } else {
      paidMonthsError.value = null;
    }

    if (hasError) {
      AppHaptics.medium();
      return;
    }

    isSubmitting.value = true;
    try {
      final creditCtrl = Get.find<CreditController>();
      final dateStr = _toYmd(selectedDate.value);
      final body = <String, dynamic>{
        'title': title,
        'provider': providerController.text.trim(),
        'installmentAmount': monthly,
        'totalInstallments': months,
        'nextDueDate': dateStr,
        'dueDay': selectedDate.value.day,
        'reminderDaysBefore': reminderDaysBefore.value,
        'category': selectedCategoryId.value,
        'notes': notesController.text.trim(),
      };

      bool ok;
      if (isEdit) {
        ok = await creditCtrl.updateCredit(editingCredit!.id, body);
      } else {
        body['startDate'] = dateStr;
        body['paidInstallments'] = paid;
        ok = await creditCtrl.createCredit(body);
      }

      if (ok) {
        Get.back(result: true);
      }
    } finally {
      isSubmitting.value = false;
    }
  }

  @override
  void onClose() {
    titleController.dispose();
    providerController.dispose();
    notesController.dispose();
    super.onClose();
  }
}
