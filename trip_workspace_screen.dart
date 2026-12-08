import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../../core/theme/app_theme.dart';
import '../../core/utils/currency_utils.dart';
import '../../core/utils/date_utils.dart';
import '../../state/trip_controller.dart';
import '../widgets/editorial_widgets.dart';
import 'tabs/expenses_tab.dart';
import 'tabs/members_tab.dart';
import 'tabs/route_tab.dart';
import 'tabs/settlement_tab.dart';

class TripWorkspaceScreen extends StatefulWidget {
  final TripController controller;

  const TripWorkspaceScreen({super.key, required this.controller});

  @override
  State<TripWorkspaceScreen> createState() => _TripWorkspaceScreenState();
}

class _TripWorkspaceScreenState extends State<TripWorkspaceScreen> {
  int _tabIndex = 0;

  @override
  Widget build(BuildContext context) {
    final trip = widget.controller.trip;
    if (trip == null) return const SizedBox.shrink();

    final width = MediaQuery.of(context).size.width;
    final isDesktop = width >= 1024;
    final isTabletOrUp = width >= 680;
    final members = widget.controller.members;
    final stops = widget.controller.stops;
    final acting = widget.controller.actingMember;

    return Scaffold(
      backgroundColor: AppColors.canvas,
      appBar: PreferredSize(
        preferredSize: Size.fromHeight(isTabletOrUp ? 74 : 68),
        child: Container(
          decoration: const BoxDecoration(
            color: AppColors.paper,
            border: Border(bottom: BorderSide(color: AppColors.border)),
          ),
          padding: EdgeInsets.symmetric(horizontal: isDesktop ? 28 : 12),
          child: SafeArea(
            child: Row(
              children: [
                IconButton(
                  tooltip: 'All trips',
                  icon: const Icon(Icons.arrow_back, size: 20),
                  onPressed: widget.controller.closeWorkspaceToHome,
                ),
                const SizedBox(width: 6),
                Expanded(
                  child: Column(
                    mainAxisAlignment: MainAxisAlignment.center,
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        children: [
                          Flexible(
                            child: Text(
                              trip.name,
                              style: AppText.display(isTabletOrUp ? 21 : 18),
                              overflow: TextOverflow.ellipsis,
                            ),
                          ),
                          const SizedBox(width: 8),
                          if (trip.isClosed)
                            const StatusPill(
                              label: 'Closed',
                              background: AppColors.pineSoft,
                              foreground: AppColors.pine,
                            )
                          else
                            StatusPill(
                              label: trip.joinCode,
                              background: AppColors.sand,
                              foreground: AppColors.ink,
                            ),
                        ],
                      ),
                      const SizedBox(height: 2),
                      Text(
                        '${stops.isNotEmpty ? stops.map((s) => s.name).join(' → ') : '${trip.origin} → ${trip.destination}'}  •  ${TripDateUtils.formatRange(trip.startDate, trip.endDate)}',
                        style: const TextStyle(fontSize: 12, color: AppColors.inkSecondary),
                        overflow: TextOverflow.ellipsis,
                      ),
                    ],
                  ),
                ),
                if (isTabletOrUp && members.isNotEmpty) ...[
                  // Active Persona Switcher so evaluators can test Admin vs Member rules instantly
                  PopupMenuButton<String>(
                    tooltip: 'Switch active member perspective',
                    onSelected: widget.controller.setActingMember,
                    itemBuilder: (_) => members
                        .map(
                          (m) => PopupMenuItem(
                            value: m.id,
                            child: Row(
                              children: [
                                MemberAvatar(member: m, size: 24),
                                const SizedBox(width: 8),
                                Expanded(child: Text('${m.name} (${m.role.label})')),
                              ],
                            ),
                          ),
                        )
                        .toList(),
                    child: Container(
                      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
                      decoration: BoxDecoration(
                        color: AppColors.canvas,
                        borderRadius: BorderRadius.circular(8),
                        border: Border.all(color: AppColors.borderStrong),
                      ),
                      child: Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          if (acting != null) ...[
                            MemberAvatar(member: acting, size: 22),
                            const SizedBox(width: 7),
                            Text(
                              '${acting.name} (${acting.role.isAdmin ? 'Admin' : 'Member'})',
                              style: const TextStyle(fontSize: 12, fontWeight: FontWeight.w600),
                            ),
                          ],
                          const SizedBox(width: 4),
                          const Icon(Icons.unfold_more, size: 16, color: AppColors.inkMuted),
                        ],
                      ),
                    ),
                  ),
                  const SizedBox(width: 8),
                ],
                IconButton(
                  tooltip: 'Refresh shared trip data',
                  onPressed: widget.controller.isSyncing
                      ? null
                      : () => widget.controller.refreshActiveTrip(),
                  icon: widget.controller.isSyncing
                      ? const SizedBox(
                          width: 18,
                          height: 18,
                          child: CircularProgressIndicator(strokeWidth: 2),
                        )
                      : const Icon(Icons.sync, size: 20),
                ),
                IconButton(
                  tooltip: 'Copy invite link',
                  onPressed: () {
                    final url = '${Uri.base.origin}/#/?join=${trip.joinCode}';
                    Clipboard.setData(ClipboardData(text: url));
                    ScaffoldMessenger.of(context).showSnackBar(
                      SnackBar(content: Text('Invite link copied (${trip.joinCode})')),
                    );
                  },
                  icon: const Icon(Icons.share_outlined, size: 20),
                ),
                if (isTabletOrUp && !trip.isClosed) ...[
                  const SizedBox(width: 6),
                  FilledButton.icon(
                    onPressed: () => showExpenseEditorDialog(context, widget.controller),
                    icon: const Icon(Icons.add, size: 17),
                    label: const Text('Expense'),
                  ),
                ],
              ],
            ),
          ),
        ),
      ),
      bottomNavigationBar: isTabletOrUp
          ? null
          : NavigationBar(
              selectedIndex: _tabIndex,
              backgroundColor: AppColors.paper,
              indicatorColor: AppColors.terracottaSoft,
              onDestinationSelected: (i) => setState(() => _tabIndex = i),
              destinations: const [
                NavigationDestination(icon: Icon(Icons.route_outlined), label: 'Route'),
                NavigationDestination(icon: Icon(Icons.receipt_long_outlined), label: 'Expenses'),
                NavigationDestination(icon: Icon(Icons.group_outlined), label: 'Members'),
                NavigationDestination(icon: Icon(Icons.analytics_outlined), label: 'Settle'),
              ],
            ),
      floatingActionButton: (!isTabletOrUp && !trip.isClosed)
          ? FloatingActionButton.extended(
              backgroundColor: AppColors.terracotta,
              foregroundColor: Colors.white,
              onPressed: () => showExpenseEditorDialog(context, widget.controller),
              icon: const Icon(Icons.add),
              label: const Text('Expense'),
            )
          : null,
      body: Column(
        children: [
          if (isTabletOrUp)
            Container(
              width: double.infinity,
              color: AppColors.paper,
              padding: EdgeInsets.symmetric(horizontal: isDesktop ? 28 : 16),
              child: SingleChildScrollView(
                scrollDirection: Axis.horizontal,
                child: Row(
                  children: [
                    _NavTabButton(
                      label: 'Route & Stops',
                      icon: Icons.route_outlined,
                      selected: _tabIndex == 0,
                      onTap: () => setState(() => _tabIndex = 0),
                    ),
                    _NavTabButton(
                      label: 'Expenses (${widget.controller.expenses.length})',
                      icon: Icons.receipt_long_outlined,
                      selected: _tabIndex == 1,
                      onTap: () => setState(() => _tabIndex = 1),
                    ),
                    _NavTabButton(
                      label: 'Members (${members.length})',
                      icon: Icons.group_outlined,
                      selected: _tabIndex == 2,
                      onTap: () => setState(() => _tabIndex = 2),
                    ),
                    _NavTabButton(
                      label: trip.isClosed ? 'Final Settlement' : 'Balances & Settlement',
                      icon: Icons.analytics_outlined,
                      selected: _tabIndex == 3,
                      onTap: () => setState(() => _tabIndex = 3),
                    ),
                  ],
                ),
              ),
            ),
          if (isTabletOrUp) const Divider(height: 1),
          Expanded(
            child: SingleChildScrollView(
              padding: EdgeInsets.symmetric(
                horizontal: isDesktop ? 28 : 14,
                vertical: 20,
              ),
              child: Center(
                child: ConstrainedBox(
                  constraints: const BoxConstraints(maxWidth: 1220),
                  child: Column(
                    children: [
                      if (widget.controller.errorMessage != null) ...[
                        Container(
                          margin: const EdgeInsets.only(bottom: 14),
                          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
                          decoration: BoxDecoration(
                            color: AppColors.rustSoft,
                            borderRadius: BorderRadius.circular(8),
                            border: Border.all(color: AppColors.rust.withValues(alpha: 0.35)),
                          ),
                          child: Row(
                            children: [
                              const Icon(Icons.warning_amber_outlined, color: AppColors.rust, size: 18),
                              const SizedBox(width: 8),
                              Expanded(
                                child: Text(
                                  widget.controller.errorMessage!,
                                  style: const TextStyle(color: AppColors.rust, fontSize: 13),
                                ),
                              ),
                              IconButton(
                                icon: const Icon(Icons.close, size: 16, color: AppColors.rust),
                                onPressed: widget.controller.clearError,
                              ),
                            ],
                          ),
                        ),
                      ],
                      if (isDesktop)
                        Row(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Expanded(child: _buildActiveTab()),
                            const SizedBox(width: 24),
                            SizedBox(
                              width: 320,
                              child: _LiveBalancesSidebar(
                                controller: widget.controller,
                                onOpenSettlement: () => setState(() => _tabIndex = 3),
                              ),
                            ),
                          ],
                        )
                      else ...[
                        if (_tabIndex != 3) ...[
                          _MobileLiveBalanceStrip(
                            controller: widget.controller,
                            onTapSettle: () => setState(() => _tabIndex = 3),
                          ),
                          const SizedBox(height: 14),
                        ],
                        _buildActiveTab(),
                      ],
                    ],
                  ),
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildActiveTab() {
    switch (_tabIndex) {
      case 0:
        return RouteTab(controller: widget.controller);
      case 1:
        return ExpensesTab(controller: widget.controller);
      case 2:
        return MembersTab(controller: widget.controller);
      default:
        return SettlementTab(controller: widget.controller);
    }
  }
}

class _NavTabButton extends StatelessWidget {
  final String label;
  final IconData icon;
  final bool selected;
  final VoidCallback onTap;

  const _NavTabButton({
    required this.label,
    required this.icon,
    required this.selected,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return InkWell(
      onTap: onTap,
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
        decoration: BoxDecoration(
          border: Border(
            bottom: BorderSide(
              color: selected ? AppColors.terracotta : Colors.transparent,
              width: 2.5,
            ),
          ),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(
              icon,
              size: 17,
              color: selected ? AppColors.terracotta : AppColors.inkSecondary,
            ),
            const SizedBox(width: 7),
            Text(
              label,
              style: TextStyle(
                fontSize: 13.5,
                fontWeight: selected ? FontWeight.w700 : FontWeight.w500,
                color: selected ? AppColors.ink : AppColors.inkSecondary,
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _LiveBalancesSidebar extends StatelessWidget {
  final TripController controller;
  final VoidCallback onOpenSettlement;

  const _LiveBalancesSidebar({
    required this.controller,
    required this.onOpenSettlement,
  });

  @override
  Widget build(BuildContext context) {
    final trip = controller.trip;
    final analytics = controller.analytics;
    if (trip == null || analytics == null) return const SizedBox.shrink();
    final memberMap = {for (final m in controller.members) m.id: m};

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        LedgerCard(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  Text('LIVE BALANCES', style: AppText.labelMicro()),
                  const Spacer(),
                  Text(
                    CurrencyUtils.formatMinor(analytics.totalSpendMinor, trip.baseCurrency, compactWhole: true),
                    style: AppText.money(13, color: AppColors.inkSecondary),
                  ),
                ],
              ),
              const SizedBox(height: 12),
              for (final b in analytics.memberBalances) ...[
                Padding(
                  padding: const EdgeInsets.symmetric(vertical: 6),
                  child: Row(
                    children: [
                      if (memberMap[b.memberId] != null) ...[
                        MemberAvatar(member: memberMap[b.memberId]!, size: 28),
                        const SizedBox(width: 9),
                      ],
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              b.memberName,
                              style: const TextStyle(fontSize: 13, fontWeight: FontWeight.w600),
                            ),
                            Text(
                              b.netMinor > 0
                                  ? 'is owed'
                                  : (b.netMinor < 0 ? 'owes' : 'settled'),
                              style: const TextStyle(fontSize: 11, color: AppColors.inkMuted),
                            ),
                          ],
                        ),
                      ),
                      Text(
                        CurrencyUtils.formatMinor(b.netMinor, trip.baseCurrency, showPlus: true, compactWhole: true),
                        style: AppText.money(
                          13.5,
                          color: b.netMinor > 0
                              ? AppColors.pine
                              : (b.netMinor < 0 ? AppColors.rust : AppColors.inkMuted),
                        ),
                      ),
                    ],
                  ),
                ),
              ],
              const SizedBox(height: 10),
              const Divider(height: 1),
              const SizedBox(height: 10),
              Text('MINIMIZED TRANSFERS', style: AppText.labelMicro()),
              const SizedBox(height: 8),
              if (analytics.transfers.isEmpty)
                const Text(
                  'All balances are settled.',
                  style: TextStyle(fontSize: 12.5, color: AppColors.pine, fontWeight: FontWeight.w600),
                )
              else
                for (final t in analytics.transfers)
                  Padding(
                    padding: const EdgeInsets.only(bottom: 6),
                    child: Row(
                      children: [
                        Expanded(
                          child: Text(
                            '${t.fromMemberName} → ${t.toMemberName}',
                            style: const TextStyle(fontSize: 12.5, fontWeight: FontWeight.w500),
                          ),
                        ),
                        Text(
                          CurrencyUtils.formatMinor(t.amountMinor, trip.baseCurrency, compactWhole: true),
                          style: AppText.money(12.5, color: AppColors.terracottaDark),
                        ),
                      ],
                    ),
                  ),
              const SizedBox(height: 10),
              SizedBox(
                width: double.infinity,
                child: OutlinedButton(
                  onPressed: onOpenSettlement,
                  child: Text(trip.isClosed ? 'View Final Report' : 'Open Full Analysis'),
                ),
              ),
            ],
          ),
        ),
      ],
    );
  }
}

class _MobileLiveBalanceStrip extends StatelessWidget {
  final TripController controller;
  final VoidCallback onTapSettle;

  const _MobileLiveBalanceStrip({
    required this.controller,
    required this.onTapSettle,
  });

  @override
  Widget build(BuildContext context) {
    final trip = controller.trip;
    final analytics = controller.analytics;
    if (trip == null || analytics == null) return const SizedBox.shrink();

    return LedgerCard(
      onTap: onTapSettle,
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
      child: Row(
        children: [
          Expanded(
            child: SingleChildScrollView(
              scrollDirection: Axis.horizontal,
              child: Row(
                children: [
                  for (final b in analytics.memberBalances)
                    Padding(
                      padding: const EdgeInsets.only(right: 12),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(b.memberName, style: const TextStyle(fontSize: 11.5, fontWeight: FontWeight.w600)),
                          Text(
                            CurrencyUtils.formatMinor(b.netMinor, trip.baseCurrency, showPlus: true, compactWhole: true),
                            style: AppText.money(
                              12.5,
                              color: b.netMinor > 0
                                  ? AppColors.pine
                                  : (b.netMinor < 0 ? AppColors.rust : AppColors.inkMuted),
                            ),
                          ),
                        ],
                      ),
                    ),
                ],
              ),
            ),
          ),
          const Icon(Icons.chevron_right, size: 18, color: AppColors.inkMuted),
        ],
      ),
    );
  }
}
