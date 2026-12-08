import 'package:flutter/material.dart';

import '../../core/theme/app_theme.dart';
import '../../core/utils/currency_utils.dart';
import '../../core/utils/date_utils.dart';
import '../../models/route_stop.dart';
import '../../models/trip.dart';
import '../../state/trip_controller.dart';
import '../widgets/editorial_widgets.dart';

class HomeLandingScreen extends StatefulWidget {
  final TripController controller;

  const HomeLandingScreen({super.key, required this.controller});

  @override
  State<HomeLandingScreen> createState() => _HomeLandingScreenState();
}

class _HomeLandingScreenState extends State<HomeLandingScreen> {
  final _joinCodeCtrl = TextEditingController();
  final _joinNameCtrl = TextEditingController();

  @override
  void dispose() {
    _joinCodeCtrl.dispose();
    _joinNameCtrl.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final trips = widget.controller.trips;
    final isWide = MediaQuery.of(context).size.width >= 900;

    return Scaffold(
      backgroundColor: AppColors.canvas,
      body: SafeArea(
        child: SingleChildScrollView(
          padding: EdgeInsets.symmetric(
            horizontal: isWide ? 40 : 16,
            vertical: isWide ? 28 : 16,
          ),
          child: Center(
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 1120),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  // Top Editorial Masthead
                  Row(
                    children: [
                      Container(
                        width: 34,
                        height: 34,
                        decoration: BoxDecoration(
                          color: AppColors.terracotta,
                          borderRadius: BorderRadius.circular(8),
                        ),
                        child: const Icon(Icons.alt_route, color: Colors.white, size: 20),
                      ),
                      const SizedBox(width: 10),
                      Text('TripSplit', style: AppText.display(24)),
                      const Spacer(),
                      StatusPill(
                        label: widget.controller.backendLabel,
                        background: widget.controller.isCloudSynced
                            ? AppColors.pineSoft
                            : AppColors.sand,
                        foreground: widget.controller.isCloudSynced
                            ? AppColors.pine
                            : AppColors.inkSecondary,
                        icon: widget.controller.isCloudSynced
                            ? Icons.cloud_done_outlined
                            : Icons.storage_outlined,
                      ),
                    ],
                  ),
                  const SizedBox(height: 12),
                  const Divider(height: 1),
                  SizedBox(height: isWide ? 36 : 24),

                  if (widget.controller.errorMessage != null) ...[
                    _ErrorBanner(
                      message: widget.controller.errorMessage!,
                      onDismiss: widget.controller.clearError,
                    ),
                    const SizedBox(height: 16),
                  ],

                  if (isWide)
                    Row(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Expanded(flex: 6, child: _buildHeroSection(context, trips)),
                        const SizedBox(width: 28),
                        Expanded(flex: 5, child: _buildJoinAndTripsColumn(context, trips)),
                      ],
                    )
                  else ...[
                    _buildHeroSection(context, trips),
                    const SizedBox(height: 22),
                    _buildJoinAndTripsColumn(context, trips),
                  ],
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildHeroSection(BuildContext context, List<Trip> trips) {
    final demoMatches = trips.where((t) => t.joinCode == 'RAJ-2026');
    final Trip? demoTrip = demoMatches.isNotEmpty
        ? demoMatches.first
        : (trips.isNotEmpty ? trips.first : null);

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text('COLLABORATIVE TRAVEL LEDGER', style: AppText.labelMicro(color: AppColors.terracotta)),
        const SizedBox(height: 10),
        Text(
          'Plan multi-stop routes.\nSplit only what you shared.',
          style: AppText.display(MediaQuery.of(context).size.width >= 600 ? 40 : 30),
        ),
        const SizedBox(height: 14),
        const Text(
          'Built for real group trips — insert stops mid-journey, switch travel modes per leg, exclude late joiners and early leavers automatically, and settle circular debts in minimal transfers.',
          style: TextStyle(fontSize: 15, color: AppColors.inkSecondary, height: 1.55),
        ),
        const SizedBox(height: 22),
        Wrap(
          spacing: 10,
          runSpacing: 10,
          children: [
            FilledButton.icon(
              onPressed: () => _showCreateTripDialog(context),
              icon: const Icon(Icons.add, size: 18),
              label: const Text('Create New Trip'),
            ),
            if (demoTrip != null)
              OutlinedButton.icon(
                onPressed: () => widget.controller.openTrip(demoTrip.id),
                icon: const Icon(Icons.explore_outlined, size: 18, color: AppColors.terracotta),
                label: Text('Open "${demoTrip.name}" Demo'),
              ),
          ],
        ),
        const SizedBox(height: 28),
        // Three crisp factual capability rows (not generic cards)
        const _CapabilityRow(
          number: '01',
          title: 'Multi-stop route & travel modes',
          body: 'Insert stops between existing cities at any time; assign car, train, bus, flight, bike, or walking per leg.',
        ),
        const SizedBox(height: 12),
        const _CapabilityRow(
          number: '02',
          title: 'Late-joiner & early-exit guardrails',
          body: 'Day-4 joiners are automatically skipped on Day 1–3 expenses unless the Trip Admin explicitly includes them.',
        ),
        const SizedBox(height: 12),
        const _CapabilityRow(
          number: '03',
          title: 'Exact-cent debt simplification',
          body: 'Integer minor-unit math ensures splits never drop a paise or cent, and circular debts collapse cleanly.',
        ),
      ],
    );
  }

  Widget _buildJoinAndTripsColumn(BuildContext context, List<Trip> trips) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        // Join Ongoing Trip Card
        LedgerCard(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text('JOIN AN ONGOING TRIP', style: AppText.labelMicro()),
              const SizedBox(height: 4),
              Text('Enter Join Code', style: AppText.display(18)),
              const SizedBox(height: 12),
              Row(
                children: [
                  Expanded(
                    flex: 2,
                    child: TextField(
                      controller: _joinCodeCtrl,
                      textCapitalization: TextCapitalization.characters,
                      decoration: const InputDecoration(
                        labelText: 'Join Code',
                        hintText: 'RAJ-2026',
                        isDense: true,
                      ),
                    ),
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    flex: 3,
                    child: TextField(
                      controller: _joinNameCtrl,
                      decoration: const InputDecoration(
                        labelText: 'Your Name',
                        hintText: 'e.g. Neha',
                        isDense: true,
                      ),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 12),
              Row(
                children: [
                  Expanded(
                    child: FilledButton(
                      onPressed: widget.controller.isLoading ? null : _handleJoinTrip,
                      child: const Text('Join Trip Now'),
                    ),
                  ),
                ],
              ),
            ],
          ),
        ),
        const SizedBox(height: 16),

        // Trips List Card
        LedgerCard(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text('YOUR LEDGERS', style: AppText.labelMicro()),
                        const SizedBox(height: 3),
                        Text('Active & Past Trips (${trips.length})', style: AppText.display(18)),
                      ],
                    ),
                  ),
                  TextButton.icon(
                    onPressed: widget.controller.isLoading ? null : widget.controller.resetDemoData,
                    icon: const Icon(Icons.restart_alt, size: 16),
                    label: const Text('Reset Demo'),
                  ),
                ],
              ),
              const SizedBox(height: 12),
              if (widget.controller.isLoading && trips.isEmpty)
                const Padding(
                  padding: EdgeInsets.symmetric(vertical: 28),
                  child: Center(child: CircularProgressIndicator()),
                )
              else if (trips.isEmpty)
                const EmptyStateBox(
                  icon: Icons.luggage_outlined,
                  title: 'No trips yet',
                  message: 'Create a trip or join an existing group using a join code.',
                )
              else
                for (final t in trips) ...[
                  _TripListTile(
                    trip: t,
                    onTap: () => widget.controller.openTrip(t.id),
                  ),
                  const SizedBox(height: 8),
                ],
            ],
          ),
        ),
      ],
    );
  }

  Future<void> _handleJoinTrip() async {
    final code = _joinCodeCtrl.text.trim();
    final name = _joinNameCtrl.text.trim();
    if (code.isEmpty || name.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Please enter both the join code and your name.')),
      );
      return;
    }
    await widget.controller.joinTripByCode(
      joinCode: code,
      memberName: name,
      joinedAt: DateTime.now(),
    );
  }

  Future<void> _showCreateTripDialog(BuildContext context) async {
    final nameCtrl = TextEditingController();
    final originCtrl = TextEditingController();
    final destCtrl = TextEditingController();
    final creatorCtrl = TextEditingController();

    String currency = 'INR';
    TravelMode mode = TravelMode.train;
    DateTime startDate = DateTime.now();
    DateTime endDate = DateTime.now().add(const Duration(days: 4));

    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setModalState) => AlertDialog(
          title: Text('Create New Group Trip', style: AppText.display(22)),
          content: SizedBox(
            width: 460,
            child: SingleChildScrollView(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  TextField(
                    controller: nameCtrl,
                    autofocus: true,
                    decoration: const InputDecoration(
                      labelText: 'Trip Name *',
                      hintText: 'e.g. Rajasthan Winter Circuit',
                    ),
                  ),
                  const SizedBox(height: 12),
                  Row(
                    children: [
                      Expanded(
                        child: TextField(
                          controller: originCtrl,
                          decoration: const InputDecoration(
                            labelText: 'Origin *',
                            hintText: 'e.g. Delhi',
                          ),
                        ),
                      ),
                      const SizedBox(width: 10),
                      Expanded(
                        child: TextField(
                          controller: destCtrl,
                          decoration: const InputDecoration(
                            labelText: 'Destination *',
                            hintText: 'e.g. Udaipur',
                          ),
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
                              initialDate: startDate,
                              firstDate: DateTime(2020),
                              lastDate: DateTime(2035),
                            );
                            if (d == null) return;
                            setModalState(() {
                              startDate = d;
                              if (endDate.isBefore(startDate)) {
                                endDate = startDate.add(const Duration(days: 3));
                              }
                            });
                          },
                          child: InputDecorator(
                            decoration: const InputDecoration(labelText: 'Start Date'),
                            child: Text(TripDateUtils.formatFullDate(startDate)),
                          ),
                        ),
                      ),
                      const SizedBox(width: 10),
                      Expanded(
                        child: InkWell(
                          onTap: () async {
                            final d = await showDatePicker(
                              context: ctx,
                              initialDate: endDate,
                              firstDate: startDate,
                              lastDate: DateTime(2035),
                            );
                            if (d == null) return;
                            setModalState(() => endDate = d);
                          },
                          child: InputDecorator(
                            decoration: const InputDecoration(labelText: 'End Date'),
                            child: Text(TripDateUtils.formatFullDate(endDate)),
                          ),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 12),
                  Row(
                    children: [
                      Expanded(
                        child: DropdownButtonFormField<String>(
                          value: currency,
                          decoration: const InputDecoration(labelText: 'Base Currency'),
                          items: CurrencyUtils.supported
                              .map(
                                (c) => DropdownMenuItem(
                                  value: c.code,
                                  child: Text('${c.code} (${c.symbol.trim()})'),
                                ),
                              )
                              .toList(),
                          onChanged: (v) {
                            if (v != null) setModalState(() => currency = v);
                          },
                        ),
                      ),
                      const SizedBox(width: 10),
                      Expanded(
                        child: DropdownButtonFormField<TravelMode>(
                          value: mode,
                          decoration: const InputDecoration(labelText: 'Initial Leg Mode'),
                          items: TravelMode.values
                              .map((m) => DropdownMenuItem(value: m, child: Text(m.label)))
                              .toList(),
                          onChanged: (v) {
                            if (v != null) setModalState(() => mode = v);
                          },
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 12),
                  TextField(
                    controller: creatorCtrl,
                    decoration: const InputDecoration(
                      labelText: 'Your Name (Trip Admin) *',
                      hintText: 'e.g. Aman',
                    ),
                  ),
                ],
              ),
            ),
          ),
          actions: [
            TextButton(onPressed: () => Navigator.pop(ctx, false), child: const Text('Cancel')),
            FilledButton(
              onPressed: () {
                if (nameCtrl.text.trim().isEmpty ||
                    originCtrl.text.trim().isEmpty ||
                    destCtrl.text.trim().isEmpty ||
                    creatorCtrl.text.trim().isEmpty) {
                  return;
                }
                Navigator.pop(ctx, true);
              },
              child: const Text('Create Trip'),
            ),
          ],
        ),
      ),
    );

    if (ok == true) {
      await widget.controller.createTrip(
        name: nameCtrl.text.trim(),
        origin: originCtrl.text.trim(),
        destination: destCtrl.text.trim(),
        startDate: startDate,
        endDate: endDate,
        baseCurrency: currency,
        creatorName: creatorCtrl.text.trim(),
        initialMode: mode,
      );
    }
  }
}

