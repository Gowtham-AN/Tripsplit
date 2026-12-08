import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../../../core/theme/app_theme.dart';
import '../../../core/utils/currency_utils.dart';
import '../../../models/trip.dart';
import '../../../services/export_service.dart';
import '../../../state/trip_controller.dart';
import '../../widgets/analytics_charts.dart';
import '../../widgets/editorial_widgets.dart';

class SettlementTab extends StatelessWidget {
  final TripController controller;

  const SettlementTab({super.key, required this.controller});

  @override
  Widget build(BuildContext context) {
    final trip = controller.trip;
    final analytics = controller.analytics;
    if (trip == null || analytics == null) return const SizedBox.shrink();

    final members = controller.members;
    final memberMap = {for (final m in members) m.id: m};
    final isAdmin = controller.isActingAdmin;
    final isWide = MediaQuery.of(context).size.width >= 880;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        // Trip Status & Close Trip Banner
        LedgerCard(
          color: trip.isClosed ? AppColors.pineSoft : AppColors.sand.withValues(alpha: 0.65),
          borderColor: trip.isClosed ? AppColors.pine.withValues(alpha: 0.35) : AppColors.borderStrong,
          child: Wrap(
            spacing: 16,
            runSpacing: 12,
            alignment: WrapAlignment.spaceBetween,
            crossAxisAlignment: WrapCrossAlignment.center,
            children: [
              Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Icon(
                        trip.isClosed ? Icons.verified_outlined : Icons.pending_actions_outlined,
                        size: 18,
                        color: trip.isClosed ? AppColors.pine : AppColors.terracotta,
                      ),
                      const SizedBox(width: 8),
                      Text(
                        trip.isClosed ? 'TRIP CLOSED — FINAL SETTLEMENT REPORT' : 'LIVE SETTLEMENT PREVIEW',
                        style: AppText.labelMicro(
                          color: trip.isClosed ? AppColors.pine : AppColors.terracottaDark,
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 6),
                  Text(
                    trip.isClosed
                        ? 'Expenses and route are locked. Share the minimized settlement plan below.'
                        : 'Running net balances and simplified transfers update automatically as expenses are logged.',
                    style: const TextStyle(fontSize: 13, color: AppColors.inkSecondary),
                  ),
                ],
              ),
              Wrap(
                spacing: 8,
                runSpacing: 8,
                children: [
                  OutlinedButton.icon(
                    onPressed: () {
                      final text = ExportService.buildShareableSettlementSummary(
                        trip: trip,
                        stops: controller.stops,
                        analytics: analytics,
                      );
                      Clipboard.setData(ClipboardData(text: text));
                      ScaffoldMessenger.of(context).showSnackBar(
                        const SnackBar(content: Text('Settlement summary copied to clipboard')),
                      );
                    },
                    icon: const Icon(Icons.copy_all_outlined, size: 16),
                    label: const Text('Copy Summary'),
                  ),
                  OutlinedButton.icon(
                    onPressed: () {
                      final csv = ExportService.buildExpensesCsv(
                        trip: trip,
                        members: members,
                        expenses: controller.expenses,
                        analytics: analytics,
                      );
                      showDialog(
                        context: context,
                        builder: (ctx) => AlertDialog(
                          title: Text('CSV Ledger Export', style: AppText.display(20)),
                          content: SizedBox(
                            width: 540,
                            child: SingleChildScrollView(
                              child: SelectableText(
                                csv,
                                style: AppText.money(11.5, weight: FontWeight.w400),
                              ),
                            ),
                          ),
                          actions: [
                            TextButton(onPressed: () => Navigator.pop(ctx), child: const Text('Close')),
                            FilledButton(
                              onPressed: () {
                                Clipboard.setData(ClipboardData(text: csv));
                                Navigator.pop(ctx);
                                ScaffoldMessenger.of(context).showSnackBar(
                                  const SnackBar(content: Text('CSV copied to clipboard')),
                                );
                              },
                              child: const Text('Copy CSV'),
                            ),
                          ],
                        ),
                      );
                    },
                    icon: const Icon(Icons.table_view_outlined, size: 16),
                    label: const Text('Export CSV'),
                  ),
                  if (isAdmin)
                    FilledButton.icon(
                      style: FilledButton.styleFrom(
                        backgroundColor: trip.isClosed ? AppColors.ink : AppColors.pine,
                      ),
                      onPressed: () => _toggleCloseTrip(context, trip.isClosed),
                      icon: Icon(trip.isClosed ? Icons.lock_open_outlined : Icons.check_circle_outline, size: 17),
                      label: Text(trip.isClosed ? 'Reopen Trip' : 'Close Trip & Settle'),
                    ),
                ],
              ),
            ],
          ),
        ),
        const SizedBox(height: 16),

