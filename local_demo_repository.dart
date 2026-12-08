import 'dart:async';
import 'dart:convert';
import 'dart:math';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:uuid/uuid.dart';

import '../models/expense.dart';
import '../models/member.dart';
import '../models/route_stop.dart';
import '../models/trip.dart';
import 'destination_guide_service.dart';
import 'settlement_engine.dart';
import 'trip_repository.dart';

/// Local persistent repository backed by SharedPreferences (browser localStorage)
/// pre-loaded with the Rajasthan Trip demo scenario so evaluators can immediately
/// explore every core and extra feature without external setup.
class LocalDemoRepository implements TripRepository {
  static const String _storageKey = 'tripsplit_local_bundles_v1';
  static const List<String> _memberPalette = [
    '#C84B31',
    '#1E6F50',
    '#2B5B84',
    '#B47019',
    '#7B4B6A',
    '#4A5568',
  ];

  final _uuid = const Uuid();
  final Map<String, TripBundle> _cache = {};
  final Map<String, StreamController<void>> _watchers = {};
  bool _initialized = false;

  @override
  bool get isCloudSynced => false;

  @override
  String get backendLabel => 'Local Demo Ledger (Browser Storage)';

  Future<void> _ensureInitialized() async {
    if (_initialized) return;
    _initialized = true;
    try {
      final prefs = await SharedPreferences.getInstance();
      final raw = prefs.getString(_storageKey);
      if (raw != null && raw.isNotEmpty) {
        final list = jsonDecode(raw) as List<dynamic>;
        for (final item in list) {
          final bundle = _bundleFromJson(item as Map<String, dynamic>);
          _cache[bundle.trip.id] = bundle;
        }
      }
    } catch (_) {
      // Safe fallback in headless/unit test environments without SharedPreferences
    }
    if (_cache.isEmpty) {
      final demo = buildRajasthanDemoBundle();
      _cache[demo.trip.id] = demo;
      await _persist();
    }
  }

