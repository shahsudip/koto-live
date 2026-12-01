import 'package:clock/clock.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

/// Injected [Clock] provider so all timestamps are deterministic in tests.
final clockProvider = Provider<Clock>((ref) => const Clock());
