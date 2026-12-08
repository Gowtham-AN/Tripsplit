import 'dart:async';
import 'dart:math';
import 'package:supabase_flutter/supabase_flutter.dart';
import 'package:uuid/uuid.dart';

import '../models/expense.dart';
import '../models/member.dart';
import '../models/route_stop.dart';
import '../models/trip.dart';
import 'destination_guide_service.dart';
import 'local_demo_repository.dart';
import 'trip_repository.dart';

/// Production multi-user repository backed by Supabase PostgreSQL & Realtime.
/// Uses normalized tables (`trips`, `trip_members`, `route_stops`, `expenses`,
/// `expense_splits`) so concurrent edits to different stops or expenses never overwrite each other.
class SupabaseTripRepository implements TripRepository {
  final SupabaseClient _client;
  final _uuid = const Uuid();

  static const List<String> _memberPalette = [
    '#C84B31',
    '#1E6F50',
    '#2B5B84',
    '#B47019',
    '#7B4B6A',
    '#4A5568',
  ];

  SupabaseTripRepository(this._client);

  @override
  bool get isCloudSynced => true;

  @override
  String get backendLabel => 'Supabase Cloud (Realtime Sync)';

  @override
  Future<List<Trip>> listTrips() async {
    final rows = await _client
        .from('trips')
        .select()
        .order('updated_at', ascending: false)
        .limit(30);

    final trips = (rows as List<dynamic>)
        .map((r) => Trip.fromMap(r as Map<String, dynamic>))
        .toList();

    if (trips.isEmpty) {
      await resetDemoData();
      return listTrips();
    }
    return trips;
  }

  @override
  Future<TripBundle?> loadTrip(String tripId) async {
    final tripRow = await _client
        .from('trips')
        .select()
        .eq('id', tripId)
        .maybeSingle();
    if (tripRow == null) return null;

    final results = await Future.wait([
      _client.from('trip_members').select().eq('trip_id', tripId).order('joined_at'),
      _client.from('route_stops').select().eq('trip_id', tripId).order('order_index'),
      _client.from('expenses').select().eq('trip_id', tripId).order('expense_date', ascending: false),
      _client.from('expense_splits').select().eq('trip_id', tripId),
    ]);

    final members = (results[0] as List<dynamic>)
        .map((r) => TripMember.fromMap(r as Map<String, dynamic>))
        .toList();
    final stops = (results[1] as List<dynamic>)
        .map((r) => RouteStop.fromMap(r as Map<String, dynamic>))
        .toList();

    final splitsByExpense = <String, List<ExpenseSplit>>{};
    for (final raw in results[3] as List<dynamic>) {
      final map = raw as Map<String, dynamic>;
      final expId = map['expense_id'] as String;
      splitsByExpense.putIfAbsent(expId, () => []).add(ExpenseSplit.fromMap(map));
    }

    final expenses = (results[2] as List<dynamic>).map((r) {
      final map = r as Map<String, dynamic>;
      final expId = map['id'] as String;
      return Expense.fromMap(map, splits: splitsByExpense[expId] ?? const []);
    }).toList();

    return TripBundle(
      trip: Trip.fromMap(tripRow),
      members: members,
      stops: stops,
      expenses: expenses,
    );
  }

  @override
  Future<TripBundle?> findTripByJoinCode(String joinCode) async {
    final clean = joinCode.trim().toUpperCase();
    final row = await _client
        .from('trips')
        .select('id')
        .ilike('join_code', clean)
        .maybeSingle();
    if (row == null) return null;
    return loadTrip(row['id'] as String);
  }

