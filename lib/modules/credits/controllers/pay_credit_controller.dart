import 'package:flutter/material.dart';
import 'package:get/get.dart';
import '../../../core/constants/api_endpoints.dart';
import '../../../core/network/api_client.dart';
import '../../../core/services/storage_service.dart';
import '../../../core/utils/app_haptics.dart';
import '../../../core/utils/currency_formatter.dart';
import '../../transactions/models/transaction_model.dart';
import '../models/credit_model.dart';
import 'credit_controller.dart';

class PayCreditController extends GetxController {
  final CreditModel credit;
  final bool initialPayOff;

  PayCreditController({
    required this.credit,
    this.initialPayOff = false,
  });

  bool get canFullPayOff => credit.remainingInstallments > 1;
  bool get isAmountEditable => isPayOff.value;

  late final RxBool isPayOff;
  late final RxString rawAmount;
  final amountError = RxnString();
  final selectedDate = Rx<DateTime>(DateTime.now());
  final isSubmitting = false.obs;

  final selectedLinkedIncomeId = RxnString();
  final selectedLinkedIncomeTitle = RxnString();
  final selectedLinkedIncomeDate = Rxn<DateTime>();
  final availableIncomes = <TransactionModel>[].obs;
  final isLoadingIncomes = false.obs;
  final isLoadingMoreIncomes = false.obs;
  final hasMoreIncomes = true.obs;
  final incomePage = 1.obs;
  final incomeSearchQuery = ''.obs;

  final TextEditingController noteController = TextEditingController();
  final TextEditingController incomeSearchController = TextEditingController();
  final ScrollController incomeScrollController = ScrollController();

  double get amountValue => double.tryParse(rawAmount.value) ?? 0.0;

  @override
  void onInit() {
    super.onInit();
    final payOffStart = initialPayOff && canFullPayOff;
    isPayOff = payOffStart.obs;
    final initialValue = payOffStart ? credit.remainingAmount : credit.installmentAmount;
    rawAmount = initialValue.round().toString().obs;

    final storage = Get.isRegistered<StorageService>() ? Get.find<StorageService>() : null;
    final userTz = storage?.user?['timezone']?.toString();
    final today = CurrencyFormatter.nowInTimezone(userTz);
    selectedDate.value = DateTime(today.year, today.month, today.day);

    incomeScrollController.addListener(_onIncomeScroll);
    loadAvailableIncomes(reset: true);
  }

  void _onIncomeScroll() {
    if (!incomeScrollController.hasClients) return;
    if (incomeScrollController.position.pixels >=
        incomeScrollController.position.maxScrollExtent - 100) {
      loadMoreIncomes();
    }
  }

  void setPayOffMode(bool payOff) {
    if (!canFullPayOff) return;
    AppHaptics.selection();
    isPayOff.value = payOff;
    amountError.value = null;
    final target = payOff ? credit.remainingAmount : credit.installmentAmount;
    rawAmount.value = target.round().toString();
  }

  void onNumpadPress(String key) {
    if (!isAmountEditable) return;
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

  Future<void> pickDate(BuildContext context) async {
    final picked = await showDatePicker(
      context: context,
      initialDate: selectedDate.value,
      firstDate: DateTime(2020),
      lastDate: DateTime(2035),
      builder: (context, child) {
        return Theme(
          data: ThemeData.dark().copyWith(
            colorScheme: ColorScheme.dark(
              primary: isPayOff.value ? const Color(0xFF6366F1) : const Color(0xFF10B981),
              surface: const Color(0xFF1E293B),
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

  Future<void> loadAvailableIncomes({bool reset = false}) async {
    if (reset) {
      incomePage.value = 1;
      hasMoreIncomes.value = true;
      availableIncomes.clear();
    }
    if (isLoadingIncomes.value || isLoadingMoreIncomes.value) return;

    if (!Get.isRegistered<ApiClient>()) {
      return;
    }

    if (incomePage.value == 1) {
      isLoadingIncomes.value = true;
    } else {
      isLoadingMoreIncomes.value = true;
    }

    try {
      final api = Get.find<ApiClient>();
      final response = await api.get(
        ApiEndpoints.availableIncomes,
        queryParameters: {
          'page': incomePage.value,
          'limit': 10,
          if (incomeSearchQuery.value.trim().isNotEmpty)
            'search': incomeSearchQuery.value.trim(),
        },
      );

      final raw = response.data;
      final payload = raw is Map && raw['data'] != null ? raw['data'] : raw;
      final rawList = payload is Map && payload['incomes'] is List
          ? payload['incomes'] as List
          : (payload is List ? payload : []);
      final list = rawList
          .map((e) => TransactionModel.fromJson(Map<String, dynamic>.from(e as Map)))
          .toList();

      bool more = list.length >= 10;
      if (payload is Map && payload['pagination'] is Map) {
        more = payload['pagination']['hasMore'] == true;
      }

      if (!Get.isRegistered<ApiClient>()) {
      return;
    }

    if (incomePage.value == 1) {
        availableIncomes.assignAll(list);
      } else {
        final existingIds = availableIncomes.map((e) => e.id).toSet();
        availableIncomes.addAll(list.where((e) => !existingIds.contains(e.id)));
      }
      hasMoreIncomes.value = more;
    } catch (_) {
      // Optional funding link
    } finally {
      isLoadingIncomes.value = false;
      isLoadingMoreIncomes.value = false;
    }
  }

  void loadMoreIncomes() {
    if (!hasMoreIncomes.value || isLoadingIncomes.value || isLoadingMoreIncomes.value) {
      return;
    }
    incomePage.value++;
    loadAvailableIncomes();
  }

  void searchIncomes(String query) {
    incomeSearchQuery.value = query;
    loadAvailableIncomes(reset: true);
  }

  void selectLinkedIncome(TransactionModel? income) {
    AppHaptics.selection();
    if (income == null) {
      selectedLinkedIncomeId.value = null;
      selectedLinkedIncomeTitle.value = null;
      selectedLinkedIncomeDate.value = null;
    } else {
      selectedLinkedIncomeId.value = income.id;
      selectedLinkedIncomeTitle.value = income.description;
      selectedLinkedIncomeDate.value = income.date;
    }
  }

  String _toYmd(DateTime dt) {
    final y = dt.year.toString().padLeft(4, '0');
    final m = dt.month.toString().padLeft(2, '0');
    final d = dt.day.toString().padLeft(2, '0');
    return '$y-$m-$d';
  }

  Future<void> submit() async {
    final amount = isPayOff.value ? amountValue : credit.installmentAmount;
    if (isPayOff.value && amount < 1) {
      AppHaptics.medium();
      amountError.value = 'Payoff amount must be greater than 0';
      return;
    }
    amountError.value = null;

    isSubmitting.value = true;
    try {
      final creditCtrl = Get.find<CreditController>();
      final linkedId = selectedLinkedIncomeId.value;
      final note = noteController.text.trim();

      final ok = await creditCtrl.payInstallment(credit, {
        'amount': amount,
        'paidAt': _toYmd(selectedDate.value),
        'payOff': isPayOff.value,
        if (linkedId != null && linkedId.isNotEmpty) 'linkedIncomeId': linkedId,
        if (note.isNotEmpty) 'note': note,
      });

      if (ok) {
        Get.back(result: true);
      }
    } finally {
      isSubmitting.value = false;
    }
  }

  @override
  void onClose() {
    noteController.dispose();
    incomeSearchController.dispose();
    incomeScrollController.dispose();
    super.onClose();
  }
}
