import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:tripsplit/services/local_demo_repository.dart';
import 'package:tripsplit/state/trip_controller.dart';
import 'package:tripsplit/main.dart';

void main() {
  testWidgets('TripSplit boots with pre-filled Rajasthan Demo and opens workspace', (tester) async {
    SharedPreferences.setMockInitialValues({});
    final controller = TripController(LocalDemoRepository());
    await controller.initialize();

    await tester.pumpWidget(TripSplitApp(controller: controller));
    await tester.pumpAndSettle();

    expect(find.text('TripSplit'), findsOneWidget);
    expect(find.textContaining('Rajasthan Trip'), findsWidgets);

    // Open the pre-filled Rajasthan Demo trip
    await tester.tap(find.textContaining('Open "Rajasthan Trip" Demo'));
    await tester.pumpAndSettle();

    expect(find.text('Route & Travel Modes'), findsOneWidget);
    expect(find.text('Delhi'), findsWidgets);
    expect(find.text('Udaipur'), findsWidgets);
  });
}
