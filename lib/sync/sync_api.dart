import 'dart:math';

import '../models/visit.dart';

/// The server, as far as the app knows. Swap [FakeSyncApi] for a real HTTP
/// client without touching the UI or the sync logic.
abstract class SyncApi {
  /// Completes when the server has accepted the visit. Throws on any failure.
  /// Must be idempotent by [Visit.id].
  Future<void> upload(Visit visit);
}

class SyncException implements Exception {
  const SyncException(this.message);
  final String message;

  @override
  String toString() => message;
}

/// A stub server that behaves like a field network:
/// fails when the phone is offline, and fails some of the time anyway.
class FakeSyncApi implements SyncApi {
  FakeSyncApi({
    this.failureRate = 0.3,
    this.latency = const Duration(milliseconds: 600),
    Future<bool> Function()? isOnline,
    Random? random,
  })  : _isOnline = isOnline,
        _random = random ?? Random();

  final double failureRate;
  final Duration latency;
  final Future<bool> Function()? _isOnline;
  final Random _random;

  /// The pretend server database, keyed by visit id. A retry overwrites the
  /// same key, so it can never create a duplicate.
  final Map<String, Visit> received = {};

  @override
  Future<void> upload(Visit visit) async {
    final isOnline = _isOnline;
    if (isOnline != null && !await isOnline()) {
      throw const SyncException('No network');
    }
    await Future<void>.delayed(latency);
    if (_random.nextDouble() < failureRate) {
      throw const SyncException('Server timed out (simulated)');
    }
    received[visit.id] = visit;
  }
}
