import '../../categories/models/category_model.dart';

class CreditPaymentModel {
  final int installmentNumber;
  final int installmentsCovered;
  final bool isFullPayoff;
  final double amount;
  final DateTime paidAt;
  final DateTime? previousDueDate;
  final String? transactionId;
  final String? linkedIncomeId;
  final String note;

  CreditPaymentModel({
    required this.installmentNumber,
    this.installmentsCovered = 1,
    this.isFullPayoff = false,
    required this.amount,
    required this.paidAt,
    this.previousDueDate,
    this.transactionId,
    this.linkedIncomeId,
    this.note = '',
  });

  String get displayLabel {
    if (isFullPayoff) {
      if (installmentsCovered > 1) {
        return 'Full Payoff (#$installmentNumber–#${installmentNumber + installmentsCovered - 1})';
      }
      return 'Full Payoff (#$installmentNumber)';
    }
    return 'Installment #$installmentNumber';
  }

  factory CreditPaymentModel.fromJson(Map<String, dynamic> json) {
    final txRaw = json['transactionId'];
    final txId = txRaw is Map
        ? (txRaw['_id']?.toString() ?? txRaw['id']?.toString())
        : txRaw?.toString();

    final incRaw = json['linkedIncomeId'];
    final incId = incRaw is Map
        ? (incRaw['_id']?.toString() ?? incRaw['id']?.toString())
        : incRaw?.toString();

    return CreditPaymentModel(
      installmentNumber: (json['installmentNumber'] as num?)?.toInt() ?? 1,
      installmentsCovered: ((json['installmentsCovered'] as num?)?.toInt() ?? 1).clamp(1, 360),
      isFullPayoff: json['isFullPayoff'] == true,
      amount: (json['amount'] as num?)?.toDouble() ?? 0.0,
      paidAt: _parseCalendarOrIso(json['paidAt']) ?? DateTime.now(),
      previousDueDate: _parseCalendarOrIso(json['previousDueDate']),
      transactionId: txId,
      linkedIncomeId: incId,
      note: json['note']?.toString() ?? '',
    );
  }

  Map<String, dynamic> toJson() => {
        'installmentNumber': installmentNumber,
        'installmentsCovered': installmentsCovered,
        'isFullPayoff': isFullPayoff,
        'amount': amount,
        'paidAt': paidAt.toIso8601String(),
        if (previousDueDate != null)
          'previousDueDate': _formatYmdIso(previousDueDate!),
        if (transactionId != null) 'transactionId': transactionId,
        if (linkedIncomeId != null) 'linkedIncomeId': linkedIncomeId,
        'note': note,
      };
}

class CreditModel {
  final String id;
  final String title;
  final String provider;
  final double installmentAmount;
  final int totalInstallments;
  final double totalAmount;
  final int paidInstallments;
  final int dueDay;
  final DateTime startDate;
  final DateTime? nextDueDate;
  final int reminderDaysBefore;
  final CategoryModel? category;
  final String status; // 'active', 'completed', 'cancelled'
  final String notes;
  final List<CreditPaymentModel> payments;
  final int? daysUntilDue;
  final String reminderStatus; // 'overdue', 'due_today', 'due_soon', 'upcoming', 'completed', 'cancelled'
  final int remainingInstallments;
  final double paidAmount;
  final double remainingAmount;
  final int progressPercentage;

  CreditModel({
    required this.id,
    required this.title,
    this.provider = '',
    required this.installmentAmount,
    required this.totalInstallments,
    required this.totalAmount,
    this.paidInstallments = 0,
    required this.dueDay,
    required this.startDate,
    this.nextDueDate,
    this.reminderDaysBefore = 3,
    this.category,
    this.status = 'active',
    this.notes = '',
    this.payments = const [],
    this.daysUntilDue,
    this.reminderStatus = 'upcoming',
    required this.remainingInstallments,
    required this.paidAmount,
    required this.remainingAmount,
    required this.progressPercentage,
  });