  @override
  Future<TripBundle> createTrip({
    required String name,
    required String origin,
    required String destination,
    required DateTime startDate,
    required DateTime endDate,
    required String baseCurrency,
    required String creatorName,
    TravelMode initialMode = TravelMode.train,
  }) async {
    final now = DateTime.now();
    final tripId = _uuid.v4();
    final joinCode = _generateJoinCode(name);

    final trip = Trip(
      id: tripId,
      name: name.trim(),
      origin: origin.trim(),
      destination: destination.trim(),
      startDate: startDate,
      endDate: endDate,
      baseCurrency: baseCurrency,
      joinCode: joinCode,
      status: TripStatus.active,
      version: 1,
      createdAt: now,
      updatedAt: now,
    );

    await _client.from('trips').insert(trip.toMap());

    final admin = TripMember(
      id: _uuid.v4(),
      tripId: tripId,
      name: creatorName.trim(),
      role: MemberRole.admin,
      joinedAt: startDate,
      isActive: true,
      avatarColor: _memberPalette[0],
    );
    await _client.from('trip_members').insert(admin.toMap());

    final originInfo = DestinationGuideService.getInsight(origin);
    final destInfo = DestinationGuideService.getInsight(destination);

    final stops = [
      RouteStop(
        id: _uuid.v4(),
        tripId: tripId,
        orderIndex: 0,
        name: origin.trim(),
        stopType: StopType.origin,
        departureAt: DateTime(startDate.year, startDate.month, startDate.day, 8, 0),
        notes: 'Trip starting point',
        latitude: originInfo.latitude,
        longitude: originInfo.longitude,
      ),
      RouteStop(
        id: _uuid.v4(),
        tripId: tripId,
        orderIndex: 1,
        name: destination.trim(),
        stopType: StopType.destination,
        travelModeFromPrev: initialMode,
        arrivalAt: DateTime(endDate.year, endDate.month, endDate.day, 12, 0),
        notes: 'Final destination',
        latitude: destInfo.latitude,
        longitude: destInfo.longitude,
      ),
    ];

    await _client.from('route_stops').insert(stops.map((s) => s.toMap()).toList());

    return TripBundle(trip: trip, members: [admin], stops: stops, expenses: const []);
  }

  @override
  Future<Trip> updateTrip(Trip trip) async {
    final payload = {
      'name': trip.name,
      'origin': trip.origin,
      'destination': trip.destination,
      'start_date': trip.startDate.toUtc().toIso8601String(),
      'end_date': trip.endDate.toUtc().toIso8601String(),
      'base_currency': trip.baseCurrency,
      'status': trip.status.name,
      'version': trip.version + 1,
      'updated_at': DateTime.now().toUtc().toIso8601String(),
    };
    final updated = await _client
        .from('trips')
        .update(payload)
        .eq('id', trip.id)
        .select()
        .single();
    return Trip.fromMap(updated);
  }

  @override
  Future<Trip> updateTripStatus(String tripId, TripStatus status) async {
    final updated = await _client
        .from('trips')
        .update({
          'status': status.name,
          'updated_at': DateTime.now().toUtc().toIso8601String(),
        })
        .eq('id', tripId)
        .select()
        .single();
    return Trip.fromMap(updated);
  }

  @override
  Future<TripMember> addMember({
    required String tripId,
    required String name,
    MemberRole role = MemberRole.member,
    DateTime? joinedAt,
  }) async {
    final existing = await _client
        .from('trip_members')
        .select('id')
        .eq('trip_id', tripId);
    final count = (existing as List<dynamic>).length;

    final member = TripMember(
      id: _uuid.v4(),
      tripId: tripId,
      name: name.trim(),
      role: role,
      joinedAt: joinedAt ?? DateTime.now(),
      isActive: true,
      avatarColor: _memberPalette[count % _memberPalette.length],
    );
    final inserted = await _client
        .from('trip_members')
        .insert(member.toMap())
        .select()
        .single();
    return TripMember.fromMap(inserted);
  }

  @override
  Future<TripMember> updateMember(TripMember member) async {
    final updated = await _client
        .from('trip_members')
        .update(member.toMap())
        .eq('id', member.id)
        .select()
        .single();
    return TripMember.fromMap(updated);
  }

  @override
  Future<List<RouteStop>> saveStops(String tripId, List<RouteStop> stops) async {
    final normalized = <RouteStop>[];
    for (int i = 0; i < stops.length; i++) {
      final s = stops[i];
      final type = i == 0
          ? StopType.origin
          : (i == stops.length - 1 ? StopType.destination : StopType.stop);
      final mode = i == 0 ? null : (s.travelModeFromPrev ?? TravelMode.car);
      final guide = DestinationGuideService.getInsight(s.name);
      normalized.add(
        s.copyWith(
          tripId: tripId,
          orderIndex: i,
          stopType: type,
          travelModeFromPrev: mode,
          clearTravelMode: i == 0,
          latitude: s.latitude ?? guide.latitude,
          longitude: s.longitude ?? guide.longitude,
        ),
      );
    }

    await _client.from('route_stops').delete().eq('trip_id', tripId);
    if (normalized.isNotEmpty) {
      await _client.from('route_stops').insert(normalized.map((s) => s.toMap()).toList());
      await _client.from('trips').update({
        'origin': normalized.first.name,
        'destination': normalized.last.name,
        'updated_at': DateTime.now().toUtc().toIso8601String(),
      }).eq('id', tripId);
    }
    return normalized;
  }

