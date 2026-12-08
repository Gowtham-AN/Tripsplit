import 'package:flutter/material.dart';
import 'package:uuid/uuid.dart';

import '../../../core/theme/app_theme.dart';
import '../../../core/utils/date_utils.dart';
import '../../../models/route_stop.dart';
import '../../../services/destination_guide_service.dart';
import '../../../state/trip_controller.dart';
import '../../widgets/editorial_widgets.dart';
import '../../widgets/route_map_painter.dart';

class RouteTab extends StatefulWidget {
  final TripController controller;

  const RouteTab({super.key, required this.controller});

  @override
  State<RouteTab> createState() => _RouteTabState();
}

class _RouteTabState extends State<RouteTab> {
  String? _selectedStopId;
  final _uuid = const Uuid();

  @override
  Widget build(BuildContext context) {
    final stops = widget.controller.stops;
    final trip = widget.controller.trip;
    if (trip == null) return const SizedBox.shrink();

    RouteStop? selectedStop;
    if (stops.isNotEmpty) {
      selectedStop = stops.firstWhere(
        (s) => s.id == _selectedStopId,
        orElse: () => stops.first,
      );
    }

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        SectionHeader(
          eyebrow: 'Multi-stop itinerary',
          title: 'Route & Travel Modes',
          trailing: FilledButton.icon(
            onPressed: trip.isClosed
                ? null
                : () => _openStopEditor(
                      context,
                      insertIndex: stops.isEmpty ? 0 : stops.length,
                    ),
            icon: const Icon(Icons.add_location_alt_outlined, size: 18),
            label: const Text('Add Stop'),
          ),
        ),
        const SizedBox(height: 14),
        RouteMapCard(
          stops: stops,
          selectedStopId: selectedStop?.id,
          onSelectStop: (stop) => setState(() => _selectedStopId = stop.id),
        ),
        if (selectedStop != null) ...[
          const SizedBox(height: 14),
          _DestinationGuideBanner(stop: selectedStop),
        ],
        const SizedBox(height: 20),
        if (stops.isEmpty)
          EmptyStateBox(
            icon: Icons.route_outlined,
            title: 'Your route has no stops',
            message: 'Add your origin, intermediate stops, and destination to coordinate travel.',
            action: FilledButton(
              onPressed: () => _openStopEditor(context, insertIndex: 0),
              child: const Text('Add Origin Stop'),
            ),
          )
        else
          for (int i = 0; i < stops.length; i++) ...[
            if (i > 0)
              _LegConnector(
                fromStop: stops[i - 1],
                toStop: stops[i],
                isClosed: trip.isClosed,
                onModeChanged: (newMode) => _changeTravelMode(i, newMode),
                onInsertBetween: () => _openStopEditor(context, insertIndex: i),
              ),
            _StopCard(
              stop: stops[i],
              index: i,
              totalStops: stops.length,
              isSelected: stops[i].id == selectedStop?.id,
              isClosed: trip.isClosed,
              onSelect: () => setState(() => _selectedStopId = stops[i].id),
              onEdit: () => _openStopEditor(context, existing: stops[i], insertIndex: i),
              onMoveUp: i > 0 ? () => _swapStops(i, i - 1) : null,
              onMoveDown: i < stops.length - 1 ? () => _swapStops(i, i + 1) : null,
              onDelete: stops.length > 2 ? () => _removeStop(i) : null,
            ),
          ],
      ],
    );
  }

  Future<void> _changeTravelMode(int stopIndex, TravelMode mode) async {
    final list = List<RouteStop>.from(widget.controller.stops);
    list[stopIndex] = list[stopIndex].copyWith(travelModeFromPrev: mode);
    await widget.controller.saveStops(list);
  }

  Future<void> _swapStops(int a, int b) async {
    final list = List<RouteStop>.from(widget.controller.stops);
    final temp = list[a];
    list[a] = list[b];
    list[b] = temp;
    await widget.controller.saveStops(list);
  }

  Future<void> _removeStop(int index) async {
    final list = List<RouteStop>.from(widget.controller.stops)..removeAt(index);
    await widget.controller.saveStops(list);
  }

  Future<void> _openStopEditor(
    BuildContext context, {
    RouteStop? existing,
    required int insertIndex,
  }) async {
    final trip = widget.controller.trip!;
    final isEditing = existing != null;
    final nameCtrl = TextEditingController(text: existing?.name ?? '');
    final notesCtrl = TextEditingController(text: existing?.notes ?? '');
    final durationCtrl = TextEditingController(
      text: existing?.durationHours?.toString() ?? '',
    );

    TravelMode mode = existing?.travelModeFromPrev ?? TravelMode.car;
    DateTime? arrival = existing?.arrivalAt;
    DateTime? departure = existing?.departureAt;
    int targetIdx = insertIndex;

    final saved = await showDialog<bool>(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setModalState) {
          final showModePicker = isEditing ? targetIdx > 0 : targetIdx > 0;
          return AlertDialog(
            title: Text(
              isEditing ? 'Edit Stop' : (targetIdx < widget.controller.stops.length ? 'Insert Stop in Route' : 'Add Route Stop'),
              style: AppText.display(20),
            ),
            content: SizedBox(
              width: 440,
              child: SingleChildScrollView(
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    TextField(
                      controller: nameCtrl,
                      autofocus: true,
                      decoration: const InputDecoration(
                        labelText: 'Stop / City Name *',
                        hintText: 'e.g. Ajmer, Pushkar, Manali',
                      ),
                    ),
                    const SizedBox(height: 12),
                    if (showModePicker) ...[
                      DropdownButtonFormField<TravelMode>(
                        value: mode,
                        decoration: const InputDecoration(
                          labelText: 'Travel Mode from Previous Stop',
                        ),
                        items: TravelMode.values
                            .map(
                              (m) => DropdownMenuItem(
                                value: m,
                                child: Row(
                                  children: [
                                    Icon(m.icon, size: 18, color: AppColors.inkSecondary),
                                    const SizedBox(width: 8),
                                    Text(m.label),
                                  ],
                                ),
                              ),
                            )
                            .toList(),
                        onChanged: (v) {
                          if (v != null) setModalState(() => mode = v);
                        },
                      ),
                      const SizedBox(height: 12),
                    ],
                    if (!isEditing && widget.controller.stops.length >= 2) ...[
                      DropdownButtonFormField<int>(
                        value: targetIdx,
                        decoration: const InputDecoration(
                          labelText: 'Position in Route',
                        ),
                        items: [
                          const DropdownMenuItem(value: 0, child: Text('Make new Origin (Start)')),
                          for (int i = 1; i < widget.controller.stops.length; i++)
                            DropdownMenuItem(
                              value: i,
                              child: Text('Between ${widget.controller.stops[i - 1].name} & ${widget.controller.stops[i].name}'),
                            ),
                          DropdownMenuItem(
                            value: widget.controller.stops.length,
                            child: const Text('Append as Final Destination'),
                          ),
                        ],
                        onChanged: (v) {
                          if (v != null) setModalState(() => targetIdx = v);
                        },
                      ),
                      const SizedBox(height: 12),
                    ],
                    Row(
                      children: [
                        Expanded(
                          child: _DateTimePickButton(
                            label: 'Arrival',
                            value: arrival,
                            initialDate: arrival ?? trip.startDate,
                            onPicked: (dt) => setModalState(() => arrival = dt),
                            onClear: arrival == null ? null : () => setModalState(() => arrival = null),
                          ),
                        ),
                        const SizedBox(width: 10),
                        Expanded(
                          child: _DateTimePickButton(
                            label: 'Departure',
                            value: departure,
                            initialDate: departure ?? arrival ?? trip.startDate,
                            onPicked: (dt) => setModalState(() => departure = dt),
                            onClear: departure == null ? null : () => setModalState(() => departure = null),
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 12),
                    TextField(
                      controller: durationCtrl,
                      keyboardType: TextInputType.number,
                      decoration: const InputDecoration(
                        labelText: 'Stay Duration (hours, optional)',
                        hintText: 'Auto-calculated if arrival & departure are set',
                      ),
                    ),
                    const SizedBox(height: 12),
                    TextField(
                      controller: notesCtrl,
                      maxLines: 2,
                      decoration: const InputDecoration(
                        labelText: 'Notes / Plan',
                        hintText: 'Train number, hotel check-in, landmarks…',
                      ),
                    ),
                  ],
                ),
              ),
            ),
            actions: [
              TextButton(
                onPressed: () => Navigator.pop(ctx, false),
                child: const Text('Cancel'),
              ),
              FilledButton(
                onPressed: () {
                  if (nameCtrl.text.trim().isEmpty) return;
                  Navigator.pop(ctx, true);
                },
                child: Text(isEditing ? 'Save Changes' : 'Save Stop'),
              ),
            ],
          );
        },
      ),
    );

    if (saved != true || nameCtrl.text.trim().isEmpty) return;

    final parsedDur = int.tryParse(durationCtrl.text.trim());
    final guide = DestinationGuideService.getInsight(nameCtrl.text.trim());

    if (isEditing) {
      final list = List<RouteStop>.from(widget.controller.stops);
      final idx = list.indexWhere((s) => s.id == existing.id);
      if (idx >= 0) {
        list[idx] = existing.copyWith(
          name: nameCtrl.text.trim(),
          travelModeFromPrev: idx == 0 ? null : mode,
          clearTravelMode: idx == 0,
          arrivalAt: arrival,
          clearArrival: arrival == null,
          departureAt: departure,
          clearDeparture: departure == null,
          durationHours: parsedDur,
          clearDuration: parsedDur == null,
          notes: notesCtrl.text.trim(),
          latitude: guide.latitude ?? existing.latitude,
          longitude: guide.longitude ?? existing.longitude,
        );
        await widget.controller.saveStops(list);
      }
    } else {
      final newStop = RouteStop(
        id: _uuid.v4(),
        tripId: trip.id,
        orderIndex: targetIdx,
        name: nameCtrl.text.trim(),
        stopType: StopType.stop,
        travelModeFromPrev: targetIdx == 0 ? null : mode,
        arrivalAt: arrival,
        departureAt: departure,
        durationHours: parsedDur,
        notes: notesCtrl.text.trim(),
        latitude: guide.latitude,
        longitude: guide.longitude,
      );
      await widget.controller.insertStopAt(targetIdx, newStop);
      setState(() => _selectedStopId = newStop.id);
    }
  }
}

