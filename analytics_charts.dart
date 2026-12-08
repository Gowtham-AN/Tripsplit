import 'dart:math' as math;
import 'package:flutter/material.dart';
import '../../core/theme/app_theme.dart';
import '../../core/utils/currency_utils.dart';
import '../../core/utils/date_utils.dart';
import '../../models/expense.dart';
import '../../models/settlement.dart';

/// Category-wise spending breakdown with proportional stacked bar + tabular rows.
class CategoryBreakdownChart extends StatelessWidget {
  final Map<ExpenseCategory, int> categoryTotalsMinor;
  final int totalSpendMinor;
  final String currencyCode;

  const CategoryBreakdownChart({
    super.key,
    required this.categoryTotalsMinor,
    required this.totalSpendMinor,
    required this.currencyCode,
  });

  static Color colorFor(ExpenseCategory cat) {
    return AppColors.chartPalette[cat.index % AppColors.chartPalette.length];
  }

  @override
  Widget build(BuildContext context) {
    final entries = ExpenseCategory.values
        .map((c) => MapEntry(c, categoryTotalsMinor[c] ?? 0))
        .where((e) => e.value > 0)
        .toList()
      ..sort((a, b) => b.value.compareTo(a.value));

    if (totalSpendMinor <= 0 || entries.isEmpty) {
      return const Padding(
        padding: EdgeInsets.symmetric(vertical: 20),
        child: Text(
          'No expenses logged yet.',
          style: TextStyle(color: AppColors.inkSecondary, fontSize: 13),
        ),
      );
    }

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        // Crisp horizontal stacked proportion bar
        ClipRRect(
          borderRadius: BorderRadius.circular(5),
          child: SizedBox(
            height: 14,
            child: Row(
              children: [
                for (final e in entries)
                  Expanded(
                    flex: math.max(1, ((e.value / totalSpendMinor) * 1000).round()),
                    child: Container(
                      margin: const EdgeInsets.only(right: 1.5),
                      color: colorFor(e.key),
                    ),
                  ),
              ],
            ),
          ),
        ),
        const SizedBox(height: 16),
        for (final e in entries) ...[
          Padding(
            padding: const EdgeInsets.symmetric(vertical: 5),
            child: Row(
              children: [
                Container(
                  width: 10,
                  height: 10,
                  decoration: BoxDecoration(
                    color: colorFor(e.key),
                    borderRadius: BorderRadius.circular(2),
                  ),
                ),
                const SizedBox(width: 8),
                Icon(e.key.icon, size: 15, color: AppColors.inkSecondary),
                const SizedBox(width: 6),
                Expanded(
                  child: Text(
                    e.key.label,
                    style: const TextStyle(fontSize: 13, fontWeight: FontWeight.w500, color: AppColors.ink),
                  ),
                ),
                Text(
                  '${((e.value / totalSpendMinor) * 100).toStringAsFixed(0)}%',
                  style: AppText.money(12, color: AppColors.inkMuted, weight: FontWeight.w500),
                ),
                const SizedBox(width: 12),
                SizedBox(
                  width: 92,
                  child: Text(
                    CurrencyUtils.formatMinor(e.value, currencyCode, compactWhole: true),
                    textAlign: TextAlign.right,
                    style: AppText.money(13, weight: FontWeight.w600),
                  ),
                ),
              ],
            ),
          ),
        ],
      ],
    );
  }
}

/// Day-wise spending trend bar chart with crisp gridlines and direct labels.
class DailySpendChart extends StatelessWidget {
  final List<DaySpend> dailySpend;
  final String currencyCode;

  const DailySpendChart({
    super.key,
    required this.dailySpend,
    required this.currencyCode,
  });

  @override
  Widget build(BuildContext context) {
    if (dailySpend.isEmpty) {
      return const Padding(
        padding: EdgeInsets.symmetric(vertical: 20),
        child: Text('No daily spending data yet.', style: TextStyle(color: AppColors.inkSecondary)),
      );
    }

    final maxMinor = dailySpend.map((d) => d.totalMinor).fold<int>(0, math.max);

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        SizedBox(
          height: 175,
          child: CustomPaint(
            painter: _DailyBarPainter(
              dailySpend: dailySpend,
              maxMinor: math.max(1, maxMinor),
              currencyCode: currencyCode,
            ),
          ),
        ),
        const SizedBox(height: 8),
        Row(
          children: [
            for (final d in dailySpend)
              Expanded(
                child: Column(
                  children: [
                    Text(
                      'D${d.dayNumber}',
                      style: const TextStyle(fontSize: 11, fontWeight: FontWeight.w700, color: AppColors.ink),
                    ),
                    Text(
                      TripDateUtils.formatDate(d.date),
                      style: const TextStyle(fontSize: 10, color: AppColors.inkMuted),
                      overflow: TextOverflow.ellipsis,
                    ),
                  ],
                ),
              ),
          ],
        ),
      ],
    );
  }
}

class _DailyBarPainter extends CustomPainter {
  final List<DaySpend> dailySpend;
  final int maxMinor;
  final String currencyCode;

  _DailyBarPainter({
    required this.dailySpend,
    required this.maxMinor,
    required this.currencyCode,
  });

