import '../core/utils/date_utils.dart';
import '../models/expense.dart';
import '../models/member.dart';
import '../models/settlement.dart';
import '../models/trip.dart';

/// Deterministic financial and analytics engine for TripSplit.
/// All calculations use integer minor units (e.g., paise/cents) so rounding
/// never drifts and split totals always match expense totals exactly.
class SettlementEngine {
  SettlementEngine._();

  /// Returns members eligible by default for an expense at [expenseDate],
  /// enforcing late-joiner and early-leaver rules.
  static List<TripMember> eligibleMembersAt(List<TripMember> members, DateTime expenseDate) {
    return members.where((m) => m.isEligibleAt(expenseDate)).toList();
  }

  /// Builds an equal split among [memberIds] with deterministic remainder distribution
  /// so the sum of all splits equals [amountMinor] exactly.
  static List<ExpenseSplit> buildEqualSplits({
    required int amountMinor,
    required List<String> memberIds,
    Set<String> adminOverrideIds = const {},
  }) {
    final uniqueIds = <String>[];
    final seen = <String>{};
    for (final id in memberIds) {
      if (seen.add(id)) uniqueIds.add(id);
    }

    if (uniqueIds.isEmpty) {
      throw ArgumentError('At least one member must be selected for splitting.');
    }
    if (amountMinor <= 0) {
      throw ArgumentError('Expense amount must be greater than zero.');
    }

    // Deterministic ordering so remainder minor units are assigned reproducibly.
    final sortedIds = List<String>.from(uniqueIds)..sort();
    final n = sortedIds.length;
    final baseShare = amountMinor ~/ n;
    final remainder = amountMinor % n;

    final shareById = <String, int>{};
    for (int i = 0; i < n; i++) {
      shareById[sortedIds[i]] = baseShare + (i < remainder ? 1 : 0);
    }

    return uniqueIds
        .map(
          (id) => ExpenseSplit(
            memberId: id,
            shareMinor: shareById[id]!,
            isAdminOverride: adminOverrideIds.contains(id),
          ),
        )
        .toList();
  }

  /// Validates and builds exact-amount splits. Throws [ArgumentError] if invalid.
  static List<ExpenseSplit> buildExactSplits({
    required int amountMinor,
    required Map<String, int> exactSharesMinor,
    Set<String> adminOverrideIds = const {},
  }) {
    if (amountMinor <= 0) {
      throw ArgumentError('Expense amount must be greater than zero.');
    }

    int sum = 0;
    final splits = <ExpenseSplit>[];
    for (final entry in exactSharesMinor.entries) {
      if (entry.value < 0) {
        throw ArgumentError('Individual share cannot be negative.');
      }
      if (entry.value > 0 || adminOverrideIds.contains(entry.key)) {
        sum += entry.value;
        splits.add(
          ExpenseSplit(
            memberId: entry.key,
            shareMinor: entry.value,
            isAdminOverride: adminOverrideIds.contains(entry.key),
          ),
        );
      }
    }

    if (splits.isEmpty) {
      throw ArgumentError('At least one participant must have a non-zero share.');
    }
    if (sum != amountMinor) {
      throw ArgumentError(
        'Exact split total ($sum) does not match expense total ($amountMinor).',
      );
    }

    return splits;
  }

