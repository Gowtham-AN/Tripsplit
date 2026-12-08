import 'package:flutter/material.dart';

enum ExpenseCategory {
  stay,
  food,
  transport,
  activities,
  shopping,
  other;

  String get label {
    switch (this) {
      case ExpenseCategory.stay:
        return 'Stay';
      case ExpenseCategory.food:
        return 'Food';
      case ExpenseCategory.transport:
        return 'Transport';
      case ExpenseCategory.activities:
        return 'Activities';
      case ExpenseCategory.shopping:
        return 'Shopping';
      case ExpenseCategory.other:
        return 'Other';
    }
  }

  IconData get icon {
    switch (this) {
      case ExpenseCategory.stay:
        return Icons.hotel_outlined;
      case ExpenseCategory.food:
        return Icons.restaurant_outlined;
      case ExpenseCategory.transport:
        return Icons.commute_outlined;
      case ExpenseCategory.activities:
        return Icons.local_activity_outlined;
      case ExpenseCategory.shopping:
        return Icons.shopping_bag_outlined;
      case ExpenseCategory.other:
        return Icons.receipt_long_outlined;
    }
  }

  static ExpenseCategory fromString(String value) {
    return ExpenseCategory.values.firstWhere(
      (c) => c.name == value,
      orElse: () => ExpenseCategory.other,
    );
  }
}

enum SplitType {
  equal,
  exact;

  String get label => this == SplitType.equal ? 'Equal split' : 'Exact amounts';

  static SplitType fromString(String value) =>
      value == 'exact' ? SplitType.exact : SplitType.equal;
}

class ExpenseSplit {
  final String memberId;
  final int shareMinor;
  final bool isAdminOverride;

  const ExpenseSplit({
    required this.memberId,
    required this.shareMinor,
    this.isAdminOverride = false,
  });

  ExpenseSplit copyWith({
    String? memberId,
    int? shareMinor,
    bool? isAdminOverride,
  }) {
    return ExpenseSplit(
      memberId: memberId ?? this.memberId,
      shareMinor: shareMinor ?? this.shareMinor,
      isAdminOverride: isAdminOverride ?? this.isAdminOverride,
    );
  }

  Map<String, dynamic> toMap({required String expenseId, required String tripId}) => {
        'expense_id': expenseId,
        'trip_id': tripId,
        'member_id': memberId,
        'share_minor': shareMinor,
        'is_admin_override': isAdminOverride,
      };

  factory ExpenseSplit.fromMap(Map<String, dynamic> map) => ExpenseSplit(
        memberId: map['member_id'] as String,
        shareMinor: (map['share_minor'] as num).toInt(),
        isAdminOverride: (map['is_admin_override'] as bool?) ?? false,
      );
}

class Expense {
  final String id;
  final String tripId;
  final String title;
  final int amountMinor;
  final ExpenseCategory category;
  final DateTime expenseDate;
  final String paidByMemberId;
  final SplitType splitType;
  final bool isFixedCost;
  final String notes;
  final String? createdByMemberId;
  final List<ExpenseSplit> splits;

  const Expense({
    required this.id,
    required this.tripId,
    required this.title,
    required this.amountMinor,
    required this.category,
    required this.expenseDate,
    required this.paidByMemberId,
    required this.splitType,
    this.isFixedCost = false,
    this.notes = '',
    this.createdByMemberId,
    required this.splits,
  });

  bool get hasAdminOverride => splits.any((s) => s.isAdminOverride);

  int shareFor(String memberId) {
    for (final s in splits) {
      if (s.memberId == memberId) return s.shareMinor;
    }
    return 0;
  }

  Expense copyWith({
    String? id,
    String? tripId,
    String? title,
    int? amountMinor,
    ExpenseCategory? category,
    DateTime? expenseDate,
    String? paidByMemberId,
    SplitType? splitType,
    bool? isFixedCost,
    String? notes,
    String? createdByMemberId,
    List<ExpenseSplit>? splits,
  }) {
    return Expense(
      id: id ?? this.id,
      tripId: tripId ?? this.tripId,
      title: title ?? this.title,
      amountMinor: amountMinor ?? this.amountMinor,
      category: category ?? this.category,
      expenseDate: expenseDate ?? this.expenseDate,
      paidByMemberId: paidByMemberId ?? this.paidByMemberId,
      splitType: splitType ?? this.splitType,
      isFixedCost: isFixedCost ?? this.isFixedCost,
      notes: notes ?? this.notes,
      createdByMemberId: createdByMemberId ?? this.createdByMemberId,
      splits: splits ?? this.splits,
    );
  }

  Map<String, dynamic> toMap() => {
        'id': id,
        'trip_id': tripId,
        'title': title,
        'amount_minor': amountMinor,
        'category': category.name,
        'expense_date': expenseDate.toUtc().toIso8601String(),
        'paid_by_member_id': paidByMemberId,
        'split_type': splitType.name,
        'is_fixed_cost': isFixedCost,
        'notes': notes,
        'created_by_member_id': createdByMemberId,
      };

  factory Expense.fromMap(Map<String, dynamic> map, {List<ExpenseSplit> splits = const []}) => Expense(
        id: map['id'] as String,
        tripId: map['trip_id'] as String,
        title: map['title'] as String,
        amountMinor: (map['amount_minor'] as num).toInt(),
        category: ExpenseCategory.fromString((map['category'] as String?) ?? 'other'),
        expenseDate: DateTime.parse(map['expense_date'] as String).toLocal(),
        paidByMemberId: map['paid_by_member_id'] as String,
        splitType: SplitType.fromString((map['split_type'] as String?) ?? 'equal'),
        isFixedCost: (map['is_fixed_cost'] as bool?) ?? false,
        notes: (map['notes'] as String?) ?? '',
        createdByMemberId: map['created_by_member_id'] as String?,
        splits: splits,
      );
}