class _LegConnector extends StatelessWidget {
  final RouteStop fromStop;
  final RouteStop toStop;
  final bool isClosed;
  final ValueChanged<TravelMode> onModeChanged;
  final VoidCallback onInsertBetween;

  const _LegConnector({
    required this.fromStop,
    required this.toStop,
    required this.isClosed,
    required this.onModeChanged,
    required this.onInsertBetween,
  });

  @override
  Widget build(BuildContext context) {
    final mode = toStop.travelModeFromPrev ?? TravelMode.car;
    final eta = DestinationGuideService.estimateLegDuration(fromStop, toStop, mode);

    return Padding(
      padding: const EdgeInsets.only(left: 19),
      child: IntrinsicHeight(
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Container(
              width: 2,
              margin: const EdgeInsets.symmetric(vertical: 2),
              color: AppColors.borderStrong,
            ),
            const SizedBox(width: 16),
            Expanded(
              child: Padding(
                padding: const EdgeInsets.symmetric(vertical: 8),
                child: Wrap(
                  spacing: 8,
                  runSpacing: 6,
                  crossAxisAlignment: WrapCrossAlignment.center,
                  children: [
                    PopupMenuButton<TravelMode>(
                      enabled: !isClosed,
                      tooltip: 'Change travel mode for ${fromStop.name} → ${toStop.name}',
                      onSelected: onModeChanged,
                      itemBuilder: (_) => TravelMode.values
                          .map(
                            (m) => PopupMenuItem(
                              value: m,
                              child: Row(
                                children: [
                                  Icon(m.icon, size: 17, color: AppColors.ink),
                                  const SizedBox(width: 10),
                                  Text(m.label),
                                ],
                              ),
                            ),
                          )
                          .toList(),
                      child: Container(
                        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
                        decoration: BoxDecoration(
                          color: AppColors.sand,
                          borderRadius: BorderRadius.circular(6),
                          border: Border.all(color: AppColors.borderStrong),
                        ),
                        child: Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            Icon(mode.icon, size: 15, color: AppColors.slateBlue),
                            const SizedBox(width: 6),
                            Text(
                              mode.label,
                              style: const TextStyle(fontSize: 12, fontWeight: FontWeight.w600, color: AppColors.ink),
                            ),
                            if (!isClosed) ...[
                              const SizedBox(width: 4),
                              const Icon(Icons.expand_more, size: 15, color: AppColors.inkMuted),
                            ],
                          ],
                        ),
                      ),
                    ),
                    Text(
                      eta,
                      style: const TextStyle(fontSize: 12, color: AppColors.inkMuted),
                    ),
                    if (!isClosed)
                      InkWell(
                        onTap: onInsertBetween,
                        borderRadius: BorderRadius.circular(6),
                        child: Container(
                          padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                          decoration: BoxDecoration(
                            color: AppColors.paper,
                            borderRadius: BorderRadius.circular(6),
                            border: Border.all(color: AppColors.border),
                          ),
                          child: const Row(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              Icon(Icons.add, size: 14, color: AppColors.terracotta),
                              SizedBox(width: 3),
                              Text(
                                'Insert stop',
                                style: TextStyle(fontSize: 11.5, fontWeight: FontWeight.w600, color: AppColors.terracotta),
                              ),
                            ],
                          ),
                        ),
                      ),
                  ],
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _StopCard extends StatelessWidget {
  final RouteStop stop;
  final int index;
  final int totalStops;
  final bool isSelected;
  final bool isClosed;
  final VoidCallback onSelect;
  final VoidCallback onEdit;
  final VoidCallback? onMoveUp;
  final VoidCallback? onMoveDown;
  final VoidCallback? onDelete;

  const _StopCard({
    required this.stop,
    required this.index,
    required this.totalStops,
    required this.isSelected,
    required this.isClosed,
    required this.onSelect,
    required this.onEdit,
    this.onMoveUp,
    this.onMoveDown,
    this.onDelete,
  });

  @override
  Widget build(BuildContext context) {
    final badgeColor = index == 0
        ? AppColors.pine
        : (index == totalStops - 1 ? AppColors.terracotta : AppColors.ink);
    final dur = stop.computedDurationHours;

    return LedgerCard(
      onTap: onSelect,
      borderColor: isSelected ? AppColors.terracotta : AppColors.border,
      padding: const EdgeInsets.all(14),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Container(
            width: 28,
            height: 28,
            margin: const EdgeInsets.only(top: 2),
            decoration: BoxDecoration(
              color: badgeColor,
              shape: BoxShape.circle,
            ),
            alignment: Alignment.center,
            child: Text(
              '${index + 1}',
              style: const TextStyle(color: Colors.white, fontSize: 12, fontWeight: FontWeight.w700),
            ),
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
                      stop.name,
                      style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w700, color: AppColors.ink),
                    ),
                    StatusPill(
                      label: stop.stopType.label,
                      background: AppColors.sand,
                      foreground: AppColors.inkSecondary,
                      border: AppColors.border,
                    ),
                    if (dur != null)
                      StatusPill(
                        label: TripDateUtils.formatDurationHours(dur),
                        background: AppColors.slateBlueSoft,
                        foreground: AppColors.slateBlue,
                      ),
                  ],
                ),
                if (stop.arrivalAt != null || stop.departureAt != null) ...[
                  const SizedBox(height: 6),
                  Wrap(
                    spacing: 12,
                    runSpacing: 4,
                    children: [
                      if (stop.arrivalAt != null)
                        Text(
                          'Arr: ${TripDateUtils.formatDateTime(stop.arrivalAt!)}',
                          style: AppText.money(12, color: AppColors.inkSecondary, weight: FontWeight.w500),
                        ),
                      if (stop.departureAt != null)
                        Text(
                          'Dep: ${TripDateUtils.formatDateTime(stop.departureAt!)}',
                          style: AppText.money(12, color: AppColors.inkSecondary, weight: FontWeight.w500),
                        ),
                    ],
                  ),
                ],
                if (stop.notes.isNotEmpty) ...[
                  const SizedBox(height: 6),
                  Text(
                    stop.notes,
                    style: const TextStyle(fontSize: 13, color: AppColors.inkSecondary, height: 1.4),
                  ),
                ],
              ],
            ),
          ),
          if (!isClosed)
            Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                if (onMoveUp != null)
                  IconButton(
                    tooltip: 'Move earlier',
                    icon: const Icon(Icons.arrow_upward, size: 17),
                    onPressed: onMoveUp,
                    visualDensity: VisualDensity.compact,
                  ),
                if (onMoveDown != null)
                  IconButton(
                    tooltip: 'Move later',
                    icon: const Icon(Icons.arrow_downward, size: 17),
                    onPressed: onMoveDown,
                    visualDensity: VisualDensity.compact,
                  ),
                IconButton(
                  tooltip: 'Edit stop',
                  icon: const Icon(Icons.edit_outlined, size: 17),
                  onPressed: onEdit,
                  visualDensity: VisualDensity.compact,
                ),
                if (onDelete != null)
                  IconButton(
                    tooltip: 'Remove stop',
                    icon: const Icon(Icons.delete_outline, size: 17, color: AppColors.rust),
                    onPressed: onDelete,
                    visualDensity: VisualDensity.compact,
                  ),
              ],
            ),
        ],
      ),
    );
  }
}