  @override
  void paint(Canvas canvas, Size size) {
    const topPad = 24.0;
    const bottomPad = 6.0;
    final chartH = math.max(20.0, size.height - topPad - bottomPad);

    final gridPaint = Paint()
      ..color = AppColors.border
      ..strokeWidth = 1;

    // 3 horizontal reference rules
    for (int i = 0; i <= 2; i++) {
      final y = topPad + (chartH * i / 2);
      canvas.drawLine(Offset(0, y), Offset(size.width, y), gridPaint);
    }

    final count = dailySpend.length;
    final slotW = size.width / math.max(1, count);
    final barW = math.min(34.0, slotW * 0.56);

    for (int i = 0; i < count; i++) {
      final d = dailySpend[i];
      final ratio = d.totalMinor / maxMinor;
      final barH = ratio * chartH;
      final cx = slotW * i + slotW / 2;
      final left = cx - barW / 2;
      final top = topPad + (chartH - barH);

      final rect = RRect.fromRectAndCorners(
        Rect.fromLTWH(left, top, barW, math.max(2, barH)),
        topLeft: const Radius.circular(4),
        topRight: const Radius.circular(4),
      );
      canvas.drawRRect(
        rect,
        Paint()..color = d.totalMinor > 0 ? AppColors.terracotta : AppColors.sandDark,
      );

      if (d.totalMinor > 0) {
        final label = CurrencyUtils.formatMinor(d.totalMinor, currencyCode, compactWhole: true);
        final tp = TextPainter(
          text: TextSpan(
            text: label,
            style: AppText.money(10, color: AppColors.inkSecondary, weight: FontWeight.w600),
          ),
          textDirection: TextDirection.ltr,
        )..layout(maxWidth: slotW + 12);
        tp.paint(canvas, Offset(cx - tp.width / 2, math.max(0, top - 16)));
      }
    }
  }

  @override
  bool shouldRepaint(covariant _DailyBarPainter oldDelegate) =>
      oldDelegate.dailySpend != dailySpend || oldDelegate.maxMinor != maxMinor;
}

/// Paid vs Consumed comparison chart per member.
class PaidVsConsumedChart extends StatelessWidget {
  final List<MemberBalance> balances;
  final String currencyCode;

  const PaidVsConsumedChart({
    super.key,
    required this.balances,
    required this.currencyCode,
  });

  @override
  Widget build(BuildContext context) {
    if (balances.isEmpty) {
      return const Text('No members yet.', style: TextStyle(color: AppColors.inkSecondary));
    }

    int maxVal = 1;
    for (final b in balances) {
      maxVal = math.max(maxVal, math.max(b.paidMinor, b.consumedMinor));
    }

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Row(
          children: [
            _legendDot(AppColors.pine, 'Paid out'),
            const SizedBox(width: 16),
            _legendDot(AppColors.terracotta, 'Actual consumed'),
          ],
        ),
        const SizedBox(height: 14),
        for (final b in balances) ...[
          Padding(
            padding: const EdgeInsets.only(bottom: 12),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Expanded(
                      child: Text(
                        b.memberName,
                        style: const TextStyle(fontSize: 13, fontWeight: FontWeight.w600),
                      ),
                    ),
                    Text(
                      'Net ${CurrencyUtils.formatMinor(b.netMinor, currencyCode, showPlus: true, compactWhole: true)}',
                      style: AppText.money(
                        12,
                        color: b.netMinor > 0
                            ? AppColors.pine
                            : (b.netMinor < 0 ? AppColors.rust : AppColors.inkMuted),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 6),
                _metricBar(
                  label: 'Paid',
                  amountMinor: b.paidMinor,
                  maxMinor: maxVal,
                  color: AppColors.pine,
                  currencyCode: currencyCode,
                ),
                const SizedBox(height: 4),
                _metricBar(
                  label: 'Share',
                  amountMinor: b.consumedMinor,
                  maxMinor: maxVal,
                  color: AppColors.terracotta,
                  currencyCode: currencyCode,
                ),
              ],
            ),
          ),
        ],
      ],
    );
  }

  Widget _legendDot(Color c, String text) {
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Container(width: 10, height: 10, decoration: BoxDecoration(color: c, borderRadius: BorderRadius.circular(2))),
        const SizedBox(width: 6),
        Text(text, style: const TextStyle(fontSize: 12, color: AppColors.inkSecondary, fontWeight: FontWeight.w500)),
      ],
    );
  }

  Widget _metricBar({
    required String label,
    required int amountMinor,
    required int maxMinor,
    required Color color,
    required String currencyCode,
  }) {
    final factor = (amountMinor / maxMinor).clamp(0.0, 1.0);
    return Row(
      children: [
        SizedBox(
          width: 42,
          child: Text(label, style: const TextStyle(fontSize: 11, color: AppColors.inkMuted)),
        ),
        Expanded(
          child: ClipRRect(
            borderRadius: BorderRadius.circular(4),
            child: Container(
              height: 10,
              color: AppColors.sand,
              alignment: Alignment.centerLeft,
              child: FractionallySizedBox(
                widthFactor: factor > 0 ? math.max(0.02, factor) : 0,
                child: Container(color: color),
              ),
            ),
          ),
        ),
        const SizedBox(width: 10),
        SizedBox(
          width: 82,
          child: Text(
            CurrencyUtils.formatMinor(amountMinor, currencyCode, compactWhole: true),
            textAlign: TextAlign.right,
            style: AppText.money(12, color: AppColors.ink, weight: FontWeight.w500),
          ),
        ),
      ],
    );
  }
}
