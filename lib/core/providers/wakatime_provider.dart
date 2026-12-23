import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../services/wakatime_service.dart';
import 'current_day_provider.dart';

final wakatimeServiceProvider = Provider<WakaTimeService>((ref) {
  return WakaTimeService();
});

final wakatimeProvider = FutureProvider<String>((ref) async {
  ref.watch(currentDayProvider);
  final service = ref.watch(wakatimeServiceProvider);
  return await service.fetchTodayCodingHours();
});