class _DestinationGuideBanner extends StatelessWidget {
  final RouteStop stop;

  const _DestinationGuideBanner({required this.stop});

  @override
  Widget build(BuildContext context) {
    final guide = DestinationGuideService.getInsight(stop.name);
    return LedgerCard(
      color: AppColors.sand.withValues(alpha: 0.5),
      padding: const EdgeInsets.all(14),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              const Icon(Icons.explore_outlined, size: 16, color: AppColors.terracotta),
              const SizedBox(width: 6),
              Text(
                'STOP NOTES & SUGGESTIONS — ${stop.name.toUpperCase()}',
                style: AppText.labelMicro(color: AppColors.terracottaDark),
              ),
            ],
          ),
          const SizedBox(height: 10),
          Wrap(
            spacing: 16,
            runSpacing: 10,
            children: [
              ConstrainedBox(
                constraints: const BoxConstraints(minWidth: 200, maxWidth: 340),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const Text('Places to visit', style: TextStyle(fontSize: 12, fontWeight: FontWeight.w700)),
                    const SizedBox(height: 4),
                    Text(
                      guide.placesToVisit.join(' • '),
                      style: const TextStyle(fontSize: 12.5, color: AppColors.inkSecondary, height: 1.4),
                    ),
                  ],
                ),
              ),
              ConstrainedBox(
                constraints: const BoxConstraints(minWidth: 200, maxWidth: 340),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const Text('Local food', style: TextStyle(fontSize: 12, fontWeight: FontWeight.w700)),
                    const SizedBox(height: 4),
                    Text(
                      guide.localFood.join(' • '),
                      style: const TextStyle(fontSize: 12.5, color: AppColors.inkSecondary, height: 1.4),
                    ),
                  ],
                ),
              ),
            ],
          ),
          const SizedBox(height: 8),
          Text(
            'Tip: ${guide.travelTip}',
            style: const TextStyle(fontSize: 12, fontStyle: FontStyle.italic, color: AppColors.inkSecondary),
          ),
        ],
      ),
    );
  }
}

