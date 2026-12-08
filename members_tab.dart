import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../../../core/theme/app_theme.dart';
import '../../../core/utils/currency_utils.dart';
import '../../../core/utils/date_utils.dart';
import '../../../models/member.dart';
import '../../../models/settlement.dart';
import '../../../state/trip_controller.dart';
import '../../widgets/editorial_widgets.dart';

class MembersTab extends StatelessWidget {
  final TripController controller;

  const MembersTab({super.key, required this.controller});

  @override
  Widget build(BuildContext context) {
    final trip = controller.trip;
    if (trip == null) return const SizedBox.shrink();

    final members = controller.members;
    final analytics = controller.analytics;
    final isAdmin = controller.isActingAdmin;
    final balanceMap = <String, MemberBalance>{
      for (final b in analytics?.memberBalances ?? const <MemberBalance>[]) b.memberId: b,
    };

    final inviteLink = '${Uri.base.origin}/#/?join=${trip.joinCode}';

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        SectionHeader(
          eyebrow: 'Trip roster & roles',
          title: 'Travelers (${members.length})',
          trailing: FilledButton.icon(
            onPressed: trip.isClosed ? null : () => _showAddMemberDialog(context),
            icon: const Icon(Icons.person_add_alt_1_outlined, size: 18),
            label: const Text('Add / Join Member'),
          ),
        ),
        const SizedBox(height: 14),
        // Shareable invite card
        LedgerCard(
          color: AppColors.sand.withValues(alpha: 0.55),
          child: Wrap(
            spacing: 16,
            runSpacing: 12,
            alignment: WrapAlignment.spaceBetween,
            crossAxisAlignment: WrapCrossAlignment.center,
            children: [
              Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text('INVITE VIA JOIN CODE OR LINK', style: AppText.labelMicro()),
                  const SizedBox(height: 6),
                  Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Container(
                        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
                        decoration: BoxDecoration(
                          color: AppColors.paper,
                          borderRadius: BorderRadius.circular(6),
                          border: Border.all(color: AppColors.borderStrong),
                        ),
                        child: Text(
                          trip.joinCode,
                          style: AppText.money(15, weight: FontWeight.w700),
                        ),
                      ),
                      const SizedBox(width: 8),
                      const Text(
                        'Late joiners only pay for expenses from their join date onward.',
                        style: TextStyle(fontSize: 12.5, color: AppColors.inkSecondary),
                      ),
                    ],
                  ),
                ],
              ),
              Wrap(
                spacing: 8,
                runSpacing: 8,
                children: [
                  OutlinedButton.icon(
                    onPressed: () {
                      Clipboard.setData(ClipboardData(text: trip.joinCode));
                      ScaffoldMessenger.of(context).showSnackBar(
                        SnackBar(content: Text('Join code ${trip.joinCode} copied')),
                      );
                    },
                    icon: const Icon(Icons.copy_outlined, size: 16),
                    label: const Text('Copy Code'),
                  ),
                  OutlinedButton.icon(
                    onPressed: () {
                      Clipboard.setData(ClipboardData(text: inviteLink));
                      ScaffoldMessenger.of(context).showSnackBar(
                        const SnackBar(content: Text('Shareable invite link copied')),
                      );
                    },
                    icon: const Icon(Icons.link, size: 16),
                    label: const Text('Copy Invite Link'),
                  ),
                ],
              ),
            ],
          ),
        ),
        const SizedBox(height: 16),
        for (final m in members) ...[
          _MemberCard(
            member: m,
            tripStart: trip.startDate,
            currencyCode: trip.baseCurrency,
            paidMinor: balanceMap[m.id]?.paidMinor ?? 0,
            consumedMinor: balanceMap[m.id]?.consumedMinor ?? 0,
            netMinor: balanceMap[m.id]?.netMinor ?? 0,
            canManage: isAdmin && !trip.isClosed,
            isCurrentPersona: controller.actingMember?.id == m.id,
            onSwitchPersona: () => controller.setActingMember(m.id),
            onToggleRole: () => _toggleRole(context, m),
            onEditJoinDate: () => _editJoinDate(context, m),
            onMarkLeft: () => _markLeftDialog(context, m),
            onReactivate: () => controller.updateMember(m.copyWith(isActive: true, clearLeftAt: true)),
          ),
          const SizedBox(height: 10),
        ],
      ],
    );
  }

  Future<void> _showAddMemberDialog(BuildContext context) async {
    final trip = controller.trip!;
    final nameCtrl = TextEditingController();
    MemberRole role = MemberRole.member;
    DateTime joinedAt = DateTime.now();

    // Default to Day 4 if demo trip is in the future/past for quick testing, or now
    if (joinedAt.isBefore(trip.startDate)) {
      joinedAt = trip.startDate;
    }

    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setModalState) => AlertDialog(
          title: Text('Add / Join Traveler', style: AppText.display(20)),
          content: SizedBox(
            width: 400,
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                TextField(
                  controller: nameCtrl,
                  autofocus: true,
                  decoration: const InputDecoration(
                    labelText: 'Traveler Name *',
                    hintText: 'e.g. Priya',
                  ),
                ),
                const SizedBox(height: 12),
                DropdownButtonFormField<MemberRole>(
                  value: role,
                  decoration: const InputDecoration(labelText: 'Role'),
                  items: MemberRole.values
                      .map((r) => DropdownMenuItem(value: r, child: Text(r.label)))
                      .toList(),
                  onChanged: (v) {
                    if (v != null) setModalState(() => role = v);
                  },
                ),
                const SizedBox(height: 12),
                InkWell(
                  onTap: () async {
                    final d = await showDatePicker(
                      context: ctx,
                      initialDate: joinedAt,
                      firstDate: trip.startDate.subtract(const Duration(days: 30)),
                      lastDate: trip.endDate.add(const Duration(days: 30)),
                    );
                    if (d == null || !ctx.mounted) return;
                    final t = await showTimePicker(
                      context: ctx,
                      initialTime: TimeOfDay.fromDateTime(joinedAt),
                    );
                    setModalState(() {
                      joinedAt = DateTime(d.year, d.month, d.day, t?.hour ?? 9, t?.minute ?? 0);
                    });
                  },
                  child: InputDecorator(
                    decoration: const InputDecoration(
                      labelText: 'Join Date & Time (Late-joiner rule)',
                      suffixIcon: Icon(Icons.calendar_today_outlined, size: 16),
                    ),
                    child: Text(
                      'Day ${TripDateUtils.tripDayNumber(trip.startDate, joinedAt)} • ${TripDateUtils.formatDateTime(joinedAt)}',
                      style: const TextStyle(fontSize: 13),
                    ),
                  ),
                ),
              ],
            ),
          ),
          actions: [
            TextButton(onPressed: () => Navigator.pop(ctx, false), child: const Text('Cancel')),
            FilledButton(
              onPressed: () {
                if (nameCtrl.text.trim().isEmpty) return;
                Navigator.pop(ctx, true);
              },
              child: const Text('Add to Trip'),
            ),
          ],
        ),
      ),
    );

    if (ok == true && nameCtrl.text.trim().isNotEmpty) {
      await controller.addMember(name: nameCtrl.text.trim(), role: role, joinedAt: joinedAt);
    }
  }

  Future<void> _toggleRole(BuildContext context, TripMember m) async {
    final admins = controller.members.where((x) => x.role.isAdmin).length;
    if (m.role.isAdmin && admins <= 1) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('At least one Trip Admin is required.')),
      );
      return;
    }
    final nextRole = m.role.isAdmin ? MemberRole.member : MemberRole.admin;
    await controller.updateMember(m.copyWith(role: nextRole));
  }

  Future<void> _editJoinDate(BuildContext context, TripMember m) async {
    final trip = controller.trip!;
    final d = await showDatePicker(
      context: context,
      initialDate: m.joinedAt,
      firstDate: trip.startDate.subtract(const Duration(days: 60)),
      lastDate: trip.endDate.add(const Duration(days: 60)),
    );
    if (d == null || !context.mounted) return;
    final t = await showTimePicker(
      context: context,
      initialTime: TimeOfDay.fromDateTime(m.joinedAt),
    );
    final dt = DateTime(d.year, d.month, d.day, t?.hour ?? m.joinedAt.hour, t?.minute ?? m.joinedAt.minute);
    await controller.updateMember(m.copyWith(joinedAt: dt));
  }

  Future<void> _markLeftDialog(BuildContext context, TripMember m) async {
    final trip = controller.trip!;
    DateTime leftAt = DateTime.now();
    if (leftAt.isBefore(m.joinedAt)) leftAt = m.joinedAt;

    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setModalState) => AlertDialog(
          title: Text('Mark ${m.name} as Left', style: AppText.display(20)),
          content: SizedBox(
            width: 380,
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Text(
                  '${m.name} will remain in past expenses up to the exit date, and will not be auto-charged for expenses dated after this exit.',
                  style: const TextStyle(fontSize: 13, color: AppColors.inkSecondary, height: 1.4),
                ),
                const SizedBox(height: 14),
                InkWell(
                  onTap: () async {
                    final d = await showDatePicker(
                      context: ctx,
                      initialDate: leftAt,
                      firstDate: m.joinedAt,
                      lastDate: trip.endDate.add(const Duration(days: 30)),
                    );
                    if (d == null || !ctx.mounted) return;
                    final t = await showTimePicker(
                      context: ctx,
                      initialTime: TimeOfDay.fromDateTime(leftAt),
                    );
                    setModalState(() {
                      leftAt = DateTime(d.year, d.month, d.day, t?.hour ?? 18, t?.minute ?? 0);
                    });
                  },
                  child: InputDecorator(
                    decoration: const InputDecoration(
                      labelText: 'Exit Date & Time',
                      suffixIcon: Icon(Icons.calendar_today_outlined, size: 16),
                    ),
                    child: Text(
                      'Day ${TripDateUtils.tripDayNumber(trip.startDate, leftAt)} • ${TripDateUtils.formatDateTime(leftAt)}',
                      style: const TextStyle(fontSize: 13),
                    ),
                  ),
                ),
              ],
            ),
          ),
          actions: [
            TextButton(onPressed: () => Navigator.pop(ctx, false), child: const Text('Cancel')),
            FilledButton(
              style: FilledButton.styleFrom(backgroundColor: AppColors.rust),
              onPressed: () => Navigator.pop(ctx, true),
              child: const Text('Confirm Exit'),
            ),
          ],
        ),
      ),
    );

    if (ok == true) {
      await controller.updateMember(m.copyWith(isActive: false, leftAt: leftAt));
    }
  }
}