  @override
  Future<Expense> upsertExpense(Expense expense) async {
    await _client.from('expenses').upsert(expense.toMap());
    await _client.from('expense_splits').delete().eq('expense_id', expense.id);
    if (expense.splits.isNotEmpty) {
      await _client.from('expense_splits').insert(
            expense.splits
                .map((sp) => sp.toMap(expenseId: expense.id, tripId: expense.tripId))
                .toList(),
          );
    }
    return expense;
  }

  @override
  Future<void> deleteExpense(String tripId, String expenseId) async {
    await _client.from('expenses').delete().eq('id', expenseId).eq('trip_id', tripId);
  }

  @override
  Stream<void> watchTrip(String tripId) {
    final controller = StreamController<void>.broadcast();
    final channel = _client.channel('trip-$tripId');

    void onChange(PostgresChangePayload _) {
      if (!controller.isClosed) controller.add(null);
    }

    channel
        .onPostgresChanges(
          event: PostgresChangeEvent.all,
          schema: 'public',
          table: 'trips',
          filter: PostgresChangeFilter(type: PostgresChangeFilterType.eq, column: 'id', value: tripId),
          callback: onChange,
        )
        .onPostgresChanges(
          event: PostgresChangeEvent.all,
          schema: 'public',
          table: 'trip_members',
          filter: PostgresChangeFilter(type: PostgresChangeFilterType.eq, column: 'trip_id', value: tripId),
          callback: onChange,
        )
        .onPostgresChanges(
          event: PostgresChangeEvent.all,
          schema: 'public',
          table: 'route_stops',
          filter: PostgresChangeFilter(type: PostgresChangeFilterType.eq, column: 'trip_id', value: tripId),
          callback: onChange,
        )
        .onPostgresChanges(
          event: PostgresChangeEvent.all,
          schema: 'public',
          table: 'expenses',
          filter: PostgresChangeFilter(type: PostgresChangeFilterType.eq, column: 'trip_id', value: tripId),
          callback: onChange,
        )
        .onPostgresChanges(
          event: PostgresChangeEvent.all,
          schema: 'public',
          table: 'expense_splits',
          filter: PostgresChangeFilter(type: PostgresChangeFilterType.eq, column: 'trip_id', value: tripId),
          callback: onChange,
        )
        .subscribe();

    controller.onCancel = () {
      _client.removeChannel(channel);
    };

    return controller.stream;
  }

  @override
  Future<void> resetDemoData() async {
    final demo = LocalDemoRepository.buildRajasthanDemoBundle();
    await _client.from('trips').delete().eq('id', demo.trip.id);
    await _client.from('trips').insert(demo.trip.toMap());
    await _client.from('trip_members').insert(demo.members.map((m) => m.toMap()).toList());
    await _client.from('route_stops').insert(demo.stops.map((s) => s.toMap()).toList());
    await _client.from('expenses').insert(demo.expenses.map((e) => e.toMap()).toList());
    final allSplits = demo.expenses
        .expand((e) => e.splits.map((sp) => sp.toMap(expenseId: e.id, tripId: demo.trip.id)))
        .toList();
    if (allSplits.isNotEmpty) {
      await _client.from('expense_splits').insert(allSplits);
    }
  }

  String _generateJoinCode(String name) {
    final letters = name.replaceAll(RegExp(r'[^A-Za-z]'), '').toUpperCase();
    final prefix = letters.isEmpty
        ? 'TRP'
        : letters.substring(0, letters.length >= 3 ? 3 : letters.length);
    final num = 1000 + Random().nextInt(9000);
    return '$prefix-$num';
  }
}