  bool get isActive => status == 'active';
  bool get isCompleted => status == 'completed';
  bool get isOverdue => reminderStatus == 'overdue';
  bool get isDueToday => reminderStatus == 'due_today';
  bool get isDueSoon => reminderStatus == 'due_soon';
  bool get isUrgent => isOverdue || isDueToday || isDueSoon;

  String get dueLabel {
    if (isCompleted) return 'Paid Off';
    if (status == 'cancelled') return 'Cancelled';
    if (isOverdue) return 'Overdue ${(daysUntilDue ?? 0).abs()}d';
    if (isDueToday) return 'Due Today';
    if (isDueSoon) return 'Due in ${daysUntilDue ?? 0}d';
    if (daysUntilDue != null) return 'In ${daysUntilDue}d';
    return 'Upcoming';
  }

  String get installmentProgressLabel {
    if (totalInstallments == 1) {
      return isCompleted ? 'Paid' : 'Single bill';
    }
    return '$paidInstallments / $totalInstallments mo';
  }

  factory CreditModel.fromJson(Map<String, dynamic> json) {
    CategoryModel? cat;
    if (json['category'] is Map) {
      cat = CategoryModel.fromJson(Map<String, dynamic>.from(json['category']));
    }

    final paymentsRaw = json['payments'] is List ? json['payments'] as List : [];
    final payments = paymentsRaw
        .map((p) => CreditPaymentModel.fromJson(Map<String, dynamic>.from(p)))
        .toList();

    final installmentAmt = (json['installmentAmount'] as num?)?.toDouble() ?? 0.0;
    final totalInst = ((json['totalInstallments'] as num?)?.toInt() ?? 1).clamp(1, 360);
    final paidInst = ((json['paidInstallments'] as num?)?.toInt() ?? 0).clamp(0, totalInst);
    final totalAmt = (json['totalAmount'] as num?)?.toDouble() ?? (installmentAmt * totalInst);
    final statusStr = json['status']?.toString() ?? 'active';

    final remainingInst = (json['remainingInstallments'] as num?)?.toInt() ??
        (totalInst - paidInst).clamp(0, totalInst);
    final paidAmt = (json['paidAmount'] as num?)?.toDouble() ?? (paidInst * installmentAmt);
    final remainingAmt = (json['remainingAmount'] as num?)?.toDouble() ??
        (statusStr == 'active' ? remainingInst * installmentAmt : 0.0);
    final progressPct = (json['progressPercentage'] as num?)?.toInt() ??
        ((paidInst / totalInst) * 100).round().clamp(0, 100);

    final startDt = _parseCalendarOrIso(json['startDate']) ?? DateTime.now();
    final nextDueDt = _parseCalendarOrIso(json['nextDueDate']);

    return CreditModel(
      id: json['_id']?.toString() ?? json['id']?.toString() ?? '',
      title: json['title']?.toString() ?? '',
      provider: json['provider']?.toString() ?? '',
      installmentAmount: installmentAmt,
      totalInstallments: totalInst,
      totalAmount: totalAmt,
      paidInstallments: paidInst,
      dueDay: (json['dueDay'] as num?)?.toInt() ?? startDt.day,
      startDate: startDt,
      nextDueDate: nextDueDt,
      reminderDaysBefore: (json['reminderDaysBefore'] as num?)?.toInt() ?? 3,
      category: cat,
      status: statusStr,
      notes: json['notes']?.toString() ?? '',
      payments: payments,
      daysUntilDue: (json['daysUntilDue'] as num?)?.toInt(),
      reminderStatus: json['reminderStatus']?.toString() ??
          (statusStr == 'completed' ? 'completed' : 'upcoming'),
      remainingInstallments: remainingInst,
      paidAmount: paidAmt,
      remainingAmount: remainingAmt,
      progressPercentage: progressPct,
    );
  }

