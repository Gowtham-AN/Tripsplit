import 'package:flutter/material.dart';

import '../../../core/theme/app_theme.dart';
import '../../../core/utils/currency_utils.dart';
import '../../../core/utils/date_utils.dart';
import '../../../models/expense.dart';
import '../../../models/member.dart';
import '../../../services/settlement_engine.dart';
import '../../../state/trip_controller.dart';
import '../../widgets/analytics_charts.dart';
import '../../widgets/editorial_widgets.dart';

class ExpensesTab extends StatefulWidget {
  final TripController controller;

  const ExpensesTab({super.key, required this.controller});

  @override
  State<ExpensesTab> createState() => _ExpensesTabState();
}

class _ExpensesTabState extends State<ExpensesTab> {
  ExpenseCategory? _categoryFilter;
  bool _fixedOnly = false;
  String _search = '';

  @override
  Widget build(BuildContext context) {
    final trip = widget.controller.trip;
    if (trip == null) return const SizedBox.shrink();

    final members = widget.controller.members;
    final memberMap = {for (final m in members) m.id: m};
    final allExpenses = widget.controller.expenses;
    final analytics = widget.controller.analytics;

    final filtered = allExpenses.where((e) {
      if (_categoryFilter != null && e.category != _categoryFilter) return false;
      if (_fixedOnly && !e.isFixedCost) return false;
      if (_search.trim().isNotEmpty) {
        final q = _search.trim().toLowerCase();
        final payerName = memberMap[e.paidByMemberId]?.name.toLowerCase() ?? '';
        if (!e.title.toLowerCase().contains(q) &&
            !e.notes.toLowerCase().contains(q) &&
            !payerName.contains(q)) {
          return false;
        }
      }
      return true;
    }).toList();

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        SectionHeader(
          eyebrow: 'Shared ledger',
          title: 'Expenses (${allExpenses.length})',
          trailing: FilledButton.icon(
            onPressed: trip.isClosed || members.isEmpty
                ? null
                : () => showExpenseEditorDialog(context, widget.controller),
            icon: const Icon(Icons.add, size: 18),
            label: const Text('Add Expense'),
          ),
        ),
        const SizedBox(height: 14),
        // Summary KPI strip
        Wrap(
          spacing: 10,
          runSpacing: 10,
          children: [
            _MiniMetric(
              label: 'TOTAL RECORDED',
              value: CurrencyUtils.formatMinor(
                analytics?.totalSpendMinor ?? 0,
                trip.baseCurrency,
                compactWhole: true,
              ),
            ),
            _MiniMetric(
              label: 'FIXED / PRE-BOOKED',
              value: CurrencyUtils.formatMinor(
                analytics?.fixedCostsTotalMinor ?? 0,
                trip.baseCurrency,
                compactWhole: true,
              ),
            ),
            _MiniMetric(
              label: 'VARIABLE ON-TRIP',
              value: CurrencyUtils.formatMinor(
                (analytics?.totalSpendMinor ?? 0) - (analytics?.fixedCostsTotalMinor ?? 0),
                trip.baseCurrency,
                compactWhole: true,
              ),
            ),
          ],
        ),
        const SizedBox(height: 14),
        // Filter bar
        LedgerCard(
          padding: const EdgeInsets.all(12),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Row(
                children: [
                  Expanded(
                    child: TextField(
                      onChanged: (v) => setState(() => _search = v),
                      decoration: const InputDecoration(
                        hintText: 'Search expense title, payer, or note…',
                        prefixIcon: Icon(Icons.search, size: 18),
                        isDense: true,
                      ),
                    ),
                  ),
                  const SizedBox(width: 10),
                  FilterChip(
                    label: const Text('Fixed costs'),
                    selected: _fixedOnly,
                    onSelected: (v) => setState(() => _fixedOnly = v),
                    selectedColor: AppColors.ochreSoft,
                    checkmarkColor: AppColors.ochre,
                  ),
                ],
              ),
              const SizedBox(height: 10),
              SingleChildScrollView(
                scrollDirection: Axis.horizontal,
                child: Row(
                  children: [
                    ChoiceChip(
                      label: const Text('All'),
                      selected: _categoryFilter == null,
                      onSelected: (_) => setState(() => _categoryFilter = null),
                    ),
                    const SizedBox(width: 6),
                    for (final c in ExpenseCategory.values) ...[
                      ChoiceChip(
                        avatar: Icon(c.icon, size: 15),
                        label: Text(c.label),
                        selected: _categoryFilter == c,
                        onSelected: (_) => setState(
                          () => _categoryFilter = _categoryFilter == c ? null : c,
                        ),
                      ),
                      const SizedBox(width: 6),
                    ],
                  ],
                ),
              ),
            ],
          ),
        ),
        const SizedBox(height: 14),
        if (filtered.isEmpty)
          EmptyStateBox(
            icon: Icons.receipt_long_outlined,
            title: allExpenses.isEmpty ? 'No expenses recorded yet' : 'No matching expenses',
            message: allExpenses.isEmpty
                ? 'Log your first shared expense or pre-booked hotel/transport fixed cost.'
                : 'Try clearing the category or search filters.',
            action: allExpenses.isEmpty && !trip.isClosed
                ? FilledButton(
                    onPressed: () => showExpenseEditorDialog(context, widget.controller),
                    child: const Text('Add First Expense'),
                  )
                : null,
          )
        else
          for (final exp in filtered) ...[
            _ExpenseRowCard(
              expense: exp,
              tripStart: trip.startDate,
              currencyCode: trip.baseCurrency,
              memberMap: memberMap,
              isClosed: trip.isClosed,
              onEdit: () => showExpenseEditorDialog(context, widget.controller, existing: exp),
              onDelete: () => _confirmDelete(context, exp),
            ),
            const SizedBox(height: 10),
          ],
      ],
    );
  }

  Future<void> _confirmDelete(BuildContext context, Expense exp) async {
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Delete Expense?'),
        content: Text('Remove "${exp.title}" from the shared ledger? Balances will recalculate immediately.'),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx, false), child: const Text('Cancel')),
          FilledButton(
            style: FilledButton.styleFrom(backgroundColor: AppColors.rust),
            onPressed: () => Navigator.pop(ctx, true),
            child: const Text('Delete'),
          ),
        ],
      ),
    );
    if (ok == true) {
      await widget.controller.deleteExpense(exp.id);
    }
  }
}

