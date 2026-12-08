enum MemberRole {
  admin,
  member;

  bool get isAdmin => this == MemberRole.admin;

  String get label => isAdmin ? 'Trip Admin' : 'Member';

  static MemberRole fromString(String value) =>
      value == 'admin' ? MemberRole.admin : MemberRole.member;
}

class TripMember {
  final String id;
  final String tripId;
  final String name;
  final MemberRole role;
  final DateTime joinedAt;
  final DateTime? leftAt;
  final bool isActive;
  final String avatarColor;

  const TripMember({
    required this.id,
    required this.tripId,
    required this.name,
    required this.role,
    required this.joinedAt,
    this.leftAt,
    required this.isActive,
    required this.avatarColor,
  });

  String get initials {
    final parts = name.trim().split(RegExp(r'\s+')).where((p) => p.isNotEmpty).toList();
    if (parts.isEmpty) return '?';
    if (parts.length == 1) return parts.first.substring(0, parts.first.length >= 2 ? 2 : 1).toUpperCase();
    return (parts.first[0] + parts.last[0]).toUpperCase();
  }

  /// Checks whether this member is active on [expenseDate] under the late-joiner and early-leaver rules.
  /// Compares at date-day granularity if exact timestamp matches or uses full DateTime comparison:
  /// Specifically: a member joining on Day 3 at 10:00 is not eligible for Day 1 or Day 2 expenses,
  /// and IS eligible for Day 3+ expenses dated on or after their join date/time.
  /// If an expense is dated on the same calendar day as joinedAt with midnight time (00:00),
  /// we check whether expenseDate is on or after the join day (or exact timestamp when times are present).
  bool isEligibleAt(DateTime expenseDate) {
    final expDay = DateTime(expenseDate.year, expenseDate.month, expenseDate.day);
    final joinDay = DateTime(joinedAt.year, joinedAt.month, joinedAt.day);

    // Strictly before the calendar day they joined -> ineligible
    if (expDay.isBefore(joinDay)) return false;

    // Same calendar day: if both have explicit non-midnight times and expense is strictly before join time
    final expHasTime = expenseDate.hour != 0 || expenseDate.minute != 0 || expenseDate.second != 0;
    final joinHasTime = joinedAt.hour != 0 || joinedAt.minute != 0 || joinedAt.second != 0;
    if (expDay == joinDay && expHasTime && joinHasTime && expenseDate.isBefore(joinedAt)) {
      return false;
    }

    if (leftAt != null) {
      final leaveDay = DateTime(leftAt!.year, leftAt!.month, leftAt!.day);
      if (expDay.isAfter(leaveDay)) return false;

      final leaveHasTime = leftAt!.hour != 0 || leftAt!.minute != 0 || leftAt!.second != 0;
      if (expDay == leaveDay && expHasTime && leaveHasTime && expenseDate.isAfter(leftAt!)) {
        return false;
      }
    } else if (!isActive) {
      // Marked inactive without explicit leftAt timestamp
      return false;
    }

    return true;
  }

  TripMember copyWith({
    String? id,
    String? tripId,
    String? name,
    MemberRole? role,
    DateTime? joinedAt,
    DateTime? leftAt,
    bool clearLeftAt = false,
    bool? isActive,
    String? avatarColor,
  }) {
    return TripMember(
      id: id ?? this.id,
      tripId: tripId ?? this.tripId,
      name: name ?? this.name,
      role: role ?? this.role,
      joinedAt: joinedAt ?? this.joinedAt,
      leftAt: clearLeftAt ? null : (leftAt ?? this.leftAt),
      isActive: isActive ?? this.isActive,
      avatarColor: avatarColor ?? this.avatarColor,
    );
  }

  Map<String, dynamic> toMap() => {
        'id': id,
        'trip_id': tripId,
        'name': name,
        'role': role.name,
        'joined_at': joinedAt.toUtc().toIso8601String(),
        'left_at': leftAt?.toUtc().toIso8601String(),
        'is_active': isActive,
        'avatar_color': avatarColor,
      };

  factory TripMember.fromMap(Map<String, dynamic> map) => TripMember(
        id: map['id'] as String,
        tripId: map['trip_id'] as String,
        name: map['name'] as String,
        role: MemberRole.fromString((map['role'] as String?) ?? 'member'),
        joinedAt: DateTime.parse(map['joined_at'] as String).toLocal(),
        leftAt: map['left_at'] != null ? DateTime.parse(map['left_at'] as String).toLocal() : null,
        isActive: (map['is_active'] as bool?) ?? true,
        avatarColor: (map['avatar_color'] as String?) ?? '#C84B31',
      );
}
