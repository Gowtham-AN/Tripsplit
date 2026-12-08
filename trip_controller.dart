import 'dart:async';
import 'package:flutter/foundation.dart';
import 'package:uuid/uuid.dart';

import '../models/expense.dart';
import '../models/member.dart';
import '../models/route_stop.dart';
import '../models/settlement.dart';
import '../models/trip.dart';
import '../services/settlement_engine.dart';
import '../services/trip_repository.dart';

class TripController extends ChangeNotifier {
  final TripRepository repository;
  final _uuid = const Uuid();

  List<Trip> _trips = [];
  TripBundle? _activeBundle;
  String? _actingMemberId;
  bool _isLoading = false;
  bool _isSyncing = false;
  String? _errorMessage;
  DateTime? _lastSyncedAt;
  StreamSubscription<void>? _watchSub;
  Timer? _debounceRefresh;

  TripController(this.repository);

  List<Trip> get trips => _trips;
  TripBundle? get activeBundle => _activeBundle;
  Trip? get trip => _activeBundle?.trip;
  List<TripMember> get members => _activeBundle?.members ?? const [];
  List<RouteStop> get stops => _activeBundle?.stops ?? const [];
  List<Expense> get expenses => _activeBundle?.expenses ?? const [];
  bool get isLoading => _isLoading;
  bool get isSyncing => _isSyncing;
  String? get errorMessage => _errorMessage;
  DateTime? get lastSyncedAt => _lastSyncedAt;
  bool get isCloudSynced => repository.isCloudSynced;
  String get backendLabel => repository.backendLabel;

  TripMember? get actingMember {
    if (members.isEmpty) return null;
    if (_actingMemberId != null) {
      for (final m in members) {
        if (m.id == _actingMemberId) return m;
      }
    }
    return members.firstWhere(
      (m) => m.role.isAdmin,
      orElse: () => members.first,
    );
  }

  bool get isActingAdmin => actingMember?.role.isAdmin ?? false;

  TripAnalytics? get analytics {
    final b = _activeBundle;
    if (b == null) return null;
    return SettlementEngine.computeAnalytics(
      trip: b.trip,
      members: b.members,
      expenses: b.expenses,
    );
  }

  void setActingMember(String memberId) {
    _actingMemberId = memberId;
    notifyListeners();
  }

  void clearError() {
    _errorMessage = null;
    notifyListeners();
  }

  Future<void> initialize({String? initialJoinCode, String? initialTripId}) async {
    _isLoading = true;
    _errorMessage = null;
    notifyListeners();

    try {
      _trips = await repository.listTrips();

      if (initialJoinCode != null && initialJoinCode.trim().isNotEmpty) {
        final joined = await repository.findTripByJoinCode(initialJoinCode);
        if (joined != null) {
          await openTrip(joined.trip.id);
          return;
        }
      }

      if (initialTripId != null && initialTripId.trim().isNotEmpty) {
        final found = await repository.loadTrip(initialTripId);
        if (found != null) {
          await openTrip(found.trip.id);
          return;
        }
      }
    } catch (e) {
      _errorMessage = 'Could not load trips: $e';
    } finally {
      _isLoading = false;
      notifyListeners();
    }
  }

  Future<void> openTrip(String tripId) async {
    _isLoading = true;
    _errorMessage = null;
    notifyListeners();

    try {
      final bundle = await repository.loadTrip(tripId);
      if (bundle == null) {
        _errorMessage = 'Trip not found.';
      } else {
        _activeBundle = bundle;
        _lastSyncedAt = DateTime.now();
        _actingMemberId ??= bundle.members
            .firstWhere((m) => m.role.isAdmin, orElse: () => bundle.members.first)
            .id;
        _subscribeWatch(tripId);
      }
    } catch (e) {
      _errorMessage = 'Failed to open trip: $e';
    } finally {
      _isLoading = false;
      notifyListeners();
    }
  }

  void closeWorkspaceToHome() {
    _watchSub?.cancel();
    _watchSub = null;
    _activeBundle = null;
    _actingMemberId = null;
    notifyListeners();
  }

  Future<void> refreshActiveTrip({bool silent = false}) async {
    final currentId = _activeBundle?.trip.id;
    if (currentId == null) return;
    if (!silent) {
      _isSyncing = true;
      notifyListeners();
    }
    try {
      final fresh = await repository.loadTrip(currentId);
      if (fresh != null) {
        _activeBundle = fresh;
        _lastSyncedAt = DateTime.now();
        _trips = await repository.listTrips();
      }
    } catch (e) {
      _errorMessage = 'Sync failed: $e';
    } finally {
      _isSyncing = false;
      notifyListeners();
    }
  }

  Future<TripBundle?> createTrip({
    required String name,
    required String origin,
    required String destination,
    required DateTime startDate,
    required DateTime endDate,
    required String baseCurrency,
    required String creatorName,
    TravelMode initialMode = TravelMode.train,
  }) async {
    _isLoading = true;
    _errorMessage = null;
    notifyListeners();
    try {
      final bundle = await repository.createTrip(
        name: name,
        origin: origin,
        destination: destination,
        startDate: startDate,
        endDate: endDate,
        baseCurrency: baseCurrency,
        creatorName: creatorName,
        initialMode: initialMode,
      );
      _activeBundle = bundle;
      _actingMemberId = bundle.members.first.id;
      _lastSyncedAt = DateTime.now();
      _trips = await repository.listTrips();
      _subscribeWatch(bundle.trip.id);
      return bundle;
    } catch (e) {
      _errorMessage = 'Could not create trip: $e';
      return null;
    } finally {
      _isLoading = false;
      notifyListeners();
    }
  }

