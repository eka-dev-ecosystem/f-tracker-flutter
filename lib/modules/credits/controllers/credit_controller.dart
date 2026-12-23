import 'package:get/get.dart';
import '../../../core/services/logger_service.dart';
import '../../../core/services/snackbar_service.dart';
import '../../../core/services/storage_service.dart';
import '../../../core/utils/app_error_handler.dart';
import '../../../core/utils/app_haptics.dart';
import '../../dashboard/controllers/dashboard_controller.dart';
import '../../transactions/controllers/transaction_controller.dart';
import '../models/credit_model.dart';
import '../repositories/credit_repository.dart';

class CreditController extends GetxController {
  final CreditRepository repository;

  CreditController({required this.repository});

  final credits = <CreditModel>[].obs;
  final summary = const CreditSummaryModel().obs;
  final selectedFilter = 'active'.obs; // 'active', 'urgent', 'completed', 'all'
  final searchQuery = ''.obs;
  final isLoading = false.obs;
  final isSubmitting = false.obs;

  StorageService get storageService => Get.find<StorageService>();

  @override
  void onInit() {
    super.onInit();
    _loadCachedCredits();
    fetchCredits();
  }

  void _loadCachedCredits() {
    final cached = storageService.cachedCredits;
    if (cached.isNotEmpty) {
      try {
        final list = cached
            .map((e) => CreditModel.fromJson(Map<String, dynamic>.from(e)))
            .toList();
        credits.assignAll(list);
      } catch (_) {}
    }
  }

  Future<void> fetchCredits() async {
    try {
      isLoading.value = true;
      final res = await repository.getCredits(
        status: selectedFilter.value,
        search: searchQuery.value,
      );
      credits.assignAll(res.items);
      summary.value = res.summary;
      if (selectedFilter.value == 'active' && searchQuery.value.trim().isEmpty) {
        storageService.saveCachedCredits(res.items.map((e) => e.toJson()).toList());
      }
    } catch (e) {
      LoggerService.e('Failed to fetch credits: $e', tag: 'CreditController');
      if (credits.isEmpty) _loadCachedCredits();
    } finally {
      isLoading.value = false;
    }
  }

  void setFilter(String filter) {
    AppHaptics.selection();
    selectedFilter.value = filter;
    fetchCredits();
  }

  void setSearch(String query) {
    searchQuery.value = query;
    fetchCredits();
  }

  Future<bool> createCredit(Map<String, dynamic> body) async {
    try {
      isSubmitting.value = true;
      await repository.createCredit(body);
      AppHaptics.medium();
      await fetchCredits();
      _refreshRelatedControllers();
      SnackbarService.success('Credit plan added successfully');
      return true;
    } catch (e) {
      SnackbarService.error(AppErrorHandler.getMessage(e, fallback: 'Failed to create credit plan'));
      return false;
    } finally {
      isSubmitting.value = false;
    }
  }

  Future<bool> updateCredit(String id, Map<String, dynamic> body) async {
    try {
      isSubmitting.value = true;
      await repository.updateCredit(id, body);
      AppHaptics.light();
      await fetchCredits();
      _refreshRelatedControllers();
      SnackbarService.success('Credit plan updated successfully');
      return true;
    } catch (e) {
      SnackbarService.error(AppErrorHandler.getMessage(e, fallback: 'Failed to update credit plan'));
      return false;
    } finally {
      isSubmitting.value = false;
    }
  }

  Future<bool> deleteCredit(CreditModel credit) async {
    try {
      isSubmitting.value = true;
      await repository.deleteCredit(credit.id);
      AppHaptics.light();
      await fetchCredits();
      _refreshRelatedControllers();
      SnackbarService.success('"${credit.title}" deleted');
      return true;
    } catch (e) {
      SnackbarService.error(AppErrorHandler.getMessage(e, fallback: 'Failed to delete credit plan'));
      return false;
    } finally {
      isSubmitting.value = false;
    }
  }

  Future<bool> payInstallment(CreditModel credit, Map<String, dynamic> body) async {
    try {
      isSubmitting.value = true;
      await repository.payInstallment(credit.id, body);
      AppHaptics.heavy();
      await fetchCredits();
      _refreshRelatedControllers(refreshTransactions: true);
      SnackbarService.success(
        body['payOff'] == true
            ? 'Credit paid off & expense recorded!'
            : 'Installment paid & expense recorded',
      );
      return true;
    } catch (e) {
      SnackbarService.error(AppErrorHandler.getMessage(e, fallback: 'Failed to record payment'));
      return false;
    } finally {
      isSubmitting.value = false;
    }
  }

  Future<bool> undoLastPayment(CreditModel credit) async {
    try {
      isSubmitting.value = true;
      await repository.undoLastPayment(credit.id);
      AppHaptics.medium();
      await fetchCredits();
      _refreshRelatedControllers(refreshTransactions: true);
      SnackbarService.success('Last payment undone');
      return true;
    } catch (e) {
      SnackbarService.error(AppErrorHandler.getMessage(e, fallback: 'Failed to undo payment'));
      return false;
    } finally {
      isSubmitting.value = false;
    }
  }

  void _refreshRelatedControllers({bool refreshTransactions = false}) {
    if (Get.isRegistered<DashboardController>()) {
      Get.find<DashboardController>().fetchDashboard();
    }
    if (refreshTransactions && Get.isRegistered<TransactionController>()) {
      Get.find<TransactionController>().fetchTransactions();
    }
  }
}
