enum TripStatus {
  active,
  closed;

  static TripStatus fromString(String value) =>
      value == 'closed' ? TripStatus.closed : TripStatus.active;
}

class Trip {
  final String id;
  final String name;
  final String origin;
  final String destination;
  final DateTime startDate;
  final DateTime endDate;
  final String baseCurrency;
  final String joinCode;
  final TripStatus status;
  final int version;
  final DateTime createdAt;
  final DateTime updatedAt;

  const Trip({
    required this.id,
    required this.name,
    required this.origin,
    required this.destination,
    required this.startDate,
    required this.endDate,
    required this.baseCurrency,
    required this.joinCode,
    required this.status,
    required this.version,
    required this.createdAt,
    required this.updatedAt,
  });

  bool get isClosed => status == TripStatus.closed;

  Trip copyWith({
    String? id,
    String? name,
    String? origin,
    String? destination,
    DateTime? startDate,
    DateTime? endDate,
    String? baseCurrency,
    String? joinCode,
    TripStatus? status,
    int? version,
    DateTime? createdAt,
    DateTime? updatedAt,
  }) {
    return Trip(
      id: id ?? this.id,
      name: name ?? this.name,
      origin: origin ?? this.origin,
      destination: destination ?? this.destination,
      startDate: startDate ?? this.startDate,
      endDate: endDate ?? this.endDate,
      baseCurrency: baseCurrency ?? this.baseCurrency,
      joinCode: joinCode ?? this.joinCode,
      status: status ?? this.status,
      version: version ?? this.version,
      createdAt: createdAt ?? this.createdAt,
      updatedAt: updatedAt ?? this.updatedAt,
    );
  }

  Map<String, dynamic> toMap() => {
        'id': id,
        'name': name,
        'origin': origin,
        'destination': destination,
        'start_date': startDate.toUtc().toIso8601String(),
        'end_date': endDate.toUtc().toIso8601String(),
        'base_currency': baseCurrency,
        'join_code': joinCode,
        'status': status.name,
        'version': version,
        'created_at': createdAt.toUtc().toIso8601String(),
        'updated_at': updatedAt.toUtc().toIso8601String(),
      };

  factory Trip.fromMap(Map<String, dynamic> map) => Trip(
        id: map['id'] as String,
        name: map['name'] as String,
        origin: map['origin'] as String,
        destination: map['destination'] as String,
        startDate: DateTime.parse(map['start_date'] as String).toLocal(),
        endDate: DateTime.parse(map['end_date'] as String).toLocal(),
        baseCurrency: (map['base_currency'] as String?) ?? 'INR',
        joinCode: map['join_code'] as String,
        status: TripStatus.fromString((map['status'] as String?) ?? 'active'),
        version: (map['version'] as num?)?.toInt() ?? 1,
        createdAt: DateTime.parse(map['created_at'] as String).toLocal(),
        updatedAt: DateTime.parse(map['updated_at'] as String).toLocal(),
      );
}
