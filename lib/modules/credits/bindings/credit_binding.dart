import 'package:get/get.dart';
import '../../../core/network/api_client.dart';
import '../controllers/credit_controller.dart';
import '../repositories/credit_repository.dart';

class CreditBinding extends Bindings {
  @override
  void dependencies() {
    if (!Get.isRegistered<CreditRepository>()) {
      Get.lazyPut<CreditRepository>(
        () => CreditRepository(apiClient: Get.find<ApiClient>()),
        fenix: true,
      );
    }
    if (!Get.isRegistered<CreditController>()) {
      Get.lazyPut<CreditController>(
        () => CreditController(repository: Get.find<CreditRepository>()),
        fenix: true,
      );
    }
  }
}
