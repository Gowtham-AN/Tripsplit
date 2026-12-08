import '../core/utils/currency_utils.dart';
import '../core/utils/date_utils.dart';
import '../models/expense.dart';
import '../models/member.dart';
import '../models/route_stop.dart';
import '../models/settlement.dart';
import '../models/trip.dart';

class ExportService {
  ExportService._();

  static String buildShareableSettlementSummary({
    required Trip trip,
    required List<RouteStop> stops,
    required TripAnalytics analytics,
  }) {
    final buf = StringBuffer();
    buf.writeln('${trip.name} — TripSplit Settlement');
    buf.writeln(TripDateUtils.formatRange(trip.startDate, trip.endDate));
    if (stops.isNotEmpty) {
      buf.writeln('Route: ${stops.map((s) => s.name).join(' → ')}');
    }
    buf.writeln('');
    buf.writeln(
      'Total Spend: ${CurrencyUtils.formatMinor(analytics.totalSpendMinor, trip.baseCurrency)}',
    );
    buf.writeln('');
    buf.writeln('Member Summary (Paid / Share / Net):');
    for (final b in analytics.memberBalances) {
      final paid = CurrencyUtils.formatMinor(b.paidMinor, trip.baseCurrency);
      final share = CurrencyUtils.formatMinor(b.consumedMinor, trip.baseCurrency);
      final net = CurrencyUtils.formatMinor(b.netMinor, trip.baseCurrency, showPlus: true);
      buf.writeln('• ${b.memberName}: Paid $paid | Consumed $share | Net $net');
    }
    buf.writeln('');
    buf.writeln('Minimized Settlement Plan (${analytics.transfers.length} transfers):');
    if (analytics.transfers.isEmpty) {
      buf.writeln('All settled! No payments required.');
    } else {
      for (final t in analytics.transfers) {
        final amt = CurrencyUtils.formatMinor(t.amountMinor, trip.baseCurrency);
        buf.writeln('→ ${t.fromMemberName} pays ${t.toMemberName}: $amt');
      }
    }
    return buf.toString();
  }

  static String buildExpensesCsv({
    required Trip trip,
    required List<TripMember> members,
    required List<Expense> expenses,
    required TripAnalytics analytics,
  }) {
    final memberNames = {for (final m in members) m.id: m.name};
    final buf = StringBuffer();
    buf.writeln('Date,Title,Category,FixedCost,PaidBy,SplitType,Amount(${trip.baseCurrency}),Participants');

    for (final e in expenses) {
      final date = TripDateUtils.formatFullDate(e.expenseDate);
      final payer = _csvEscape(memberNames[e.paidByMemberId] ?? 'Unknown');
      final parts = e.splits
          .map((s) => '${memberNames[s.memberId] ?? s.memberId}:${CurrencyUtils.minorToInputString(s.shareMinor, trip.baseCurrency)}')
          .join(' | ');
      buf.writeln(
        '${_csvEscape(date)},${_csvEscape(e.title)},${e.category.label},${e.isFixedCost},$payer,${e.splitType.label},${CurrencyUtils.minorToInputString(e.amountMinor, trip.baseCurrency)},${_csvEscape(parts)}',
      );
    }

    buf.writeln('');
    buf.writeln('Settlement Transfers');
    buf.writeln('From,To,Amount(${trip.baseCurrency})');
    for (final t in analytics.transfers) {
      buf.writeln(
        '${_csvEscape(t.fromMemberName)},${_csvEscape(t.toMemberName)},${CurrencyUtils.minorToInputString(t.amountMinor, trip.baseCurrency)}',
      );
    }
    return buf.toString();
  }

  static String _csvEscape(String value) {
    if (value.contains(',') || value.contains('"') || value.contains('\n')) {
      return '"${value.replaceAll('"', '""')}"';
    }
    return value;
  }
}
