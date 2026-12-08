import 'expense.dart';

class MemberBalance {
  final String memberId;
  final String memberName;
  final int paidMinor;
  final int consumedMinor;

  const MemberBalance({
    required this.memberId,
    required this.memberName,
    required this.paidMinor,
    required this.consumedMinor,
  });

  /// Positive = is owed money; Negative = owes money; 0 = settled.
  int get netMinor => paidMinor - consumedMinor;
}

class SettlementTransfer {
  final String fromMemberId;
  final String fromMemberName;
  final String toMemberId;
  final String toMemberName;
  final int amountMinor;

  const SettlementTransfer({
    required this.fromMemberId,
    required this.fromMemberName,
    required this.toMemberId,
    required this.toMemberName,
    required this.amountMinor,
  });
}

class DaySpend {
  final DateTime date;
  final int dayNumber;
  final int totalMinor;
  final int expenseCount;

  const DaySpend({
    required this.date,
    required this.dayNumber,
    required this.totalMinor,
    required this.expenseCount,
  });
}

class TripAnalytics {
  final int totalSpendMinor;
  final int averagePerActiveMemberMinor;
  final int fixedCostsTotalMinor;
  final Map<ExpenseCategory, int> categoryTotalsMinor;
  final List<DaySpend> dailySpend;
  final List<MemberBalance> memberBalances;
  final List<SettlementTransfer> transfers;

  const TripAnalytics({
    required this.totalSpendMinor,
    required this.averagePerActiveMemberMinor,
    required this.fixedCostsTotalMinor,
    required this.categoryTotalsMinor,
    required this.dailySpend,
    required this.memberBalances,
    required this.transfers,
  });
}
