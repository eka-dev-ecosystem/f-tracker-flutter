import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:get/get.dart';
import '../../../core/theme/app_colors.dart';
import '../../../core/utils/category_icon_helper.dart';
import '../../../core/utils/currency_formatter.dart';
import '../controllers/add_credit_controller.dart';

class AddCreditView extends GetView<AddCreditController> {
  const AddCreditView({super.key});

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: AppColors.background,
      appBar: AppBar(
        title: Text(controller.isEdit ? 'Edit Credit Plan' : 'Add Credit Plan'),
        backgroundColor: AppColors.surface,
      ),
      body: SafeArea(
        child: GestureDetector(
          onTap: () => FocusScope.of(context).unfocus(),
          behavior: HitTestBehavior.translucent,
          child: LayoutBuilder(
            builder: (context, constraints) {
              final isKeyboardOpen = MediaQuery.of(context).viewInsets.bottom > 0;

              return SingleChildScrollView(
                physics: const ClampingScrollPhysics(),
                child: ConstrainedBox(
                  constraints: BoxConstraints(minHeight: constraints.maxHeight),
                  child: IntrinsicHeight(
                    child: Column(
                      children: [
                        // Tenor Segmented Pill Bar
                        Padding(
                          padding: const EdgeInsets.fromLTRB(16, 12, 16, 4),
                          child: Obx(() {
                            final months = controller.totalInstallments.value;
                            final isPreset = AddCreditController.tenorPresets.contains(months);
                            final tenorErr = controller.tenorError.value;

                            return Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Container(
                                  decoration: BoxDecoration(
                                    color: AppColors.surfaceVariant,
                                    borderRadius: BorderRadius.circular(16),
                                    border: tenorErr != null
                                        ? Border.all(color: AppColors.error, width: 1.4)
                                        : null,
                                  ),
                                  padding: const EdgeInsets.all(4),
                                  child: Row(
                                    children: [
                                      ...AddCreditController.tenorPresets.map((m) {
                                        final isSelected = months == m;
                                        return Expanded(
                                          child: GestureDetector(
                                            onTap: () => controller.setTenor(m),
                                            child: AnimatedContainer(
                                              duration: const Duration(milliseconds: 200),
                                              padding: const EdgeInsets.symmetric(vertical: 9),
                                              decoration: BoxDecoration(
                                                color: isSelected
                                                    ? AppColors.expense
                                                    : Colors.transparent,
                                                borderRadius: BorderRadius.circular(12),
                                              ),
                                              child: Center(
                                                child: Text(
                                                  '${m}m',
                                                  style: TextStyle(
                                                    color: Colors.white,
                                                    fontSize: 12,
                                                    fontWeight: isSelected
                                                        ? FontWeight.bold
                                                        : FontWeight.w500,
                                                  ),
                                                ),
                                              ),
                                            ),
                                          ),
                                        );
                                      }),
                                      Expanded(
                                        child: GestureDetector(
                                          onTap: () => _showCustomTenorDialog(context, months),
                                          child: AnimatedContainer(
                                            duration: const Duration(milliseconds: 200),
                                            padding: const EdgeInsets.symmetric(vertical: 9),
                                            decoration: BoxDecoration(
                                              color: !isPreset
                                                  ? AppColors.expense
                                                  : Colors.transparent,
                                              borderRadius: BorderRadius.circular(12),
                                            ),
                                            child: Center(
                                              child: Text(
                                                isPreset ? 'Custom' : '${months}m',
                                                style: TextStyle(
                                                  color: Colors.white,
                                                  fontSize: 11,
                                                  fontWeight: !isPreset
                                                      ? FontWeight.bold
                                                      : FontWeight.w500,
                                                ),
                                                maxLines: 1,
                                                overflow: TextOverflow.ellipsis,
                                              ),
                                            ),
                                          ),
                                        ),
                                      ),
                                    ],
                                  ),
                                ),
                                if (tenorErr != null) ...[
                                  const SizedBox(height: 4),
                                  Padding(
                                    padding: const EdgeInsets.only(left: 4),
                                    child: Text(
                                      tenorErr,
                                      style: const TextStyle(
                                        color: AppColors.error,
                                        fontSize: 11,
                                        fontWeight: FontWeight.w600,
                                      ),
                                    ),
                                  ),
                                ],
                              ],
                            );
                          }),
                        ),

                        // Large Animated Monthly Payment Display
                        Padding(
                          padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 8),
                          child: Obx(() {
                            final months = controller.totalInstallments.value;
                            final amountErr = controller.amountError.value;
                            final hasError = amountErr != null;

                            return Column(
                              children: [
                                AnimatedContainer(
                                  duration: const Duration(milliseconds: 200),
                                  width: double.infinity,
                                  padding: const EdgeInsets.symmetric(
                                    horizontal: 16,
                                    vertical: 10,
                                  ),
                                  decoration: BoxDecoration(
                                    color: hasError
                                        ? AppColors.error.withValues(alpha: 0.08)
                                        : Colors.transparent,
                                    borderRadius: BorderRadius.circular(16),
                                    border: Border.all(
                                      color: hasError
                                          ? AppColors.error
                                          : Colors.transparent,
                                      width: 1.5,
                                    ),
                                  ),
                                  child: Column(
                                    children: [
                                      Text(
                                        CurrencyFormatter.format(
                                          controller.amountValue,
                                          prefix: '-',
                                        ),
                                        style: TextStyle(
                                          color: hasError
                                              ? AppColors.error
                                              : AppColors.expense,
                                          fontSize: 34,
                                          fontWeight: FontWeight.w800,
                                          letterSpacing: -0.5,
                                        ),
                                      ),
                                      const SizedBox(height: 4),
                                      const Text(
                                        'Monthly Payment',
                                        style: TextStyle(
                                          color: AppColors.textMuted,
                                          fontSize: 12,
                                        ),
                                      ),
                                      const SizedBox(height: 8),
                                      Container(
                                        padding: const EdgeInsets.symmetric(
                                          horizontal: 12,
                                          vertical: 5,
                                        ),
                                        decoration: BoxDecoration(
                                          color: AppColors.secondary.withValues(alpha: 0.12),
                                          borderRadius: BorderRadius.circular(12),
                                          border: Border.all(
                                            color: AppColors.secondary.withValues(alpha: 0.35),
                                          ),
                                        ),
                                        child: Text(
                                          '$months mo · Total ${CurrencyFormatter.format(controller.totalCommitment)}',
                                          style: const TextStyle(
                                            color: AppColors.secondary,
                                            fontSize: 11,
                                            fontWeight: FontWeight.w700,
                                          ),
                                        ),
                                      ),
                                    ],
                                  ),
                                ),
                                if (hasError) ...[
                                  const SizedBox(height: 6),
                                  Row(
                                    mainAxisAlignment: MainAxisAlignment.center,
                                    children: [
                                      const Icon(
                                        Icons.error_outline_rounded,
                                        size: 14,
                                        color: AppColors.error,
                                      ),
                                      const SizedBox(width: 4),
                                      Text(
                                        amountErr,
                                        style: const TextStyle(
                                          color: AppColors.error,
                                          fontSize: 11,
                                          fontWeight: FontWeight.w600,
                                        ),
                                      ),
                                    ],
                                  ),
                                ],
                              ],
                            );
                          }),
                        ),

                        // Horizontal Expense Category ChoiceChip Row
                        SizedBox(
                          height: 42,
                          child: Obx(() {
                            final list = controller.expenseCategories;
                            final selectedId = controller.selectedCategoryId.value;

                            if (controller.isLoadingCategories.value && list.isEmpty) {
                              return const Center(
                                child: SizedBox(
                                  width: 18,
                                  height: 18,
                                  child: CircularProgressIndicator(strokeWidth: 2),
                                ),
                              );
                            }

                            return ListView.separated(
                              scrollDirection: Axis.horizontal,
                              padding: const EdgeInsets.symmetric(horizontal: 16),
                              itemCount: list.length,
                              separatorBuilder: (_, _) => const SizedBox(width: 8),
                              itemBuilder: (context, index) {
                                final cat = list[index];
                                final isSelected = selectedId == cat.id;

                                return ChoiceChip(
                                  avatar: Icon(
                                    CategoryIconHelper.getIconData(cat.icon, cat.name),
                                    size: 16,
                                    color: isSelected
                                        ? Colors.white
                                        : AppColors.textSecondary,
                                  ),
                                  label: Text(cat.name),
                                  selected: isSelected,
                                  selectedColor: AppColors.expense,
                                  labelStyle: TextStyle(
                                    color: isSelected
                                        ? Colors.white
                                        : AppColors.textSecondary,
                                    fontWeight: isSelected
                                        ? FontWeight.bold
                                        : FontWeight.normal,
                                    fontSize: 12,
                                  ),
                                  onSelected: (_) => controller.selectCategory(cat.id),
                                );
                              },
                            );
                          }),
                        ),

                        // Due Date Selector Card
                        Padding(
                          padding: const EdgeInsets.fromLTRB(16, 10, 16, 4),
                          child: Obx(() {
                            final date = controller.selectedDate.value;
                            final dateText = CurrencyFormatter.formatDisplayDate(date);

                            return Material(
                              color: AppColors.surface,
                              shape: RoundedRectangleBorder(
                                borderRadius: BorderRadius.circular(14),
                                side: const BorderSide(color: AppColors.border),
                              ),
                              clipBehavior: Clip.antiAlias,
                              child: InkWell(
                                onTap: () => controller.pickDate(context),
                                child: Padding(
                                  padding: const EdgeInsets.symmetric(
                                    horizontal: 14,
                                    vertical: 10,
                                  ),
                                  child: Row(
                                    children: [
                                      Container(
                                        padding: const EdgeInsets.all(6),
                                        decoration: BoxDecoration(
                                          color: AppColors.primary.withValues(alpha: 0.15),
                                          borderRadius: BorderRadius.circular(8),
                                        ),
                                        child: const Icon(
                                          Icons.calendar_today_rounded,
                                          size: 16,
                                          color: AppColors.primaryLight,
                                        ),
                                      ),
                                      const SizedBox(width: 12),
                                      Column(
                                        crossAxisAlignment: CrossAxisAlignment.start,
                                        mainAxisSize: MainAxisSize.min,
                                        children: [
                                          Text(
                                            controller.isEdit
                                                ? 'Next Due Date'
                                                : 'First Due Date',
                                            style: const TextStyle(
                                              color: AppColors.textMuted,
                                              fontSize: 10,
                                              fontWeight: FontWeight.w500,
                                            ),
                                          ),
                                          const SizedBox(height: 2),
                                          Text(
                                            dateText,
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
                            );
                          }),
                        ),

                        // Reminder & Already Paid Card
                        Padding(
                          padding: const EdgeInsets.fromLTRB(16, 4, 16, 4),
                          child: Obx(() {
                            final reminderDays = controller.reminderDaysBefore.value;
                            final months = controller.totalInstallments.value;
                            final paid = controller.paidInstallments.value;
                            final showPaidStepper = !controller.isEdit && months > 1;
                            final paidErr = controller.paidMonthsError.value;

                            return Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Container(
                                  padding: const EdgeInsets.symmetric(
                                    horizontal: 14,
                                    vertical: 10,
                                  ),
                                  decoration: BoxDecoration(
                                    color: AppColors.surface,
                                    borderRadius: BorderRadius.circular(14),
                                    border: Border.all(
                                      color: paidErr != null
                                          ? AppColors.error
                                          : AppColors.border,
                                      width: paidErr != null ? 1.4 : 1,
                                    ),
                                  ),
                                  child: Row(
                                    children: [
                                      Container(
                                        padding: const EdgeInsets.all(6),
                                        decoration: BoxDecoration(
                                          color: AppColors.warning.withValues(alpha: 0.15),
                                          borderRadius: BorderRadius.circular(8),
                                        ),
                                        child: const Icon(
                                          Icons.notifications_active_rounded,
                                          size: 16,
                                          color: AppColors.warning,
                                        ),
                                      ),
                                      const SizedBox(width: 10),
                                      Column(
                                        crossAxisAlignment: CrossAxisAlignment.start,
                                        mainAxisSize: MainAxisSize.min,
                                        children: [
                                          const Text(
                                            'Remind',
                                            style: TextStyle(
                                              color: AppColors.textMuted,
                                              fontSize: 10,
                                              fontWeight: FontWeight.w500,
                                            ),
                                          ),
                                          const SizedBox(height: 4),
                                          Row(
                                            mainAxisSize: MainAxisSize.min,
                                            children: AddCreditController.reminderPresets.map((d) {
                                              final isSelected = reminderDays == d;
                                              return Padding(
                                                padding: const EdgeInsets.only(right: 6),
                                                child: GestureDetector(
                                                  onTap: () => controller.setReminderDays(d),
                                                  child: AnimatedContainer(
                                                    duration: const Duration(milliseconds: 180),
                                                    padding: const EdgeInsets.symmetric(
                                                      horizontal: 10,
                                                      vertical: 5,
                                                    ),
                                                    decoration: BoxDecoration(
                                                      color: isSelected
                                                          ? AppColors.warning
                                                          : AppColors.surfaceVariant,
                                                      borderRadius: BorderRadius.circular(8),
                                                      border: Border.all(
                                                        color: isSelected
                                                            ? AppColors.warning
                                                            : AppColors.border,
                                                      ),
                                                    ),
                                                    child: Text(
                                                      '${d}d',
                                                      style: TextStyle(
                                                        color: isSelected
                                                            ? Colors.black
                                                            : AppColors.textSecondary,
                                                        fontSize: 11,
                                                        fontWeight: FontWeight.bold,
                                                      ),
                                                    ),
                                                  ),
                                                ),
                                              );
                                            }).toList(),
                                          ),
                                        ],
                                      ),
                                      if (showPaidStepper) ...[
                                        const Spacer(),
                                        Column(
                                          crossAxisAlignment: CrossAxisAlignment.end,
                                          mainAxisSize: MainAxisSize.min,
                                          children: [
                                            const Text(
                                              'Already Paid',
                                              style: TextStyle(
                                                color: AppColors.textMuted,
                                                fontSize: 10,
                                                fontWeight: FontWeight.w500,
                                              ),
                                            ),
                                            const SizedBox(height: 4),
                                            Row(
                                              mainAxisSize: MainAxisSize.min,
                                              children: [
                                                _buildStepperButton(
                                                  icon: Icons.remove_rounded,
                                                  enabled: paid > 0,
                                                  onTap: controller.decrementPaidMonths,
                                                ),
                                                Padding(
                                                  padding: const EdgeInsets.symmetric(horizontal: 10),
                                                  child: Text(
                                                    '$paid',
                                                    style: const TextStyle(
                                                      color: AppColors.textPrimary,
                                                      fontSize: 13,
                                                      fontWeight: FontWeight.bold,
                                                    ),
                                                  ),
                                                ),
                                                _buildStepperButton(
                                                  icon: Icons.add_rounded,
                                                  enabled: paid < months - 1,
                                                  onTap: controller.incrementPaidMonths,
                                                ),
                                              ],
                                            ),
                                          ],
                                        ),
                                      ],
                                    ],
                                  ),
                                ),
                                if (paidErr != null) ...[
                                  const SizedBox(height: 4),
                                  Padding(
                                    padding: const EdgeInsets.only(left: 4),
                                    child: Text(
                                      paidErr,
                                      style: const TextStyle(
                                        color: AppColors.error,
                                        fontSize: 11,
                                        fontWeight: FontWeight.w600,
                                      ),
                                    ),
                                  ),
                                ],
                              ],
                            );
                          }),
                        ),

                        // Title Field
                        Padding(
                          padding: const EdgeInsets.fromLTRB(16, 4, 16, 4),
                          child: Obx(
                            () => TextField(
                              controller: controller.titleController,
                              textInputAction: TextInputAction.done,
                              onSubmitted: (_) => FocusScope.of(context).unfocus(),
                              style: const TextStyle(
                                color: AppColors.textPrimary,
                                fontSize: 14,
                              ),
                              decoration: InputDecoration(
                                hintText: 'Credit title (e.g. SPayLater, Phone)...',
                                errorText: controller.titleError.value,
                                contentPadding: const EdgeInsets.symmetric(
                                  horizontal: 16,
                                  vertical: 12,
                                ),
                                prefixIcon: const Icon(
                                  Icons.credit_card_rounded,
                                  size: 20,
                                ),
                              ),
                            ),
                          ),
                        ),

                        // Expandable Provider & Notes
                        Obx(() {
                          final expanded = controller.showExtraFields.value;
                          return Column(
                            children: [
                              Padding(
                                padding: const EdgeInsets.symmetric(horizontal: 16),
                                child: InkWell(
                                  borderRadius: BorderRadius.circular(10),
                                  onTap: controller.toggleExtraFields,
                                  child: Padding(
                                    padding: const EdgeInsets.symmetric(
                                      horizontal: 4,
                                      vertical: 6,
                                    ),
                                    child: Row(
                                      children: [
                                        Icon(
                                          expanded
                                              ? Icons.expand_less_rounded
                                              : Icons.expand_more_rounded,
                                          size: 18,
                                          color: AppColors.textMuted,
                                        ),
                                        const SizedBox(width: 4),
                                        const Text(
                                          'Provider & Notes (Optional)',
                                          style: TextStyle(
                                            color: AppColors.textMuted,
                                            fontSize: 12,
                                            fontWeight: FontWeight.w500,
                                          ),
                                        ),
                                      ],
                                    ),
                                  ),
                                ),
                              ),
                              if (expanded) ...[
                                Padding(
                                  padding: const EdgeInsets.fromLTRB(16, 2, 16, 4),
                                  child: TextField(
                                    controller: controller.providerController,
                                    textInputAction: TextInputAction.next,
                                    style: const TextStyle(
                                      color: AppColors.textPrimary,
                                      fontSize: 14,
                                    ),
                                    decoration: const InputDecoration(
                                      hintText: 'Provider (e.g. BCA, Kredivo, SPayLater)',
                                      contentPadding: EdgeInsets.symmetric(
                                        horizontal: 16,
                                        vertical: 12,
                                      ),
                                      prefixIcon: Icon(
                                        Icons.account_balance_rounded,
                                        size: 20,
                                      ),
                                    ),
                                  ),
                                ),
                                Padding(
                                  padding: const EdgeInsets.fromLTRB(16, 4, 16, 8),
                                  child: TextField(
                                    controller: controller.notesController,
                                    textInputAction: TextInputAction.done,
                                    onSubmitted: (_) => FocusScope.of(context).unfocus(),
                                    style: const TextStyle(
                                      color: AppColors.textPrimary,
                                      fontSize: 14,
                                    ),
                                    decoration: const InputDecoration(
                                      hintText: 'Notes (account number, promo info)...',
                                      contentPadding: EdgeInsets.symmetric(
                                        horizontal: 16,
                                        vertical: 12,
                                      ),
                                      prefixIcon: Icon(
                                        Icons.edit_note_rounded,
                                        size: 20,
                                      ),
                                    ),
                                  ),
                                ),
                              ],
                            ],
                          );
                        }),

                        if (!isKeyboardOpen)
                          const Spacer()
                        else
                          const SizedBox(height: 16),

                        // Bottom Tactile FinTech Numeric Keypad
                        Container(
                          padding: const EdgeInsets.fromLTRB(20, 8, 20, 16),
                          decoration: const BoxDecoration(
                            color: AppColors.surface,
                            borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
                          ),
                          child: Column(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              if (!isKeyboardOpen) ...[
                                _buildNumpadRow(['1', '2', '3']),
                                _buildNumpadRow(['4', '5', '6']),
                                _buildNumpadRow(['7', '8', '9']),
                                _buildNumpadRow(['000', '0', 'back']),
                                const SizedBox(height: 12),
                              ],
                              Obx(() {
                                final isSubmitting = controller.isSubmitting.value;
                                return ElevatedButton(
                                  style: ElevatedButton.styleFrom(
                                    backgroundColor: AppColors.expense,
                                  ),
                                  onPressed: isSubmitting ? null : controller.submit,
                                  child: isSubmitting
                                      ? const SizedBox(
                                          height: 20,
                                          width: 20,
                                          child: CircularProgressIndicator(
                                            strokeWidth: 2,
                                            color: Colors.white,
                                          ),
                                        )
                                      : Text(
                                          controller.isEdit
                                              ? 'Save Changes'
                                              : 'Create Credit Plan',
                                        ),
                                );
                              }),
                            ],
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              );
            },
          ),
        ),
      ),
    );
  }

  Widget _buildStepperButton({
    required IconData icon,
    required bool enabled,
    required VoidCallback onTap,
  }) {
    return GestureDetector(
      onTap: enabled ? onTap : null,
      child: Container(
        width: 26,
        height: 26,
        decoration: BoxDecoration(
          color: AppColors.surfaceVariant,
          borderRadius: BorderRadius.circular(8),
          border: Border.all(
            color: enabled ? AppColors.borderLight : AppColors.border,
          ),
        ),
        child: Icon(
          icon,
          size: 16,
          color: enabled ? AppColors.textPrimary : AppColors.textMuted,
        ),
      ),
    );
  }

  Future<void> _showCustomTenorDialog(BuildContext context, int currentMonths) async {
    final textCtrl = TextEditingController(text: currentMonths.toString());
    final dialogError = RxnString();
    final minMonths =
        controller.isEdit ? controller.editingCredit!.paidInstallments.clamp(1, 360) : 1;

    textCtrl.addListener(() {
      if (dialogError.value != null) dialogError.value = null;
    });

    await Get.dialog(
      AlertDialog(
        backgroundColor: AppColors.surface,
        title: const Text(
          'Custom Duration (Months)',
          style: TextStyle(color: AppColors.textPrimary, fontSize: 16),
        ),
        content: Obx(
          () => TextField(
            controller: textCtrl,
            autofocus: true,
            keyboardType: TextInputType.number,
            inputFormatters: [FilteringTextInputFormatter.digitsOnly],
            style: const TextStyle(color: AppColors.textPrimary),
            decoration: InputDecoration(
              hintText: '$minMonths–360',
              labelText: 'Months',
              errorText: dialogError.value,
            ),
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Get.back(),
            child: const Text('Cancel', style: TextStyle(color: AppColors.textMuted)),
          ),
          FilledButton(
            style: FilledButton.styleFrom(backgroundColor: AppColors.expense),
            onPressed: () {
              final parsed = int.tryParse(textCtrl.text.trim());
              if (parsed == null || parsed < minMonths || parsed > 360) {
                dialogError.value = 'Enter a whole number between $minMonths and 360';
                return;
              }
              controller.setTenor(parsed);
              Get.back();
            },
            child: const Text('Apply'),
          ),
        ],
      ),
    );
    textCtrl.dispose();
  }

  Widget _buildNumpadRow(List<String> keys) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 4),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.spaceEvenly,
        children: keys.map((key) {
          final isBack = key == 'back';
          return Expanded(
            child: InkWell(
              borderRadius: BorderRadius.circular(12),
              onTap: () => controller.onNumpadPress(key),
              child: Container(
                height: 48,
                alignment: Alignment.center,
                child: isBack
                    ? const Icon(
                        Icons.backspace_outlined,
                        color: AppColors.textPrimary,
                        size: 20,
                      )
                    : Text(
                        key,
                        style: const TextStyle(
                          color: AppColors.textPrimary,
                          fontSize: 22,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
              ),
            ),
          );
        }).toList(),
      ),
    );
  }
}
