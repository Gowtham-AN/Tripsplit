import 'package:flutter/material.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import 'core/config/app_config.dart';
import 'core/theme/app_theme.dart';
import 'services/local_demo_repository.dart';
import 'services/supabase_trip_repository.dart';
import 'services/trip_repository.dart';
import 'state/trip_controller.dart';
import 'ui/screens/home_landing_screen.dart';
import 'ui/screens/trip_workspace_screen.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();

  TripRepository repository;
  if (AppConfig.hasSupabase) {
    await Supabase.initialize(
      url: AppConfig.supabaseUrl,
      anonKey: AppConfig.supabaseAnonKey,
    );
    repository = SupabaseTripRepository(Supabase.instance.client);
  } else {
    repository = LocalDemoRepository();
  }

  final controller = TripController(repository);
  final queryParams = _extractInitialParams();
  await controller.initialize(
    initialJoinCode: queryParams.$1,
    initialTripId: queryParams.$2,
  );

  runApp(TripSplitApp(controller: controller));
}

(String?, String?) _extractInitialParams() {
  final base = Uri.base;
  String? joinCode = base.queryParameters['join'];
  String? tripId = base.queryParameters['trip'];

  if ((joinCode == null || joinCode.isEmpty) && base.fragment.contains('?')) {
    final fragUri = Uri.tryParse(base.fragment);
    joinCode = fragUri?.queryParameters['join'] ?? joinCode;
    tripId = fragUri?.queryParameters['trip'] ?? tripId;
  }
  return (joinCode, tripId);
}

class TripSplitApp extends StatelessWidget {
  final TripController controller;

  const TripSplitApp({super.key, required this.controller});

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'TripSplit — Collaborative Group Trip & Expense Ledger',
      debugShowCheckedModeBanner: false,
      theme: AppTheme.build(),
      home: AnimatedBuilder(
        animation: controller,
        builder: (context, _) {
          if (controller.activeBundle != null) {
            return TripWorkspaceScreen(controller: controller);
          }
          return HomeLandingScreen(controller: controller);
        },
      ),
    );
  }
}