class _MemberCard extends StatelessWidget {
  final TripMember member;
  final DateTime tripStart;
  final String currencyCode;
  final int paidMinor;
  final int consumedMinor;
  final int netMinor;
  final bool canManage;
  final bool isCurrentPersona;
  final VoidCallback onSwitchPersona;
  final VoidCallback onToggleRole;
  final VoidCallback onEditJoinDate;
  final VoidCallback onMarkLeft;
  final VoidCallback onReactivate;

  const _MemberCard({
    required this.member,
    required this.tripStart,
    required this.currencyCode,
    required this.paidMinor,
    required this.consumedMinor,
    required this.netMinor,
    required this.canManage,
    required this.isCurrentPersona,
    required this.onSwitchPersona,
    required this.onToggleRole,
    required this.onEditJoinDate,
    required this.onMarkLeft,
    required this.onReactivate,
  });

  @override
  Widget build(BuildContext context) {
    final joinDay = TripDateUtils.tripDayNumber(tripStart, member.joinedAt);
    final isLate = joinDay > 1;

    return LedgerCard(
      borderColor: isCurrentPersona ? AppColors.terracotta : AppColors.border,
      padding: const EdgeInsets.all(14),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              MemberAvatar(member: member, size: 38),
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
                          member.name,
                          style: const TextStyle(fontSize: 15, fontWeight: FontWeight.w700),
                        ),
                        StatusPill(
                          label: member.role.label,
                          background: member.role.isAdmin ? AppColors.ink : AppColors.sand,
                          foreground: member.role.isAdmin ? Colors.white : AppColors.inkSecondary,
                        ),
                        if (isLate)
                          StatusPill(
                            label: 'Joined Day $joinDay',
                            background: AppColors.ochreSoft,
                            foreground: AppColors.ochre,
                          ),
                        if (!member.isActive)
                          StatusPill(
                            label: member.leftAt != null
                                ? 'Left Day ${TripDateUtils.tripDayNumber(tripStart, member.leftAt!)}'
                                : 'Left Trip',
                            background: AppColors.rustSoft,
                            foreground: AppColors.rust,
                          ),
                      ],
                    ),
                    const SizedBox(height: 4),
                    Text(
                      'Joined ${TripDateUtils.formatDateTime(member.joinedAt)}'
                      '${member.leftAt != null ? ' • Left ${TripDateUtils.formatDateTime(member.leftAt!)}' : ''}',
                      style: const TextStyle(fontSize: 12, color: AppColors.inkMuted),
                    ),
                  ],
                ),
              ),
              Column(
                crossAxisAlignment: CrossAxisAlignment.end,
                children: [
                  Text(
                    CurrencyUtils.formatMinor(netMinor, currencyCode, showPlus: true),
                    style: AppText.money(
                      15,
                      color: netMinor > 0
                          ? AppColors.pine
                          : (netMinor < 0 ? AppColors.rust : AppColors.inkMuted),
                    ),
                  ),
                  Text(
                    netMinor > 0 ? 'is owed' : (netMinor < 0 ? 'owes' : 'settled'),
                    style: const TextStyle(fontSize: 11, color: AppColors.inkMuted),
                  ),
                ],
              ),
            ],
          ),
          const SizedBox(height: 10),
          const Divider(height: 1),
          const SizedBox(height: 10),
          Wrap(
            spacing: 12,
            runSpacing: 8,
            alignment: WrapAlignment.spaceBetween,
            crossAxisAlignment: WrapCrossAlignment.center,
            children: [
              Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Text(
                    'Paid: ${CurrencyUtils.formatMinor(paidMinor, currencyCode, compactWhole: true)}',
                    style: AppText.money(12, color: AppColors.inkSecondary, weight: FontWeight.w500),
                  ),
                  const SizedBox(width: 14),
                  Text(
                    'Share: ${CurrencyUtils.formatMinor(consumedMinor, currencyCode, compactWhole: true)}',
                    style: AppText.money(12, color: AppColors.inkSecondary, weight: FontWeight.w500),
                  ),
                ],
              ),
              Wrap(
                spacing: 8,
                runSpacing: 6,
                children: [
                  if (!isCurrentPersona)
                    OutlinedButton(
                      onPressed: onSwitchPersona,
                      style: OutlinedButton.styleFrom(padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6)),
                      child: const Text('Act as user', style: TextStyle(fontSize: 12)),
                    )
                  else
                    const StatusPill(
                      label: 'Active Viewer',
                      background: AppColors.terracottaSoft,
                      foreground: AppColors.terracottaDark,
                    ),
                  if (canManage) ...[
                    OutlinedButton(
                      onPressed: onEditJoinDate,
                      style: OutlinedButton.styleFrom(padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6)),
                      child: const Text('Join Date', style: TextStyle(fontSize: 12)),
                    ),
                    OutlinedButton(
                      onPressed: onToggleRole,
                      style: OutlinedButton.styleFrom(padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6)),
                      child: Text(member.role.isAdmin ? 'Make Member' : 'Make Admin', style: const TextStyle(fontSize: 12)),
                    ),
                    if (member.isActive)
                      OutlinedButton(
                        onPressed: onMarkLeft,
                        style: OutlinedButton.styleFrom(
                          foregroundColor: AppColors.rust,
                          padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
                        ),
                        child: const Text('Mark Left', style: TextStyle(fontSize: 12)),
                      )
                    else
                      OutlinedButton(
                        onPressed: onReactivate,
                        style: OutlinedButton.styleFrom(
                          foregroundColor: AppColors.pine,
                          padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
                        ),
                        child: const Text('Re-activate', style: TextStyle(fontSize: 12)),
                      ),
                  ],
                ],
              ),
            ],
          ),
        ],
      ),
    );
  }
}
