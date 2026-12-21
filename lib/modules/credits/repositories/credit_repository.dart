import '../../../core/constants/api_endpoints.dart';
import '../../../core/network/api_client.dart';
import '../models/credit_model.dart';

class CreditListResponse {
  final List<CreditModel> items;
  final CreditSummaryModel summary;

  CreditListResponse({required this.items, required this.summary});
}

class CreditRepository {
  final ApiClient apiClient;

  CreditRepository({required this.apiClient});

  Future<CreditListResponse> getCredits({
    String status = 'active',
    String search = '',
    String sort = 'due_soonest',
  }) async {
    final response = await apiClient.get(
      ApiEndpoints.credits,
      queryParameters: {
        'status': status,
        if (search.trim().isNotEmpty) 'search': search.trim(),
        'sort': sort,
      },
    );

    final data = response.data;
    final payload = data is Map && data['data'] != null ? data['data'] : data;
    final map = Map<String, dynamic>.from(payload as Map);

    final rawItems = map['items'] is List ? map['items'] as List : [];
    final items = rawItems
        .map((e) => CreditModel.fromJson(Map<String, dynamic>.from(e)))
        .toList();

    final summaryJson = map['summary'] is Map
        ? Map<String, dynamic>.from(map['summary'])
        : <String, dynamic>{};

    return CreditListResponse(
      items: items,
      summary: CreditSummaryModel.fromJson(summaryJson),
    );
  }

  Future<CreditSummaryModel> getCreditReminders() async {
    final response = await apiClient.get(ApiEndpoints.creditReminders);
    final data = response.data;
    final payload = data is Map && data['data'] != null ? data['data'] : data;
    return CreditSummaryModel.fromJson(Map<String, dynamic>.from(payload));
  }

  Future<CreditModel> getCreditById(String id) async {
    final response = await apiClient.get(ApiEndpoints.creditDetail(id));
    final data = response.data;
    final payload = data is Map && data['data'] != null ? data['data'] : data;
    return CreditModel.fromJson(Map<String, dynamic>.from(payload));
  }

  Future<CreditModel> createCredit(Map<String, dynamic> body) async {
    final response = await apiClient.post(ApiEndpoints.credits, data: body);
    final data = response.data;
    final payload = data is Map && data['data'] != null ? data['data'] : data;
    return CreditModel.fromJson(Map<String, dynamic>.from(payload));
  }

  Future<CreditModel> updateCredit(String id, Map<String, dynamic> body) async {
    final response = await apiClient.put(ApiEndpoints.creditDetail(id), data: body);
    final data = response.data;
    final payload = data is Map && data['data'] != null ? data['data'] : data;
    return CreditModel.fromJson(Map<String, dynamic>.from(payload));
  }

  Future<void> deleteCredit(String id) async {
    await apiClient.delete(ApiEndpoints.creditDetail(id));
  }

  Future<CreditModel> payInstallment(String id, Map<String, dynamic> body) async {
    final response = await apiClient.post(ApiEndpoints.creditPay(id), data: body);
    final data = response.data;
    final payload = data is Map && data['data'] != null ? data['data'] : data;
    final map = Map<String, dynamic>.from(payload as Map);
    final creditJson = map['credit'] is Map ? Map<String, dynamic>.from(map['credit']) : map;
    return CreditModel.fromJson(creditJson);
  }

  Future<CreditModel> undoLastPayment(String id) async {
    final response = await apiClient.post(ApiEndpoints.creditUndoPayment(id));
    final data = response.data;
    final payload = data is Map && data['data'] != null ? data['data'] : data;
    final map = Map<String, dynamic>.from(payload as Map);
    final creditJson = map['credit'] is Map ? Map<String, dynamic>.from(map['credit']) : map;
    return CreditModel.fromJson(creditJson);
  }
}
