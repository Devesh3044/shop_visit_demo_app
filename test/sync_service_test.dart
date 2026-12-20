import 'package:field/data/visit_repository.dart';
import 'package:field/data/visit_store.dart';
import 'package:field/models/visit.dart';
import 'package:field/sync/sync_api.dart';
import 'package:field/sync/sync_service.dart';
import 'package:flutter_test/flutter_test.dart';

/// A server we control: fails the first [failures] uploads, then succeeds.
class ScriptedApi implements SyncApi {
  ScriptedApi({this.failures = 0});

  int failures;
  final List<String> uploadCalls = [];
  final Map<String, Visit> server = {};

  @override
  Future<void> upload(Visit visit) async {
    uploadCalls.add(visit.id);
    if (failures > 0) {
      failures--;
      throw const SyncException('No network');
    }
    server[visit.id] = visit;
  }
}

void main() {
  final services = <SyncService>[];
  tearDown(() {
    for (final service in services) {
      service.dispose();
    }
    services.clear();
  });

  // Long backoff so the retry timer never fires on its own during a test;
  // each test triggers retries itself with syncNow().
  Future<(VisitRepository, SyncService)> build(
    SyncApi api, {
    VisitStore? store,
  }) async {
    final repository = await VisitRepository.load(store ?? MemoryVisitStore());
    final sync = SyncService(
      repository: repository,
      api: api,
      baseDelay: const Duration(hours: 1),
      maxDelay: const Duration(hours: 1),
    );
    services.add(sync);
    return (repository, sync);
  }

  test('a new visit is saved on the phone as pending before any upload',
      () async {
    final api = ScriptedApi();
    final (repository, _) = await build(api);

    final visit = await repository.add(
      shopName: '  Sharma General Store ',
      outcome: Outcome.orderPlaced,
      note: '   ',
    );

    final saved = repository.byId(visit.id)!;
    expect(saved.syncStatus, SyncStatus.pending);
    expect(saved.shopName, 'Sharma General Store');
    expect(saved.note, isNull);
    expect(api.uploadCalls, isEmpty);
  });

  test('a successful upload marks the visit synced', () async {
    final api = ScriptedApi();
    final (repository, sync) = await build(api);
    final visit =
        await repository.add(shopName: 'Gupta Kirana', outcome: Outcome.visited);

    await sync.syncNow();

    final synced = repository.byId(visit.id)!;
    expect(synced.syncStatus, SyncStatus.synced);
    expect(synced.syncedAt, isNotNull);
    expect(synced.lastError, isNull);
    expect(api.server.keys, [visit.id]);
  });

  test('a failed upload marks the visit failed and keeps the error', () async {
    final api = ScriptedApi(failures: 1);
    final (repository, sync) = await build(api);
    final visit =
        await repository.add(shopName: 'Gupta Kirana', outcome: Outcome.visited);

    await sync.syncNow();

    final failed = repository.byId(visit.id)!;
    expect(failed.syncStatus, SyncStatus.failed);
    expect(failed.attemptCount, 1);
    expect(failed.lastError, 'No network');
    expect(api.server, isEmpty);
  });

  test('a retry after a failure syncs with the same id and no duplicate',
      () async {
    final api = ScriptedApi(failures: 1);
    final (repository, sync) = await build(api);
    final visit =
        await repository.add(shopName: 'Gupta Kirana', outcome: Outcome.visited);

    await sync.syncNow(); // fails
    await sync.syncNow(); // retry succeeds

    expect(repository.byId(visit.id)!.syncStatus, SyncStatus.synced);
    expect(repository.byId(visit.id)!.attemptCount, 2);
    expect(api.uploadCalls, [visit.id, visit.id]);
    expect(api.server.length, 1);
  });

  test('two sync calls at once never upload the same visit twice', () async {
    final api = ScriptedApi();
    final (repository, sync) = await build(api);
    await repository.add(shopName: 'Gupta Kirana', outcome: Outcome.visited);

    await Future.wait([sync.syncNow(), sync.syncNow()]);

    expect(api.uploadCalls.length, 1);
  });

  test('visits survive a restart, and one stuck mid-upload goes back to pending',
      () async {
    final store = MemoryVisitStore();
    final (repository, _) = await build(ScriptedApi(), store: store);
    final visit =
        await repository.add(shopName: 'Gupta Kirana', outcome: Outcome.shopClosed);
    // Simulate the app being killed while this visit was uploading.
    await repository
        .save(repository.byId(visit.id)!.copyWith(syncStatus: SyncStatus.syncing));

    final reopened = await VisitRepository.load(store);

    final restored = reopened.byId(visit.id)!;
    expect(restored.shopName, 'Gupta Kirana');
    expect(restored.outcome, Outcome.shopClosed);
    expect(restored.syncStatus, SyncStatus.pending);
  });

  test("today's list leaves out yesterday's visits, newest first", () async {
    final (repository, _) = await build(ScriptedApi());
    final now = DateTime(2026, 12, 18, 15);
    await repository.add(
        shopName: 'Yesterday', outcome: Outcome.visited, now: DateTime(2026, 12, 17, 18));
    await repository.add(
        shopName: 'Morning', outcome: Outcome.visited, now: DateTime(2026, 12, 18, 9));
    await repository.add(
        shopName: 'Afternoon', outcome: Outcome.visited, now: DateTime(2026, 12, 18, 14));

    expect(repository.today(now: now).map((v) => v.shopName),
        ['Afternoon', 'Morning']);
  });

  test('offline: the visit stays pending and no upload is attempted',
      () async {
    final api = ScriptedApi();
    var online = false;
    final repository = await VisitRepository.load(MemoryVisitStore());
    final sync = SyncService(
      repository: repository,
      api: api,
      isOnline: () async => online,
      baseDelay: const Duration(hours: 1),
      maxDelay: const Duration(hours: 1),
    );
    services.add(sync);
    final visit =
        await repository.add(shopName: 'Gupta Kirana', outcome: Outcome.visited);

    await sync.syncNow();

    expect(repository.byId(visit.id)!.syncStatus, SyncStatus.pending);
    expect(repository.byId(visit.id)!.attemptCount, 0);
    expect(api.uploadCalls, isEmpty);

    online = true; // network comes back
    await sync.syncNow();

    expect(repository.byId(visit.id)!.syncStatus, SyncStatus.synced);
  });

  test('backoff doubles from 2s and stops growing at 32s', () {
    expect(
      [1, 2, 3, 4, 5, 6, 10].map((a) => SyncService.backoffFor(a).inSeconds),
      [2, 4, 8, 16, 32, 32, 32],
    );
  });
}