        // KPI Row
        Wrap(
          spacing: 12,
          runSpacing: 12,
          children: [
            _KpiBox(
              eyebrow: 'TOTAL TRIP COST',
              value: CurrencyUtils.formatMinor(analytics.totalSpendMinor, trip.baseCurrency),
              sub: '${controller.expenses.length} expenses logged',
            ),
            _KpiBox(
              eyebrow: 'AVG PER PERSON',
              value: CurrencyUtils.formatMinor(analytics.averagePerActiveMemberMinor, trip.baseCurrency),
              sub: 'Across ${members.length} travelers',
            ),
            _KpiBox(
              eyebrow: 'PRE-BOOKED FIXED',
              value: CurrencyUtils.formatMinor(analytics.fixedCostsTotalMinor, trip.baseCurrency),
              sub: 'Hotels, tickets & bookings',
            ),
            _KpiBox(
              eyebrow: 'TRANSFERS NEEDED',
              value: '${analytics.transfers.length}',
              sub: 'Debt-simplified payments',
            ),
          ],
        ),
        const SizedBox(height: 18),

        // Minimized Settlement Plan
        LedgerCard(
          borderColor: AppColors.terracotta.withValues(alpha: 0.35),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text('DEBT SIMPLIFICATION', style: AppText.labelMicro(color: AppColors.terracottaDark)),
                        const SizedBox(height: 3),
                        Text('Minimized Settlement Plan', style: AppText.display(20)),
                      ],
                    ),
                  ),
                  StatusPill(
                    label: '${analytics.transfers.length} payments',
                    background: AppColors.terracottaSoft,
                    foreground: AppColors.terracottaDark,
                  ),
                ],
              ),
              const SizedBox(height: 14),
              if (analytics.transfers.isEmpty)
                Container(
                  padding: const EdgeInsets.all(14),
                  decoration: BoxDecoration(
                    color: AppColors.pineSoft,
                    borderRadius: BorderRadius.circular(8),
                    border: Border.all(color: AppColors.pine.withValues(alpha: 0.25)),
                  ),
                  child: const Row(
                    children: [
                      Icon(Icons.check_circle_outline, color: AppColors.pine),
                      SizedBox(width: 10),
                      Expanded(
                        child: Text(
                          'All square! Net balances are zero — no transfers required.',
                          style: TextStyle(fontSize: 13.5, fontWeight: FontWeight.w600, color: AppColors.pine),
                        ),
                      ),
                    ],
                  ),
                )
              else
                for (int i = 0; i < analytics.transfers.length; i++) ...[
                  Builder(
                    builder: (_) {
                      final t = analytics.transfers[i];
                      final fromM = memberMap[t.fromMemberId];
                      final toM = memberMap[t.toMemberId];
                      return Container(
                        margin: EdgeInsets.only(bottom: i == analytics.transfers.length - 1 ? 0 : 8),
                        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
                        decoration: BoxDecoration(
                          color: AppColors.canvas,
                          borderRadius: BorderRadius.circular(8),
                          border: Border.all(color: AppColors.border),
                        ),
                        child: Row(
                          children: [
                            if (fromM != null) ...[
                              MemberAvatar(member: fromM, size: 30),
                              const SizedBox(width: 10),
                            ],
                            Expanded(
                              child: Wrap(
                                spacing: 6,
                                runSpacing: 2,
                                crossAxisAlignment: WrapCrossAlignment.center,
                                children: [
                                  Text(
                                    t.fromMemberName,
                                    style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 14),
                                  ),
                                  const Text('pays', style: TextStyle(fontSize: 13, color: AppColors.inkMuted)),
                                  const Icon(Icons.arrow_forward, size: 15, color: AppColors.terracotta),
                                  if (toM != null) MemberAvatar(member: toM, size: 24),
                                  Text(
                                    t.toMemberName,
                                    style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 14),
                                  ),
                                ],
                              ),
                            ),
                            Text(
                              CurrencyUtils.formatMinor(t.amountMinor, trip.baseCurrency),
                              style: AppText.money(16, color: AppColors.terracottaDark, weight: FontWeight.w700),
                            ),
                          ],
                        ),
                      );
                    },
                  ),
                ],
            ],
          ),
        ),
        const SizedBox(height: 18),

        // Charts Grid
        if (isWide)
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Expanded(
                child: LedgerCard(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text('CATEGORY BREAKDOWN', style: AppText.labelMicro()),
                      const SizedBox(height: 4),
                      Text('Where the budget went', style: AppText.display(18)),
                      const SizedBox(height: 14),
                      CategoryBreakdownChart(
                        categoryTotalsMinor: analytics.categoryTotalsMinor,
                        totalSpendMinor: analytics.totalSpendMinor,
                        currencyCode: trip.baseCurrency,
                      ),
                    ],
                  ),
                ),
              ),
              const SizedBox(width: 14),
              Expanded(
                child: LedgerCard(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text('DAY-WISE SPENDING TREND', style: AppText.labelMicro()),
                      const SizedBox(height: 4),
                      Text('Daily spend velocity', style: AppText.display(18)),
                      const SizedBox(height: 14),
                      DailySpendChart(
                        dailySpend: analytics.dailySpend,
                        currencyCode: trip.baseCurrency,
                      ),
                    ],
                  ),
                ),
              ),
            ],
          )
        else ...[
          LedgerCard(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text('CATEGORY BREAKDOWN', style: AppText.labelMicro()),
                const SizedBox(height: 4),
                Text('Where the budget went', style: AppText.display(18)),
                const SizedBox(height: 14),
                CategoryBreakdownChart(
                  categoryTotalsMinor: analytics.categoryTotalsMinor,
                  totalSpendMinor: analytics.totalSpendMinor,
                  currencyCode: trip.baseCurrency,
                ),
              ],
            ),
          ),
          const SizedBox(height: 14),
          LedgerCard(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text('DAY-WISE SPENDING TREND', style: AppText.labelMicro()),
                const SizedBox(height: 4),
                Text('Daily spend velocity', style: AppText.display(18)),
                const SizedBox(height: 14),
                DailySpendChart(
                  dailySpend: analytics.dailySpend,
                  currencyCode: trip.baseCurrency,
                ),
              ],
            ),
          ),
        ],
        const SizedBox(height: 14),

        // Paid vs Consumed Ledger
        LedgerCard(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text('PAID VS CONSUMED', style: AppText.labelMicro()),
              const SizedBox(height: 4),
              Text('Individual Contribution & Fair Share', style: AppText.display(18)),
              const SizedBox(height: 14),
              PaidVsConsumedChart(
                balances: analytics.memberBalances,
                currencyCode: trip.baseCurrency,
              ),
            ],
          ),
        ),
      ],
    );
  }

  Future<void> _toggleCloseTrip(BuildContext context, bool currentlyClosed) async {
    if (currentlyClosed) {
      await controller.toggleTripStatus(TripStatus.active);
      return;
    }
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text('Close Trip & Finalize Settlement?', style: AppText.display(20)),
        content: const Text(
          'Closing the trip locks route edits and expense entries and publishes the final settlement report. You can reopen it anytime as Trip Admin.',
        ),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx, false), child: const Text('Cancel')),
          FilledButton(
            style: FilledButton.styleFrom(backgroundColor: AppColors.pine),
            onPressed: () => Navigator.pop(ctx, true),
            child: const Text('Close Trip'),
          ),
        ],
      ),
    );
    if (ok == true) {
      await controller.toggleTripStatus(TripStatus.closed);
    }
  }
}

class _KpiBox extends StatelessWidget {
  final String eyebrow;
  final String value;
  final String sub;

  const _KpiBox({required this.eyebrow, required this.value, required this.sub});

  @override
  Widget build(BuildContext context) {
    return ConstrainedBox(
      constraints: const BoxConstraints(minWidth: 165, maxWidth: 260),
      child: LedgerCard(
        padding: const EdgeInsets.all(14),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(eyebrow, style: AppText.labelMicro()),
            const SizedBox(height: 6),
            Text(value, style: AppText.money(19, weight: FontWeight.w700)),
            const SizedBox(height: 4),
            Text(sub, style: const TextStyle(fontSize: 12, color: AppColors.inkMuted)),
          ],
        ),
      ),
    );
  }
}
