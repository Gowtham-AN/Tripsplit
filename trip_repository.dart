import '../models/expense.dart';
import '../models/member.dart';
import '../models/route_stop.dart';
import '../models/trip.dart';

class TripBundle {
  final Trip trip;
  final List<TripMember> members;
  final List<RouteStop> stops;
  final List<Expense> expenses;

  const TripBundle({
    required this.trip,
    required this.members,
    required this.stops,
    required this.expenses,
  });

  TripBundle copyWith({
    Trip? trip,
    List<TripMember>? members,
    List<RouteStop>? stops,
    List<Expense>? expenses,
  }) {
    return TripBundle(
      trip: trip ?? this.trip,
      members: members ?? this.members,
      stops: stops ?? this.stops,
      expenses: expenses ?? this.expenses,
    );
  }
}

abstract class TripRepository {
  bool get isCloudSynced;
  String get backendLabel;

  Future<List<Trip>> listTrips();
  Future<TripBundle?> loadTrip(String tripId);
  Future<TripBundle?> findTripByJoinCode(String joinCode);

  Future<TripBundle> createTrip({
    required String name,
    required String origin,
    required String destination,
    required DateTime startDate,
    required DateTime endDate,
    required String baseCurrency,
    required String creatorName,
    TravelMode initialMode = TravelMode.train,
  });

  Future<Trip> updateTrip(Trip trip);
  Future<Trip> updateTripStatus(String tripId, TripStatus status);

  Future<TripMember> addMember({
    required String tripId,
    required String name,
    MemberRole role = MemberRole.member,
    DateTime? joinedAt,
  });

  Future<TripMember> updateMember(TripMember member);

  Future<List<RouteStop>> saveStops(String tripId, List<RouteStop> stops);

  Future<Expense> upsertExpense(Expense expense);
  Future<void> deleteExpense(String tripId, String expenseId);

  Stream<void> watchTrip(String tripId);
  Future<void> resetDemoData();
}
