import 'package:flutter/material.dart';
import 'package:get/get.dart';
import '../../../../routes/app_routes.dart';
import '../../models/credit_model.dart';

class CreditFormSheet {
  CreditFormSheet._();

  static Future<void> show(BuildContext context, {CreditModel? credit}) async {
    await Get.toNamed(Routes.addCredit, arguments: credit);
  }
}