  Future<TripMember?> joinTripByCode({
    required String joinCode,
    required String memberName,
    DateTime? joinedAt,
  }) async {
    _isLoading = true;
    _errorMessage = null;
    notifyListeners();
    try {
      final bundle = await repository.findTripByJoinCode(joinCode);
      if (bundle == null) {
        _errorMessage = 'No trip found for join code "${joinCode.trim().toUpperCase()}".';
        return null;
      }

      // If a member with same name already exists and is active, reuse & switch persona
      final normalized = memberName.trim().toLowerCase();
      for (final existing in bundle.members) {
        if (existing.name.trim().toLowerCase() == normalized) {
          _activeBundle = bundle;
          _actingMemberId = existing.id;
          _trips = await repository.listTrips();
          _subscribeWatch(bundle.trip.id);
          return existing;
        }
      }

      final created = await repository.addMember(
        tripId: bundle.trip.id,
        name: memberName,
        role: MemberRole.member,
        joinedAt: joinedAt ?? DateTime.now(),
      );
      await openTrip(bundle.trip.id);
      _actingMemberId = created.id;
      return created;
    } catch (e) {
      _errorMessage = 'Failed to join trip: $e';
      return null;
    } finally {
      _isLoading = false;
      notifyListeners();
    }
  }

  Future<void> addMember({
    required String name,
    MemberRole role = MemberRole.member,
    DateTime? joinedAt,
  }) async {
    final t = trip;
    if (t == null) return;
    await _runSyncOp(() async {
      await repository.addMember(
        tripId: t.id,
        name: name,
        role: role,
        joinedAt: joinedAt ?? DateTime.now(),
      );
      await refreshActiveTrip(silent: true);
    });
  }

  Future<void> updateMember(TripMember member) async {
    await _runSyncOp(() async {
      await repository.updateMember(member);
      await refreshActiveTrip(silent: true);
    });
  }

  Future<void> toggleTripStatus(TripStatus newStatus) async {
    final t = trip;
    if (t == null) return;
    await _runSyncOp(() async {
      await repository.updateTripStatus(t.id, newStatus);
      await refreshActiveTrip(silent: true);
    });
  }

  Future<void> insertStopAt(int index, RouteStop stop) async {
    final t = trip;
    if (t == null) return;
    final updated = List<RouteStop>.from(stops);
    final clamped = index.clamp(0, updated.length);
    updated.insert(clamped, stop);
    await saveStops(updated);
  }

  Future<void> saveStops(List<RouteStop> updatedStops) async {
    final t = trip;
    if (t == null) return;
    await _runSyncOp(() async {
      await repository.saveStops(t.id, updatedStops);
      await refreshActiveTrip(silent: true);
    });
  }

  Future<void> saveExpense({
    String? existingId,
    required String title,
    required int amountMinor,
    required ExpenseCategory category,
    required DateTime expenseDate,
    required String paidByMemberId,
    required SplitType splitType,
    required bool isFixedCost,
    required String notes,
    required List<ExpenseSplit> splits,
  }) async {
    final t = trip;
    if (t == null) return;
    final expense = Expense(
      id: existingId ?? _uuid.v4(),
      tripId: t.id,
      title: title.trim(),
      amountMinor: amountMinor,
      category: category,
      expenseDate: expenseDate,
      paidByMemberId: paidByMemberId,
      splitType: splitType,
      isFixedCost: isFixedCost,
      notes: notes.trim(),
      createdByMemberId: actingMember?.id,
      splits: splits,
    );
    await _runSyncOp(() async {
      await repository.upsertExpense(expense);
      await refreshActiveTrip(silent: true);
    });
  }

  Future<void> deleteExpense(String expenseId) async {
    final t = trip;
    if (t == null) return;
    await _runSyncOp(() async {
      await repository.deleteExpense(t.id, expenseId);
      await refreshActiveTrip(silent: true);
    });
  }

  Future<void> resetDemoData() async {
    _isLoading = true;
    notifyListeners();
    try {
      await repository.resetDemoData();
      _trips = await repository.listTrips();
      if (_trips.isNotEmpty) {
        await openTrip(_trips.first.id);
      }
    } catch (e) {
      _errorMessage = 'Reset failed: $e';
    } finally {
      _isLoading = false;
      notifyListeners();
    }
  }

  Future<void> _runSyncOp(Future<void> Function() op) async {
    _isSyncing = true;
    _errorMessage = null;
    notifyListeners();
    try {
      await op();
      _lastSyncedAt = DateTime.now();
    } catch (e) {
      _errorMessage = e.toString();
    } finally {
      _isSyncing = false;
      notifyListeners();
    }
  }

  void _subscribeWatch(String tripId) {
    _watchSub?.cancel();
    _watchSub = repository.watchTrip(tripId).listen((_) {
      _debounceRefresh?.cancel();
      _debounceRefresh = Timer(const Duration(milliseconds: 250), () {
        refreshActiveTrip(silent: true);
      });
    });
  }

  @override
  void dispose() {
    _watchSub?.cancel();
    _debounceRefresh?.cancel();
    super.dispose();
  }
}
