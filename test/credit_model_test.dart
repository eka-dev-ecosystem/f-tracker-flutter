import 'package:f_tracker_mobile/core/services/push_notification_service.dart';
import 'package:f_tracker_mobile/core/utils/currency_formatter.dart';
import 'package:f_tracker_mobile/modules/credits/controllers/pay_credit_controller.dart';
import 'package:f_tracker_mobile/modules/credits/models/credit_model.dart';
import 'package:f_tracker_mobile/modules/dashboard/models/dashboard_model.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  group('CreditModel', () {
    test('parses monthly-payment-first fields and reminder helpers', () {
      final json = {
        '_id': 'credit_123',
        'title': 'Phone Installment',
        'provider': 'Kredivo',
        'installmentAmount': 500000,
        'totalInstallments': 6,
        'totalAmount': 3000000,
        'paidInstallments': 2,
        'dueDay': 19,
        'startDate': '2026-10-19T00:00:00.000Z',
        'nextDueDate': '2026-12-19T00:00:00.000Z',
        'reminderDaysBefore': 3,
        'status': 'active',
        'daysUntilDue': -2,
        'reminderStatus': 'overdue',
        'remainingInstallments': 4,
        'paidAmount': 1000000,
        'remainingAmount': 2000000,
        'progressPercentage': 33,
        'payments': [
          {
            'installmentNumber': 1,
            'amount': 500000,
            'paidAt': '2026-10-19T10:00:00.000Z',
            'previousDueDate': '2026-10-19T00:00:00.000Z',
            'note': 'Paid month 1',
          },
        ],
      };

      final model = CreditModel.fromJson(json);

      expect(model.id, 'credit_123');
      expect(model.title, 'Phone Installment');
      expect(model.provider, 'Kredivo');
      expect(model.installmentAmount, 500000);
      expect(model.totalInstallments, 6);
      expect(model.totalAmount, 3000000);
      expect(model.remainingAmount, 2000000);
      expect(model.isOverdue, isTrue);
      expect(model.isUrgent, isTrue);
      expect(model.dueLabel, 'Overdue 2d');
      expect(model.installmentProgressLabel, '2 / 6 mo');
      expect(model.payments.length, 1);

      final roundTrip = CreditModel.fromJson(model.toJson());
      expect(roundTrip.id, model.id);
      expect(roundTrip.installmentAmount, model.installmentAmount);
      expect(roundTrip.reminderStatus, 'overdue');
    });

    test('formats due_today, due_soon, and completed labels correctly', () {
      final dueToday = CreditModel.fromJson({
        '_id': 'c1',
        'title': 'SPayLater',
        'installmentAmount': 250000,
        'totalInstallments': 1,
        'daysUntilDue': 0,
        'reminderStatus': 'due_today',
      });
      expect(dueToday.isDueToday, isTrue);
      expect(dueToday.dueLabel, 'Due Today');
      expect(dueToday.installmentProgressLabel, 'Single bill');

      final dueSoon = CreditModel.fromJson({
        '_id': 'c2',
        'title': 'Laptop',
        'installmentAmount': 1000000,
        'totalInstallments': 12,
        'daysUntilDue': 3,
        'reminderStatus': 'due_soon',
      });
      expect(dueSoon.isDueSoon, isTrue);
      expect(dueSoon.dueLabel, 'Due in 3d');

      final completed = CreditModel.fromJson({
        '_id': 'c3',
        'title': 'Old Bill',
        'installmentAmount': 300000,
        'totalInstallments': 3,
        'paidInstallments': 3,
        'status': 'completed',
        'reminderStatus': 'completed',
      });
      expect(completed.isCompleted, isTrue);
      expect(completed.remainingAmount, 0);
      expect(completed.dueLabel, 'Paid Off');
    });
  });

  group('CreditSummaryModel & DashboardData', () {
    test('parses dashboard payload with and without creditSummary', () {
      final legacyPayload = {
        'metrics': {
          'balance': 500000,
          'incomeTotal': 1000000,
          'expenseTotal': 500000,
          'transactionCount': 3,
        },
        'recentTransactions': [],
        'topExpenses': [],
      };

      final legacyDashboard = DashboardData.fromJson(legacyPayload);
      expect(legacyDashboard.creditSummary, isNull);
      expect(legacyDashboard.metrics.balance, 500000);

      final withCredit = {
        ...legacyPayload,
        'creditSummary': {
          'activeCount': 2,
          'overdueCount': 1,
          'dueTodayCount': 0,
          'dueSoonCount': 1,
          'urgentCount': 2,
          'totalOutstanding': 4500000,
          'dueThisMonthTotal': 1500000,
          'urgentCredits': [
            {
              '_id': 'u1',
              'title': 'Urgent Credit',
              'installmentAmount': 500000,
              'totalInstallments': 3,
              'daysUntilDue': -1,
              'reminderStatus': 'overdue',
            },
          ],
        },
      };

      final dashboard = DashboardData.fromJson(withCredit);
      expect(dashboard.creditSummary, isNotNull);
      expect(dashboard.creditSummary!.activeCount, 2);
      expect(dashboard.creditSummary!.overdueCount, 1);
      expect(dashboard.creditSummary!.urgentCount, 2);
      expect(dashboard.creditSummary!.totalOutstanding, 4500000);
      expect(dashboard.creditSummary!.urgentCredits.length, 1);
    });
  });

  group('CurrencyFormatter & ThousandsSeparatorInputFormatter', () {
    const formatter = ThousandsSeparatorInputFormatter();

    TextEditingValue apply(String text, {int? cursor}) {
      return formatter.formatEditUpdate(
        TextEditingValue.empty,
        TextEditingValue(
          text: text,
          selection: TextSelection.collapsed(offset: cursor ?? text.length),
        ),
      );
    }

    test('formats currency inputs with dot thousand separators', () {
      expect(CurrencyFormatter.formatNumber(1500000), '1.500.000');

      expect(apply('500000').text, '500.000');
      expect(apply('500000').selection.baseOffset, 7);

      expect(apply('1500000').text, '1.500.000');
      expect(apply('1500000').selection.baseOffset, 9);

      expect(apply('005000').text, '5.000');
      expect(apply('').text, '');
      expect(apply('').selection.baseOffset, 0);
    });

    test('preserves cursor position when editing in the middle', () {
      // Typing '2' after '1' in '1.500.000' -> raw '12.500.000' with cursor at 2
      final result = apply('12.500.000', cursor: 2);
      expect(result.text, '12.500.000');
      expect(result.selection.baseOffset, 2);

      // Cursor after '125' in '1250000' -> formatted '1.250.000', cursor right after '5' (index 4)
      final mid = apply('1250000', cursor: 3);
      expect(mid.text, '1.250.000');
      expect(mid.selection.baseOffset, 4);
    });
  });

  group('PushNotificationService routing', () {
    test('identifies credit reminder notification payloads for deep navigation', () {
      expect(
        PushNotificationService.shouldOpenCreditsRoute({'route': '/credits'}),
        isTrue,
      );
      expect(
        PushNotificationService.shouldOpenCreditsRoute({'type': 'credit_reminder'}),
        isTrue,
      );
      expect(
        PushNotificationService.shouldOpenCreditsRoute({'route': '/settings'}),
        isFalse,
      );
      expect(PushNotificationService.shouldOpenCreditsRoute({}), isFalse);
    });
  });

  group('CreditPaymentModel full payoff', () {
    test('parses installmentsCovered, isFullPayoff, and displayLabel accurately', () {
      final normal = CreditPaymentModel.fromJson({
        'installmentNumber': 2,
        'amount': 500000,
        'paidAt': '2026-11-19T00:00:00.000Z',
      });
      expect(normal.installmentsCovered, 1);
      expect(normal.isFullPayoff, isFalse);
      expect(normal.displayLabel, 'Installment #2');

      final payoffSingle = CreditPaymentModel.fromJson({
        'installmentNumber': 6,
        'installmentsCovered': 1,
        'isFullPayoff': true,
        'amount': 500000,
        'paidAt': '2026-12-23T00:00:00.000Z',
      });
      expect(payoffSingle.isFullPayoff, isTrue);
      expect(payoffSingle.displayLabel, 'Full Payoff (#6)');

      final payoffRange = CreditPaymentModel.fromJson({
        'installmentNumber': 3,
        'installmentsCovered': 4,
        'isFullPayoff': true,
        'amount': 2000000,
        'paidAt': '2026-12-23T00:00:00.000Z',
      });
      expect(payoffRange.installmentsCovered, 4);
      expect(payoffRange.isFullPayoff, isTrue);
      expect(payoffRange.displayLabel, 'Full Payoff (#3–#6)');

      final roundTrip = CreditPaymentModel.fromJson(payoffRange.toJson());
      expect(roundTrip.installmentsCovered, 4);
      expect(roundTrip.isFullPayoff, isTrue);
      expect(roundTrip.displayLabel, 'Full Payoff (#3–#6)');
    });
  });

  group('PayCreditController amount lock & validation', () {
    test('locks amount in Pay 1 Month mode and allows editing in Pay Off Full mode', () {
      final credit = CreditModel.fromJson({
        '_id': 'credit_lock_test',
        'title': 'Laptop',
        'installmentAmount': 500000,
        'totalInstallments': 6,
        'paidInstallments': 2,
        'remainingInstallments': 4,
        'remainingAmount': 2000000,
        'status': 'active',
      });

      final controller = PayCreditController(credit: credit, initialPayOff: false);
      controller.onInit();
      addTearDown(controller.onClose);

      expect(controller.isPayOff.value, isFalse);
      expect(controller.isAmountEditable, isFalse);
      expect(controller.amountValue, 500000);

      // Numpad taps are ignored while locked in Pay 1 Month mode
      controller.onNumpadPress('9');
      controller.onNumpadPress('back');
      expect(controller.amountValue, 500000);

      // Switching to Pay Off Full unlocks editing with remainingAmount
      controller.setPayOffMode(true);
      expect(controller.isPayOff.value, isTrue);
      expect(controller.isAmountEditable, isTrue);
      expect(controller.amountValue, 2000000);

      controller.onNumpadPress('back');
      expect(controller.amountValue, 200000);
    });
  });
}
