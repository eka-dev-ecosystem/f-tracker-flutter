import 'package:f_tracker_mobile/modules/credits/models/credit_model.dart';
import 'package:f_tracker_mobile/modules/dashboard/models/dashboard_model.dart';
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
}