  Future<void> _persist() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final encoded = jsonEncode(_cache.values.map(_bundleToJson).toList());
      await prefs.setString(_storageKey, encoded);
    } catch (_) {
      // Ignore in test environments
    }
  }

  void _notify(String tripId) {
    _watchers[tripId]?.add(null);
  }

  @override
  Future<List<Trip>> listTrips() async {
    await _ensureInitialized();
    final trips = _cache.values.map((b) => b.trip).toList()
      ..sort((a, b) => b.updatedAt.compareTo(a.updatedAt));
    return trips;
  }

  @override
  Future<TripBundle?> loadTrip(String tripId) async {
    await _ensureInitialized();
    return _cache[tripId];
  }

  @override
  Future<TripBundle?> findTripByJoinCode(String joinCode) async {
    await _ensureInitialized();
    final clean = joinCode.trim().toUpperCase();
    for (final b in _cache.values) {
      if (b.trip.joinCode.toUpperCase() == clean) return b;
    }
    return null;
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
    await _ensureInitialized();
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

    final admin = TripMember(
      id: _uuid.v4(),
      tripId: tripId,
      name: creatorName.trim(),
      role: MemberRole.admin,
      joinedAt: startDate,
      isActive: true,
      avatarColor: _memberPalette[0],
    );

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

    final bundle = TripBundle(
      trip: trip,
      members: [admin],
      stops: stops,
      expenses: const [],
    );
    _cache[tripId] = bundle;
    await _persist();
    _notify(tripId);
    return bundle;
  }

  @override
  Future<Trip> updateTrip(Trip trip) async {
    await _ensureInitialized();
    final existing = _cache[trip.id];
    if (existing == null) throw StateError('Trip not found');
    final updated = trip.copyWith(
      version: existing.trip.version + 1,
      updatedAt: DateTime.now(),
    );
    _cache[trip.id] = existing.copyWith(trip: updated);
    await _persist();
    _notify(trip.id);
    return updated;
  }

  @override
  Future<Trip> updateTripStatus(String tripId, TripStatus status) async {
    await _ensureInitialized();
    final existing = _cache[tripId];
    if (existing == null) throw StateError('Trip not found');
    return updateTrip(existing.trip.copyWith(status: status));
  }

  @override
  Future<TripMember> addMember({
    required String tripId,
    required String name,
    MemberRole role = MemberRole.member,
    DateTime? joinedAt,
  }) async {
    await _ensureInitialized();
    final existing = _cache[tripId];
    if (existing == null) throw StateError('Trip not found');

    final color = _memberPalette[existing.members.length % _memberPalette.length];
    final member = TripMember(
      id: _uuid.v4(),
      tripId: tripId,
      name: name.trim(),
      role: role,
      joinedAt: joinedAt ?? DateTime.now(),
      isActive: true,
      avatarColor: color,
    );

    _cache[tripId] = existing.copyWith(
      trip: existing.trip.copyWith(
        version: existing.trip.version + 1,
        updatedAt: DateTime.now(),
      ),
      members: [...existing.members, member],
    );
    await _persist();
    _notify(tripId);
    return member;
  }

  @override
  Future<TripMember> updateMember(TripMember member) async {
    await _ensureInitialized();
    final existing = _cache[member.tripId];
    if (existing == null) throw StateError('Trip not found');

    final updatedMembers = existing.members
        .map((m) => m.id == member.id ? member : m)
        .toList();
    _cache[member.tripId] = existing.copyWith(
      trip: existing.trip.copyWith(
        version: existing.trip.version + 1,
        updatedAt: DateTime.now(),
      ),
      members: updatedMembers,
    );
    await _persist();
    _notify(member.tripId);
    return member;
  }

  @override
  Future<List<RouteStop>> saveStops(String tripId, List<RouteStop> stops) async {
    await _ensureInitialized();
    final existing = _cache[tripId];
    if (existing == null) throw StateError('Trip not found');

    final normalized = _normalizeStops(tripId, stops);
    final updatedTrip = existing.trip.copyWith(
      origin: normalized.isNotEmpty ? normalized.first.name : existing.trip.origin,
      destination: normalized.length > 1 ? normalized.last.name : existing.trip.destination,
      version: existing.trip.version + 1,
      updatedAt: DateTime.now(),
    );

    _cache[tripId] = existing.copyWith(trip: updatedTrip, stops: normalized);
    await _persist();
    _notify(tripId);
    return normalized;
  }

  @override
  Future<Expense> upsertExpense(Expense expense) async {
    await _ensureInitialized();
    final existing = _cache[expense.tripId];
    if (existing == null) throw StateError('Trip not found');

    final idx = existing.expenses.indexWhere((e) => e.id == expense.id);
    final updatedList = List<Expense>.from(existing.expenses);
    if (idx >= 0) {
      updatedList[idx] = expense;
    } else {
      updatedList.add(expense);
    }
    updatedList.sort((a, b) => b.expenseDate.compareTo(a.expenseDate));

    _cache[expense.tripId] = existing.copyWith(
      trip: existing.trip.copyWith(
        version: existing.trip.version + 1,
        updatedAt: DateTime.now(),
      ),
      expenses: updatedList,
    );
    await _persist();
    _notify(expense.tripId);
    return expense;
  }

  @override
  Future<void> deleteExpense(String tripId, String expenseId) async {
    await _ensureInitialized();
    final existing = _cache[tripId];
    if (existing == null) return;

    _cache[tripId] = existing.copyWith(
      trip: existing.trip.copyWith(
        version: existing.trip.version + 1,
        updatedAt: DateTime.now(),
      ),
      expenses: existing.expenses.where((e) => e.id != expenseId).toList(),
    );
    await _persist();
    _notify(tripId);
  }

  @override
  Stream<void> watchTrip(String tripId) {
    return _watchers
        .putIfAbsent(tripId, () => StreamController<void>.broadcast())
        .stream;
  }

  @override
  Future<void> resetDemoData() async {
    _cache.clear();
    final demo = buildRajasthanDemoBundle();
    _cache[demo.trip.id] = demo;
    await _persist();
    _notify(demo.trip.id);
  }

  List<RouteStop> _normalizeStops(String tripId, List<RouteStop> stops) {
    final result = <RouteStop>[];
    for (int i = 0; i < stops.length; i++) {
      final s = stops[i];
      final type = i == 0
          ? StopType.origin
          : (i == stops.length - 1 ? StopType.destination : StopType.stop);
      final mode = i == 0 ? null : (s.travelModeFromPrev ?? TravelMode.car);
      final guide = DestinationGuideService.getInsight(s.name);
      result.add(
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
    return result;
  }

  String _generateJoinCode(String name) {
    final letters = name.replaceAll(RegExp(r'[^A-Za-z]'), '').toUpperCase();
    final prefix = letters.isEmpty
        ? 'TRP'
        : letters.substring(0, letters.length >= 3 ? 3 : letters.length);
    final num = 1000 + Random().nextInt(9000);
    return '$prefix-$num';
  }

  /// Pre-filled Rajasthan Trip matching Section 9 of the TripSplit Problem Statement.
  static TripBundle buildRajasthanDemoBundle() {
    const tripId = '11111111-1111-4111-8111-111111111111';
    final day1 = DateTime(2026, 12, 1, 8, 0);
    final day2 = DateTime(2026, 12, 2, 20, 0);
    final day3 = DateTime(2026, 12, 3, 12, 0);
    final day4 = DateTime(2026, 12, 4, 9, 30);
    final day5 = DateTime(2026, 12, 5, 16, 0);
    final day6 = DateTime(2026, 12, 6, 19, 0);

    final trip = Trip(
      id: tripId,
      name: 'Rajasthan Trip',
      origin: 'Delhi',
      destination: 'Udaipur',
      startDate: day1,
      endDate: day6,
      baseCurrency: 'INR',
      joinCode: 'RAJ-2026',
      status: TripStatus.active,
      version: 7,
      createdAt: day1,
      updatedAt: day5,
    );

    const amanId = '22222222-2222-4222-8222-222222222201';
    const riyaId = '22222222-2222-4222-8222-222222222202';
    const karanId = '22222222-2222-4222-8222-222222222203';
    const nehaId = '22222222-2222-4222-8222-222222222204';

    final members = [
      TripMember(
        id: amanId,
        tripId: tripId,
        name: 'Aman',
        role: MemberRole.admin,
        joinedAt: day1,
        isActive: true,
        avatarColor: '#C84B31',
      ),
      TripMember(
        id: riyaId,
        tripId: tripId,
        name: 'Riya',
        role: MemberRole.member,
        joinedAt: day1,
        isActive: true,
        avatarColor: '#1E6F50',
      ),
      TripMember(
        id: karanId,
        tripId: tripId,
        name: 'Karan',
        role: MemberRole.member,
        joinedAt: day1,
        isActive: true,
        avatarColor: '#2B5B84',
      ),
      TripMember(
        id: nehaId,
        tripId: tripId,
        name: 'Neha',
        role: MemberRole.member,
        joinedAt: day4,
        isActive: true,
        avatarColor: '#B47019',
      ),
    ];

    final stops = [
      RouteStop(
        id: '33333333-3333-4333-8333-333333333301',
        tripId: tripId,
        orderIndex: 0,
        name: 'Delhi',
        stopType: StopType.origin,
        departureAt: DateTime(2026, 12, 1, 7, 15),
        notes: 'Meet at New Delhi Station Gate 1 for morning Shatabdi.',
        latitude: 28.6139,
        longitude: 77.2090,
      ),
      RouteStop(
        id: '33333333-3333-4333-8333-333333333302',
        tripId: tripId,
        orderIndex: 1,
        name: 'Jaipur',
        stopType: StopType.stop,
        travelModeFromPrev: TravelMode.train,
        arrivalAt: DateTime(2026, 12, 1, 12, 15),
        departureAt: DateTime(2026, 12, 3, 9, 0),
        durationHours: 45,
        notes: 'Check into Heritage Haveli. Cover Amber Fort & Hawa Mahal.',
        latitude: 26.9124,
        longitude: 75.7873,
      ),
      RouteStop(
        id: '33333333-3333-4333-8333-333333333303',
        tripId: tripId,
        orderIndex: 2,
        name: 'Ajmer',
        stopType: StopType.stop,
        travelModeFromPrev: TravelMode.car,
        arrivalAt: DateTime(2026, 12, 3, 11, 30),
        departureAt: DateTime(2026, 12, 3, 15, 0),
        durationHours: 3,
        notes: 'Added mid-trip on Day 3 between Jaipur and Pushkar.',
        latitude: 26.4499,
        longitude: 74.6399,
      ),
      RouteStop(
        id: '33333333-3333-4333-8333-333333333304',
        tripId: tripId,
        orderIndex: 3,
        name: 'Pushkar',
        stopType: StopType.stop,
        travelModeFromPrev: TravelMode.car,
        arrivalAt: DateTime(2026, 12, 3, 15, 45),
        departureAt: DateTime(2026, 12, 5, 8, 30),
        durationHours: 41,
        notes: 'Neha joins on Day 4 morning! Sunset at Savitri Hill.',
        latitude: 26.4897,
        longitude: 74.5511,
      ),
      RouteStop(
        id: '33333333-3333-4333-8333-333333333305',
        tripId: tripId,
        orderIndex: 4,
        name: 'Udaipur',
        stopType: StopType.destination,
        travelModeFromPrev: TravelMode.bus,
        arrivalAt: DateTime(2026, 12, 5, 15, 30),
        departureAt: DateTime(2026, 12, 6, 19, 0),
        durationHours: 27,
        notes: 'Lake Pichola sunset boat ride and City Palace farewell dinner.',
        latitude: 24.5854,
        longitude: 73.7125,
      ),
    ];

    final expenses = [
      Expense(
        id: '44444444-4444-4444-8444-444444444401',
        tripId: tripId,
        title: 'Jaipur Hotel Booking (Advance)',
        amountMinor: 900000, // ₹9,000.00
        category: ExpenseCategory.stay,
        expenseDate: day1,
        paidByMemberId: amanId,
        splitType: SplitType.equal,
        isFixedCost: true,
        notes: 'Pre-booked 2-night heritage stay for the initial trio.',
        createdByMemberId: amanId,
        splits: SettlementEngine.buildEqualSplits(
          amountMinor: 900000,
          memberIds: [amanId, riyaId, karanId],
        ),
      ),
      Expense(
        id: '44444444-4444-4444-8444-444444444402',
        tripId: tripId,
        title: 'Delhi → Jaipur Shatabdi Tickets',
        amountMinor: 270000, // ₹2,700.00
        category: ExpenseCategory.transport,
        expenseDate: day1,
        paidByMemberId: amanId,
        splitType: SplitType.equal,
        isFixedCost: true,
        notes: 'Confirmed chair car seats.',
        createdByMemberId: amanId,
        splits: SettlementEngine.buildEqualSplits(
          amountMinor: 270000,
          memberIds: [amanId, riyaId, karanId],
        ),
      ),
      Expense(
        id: '44444444-4444-4444-8444-444444444403',
        tripId: tripId,
        title: 'Dinner in Jaipur',
        amountMinor: 240000, // ₹2,400.00
        category: ExpenseCategory.food,
        expenseDate: day2,
        paidByMemberId: riyaId,
        splitType: SplitType.equal,
        isFixedCost: false,
        notes: 'Rajasthani thali & lassi at MI Road.',
        createdByMemberId: riyaId,
        splits: SettlementEngine.buildEqualSplits(
          amountMinor: 240000,
          memberIds: [amanId, riyaId, karanId],
        ),
      ),
      Expense(
        id: '44444444-4444-4444-8444-444444444404',
        tripId: tripId,
        title: 'Jaipur → Ajmer → Pushkar Cab',
        amountMinor: 330000, // ₹3,300.00
        category: ExpenseCategory.transport,
        expenseDate: day3,
        paidByMemberId: karanId,
        splitType: SplitType.equal,
        isFixedCost: false,
        notes: 'Full-day Innova with Ajmer detour.',
        createdByMemberId: karanId,
        splits: SettlementEngine.buildEqualSplits(
          amountMinor: 330000,
          memberIds: [amanId, riyaId, karanId],
        ),
      ),
      Expense(
        id: '44444444-4444-4444-8444-444444444405',
        tripId: tripId,
        title: 'Pushkar Scooter Rental',
        amountMinor: 120000, // ₹1,200.00
        category: ExpenseCategory.transport,
        expenseDate: DateTime(2026, 12, 4, 14, 0),
        paidByMemberId: karanId,
        splitType: SplitType.equal,
        isFixedCost: false,
        notes: 'Two Activas for the four of us after Neha joined.',
        createdByMemberId: karanId,
        splits: SettlementEngine.buildEqualSplits(
          amountMinor: 120000,
          memberIds: [amanId, riyaId, karanId, nehaId],
        ),
      ),
      Expense(
        id: '44444444-4444-4444-8444-444444444406',
        tripId: tripId,
        title: 'Pushkar Ghat Cafe & Rooftop Dinner',
        amountMinor: 200000, // ₹2,000.00
        category: ExpenseCategory.food,
        expenseDate: DateTime(2026, 12, 4, 20, 30),
        paidByMemberId: nehaId,
        splitType: SplitType.equal,
        isFixedCost: false,
        notes: 'Wood-fired pizza and rose shakes.',
        createdByMemberId: nehaId,
        splits: SettlementEngine.buildEqualSplits(
          amountMinor: 200000,
          memberIds: [amanId, riyaId, karanId, nehaId],
        ),
      ),
      Expense(
        id: '44444444-4444-4444-8444-444444444407',
        tripId: tripId,
        title: 'Lake Pichola Boat & City Palace Entry',
        amountMinor: 320000, // ₹3,200.00
        category: ExpenseCategory.activities,
        expenseDate: day5,
        paidByMemberId: riyaId,
        splitType: SplitType.equal,
        isFixedCost: false,
        notes: 'All four tickets at Udaipur.',
        createdByMemberId: riyaId,
        splits: SettlementEngine.buildEqualSplits(
          amountMinor: 320000,
          memberIds: [amanId, riyaId, karanId, nehaId],
        ),
      ),
    ]..sort((a, b) => b.expenseDate.compareTo(a.expenseDate));

    return TripBundle(
      trip: trip,
      members: members,
      stops: stops,
      expenses: expenses,
    );
  }

  Map<String, dynamic> _bundleToJson(TripBundle b) => {
        'trip': b.trip.toMap(),
        'members': b.members.map((m) => m.toMap()).toList(),
        'stops': b.stops.map((s) => s.toMap()).toList(),
        'expenses': b.expenses
            .map((e) => {
                  ...e.toMap(),
                  'splits': e.splits
                      .map((sp) => sp.toMap(expenseId: e.id, tripId: b.trip.id))
                      .toList(),
                })
            .toList(),
      };

  TripBundle _bundleFromJson(Map<String, dynamic> map) {
    final trip = Trip.fromMap(map['trip'] as Map<String, dynamic>);
    final members = (map['members'] as List<dynamic>)
        .map((m) => TripMember.fromMap(m as Map<String, dynamic>))
        .toList();
    final stops = (map['stops'] as List<dynamic>)
        .map((s) => RouteStop.fromMap(s as Map<String, dynamic>))
        .toList()
      ..sort((a, b) => a.orderIndex.compareTo(b.orderIndex));
    final expenses = (map['expenses'] as List<dynamic>).map((raw) {
      final em = raw as Map<String, dynamic>;
      final splits = ((em['splits'] as List<dynamic>?) ?? [])
          .map((sp) => ExpenseSplit.fromMap(sp as Map<String, dynamic>))
          .toList();
      return Expense.fromMap(em, splits: splits);
    }).toList()
      ..sort((a, b) => b.expenseDate.compareTo(a.expenseDate));

    return TripBundle(
      trip: trip,
      members: members,
      stops: stops,
      expenses: expenses,
    );
  }
}
