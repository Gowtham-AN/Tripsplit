import 'package:flutter/material.dart';

enum StopType {
  origin,
  stop,
  destination;

  String get label {
    switch (this) {
      case StopType.origin:
        return 'Origin';
      case StopType.stop:
        return 'Stop';
      case StopType.destination:
        return 'Destination';
    }
  }

  static StopType fromString(String value) {
    switch (value) {
      case 'origin':
        return StopType.origin;
      case 'destination':
        return StopType.destination;
      default:
        return StopType.stop;
    }
  }
}

enum TravelMode {
  car,
  bus,
  train,
  flight,
  bike,
  walking;

  String get label {
    switch (this) {
      case TravelMode.car:
        return 'Car / Cab';
      case TravelMode.bus:
        return 'Bus';
      case TravelMode.train:
        return 'Train';
      case TravelMode.flight:
        return 'Flight';
      case TravelMode.bike:
        return 'Bike / 2-Wheeler';
      case TravelMode.walking:
        return 'Walking';
    }
  }

  IconData get icon {
    switch (this) {
      case TravelMode.car:
        return Icons.local_taxi_outlined;
      case TravelMode.bus:
        return Icons.directions_bus_outlined;
      case TravelMode.train:
        return Icons.train_outlined;
      case TravelMode.flight:
        return Icons.flight_outlined;
      case TravelMode.bike:
        return Icons.two_wheeler_outlined;
      case TravelMode.walking:
        return Icons.directions_walk_outlined;
    }
  }

  static TravelMode fromString(String value) {
    return TravelMode.values.firstWhere(
      (m) => m.name == value,
      orElse: () => TravelMode.car,
    );
  }
}

class RouteStop {
  final String id;
  final String tripId;
  final int orderIndex;
  final String name;
  final StopType stopType;
  final TravelMode? travelModeFromPrev;
  final DateTime? arrivalAt;
  final DateTime? departureAt;
  final int? durationHours;
  final String notes;
  final double? latitude;
  final double? longitude;

  const RouteStop({
    required this.id,
    required this.tripId,
    required this.orderIndex,
    required this.name,
    required this.stopType,
    this.travelModeFromPrev,
    this.arrivalAt,
    this.departureAt,
    this.durationHours,
    this.notes = '',
    this.latitude,
    this.longitude,
  });

  int? get computedDurationHours {
    if (durationHours != null) return durationHours;
    if (arrivalAt != null && departureAt != null) {
      final hrs = departureAt!.difference(arrivalAt!).inHours;
      return hrs >= 0 ? hrs : null;
    }
    return null;
  }

  RouteStop copyWith({
    String? id,
    String? tripId,
    int? orderIndex,
    String? name,
    StopType? stopType,
    TravelMode? travelModeFromPrev,
    bool clearTravelMode = false,
    DateTime? arrivalAt,
    bool clearArrival = false,
    DateTime? departureAt,
    bool clearDeparture = false,
    int? durationHours,
    bool clearDuration = false,
    String? notes,
    double? latitude,
    double? longitude,
  }) {
    return RouteStop(
      id: id ?? this.id,
      tripId: tripId ?? this.tripId,
      orderIndex: orderIndex ?? this.orderIndex,
      name: name ?? this.name,
      stopType: stopType ?? this.stopType,
      travelModeFromPrev: clearTravelMode ? null : (travelModeFromPrev ?? this.travelModeFromPrev),
      arrivalAt: clearArrival ? null : (arrivalAt ?? this.arrivalAt),
      departureAt: clearDeparture ? null : (departureAt ?? this.departureAt),
      durationHours: clearDuration ? null : (durationHours ?? this.durationHours),
      notes: notes ?? this.notes,
      latitude: latitude ?? this.latitude,
      longitude: longitude ?? this.longitude,
    );
  }

  Map<String, dynamic> toMap() => {
        'id': id,
        'trip_id': tripId,
        'order_index': orderIndex,
        'name': name,
        'stop_type': stopType.name,
        'travel_mode_from_prev': travelModeFromPrev?.name,
        'arrival_at': arrivalAt?.toUtc().toIso8601String(),
        'departure_at': departureAt?.toUtc().toIso8601String(),
        'duration_hours': durationHours,
        'notes': notes,
        'latitude': latitude,
        'longitude': longitude,
      };

  factory RouteStop.fromMap(Map<String, dynamic> map) => RouteStop(
        id: map['id'] as String,
        tripId: map['trip_id'] as String,
        orderIndex: (map['order_index'] as num).toInt(),
        name: map['name'] as String,
        stopType: StopType.fromString((map['stop_type'] as String?) ?? 'stop'),
        travelModeFromPrev: map['travel_mode_from_prev'] != null
            ? TravelMode.fromString(map['travel_mode_from_prev'] as String)
            : null,
        arrivalAt: map['arrival_at'] != null ? DateTime.parse(map['arrival_at'] as String).toLocal() : null,
        departureAt: map['departure_at'] != null ? DateTime.parse(map['departure_at'] as String).toLocal() : null,
        durationHours: (map['duration_hours'] as num?)?.toInt(),
        notes: (map['notes'] as String?) ?? '',
        latitude: (map['latitude'] as num?)?.toDouble(),
        longitude: (map['longitude'] as num?)?.toDouble(),
      );
}