class _CapabilityRow extends StatelessWidget {
  final String number;
  final String title;
  final String body;

  const _CapabilityRow({
    required this.number,
    required this.title,
    required this.body,
  });

  @override
  Widget build(BuildContext context) {
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Container(
          width: 30,
          height: 30,
          alignment: Alignment.center,
          decoration: BoxDecoration(
            color: AppColors.sand,
            borderRadius: BorderRadius.circular(6),
            border: Border.all(color: AppColors.borderStrong),
          ),
          child: Text(number, style: AppText.money(12, color: AppColors.terracottaDark)),
        ),
        const SizedBox(width: 12),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(title, style: const TextStyle(fontSize: 14, fontWeight: FontWeight.w700)),
              const SizedBox(height: 2),
              Text(body, style: const TextStyle(fontSize: 13, color: AppColors.inkSecondary, height: 1.4)),
            ],
          ),
        ),
      ],
    );
  }
}

class _TripListTile extends StatelessWidget {
  final Trip trip;
  final VoidCallback onTap;

  const _TripListTile({required this.trip, required this.onTap});

  @override
  Widget build(BuildContext context) {
    return LedgerCard(
      onTap: onTap,
      color: AppColors.canvas,
      padding: const EdgeInsets.all(12),
      child: Row(
        children: [
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Wrap(
                  spacing: 8,
                  runSpacing: 4,
                  crossAxisAlignment: WrapCrossAlignment.center,
                  children: [
                    Text(trip.name, style: const TextStyle(fontSize: 15, fontWeight: FontWeight.w700)),
                    StatusPill(
                      label: trip.joinCode,
                      background: AppColors.paper,
                      foreground: AppColors.ink,
                      border: AppColors.borderStrong,
                    ),
                    if (trip.isClosed)
                      const StatusPill(
                        label: 'Closed',
                        background: AppColors.pineSoft,
                        foreground: AppColors.pine,
                      ),
                  ],
                ),
                const SizedBox(height: 4),
                Text(
                  '${trip.origin} → ${trip.destination} • ${TripDateUtils.formatRange(trip.startDate, trip.endDate)} • ${trip.baseCurrency}',
                  style: const TextStyle(fontSize: 12.5, color: AppColors.inkSecondary),
                ),
              ],
            ),
          ),
          const Icon(Icons.arrow_forward_ios, size: 14, color: AppColors.inkMuted),
        ],
      ),
    );
  }
}

class _ErrorBanner extends StatelessWidget {
  final String message;
  final VoidCallback onDismiss;

  const _ErrorBanner({required this.message, required this.onDismiss});

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
      decoration: BoxDecoration(
        color: AppColors.rustSoft,
        borderRadius: BorderRadius.circular(8),
        border: Border.all(color: AppColors.rust.withValues(alpha: 0.4)),
      ),
      child: Row(
        children: [
          const Icon(Icons.error_outline, color: AppColors.rust, size: 18),
          const SizedBox(width: 10),
          Expanded(
            child: Text(message, style: const TextStyle(fontSize: 13, color: AppColors.rust)),
          ),
          IconButton(
            icon: const Icon(Icons.close, size: 16, color: AppColors.rust),
            onPressed: onDismiss,
            visualDensity: VisualDensity.compact,
          ),
        ],
      ),
    );
  }
}