class _DateTimePickButton extends StatelessWidget {
  final String label;
  final DateTime? value;
  final DateTime initialDate;
  final ValueChanged<DateTime> onPicked;
  final VoidCallback? onClear;

  const _DateTimePickButton({
    required this.label,
    required this.value,
    required this.initialDate,
    required this.onPicked,
    this.onClear,
  });

  @override
  Widget build(BuildContext context) {
    return InkWell(
      onTap: () async {
        final d = await showDatePicker(
          context: context,
          initialDate: value ?? initialDate,
          firstDate: DateTime(2020),
          lastDate: DateTime(2035),
        );
        if (d == null || !context.mounted) return;
        final t = await showTimePicker(
          context: context,
          initialTime: TimeOfDay.fromDateTime(value ?? initialDate),
        );
        final dt = DateTime(d.year, d.month, d.day, t?.hour ?? 10, t?.minute ?? 0);
        onPicked(dt);
      },
      borderRadius: BorderRadius.circular(8),
      child: InputDecorator(
        decoration: InputDecoration(
          labelText: label,
          suffixIcon: onClear != null
              ? IconButton(
                  icon: const Icon(Icons.close, size: 16),
                  onPressed: onClear,
                )
              : const Icon(Icons.calendar_today_outlined, size: 15),
        ),
        child: Text(
          value != null ? TripDateUtils.formatDateTime(value!) : 'Set time',
          style: TextStyle(
            fontSize: 12.5,
            color: value != null ? AppColors.ink : AppColors.inkMuted,
          ),
        ),
      ),
    );
  }
}