class _MiniMetric extends StatelessWidget {
  final String label;
  final String value;

  const _MiniMetric({required this.label, required this.value});

  @override
  Widget build(BuildContext context) {
    return LedgerCard(
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(label, style: AppText.labelMicro()),
          const SizedBox(height: 4),
          Text(value, style: AppText.money(16, weight: FontWeight.w700)),
        ],
      ),
    );
  }
}

class _ExpenseRowCard extends StatelessWidget {
  final Expense expense;
  final DateTime tripStart;
  final String currencyCode;
  final Map<String, TripMember> memberMap;
  final bool isClosed;
  final VoidCallback onEdit;
  final VoidCallback onDelete;

  const _ExpenseRowCard({
    required this.expense,
    required this.tripStart,
    required this.currencyCode,
    required this.memberMap,
    required this.isClosed,
    required this.onEdit,
    required this.onDelete,
  });

  @override
  Widget build(BuildContext context) {
    final payer = memberMap[expense.paidByMemberId]?.name ?? 'Unknown';
    final dayNum = TripDateUtils.tripDayNumber(tripStart, expense.expenseDate);
    final catColor = CategoryBreakdownChart.colorFor(expense.category);

    return LedgerCard(
      padding: const EdgeInsets.all(14),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Container(
                width: 36,
                height: 36,
                decoration: BoxDecoration(
                  color: catColor.withValues(alpha: 0.12),
                  borderRadius: BorderRadius.circular(8),
                  border: Border.all(color: catColor.withValues(alpha: 0.3)),
                ),
                child: Icon(expense.category.icon, size: 18, color: catColor),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Wrap(
                      spacing: 8,
                      runSpacing: 4,
                      crossAxisAlignment: WrapCrossAlignment.center,
                      children: [
                        Text(
                          expense.title,
                          style: const TextStyle(fontSize: 15, fontWeight: FontWeight.w700, color: AppColors.ink),
                        ),
                        if (expense.isFixedCost)
                          const StatusPill(
                            label: 'Fixed Cost',
                            background: AppColors.ochreSoft,
                            foreground: AppColors.ochre,
                          ),
                        if (expense.hasAdminOverride)
                          const StatusPill(
                            label: 'Admin Override',
                            background: AppColors.slateBlueSoft,
                            foreground: AppColors.slateBlue,
                          ),
                      ],
                    ),
                    const SizedBox(height: 4),
                    Text(
                      'Day $dayNum (${TripDateUtils.formatDate(expense.expenseDate)}) • Paid by $payer • ${expense.splitType.label}',
                      style: const TextStyle(fontSize: 12.5, color: AppColors.inkSecondary),
                    ),
                  ],
                ),
              ),
              const SizedBox(width: 10),
              Column(
                crossAxisAlignment: CrossAxisAlignment.end,
                children: [
                  Text(
                    CurrencyUtils.formatMinor(expense.amountMinor, currencyCode),
                    style: AppText.money(16, weight: FontWeight.w700),
                  ),
                  if (!isClosed)
                    Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        IconButton(
                          tooltip: 'Edit expense',
                          icon: const Icon(Icons.edit_outlined, size: 16),
                          onPressed: onEdit,
                          visualDensity: VisualDensity.compact,
                        ),
                        IconButton(
                          tooltip: 'Delete expense',
                          icon: const Icon(Icons.delete_outline, size: 16, color: AppColors.rust),
                          onPressed: onDelete,
                          visualDensity: VisualDensity.compact,
                        ),
                      ],
                    ),
                ],
              ),
            ],
          ),
          if (expense.notes.isNotEmpty) ...[
            const SizedBox(height: 8),
            Text(
              expense.notes,
              style: const TextStyle(fontSize: 12.5, color: AppColors.inkMuted),
            ),
          ],
          const SizedBox(height: 10),
          Wrap(
            spacing: 6,
            runSpacing: 6,
            children: [
              for (final sp in expense.splits)
                Container(
                  padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                  decoration: BoxDecoration(
                    color: sp.isAdminOverride ? AppColors.slateBlueSoft : AppColors.sand,
                    borderRadius: BorderRadius.circular(5),
                    border: Border.all(
                      color: sp.isAdminOverride ? AppColors.slateBlue.withValues(alpha: 0.4) : AppColors.border,
                    ),
                  ),
                  child: Text(
                    '${memberMap[sp.memberId]?.name ?? '?'}: ${CurrencyUtils.formatMinor(sp.shareMinor, currencyCode, compactWhole: true)}${sp.isAdminOverride ? ' *' : ''}',
                    style: AppText.money(
                      11.5,
                      color: sp.isAdminOverride ? AppColors.slateBlue : AppColors.inkSecondary,
                      weight: FontWeight.w500,
                    ),
                  ),
                ),
            ],
          ),
        ],
      ),
    );
  }
}

