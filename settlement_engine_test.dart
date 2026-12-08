import 'package:flutter_test/flutter_test.dart';
import 'package:tripsplit/core/utils/currency_utils.dart';
import 'package:tripsplit/models/expense.dart';
import 'package:tripsplit/models/member.dart';
import 'package:tripsplit/models/route_stop.dart';
import 'package:tripsplit/models/settlement.dart';
import 'package:tripsplit/models/trip.dart';
import 'package:tripsplit/services/local_demo_repository.dart';
import 'package:tripsplit/services/settlement_engine.dart';

void main() {
  group('Section 5 Edge Cases & Deterministic Settlement Engine', () {
    final day1 = DateTime(2026, 12, 1, 9, 0);
    final day2 = DateTime(2026, 12, 2, 18, 0);
    final day3 = DateTime(2026, 12, 3, 10, 0);
    final day4 = DateTime(2026, 12, 4, 14, 0);
    final day5 = DateTime(2026, 12, 5, 16, 0);

    final trip = Trip(
      id: 't1',
      name: 'Test Trip',
      origin: 'Delhi',
      destination: 'Udaipur',
      startDate: day1,
      endDate: day5,
      baseCurrency: 'INR',
      joinCode: 'TST-1001',
      status: TripStatus.active,
      version: 1,
      createdAt: day1,
      updatedAt: day1,
    );

    test('1. Late joiner is not charged for earlier expenses unless Admin overrides', () {
      final aman = TripMember(
        id: 'm1',
        tripId: 't1',
        name: 'Aman',
        role: MemberRole.admin,
        joinedAt: day1,
        isActive: true,
        avatarColor: '#C84B31',
      );
      final neha = TripMember(
        id: 'm2',
        tripId: 't1',
        name: 'Neha',
        role: MemberRole.member,
        joinedAt: day3,
        isActive: true,
        avatarColor: '#1E6F50',
      );

      expect(neha.isEligibleAt(day1), isFalse);
      expect(neha.isEligibleAt(day2), isFalse);
      expect(neha.isEligibleAt(day3), isTrue);
      expect(neha.isEligibleAt(day4), isTrue);

      final day2Eligible = SettlementEngine.eligibleMembersAt([aman, neha], day2);
      expect(day2Eligible.map((m) => m.id), ['m1']);
    });

    test('2. Early leaver is not charged for expenses after exit', () {
      final karan = TripMember(
        id: 'm3',
        tripId: 't1',
        name: 'Karan',
        role: MemberRole.member,
        joinedAt: day1,
        leftAt: day3,
        isActive: false,
        avatarColor: '#2B5B84',
      );

      expect(karan.isEligibleAt(day1), isTrue);
      expect(karan.isEligibleAt(day2), isTrue);
      expect(karan.isEligibleAt(day4), isFalse);
      expect(karan.isEligibleAt(day5), isFalse);
    });

    test('3 & 4. Expense split among subset and payer included in split', () {
      final m1 = TripMember(
        id: 'a', tripId: 't1', name: 'Aman', role: MemberRole.admin, joinedAt: day1, isActive: true, avatarColor: '#111111',
      );
      final m2 = TripMember(
        id: 'b', tripId: 't1', name: 'Riya', role: MemberRole.member, joinedAt: day1, isActive: true, avatarColor: '#222222',
      );
      final m3 = TripMember(
        id: 'c', tripId: 't1', name: 'Karan', role: MemberRole.member, joinedAt: day1, isActive: true, avatarColor: '#333333',
      );

      final exp = Expense(
        id: 'e1',
        tripId: 't1',
        title: 'Cab',
        amountMinor: 100000, // ₹1000
        category: ExpenseCategory.transport,
        expenseDate: day1,
        paidByMemberId: 'a',
        splitType: SplitType.equal,
        splits: SettlementEngine.buildEqualSplits(amountMinor: 100000, memberIds: ['a', 'b']),
      );

      final analytics = SettlementEngine.computeAnalytics(
        trip: trip,
        members: [m1, m2, m3],
        expenses: [exp],
      );

      final balA = analytics.memberBalances.firstWhere((x) => x.memberId == 'a');
      final balB = analytics.memberBalances.firstWhere((x) => x.memberId == 'b');
      final balC = analytics.memberBalances.firstWhere((x) => x.memberId == 'c');

      expect(balA.netMinor, 50000); // paid 1000, consumed 500 -> owed 500
      expect(balB.netMinor, -50000); // owes 500
      expect(balC.netMinor, 0); // unaffected
      expect(analytics.transfers.length, 1);
      expect(analytics.transfers.first.fromMemberId, 'b');
      expect(analytics.transfers.first.toMemberId, 'a');
      expect(analytics.transfers.first.amountMinor, 50000);
    });

    test('5. Uneven rounding distributes exact minor units so total matches', () {
      final splits = SettlementEngine.buildEqualSplits(
        amountMinor: 10000, // ₹100.00
        memberIds: ['a', 'b', 'c'],
      );
      final sum = splits.fold<int>(0, (acc, s) => acc + s.shareMinor);
      expect(sum, 10000);
      expect(splits.map((s) => s.shareMinor).toSet(), {3334, 3333});
    });

    test('6. Circular debts (A->B->C->A) simplify cleanly', () {
      // Equal circular debt: A owes B 500, B owes C 500, C owes A 500 -> net 0 for all!
      final balances = [
        const MemberBalance(memberId: 'a', memberName: 'A', paidMinor: 50000, consumedMinor: 50000),
        const MemberBalance(memberId: 'b', memberName: 'B', paidMinor: 50000, consumedMinor: 50000),
        const MemberBalance(memberId: 'c', memberName: 'C', paidMinor: 50000, consumedMinor: 50000),
      ];
      expect(SettlementEngine.simplifyDebts(balances), isEmpty);

      // Asymmetric circular chain: A net +300, B net -100, C net -200 -> 2 transfers max
      final asym = [
        const MemberBalance(memberId: 'a', memberName: 'A', paidMinor: 80000, consumedMinor: 50000),
        const MemberBalance(memberId: 'b', memberName: 'B', paidMinor: 40000, consumedMinor: 50000),
        const MemberBalance(memberId: 'c', memberName: 'C', paidMinor: 30000, consumedMinor: 50000),
      ];
      final transfers = SettlementEngine.simplifyDebts(asym);
      expect(transfers.length, 2);
      final totalTransferred = transfers.fold<int>(0, (s, t) => s + t.amountMinor);
      expect(totalTransferred, 30000);
    });

    test('7. Exact split validation rejects mismatched totals', () {
      expect(
        () => SettlementEngine.buildExactSplits(
          amountMinor: 10000,
          exactSharesMinor: {'a': 6000, 'b': 3000},
        ),
        throwsArgumentError,
      );
      final valid = SettlementEngine.buildExactSplits(
        amountMinor: 10000,
        exactSharesMinor: {'a': 6000, 'b': 4000},
      );
      expect(valid.fold<int>(0, (s, x) => s + x.shareMinor), 10000);
    });

    test('8. Pre-filled Rajasthan Demo Trip balances & zero-sum invariant', () {
      final demo = LocalDemoRepository.buildRajasthanDemoBundle();
      final analytics = SettlementEngine.computeAnalytics(
        trip: demo.trip,
        members: demo.members,
        expenses: demo.expenses,
      );

      final netSum = analytics.memberBalances.fold<int>(0, (s, b) => s + b.netMinor);
      expect(netSum, 0);

      // Neha joined Day 4, so she must NOT be in Day 1 Jaipur Hotel (₹9,000)
      final hotel = demo.expenses.firstWhere((e) => e.title.contains('Hotel'));
      expect(hotel.shareFor('22222222-2222-4222-8222-222222222204'), 0);

      // Neha MUST be in Day 4 Scooter rental (₹1,200)
      final scooter = demo.expenses.firstWhere((e) => e.title.contains('Scooter'));
      expect(scooter.shareFor('22222222-2222-4222-8222-222222222204'), 30000);

      // Total transfers equal sum of positive nets
      final totalPositiveNet = analytics.memberBalances
          .where((b) => b.netMinor > 0)
          .fold<int>(0, (s, b) => s + b.netMinor);
      final totalTransfers = analytics.transfers.fold<int>(0, (s, t) => s + t.amountMinor);
      expect(totalTransfers, totalPositiveNet);
    });

    test('9. Inserting intermediate stop re-normalizes route order & preserves modes', () async {
      final repo = LocalDemoRepository();
      final bundle = await repo.createTrip(
        name: 'Route Test',
        origin: 'Delhi',
        destination: 'Pushkar',
        startDate: day1,
        endDate: day4,
        baseCurrency: 'INR',
        creatorName: 'Aman',
        initialMode: TravelMode.train,
      );

      final inserted = RouteStop(
        id: 'mid1',
        tripId: bundle.trip.id,
        orderIndex: 1,
        name: 'Jaipur',
        stopType: StopType.stop,
        travelModeFromPrev: TravelMode.train,
      );

      final updatedStops = [bundle.stops[0], inserted, bundle.stops[1].copyWith(travelModeFromPrev: TravelMode.car)];
      final saved = await repo.saveStops(bundle.trip.id, updatedStops);

      expect(saved.length, 3);
      expect(saved[0].stopType, StopType.origin);
      expect(saved[0].travelModeFromPrev, isNull);
      expect(saved[1].name, 'Jaipur');
      expect(saved[1].orderIndex, 1);
      expect(saved[1].travelModeFromPrev, TravelMode.train);
      expect(saved[2].stopType, StopType.destination);
      expect(saved[2].orderIndex, 2);
      expect(saved[2].travelModeFromPrev, TravelMode.car);
    });

    test('Currency formatting and minor-unit parsing', () {
      expect(CurrencyUtils.parseToMinor('2,400.50', 'INR'), 240050);
      expect(CurrencyUtils.formatMinor(900000, 'INR', compactWhole: true), '₹9,000');
      expect(CurrencyUtils.formatMinor(12345678, 'INR', compactWhole: true), '₹1,23,456.78');
      expect(CurrencyUtils.formatMinor(500, 'JPY'), '¥500');
    });
  });
}
