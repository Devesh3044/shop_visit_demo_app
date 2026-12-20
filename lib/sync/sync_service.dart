import 'dart:async';
import 'dart:math';

import '../data/visit_repository.dart';
import '../models/visit.dart';
import 'sync_api.dart';

/// Uploads every pending or failed visit, one at a time.
///
/// Runs on: app start, after each save, when the network comes back,
/// on pull-to-refresh, and on a backoff timer after a failure.
class SyncService {
  SyncService({
    required this.repository,
    required this.api,
    this.isOnline,
    this.settleDelay = const Duration(milliseconds: 1500),
    this.baseDelay = const Duration(seconds: 2),
    this.maxDelay = const Duration(seconds: 32),
  });

  final VisitRepository repository;
  final SyncApi api;

  /// Checked before each sync run. Offline is not an error: visits stay
  /// pending and the next connectivity event starts the sync.
  final Future<bool> Function()? isOnline;

  /// Android reports "connected" a moment before the network is usable.
  /// Wait this long after it comes back before syncing.
  final Duration settleDelay;
  final Duration baseDelay;
  final Duration maxDelay;

  bool _running = false;
  bool _runAgain = false;
  Timer? _retryTimer;
  Timer? _settleTimer;
  StreamSubscription<void>? _onlineSubscription;

  /// 2s, 4s, 8s, 16s, 32s, 32s, ... for attempt 1, 2, 3, ...
  static Duration backoffFor(
    int attempt, {
    Duration baseDelay = const Duration(seconds: 2),
    Duration maxDelay = const Duration(seconds: 32),
  }) {
    final exponent = max(0, min(attempt - 1, 20));
    final millis = baseDelay.inMilliseconds * pow(2, exponent).toInt();
    return Duration(milliseconds: min(millis, maxDelay.inMilliseconds));
  }

  void start({Stream<void>? onlineEvents}) {
    _onlineSubscription = onlineEvents?.listen((_) {
      // Several events often arrive together; they become one sync.
      _settleTimer?.cancel();
      _settleTimer = Timer(settleDelay, syncNow);
    });
    syncNow();
  }

  /// Safe to call any number of times: only one sync loop runs at once.
  /// A call that arrives mid-run makes the loop go round once more.
  Future<void> syncNow() async {
    if (_running) {
      _runAgain = true;
      return;
    }
    _running = true;
    _retryTimer?.cancel();
    _retryTimer = null;
    var offline = false;
    try {
      do {
        _runAgain = false;
        offline = !await _hasNetwork();
        if (offline) break;
        for (final visit in repository.unsynced()) {
          await _syncOne(visit);
        }
      } while (_runAgain);
    } finally {
      _running = false;
    }
    // Offline: no timer needed, the connectivity listener will call us.
    if (!offline) _scheduleRetryIfNeeded();
  }

  Future<bool> _hasNetwork() async {
    final check = isOnline;
    return check == null || await check();
  }

  Future<void> _syncOne(Visit visit) async {
    await repository.save(visit.copyWith(syncStatus: SyncStatus.syncing));
    final attempt = visit.attemptCount + 1;
    try {
      await api.upload(visit);
      // Only a confirmed upload ever marks a visit synced.
      await repository.save(visit.copyWith(
        syncStatus: SyncStatus.synced,
        attemptCount: attempt,
        syncedAt: DateTime.now(),
        clearError: true,
      ));
    } catch (error) {
      await repository.save(visit.copyWith(
        syncStatus: SyncStatus.failed,
        attemptCount: attempt,
        lastError: error.toString(),
      ));
    }
  }

  void _scheduleRetryIfNeeded() {
    final failed =
        repository.all.where((v) => v.syncStatus == SyncStatus.failed);
    if (failed.isEmpty) return;
    // Retry as soon as the freshest failure is due; everything goes together.
    final attempts = failed.map((v) => v.attemptCount).reduce(min);
    _retryTimer = Timer(
      backoffFor(attempts, baseDelay: baseDelay, maxDelay: maxDelay),
      syncNow,
    );
  }

  void dispose() {
    _retryTimer?.cancel();
    _settleTimer?.cancel();
    _onlineSubscription?.cancel();
  }
}