/// Reusable Quick-Add / Edit Expense dialog enforcing late-joiner, early-leaver,
/// admin override, fixed cost, and exact-cent rounding rules.
Future<void> showExpenseEditorDialog(
  BuildContext context,
  TripController controller, {
  Expense? existing,
}) async {
  final trip = controller.trip;
  final members = controller.members;
  if (trip == null || members.isEmpty) return;

  final isAdmin = controller.isActingAdmin;
  final titleCtrl = TextEditingController(text: existing?.title ?? '');
  final amountCtrl = TextEditingController(
    text: existing != null
        ? CurrencyUtils.minorToInputString(existing.amountMinor, trip.baseCurrency)
        : '',
  );
  final notesCtrl = TextEditingController(text: existing?.notes ?? '');

  ExpenseCategory category = existing?.category ?? ExpenseCategory.food;
  SplitType splitType = existing?.splitType ?? SplitType.equal;
  bool isFixedCost = existing?.isFixedCost ?? false;

  DateTime expenseDate = existing?.expenseDate ?? DateTime.now();
  if (existing == null && expenseDate.isBefore(trip.startDate)) {
    expenseDate = trip.startDate;
  }

  String paidByMemberId = existing?.paidByMemberId ??
      (controller.actingMember?.id ?? members.first.id);
  if (!members.any((m) => m.id == paidByMemberId)) {
    paidByMemberId = members.first.id;
  }

  // Track selection and exact amount inputs per member
  final selectedIds = <String>{};
  final adminOverrideIds = <String>{};
  final exactCtrls = <String, TextEditingController>{};

  if (existing != null) {
    for (final sp in existing.splits) {
      selectedIds.add(sp.memberId);
      if (sp.isAdminOverride) adminOverrideIds.add(sp.memberId);
    }
    for (final m in members) {
      final share = existing.shareFor(m.id);
      exactCtrls[m.id] = TextEditingController(
        text: share > 0 ? CurrencyUtils.minorToInputString(share, trip.baseCurrency) : '',
      );
    }
  } else {
    for (final m in members) {
      if (m.isEligibleAt(expenseDate)) {
        selectedIds.add(m.id);
      }
      exactCtrls[m.id] = TextEditingController();
    }
  }

  String? formError;

  final saved = await showDialog<bool>(
    context: context,
    builder: (ctx) => StatefulBuilder(
      builder: (ctx, setModalState) {
        final totalMinor = CurrencyUtils.parseToMinor(
          amountCtrl.text,
          trip.baseCurrency,
        );

        // Build live split preview
        List<ExpenseSplit> previewSplits = const [];
        String? splitStatusText;
        if (totalMinor != null && selectedIds.isNotEmpty) {
          if (splitType == SplitType.equal) {
            previewSplits = SettlementEngine.buildEqualSplits(
              amountMinor: totalMinor,
              memberIds: selectedIds.toList(),
              adminOverrideIds: adminOverrideIds,
            );
          } else {
            int exactSum = 0;
            final map = <String, int>{};
            for (final id in selectedIds) {
              final val = CurrencyUtils.parseToMinor(
                    exactCtrls[id]?.text ?? '',
                    trip.baseCurrency,
                    allowZero: true,
                  ) ??
                  0;
              map[id] = val;
              exactSum += val;
            }
            final diff = totalMinor - exactSum;
            if (diff == 0) {
              splitStatusText = 'Exact total matches (${CurrencyUtils.formatMinor(totalMinor, trip.baseCurrency)})';
            } else if (diff > 0) {
              splitStatusText = 'Remaining to allocate: ${CurrencyUtils.formatMinor(diff, trip.baseCurrency)}';
            } else {
              splitStatusText = 'Over-allocated by ${CurrencyUtils.formatMinor(-diff, trip.baseCurrency)}';
            }
            if (diff == 0) {
              previewSplits = [
                for (final id in selectedIds)
                  ExpenseSplit(
                    memberId: id,
                    shareMinor: map[id] ?? 0,
                    isAdminOverride: adminOverrideIds.contains(id),
                  ),
              ];
            }
          }
        }

        void onDateChanged(DateTime newDate) {
          setModalState(() {
            expenseDate = newDate;
            // Re-apply late joiner / early leaver rules automatically unless explicitly overridden
            for (final m in members) {
              final eligible = m.isEligibleAt(newDate);
              if (!eligible && !adminOverrideIds.contains(m.id)) {
                selectedIds.remove(m.id);
              } else if (eligible && existing == null) {
                selectedIds.add(m.id);
                adminOverrideIds.remove(m.id);
              } else if (eligible) {
                adminOverrideIds.remove(m.id);
              }
            }
          });
        }

        return AlertDialog(
          title: Text(
            existing == null ? 'Add Shared Expense' : 'Edit Expense',
            style: AppText.display(20),
          ),
          content: SizedBox(
            width: 500,
            child: SingleChildScrollView(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  TextField(
                    controller: titleCtrl,
                    autofocus: existing == null,
                    decoration: const InputDecoration(
                      labelText: 'Title *',
                      hintText: 'e.g. Jaipur Hotel, Dinner, Scooter Rental',
                    ),
                  ),
                  const SizedBox(height: 12),
                  Row(
                    children: [
                      Expanded(
                        child: TextField(
                          controller: amountCtrl,
                          keyboardType: const TextInputType.numberWithOptions(decimal: true),
                          onChanged: (_) => setModalState(() {}),
                          decoration: InputDecoration(
                            labelText: 'Amount (${trip.baseCurrency}) *',
                            prefixText: '${CurrencyUtils.of(trip.baseCurrency).symbol} ',
                          ),
                        ),
                      ),
                      const SizedBox(width: 10),
                      Expanded(
                        child: DropdownButtonFormField<ExpenseCategory>(
                          value: category,
                          decoration: const InputDecoration(labelText: 'Category'),
                          items: ExpenseCategory.values
                              .map(
                                (c) => DropdownMenuItem(
                                  value: c,
                                  child: Row(
                                    children: [
                                      Icon(c.icon, size: 16, color: AppColors.inkSecondary),
                                      const SizedBox(width: 8),
                                      Text(c.label),
                                    ],
                                  ),
                                ),
                              )
                              .toList(),
                          onChanged: (v) {
                            if (v != null) setModalState(() => category = v);
                          },
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 12),
                  Row(
                    children: [
                      Expanded(
                        child: InkWell(
                          onTap: () async {
                            final d = await showDatePicker(
                              context: ctx,
                              initialDate: expenseDate,
                              firstDate: trip.startDate.subtract(const Duration(days: 60)),
                              lastDate: trip.endDate.add(const Duration(days: 60)),
                            );
                            if (d == null || !ctx.mounted) return;
                            onDateChanged(DateTime(
                              d.year,
                              d.month,
                              d.day,
                              expenseDate.hour,
                              expenseDate.minute,
                            ));
                          },
                          child: InputDecorator(
                            decoration: const InputDecoration(
                              labelText: 'Expense Date',
                              suffixIcon: Icon(Icons.calendar_today_outlined, size: 16),
                            ),
                            child: Text(
                              'Day ${TripDateUtils.tripDayNumber(trip.startDate, expenseDate)} • ${TripDateUtils.formatDate(expenseDate)}',
                              style: const TextStyle(fontSize: 13),
                            ),
                          ),
                        ),
                      ),
                      const SizedBox(width: 10),
                      Expanded(
                        child: DropdownButtonFormField<String>(
                          value: paidByMemberId,
                          decoration: const InputDecoration(labelText: 'Paid By (1 person)'),
                          items: members
                              .map(
                                (m) => DropdownMenuItem(
                                  value: m.id,
                                  child: Text(m.name),
                                ),
                              )
                              .toList(),
                          onChanged: (v) {
                            if (v != null) setModalState(() => paidByMemberId = v);
                          },
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 10),
                  SwitchListTile.adaptive(
                    contentPadding: EdgeInsets.zero,
                    value: isFixedCost,
                    onChanged: (v) => setModalState(() => isFixedCost = v),
                    title: const Text(
                      'Pre-booked / Fixed cost (Hotel, tickets, advance cab)',
                      style: TextStyle(fontSize: 13, fontWeight: FontWeight.w600),
                    ),
                    subtitle: const Text(
                      'Tag advance bookings clearly in the trip ledger',
                      style: TextStyle(fontSize: 11.5, color: AppColors.inkMuted),
                    ),
                  ),
                  const Divider(height: 16),
                  Row(
                    children: [
                      Text('SPLIT AMONG', style: AppText.labelMicro()),
                      const Spacer(),
                      SegmentedButton<SplitType>(
                        segments: const [
                          ButtonSegment(value: SplitType.equal, label: Text('Equal')),
                          ButtonSegment(value: SplitType.exact, label: Text('Exact')),
                        ],
                        selected: {splitType},
                        onSelectionChanged: (s) => setModalState(() => splitType = s.first),
                      ),
                    ],
                  ),
                  const SizedBox(height: 8),
                  for (final m in members) ...[
                    Builder(
                      builder: (_) {
                        final eligible = m.isEligibleAt(expenseDate);
                        final isSelected = selectedIds.contains(m.id);
                        final isOverride = !eligible && isSelected;
                        final joinDay = TripDateUtils.tripDayNumber(trip.startDate, m.joinedAt);
                        final reason = !eligible
                            ? (m.leftAt != null && expenseDate.isAfter(m.leftAt!)
                                ? 'Left Day ${TripDateUtils.tripDayNumber(trip.startDate, m.leftAt!)}'
                                : 'Joined Day $joinDay')
                            : null;

                        final matchingSplits = previewSplits.where((sp) => sp.memberId == m.id);
                        final int? previewShare =
                            matchingSplits.isEmpty ? null : matchingSplits.first.shareMinor;

                        return Container(
                          margin: const EdgeInsets.only(bottom: 6),
                          padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
                          decoration: BoxDecoration(
                            color: isSelected
                                ? (isOverride ? AppColors.slateBlueSoft : AppColors.sand.withValues(alpha: 0.5))
                                : AppColors.canvas,
                            borderRadius: BorderRadius.circular(8),
                            border: Border.all(color: AppColors.border),
                          ),
                          child: Row(
                            children: [
                              Checkbox(
                                value: isSelected,
                                onChanged: (!eligible && !isAdmin)
                                    ? null
                                    : (checked) {
                                        setModalState(() {
                                          if (checked == true) {
                                            selectedIds.add(m.id);
                                            if (!eligible) adminOverrideIds.add(m.id);
                                          } else {
                                            selectedIds.remove(m.id);
                                            adminOverrideIds.remove(m.id);
                                          }
                                        });
                                      },
                              ),
                              Expanded(
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    Text(
                                      m.name,
                                      style: TextStyle(
                                        fontSize: 13.5,
                                        fontWeight: FontWeight.w600,
                                        color: eligible || isSelected ? AppColors.ink : AppColors.inkMuted,
                                      ),
                                    ),
                                    if (reason != null)
                                      Text(
                                        isOverride
                                            ? '$reason • Admin override included'
                                            : (isAdmin
                                                ? '$reason (excluded by default — Admin can override)'
                                                : '$reason (excluded by late-joiner/exit rule)'),
                                        style: TextStyle(
                                          fontSize: 11,
                                          color: isOverride ? AppColors.slateBlue : AppColors.inkMuted,
                                        ),
                                      ),
                                  ],
                                ),
                              ),
                              if (splitType == SplitType.exact && isSelected)
                                SizedBox(
                                  width: 105,
                                  child: TextField(
                                    controller: exactCtrls[m.id],
                                    keyboardType: const TextInputType.numberWithOptions(decimal: true),
                                    onChanged: (_) => setModalState(() {}),
                                    textAlign: TextAlign.right,
                                    decoration: InputDecoration(
                                      isDense: true,
                                      prefixText: '${CurrencyUtils.of(trip.baseCurrency).symbol} ',
                                      hintText: '0',
                                    ),
                                  ),
                                )
                              else if (splitType == SplitType.equal && previewShare != null)
                                Text(
                                  CurrencyUtils.formatMinor(previewShare, trip.baseCurrency),
                                  style: AppText.money(12.5, color: AppColors.inkSecondary),
                                ),
                            ],
                          ),
                        );
                      },
                    ),
                  ],
                  if (splitStatusText != null) ...[
                    const SizedBox(height: 6),
                    Text(
                      splitStatusText,
                      style: TextStyle(
                        fontSize: 12,
                        fontWeight: FontWeight.w600,
                        color: previewSplits.isNotEmpty ? AppColors.pine : AppColors.rust,
                      ),
                    ),
                  ],
                  const SizedBox(height: 10),
                  TextField(
                    controller: notesCtrl,
                    decoration: const InputDecoration(
                      labelText: 'Notes (optional)',
                      hintText: 'Receipt ref, restaurant name…',
                    ),
                  ),
                  if (formError != null) ...[
                    const SizedBox(height: 10),
                    Text(
                      formError!,
                      style: const TextStyle(fontSize: 12.5, color: AppColors.rust, fontWeight: FontWeight.w600),
                    ),
                  ],
                ],
              ),
            ),
          ),
          actions: [
            TextButton(onPressed: () => Navigator.pop(ctx, false), child: const Text('Cancel')),
            FilledButton(
              onPressed: () {
                if (titleCtrl.text.trim().isEmpty) {
                  setModalState(() => formError = 'Please enter an expense title.');
                  return;
                }
                final amt = CurrencyUtils.parseToMinor(amountCtrl.text, trip.baseCurrency);
                if (amt == null) {
                  setModalState(() => formError = 'Enter a valid amount greater than 0.');
                  return;
                }
                if (selectedIds.isEmpty) {
                  setModalState(() => formError = 'Select at least one person to split among.');
                  return;
                }
                if (splitType == SplitType.exact) {
                  try {
                    final map = <String, int>{};
                    for (final id in selectedIds) {
                      map[id] = CurrencyUtils.parseToMinor(
                            exactCtrls[id]?.text ?? '',
                            trip.baseCurrency,
                            allowZero: true,
                          ) ??
                          0;
                    }
                    SettlementEngine.buildExactSplits(
                      amountMinor: amt,
                      exactSharesMinor: map,
                      adminOverrideIds: adminOverrideIds,
                    );
                  } catch (e) {
                    setModalState(() => formError = e.toString().replaceFirst('Invalid argument(s): ', ''));
                    return;
                  }
                }
                Navigator.pop(ctx, true);
              },
              child: Text(existing == null ? 'Save Expense' : 'Update Expense'),
            ),
          ],
        );
      },
    ),
  );

  if (saved != true) return;

  final amt = CurrencyUtils.parseToMinor(amountCtrl.text, trip.baseCurrency)!;
  final List<ExpenseSplit> finalSplits;
  if (splitType == SplitType.equal) {
    finalSplits = SettlementEngine.buildEqualSplits(
      amountMinor: amt,
      memberIds: selectedIds.toList(),
      adminOverrideIds: adminOverrideIds,
    );
  } else {
    final map = <String, int>{};
    for (final id in selectedIds) {
      map[id] = CurrencyUtils.parseToMinor(
            exactCtrls[id]?.text ?? '',
            trip.baseCurrency,
            allowZero: true,
          ) ??
          0;
    }
    finalSplits = SettlementEngine.buildExactSplits(
      amountMinor: amt,
      exactSharesMinor: map,
      adminOverrideIds: adminOverrideIds,
    );
  }

  await controller.saveExpense(
    existingId: existing?.id,
    title: titleCtrl.text.trim(),
    amountMinor: amt,
    category: category,
    expenseDate: expenseDate,
    paidByMemberId: paidByMemberId,
    splitType: splitType,
    isFixedCost: isFixedCost,
    notes: notesCtrl.text.trim(),
    splits: finalSplits,
  );
}
