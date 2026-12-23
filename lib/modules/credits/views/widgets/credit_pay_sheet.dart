import 'package:flutter/material.dart';
import 'package:get/get.dart';
import '../../../../routes/app_routes.dart';
import '../../models/credit_model.dart';

class CreditPaySheet {
  CreditPaySheet._();

  static Future<void> show(
    BuildContext context,
    CreditModel credit, {
    VoidCallback? onPaid,
    bool payOff = false,
  }) async {
    final result = await Get.toNamed(
      Routes.payCredit,
      arguments: {'credit': credit, 'payOff': payOff},
    );
    if (result == true) {
      onPaid?.call();
    }
  }
}