  Map<String, dynamic> toJson() => {
        '_id': id,
        'title': title,
        'provider': provider,
        'installmentAmount': installmentAmount,
        'totalInstallments': totalInstallments,
        'totalAmount': totalAmount,
        'paidInstallments': paidInstallments,
        'dueDay': dueDay,
        'startDate': _formatYmdIso(startDate),
        'nextDueDate': nextDueDate != null ? _formatYmdIso(nextDueDate!) : null,
        'reminderDaysBefore': reminderDaysBefore,
        if (category != null) 'category': category!.toJson(),
        'status': status,
        'notes': notes,
        'payments': payments.map((p) => p.toJson()).toList(),
        if (daysUntilDue != null) 'daysUntilDue': daysUntilDue,
        'reminderStatus': reminderStatus,
        'remainingInstallments': remainingInstallments,
        'paidAmount': paidAmount,
        'remainingAmount': remainingAmount,
        'progressPercentage': progressPercentage,
      };
}

class CreditSummaryModel {
  final int activeCount;
  final int overdueCount;
  final int dueTodayCount;
  final int dueSoonCount;
  final int urgentCount;
  final double totalOutstanding;
  final double dueThisMonthTotal;
  final List<CreditModel> urgentCredits;

  const CreditSummaryModel({
    this.activeCount = 0,
    this.overdueCount = 0,
    this.dueTodayCount = 0,
    this.dueSoonCount = 0,
    this.urgentCount = 0,
    this.totalOutstanding = 0.0,
    this.dueThisMonthTotal = 0.0,
    this.urgentCredits = const [],
  });

  factory CreditSummaryModel.fromJson(Map<String, dynamic> json) {
    final urgentRaw = json['urgentCredits'] is List ? json['urgentCredits'] as List : [];
    final overdue = (json['overdueCount'] as num?)?.toInt() ?? 0;
    final dueToday = (json['dueTodayCount'] as num?)?.toInt() ?? 0;
    final dueSoon = (json['dueSoonCount'] as num?)?.toInt() ?? 0;

    return CreditSummaryModel(
      activeCount: (json['activeCount'] as num?)?.toInt() ?? 0,
      overdueCount: overdue,
      dueTodayCount: dueToday,
      dueSoonCount: dueSoon,
      urgentCount: (json['urgentCount'] as num?)?.toInt() ?? (overdue + dueToday + dueSoon),
      totalOutstanding: (json['totalOutstanding'] as num?)?.toDouble() ?? 0.0,
      dueThisMonthTotal: (json['dueThisMonthTotal'] as num?)?.toDouble() ?? 0.0,
      urgentCredits: urgentRaw
          .map((e) => CreditModel.fromJson(Map<String, dynamic>.from(e)))
          .toList(),
    );
  }

  Map<String, dynamic> toJson() => {
        'activeCount': activeCount,
        'overdueCount': overdueCount,
        'dueTodayCount': dueTodayCount,
        'dueSoonCount': dueSoonCount,
        'urgentCount': urgentCount,
        'totalOutstanding': totalOutstanding,
        'dueThisMonthTotal': dueThisMonthTotal,
        'urgentCredits': urgentCredits.map((e) => e.toJson()).toList(),
      };
}

DateTime? _parseCalendarOrIso(dynamic raw) {
  if (raw == null) return null;
  final str = raw.toString().trim();
  if (str.isEmpty) return null;
  final match = RegExp(r'^(\d{4})-(\d{2})-(\d{2})').firstMatch(str);
  if (match != null) {
    return DateTime(
      int.parse(match.group(1)!),
      int.parse(match.group(2)!),
      int.parse(match.group(3)!),
    );
  }
  final parsed = DateTime.tryParse(str);
  if (parsed == null) return null;
  return DateTime(parsed.year, parsed.month, parsed.day);
}

String _formatYmdIso(DateTime dt) {
  final y = dt.year.toString().padLeft(4, '0');
  final m = dt.month.toString().padLeft(2, '0');
  final d = dt.day.toString().padLeft(2, '0');
  return '$y-$m-${d}T00:00:00.000Z';
}