  /// Computes live balances, category totals, daily spending trend, and
  /// minimal-transaction debt simplification for a trip.
  static TripAnalytics computeAnalytics({
    required Trip trip,
    required List<TripMember> members,
    required List<Expense> expenses,
  }) {
    final paidByMember = <String, int>{for (final m in members) m.id: 0};
    final consumedByMember = <String, int>{for (final m in members) m.id: 0};
    final categoryTotals = <ExpenseCategory, int>{
      for (final c in ExpenseCategory.values) c: 0,
    };

    int totalSpendMinor = 0;
    int fixedCostsTotalMinor = 0;
    final dayBuckets = <DateTime, _DayAccumulator>{};

    // Pre-populate trip day range so charts display quiet days accurately.
    final startDay = TripDateUtils.dateOnly(trip.startDate);
    final endDay = TripDateUtils.dateOnly(trip.endDate);
    if (!endDay.isBefore(startDay) && endDay.difference(startDay).inDays <= 60) {
      for (var d = startDay; !d.isAfter(endDay); d = d.add(const Duration(days: 1))) {
        dayBuckets[d] = _DayAccumulator();
      }
    }

    for (final expense in expenses) {
      totalSpendMinor += expense.amountMinor;
      if (expense.isFixedCost) {
        fixedCostsTotalMinor += expense.amountMinor;
      }

      categoryTotals[expense.category] =
          (categoryTotals[expense.category] ?? 0) + expense.amountMinor;

      paidByMember[expense.paidByMemberId] =
          (paidByMember[expense.paidByMemberId] ?? 0) + expense.amountMinor;

      for (final split in expense.splits) {
        consumedByMember[split.memberId] =
            (consumedByMember[split.memberId] ?? 0) + split.shareMinor;
      }

      final dayKey = TripDateUtils.dateOnly(expense.expenseDate);
      final acc = dayBuckets.putIfAbsent(dayKey, () => _DayAccumulator());
      acc.totalMinor += expense.amountMinor;
      acc.count += 1;
    }

    final memberBalances = members
        .map(
          (m) => MemberBalance(
            memberId: m.id,
            memberName: m.name,
            paidMinor: paidByMember[m.id] ?? 0,
            consumedMinor: consumedByMember[m.id] ?? 0,
          ),
        )
        .toList();

    final sortedDays = dayBuckets.keys.toList()..sort();
    final dailySpend = sortedDays
        .map(
          (d) => DaySpend(
            date: d,
            dayNumber: TripDateUtils.tripDayNumber(trip.startDate, d),
            totalMinor: dayBuckets[d]!.totalMinor,
            expenseCount: dayBuckets[d]!.count,
          ),
        )
        .toList();

    final transfers = simplifyDebts(memberBalances);

    final participantCount = members.where((m) =>
        (paidByMember[m.id] ?? 0) > 0 || (consumedByMember[m.id] ?? 0) > 0 || m.isActive).length;
    final avgPerPerson = participantCount > 0 ? (totalSpendMinor / participantCount).round() : 0;

    return TripAnalytics(
      totalSpendMinor: totalSpendMinor,
      averagePerActiveMemberMinor: avgPerPerson,
      fixedCostsTotalMinor: fixedCostsTotalMinor,
      categoryTotalsMinor: categoryTotals,
      dailySpend: dailySpend,
      memberBalances: memberBalances,
      transfers: transfers,
    );
  }

  /// Minimises the number of settlement transfers by matching largest creditors
  /// with largest debtors using integer minor units (handles circular debts cleanly).
  static List<SettlementTransfer> simplifyDebts(List<MemberBalance> balances) {
    final creditors = <_Node>[];
    final debtors = <_Node>[];

    for (final b in balances) {
      if (b.netMinor > 0) {
        creditors.add(_Node(b.memberId, b.memberName, b.netMinor));
      } else if (b.netMinor < 0) {
        debtors.add(_Node(b.memberId, b.memberName, -b.netMinor));
      }
    }

    if (creditors.isEmpty || debtors.isEmpty) return const [];

    creditors.sort((a, b) {
      final cmp = b.amount.compareTo(a.amount);
      return cmp != 0 ? cmp : a.id.compareTo(b.id);
    });
    debtors.sort((a, b) {
      final cmp = b.amount.compareTo(a.amount);
      return cmp != 0 ? cmp : a.id.compareTo(b.id);
    });

    final transfers = <SettlementTransfer>[];
    int cIdx = 0;
    int dIdx = 0;

    while (cIdx < creditors.length && dIdx < debtors.length) {
      final creditor = creditors[cIdx];
      final debtor = debtors[dIdx];
      final settleAmount = creditor.amount < debtor.amount ? creditor.amount : debtor.amount;

      if (settleAmount > 0) {
        transfers.add(
          SettlementTransfer(
            fromMemberId: debtor.id,
            fromMemberName: debtor.name,
            toMemberId: creditor.id,
            toMemberName: creditor.name,
            amountMinor: settleAmount,
          ),
        );
      }

      creditor.amount -= settleAmount;
      debtor.amount -= settleAmount;

      if (creditor.amount == 0) cIdx++;
      if (debtor.amount == 0) dIdx++;
    }

    return transfers;
  }
}

class _Node {
  final String id;
  final String name;
  int amount;

  _Node(this.id, this.name, this.amount);
}

class _DayAccumulator {
  int totalMinor = 0;
  int count = 0;
}
