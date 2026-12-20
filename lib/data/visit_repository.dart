import 'package:flutter/foundation.dart';
import 'package:uuid/uuid.dart';

import '../models/visit.dart';
import 'visit_store.dart';

/// The single source of truth for the UI. Every change is written to the
/// phone first, then listeners (the screens) are told to rebuild.
/// The UI never talks to the network.
class VisitRepository extends ChangeNotifier {
  VisitRepository._(this._store, Iterable<Visit> visits) {
    for (final visit in visits) {
      _visits[visit.id] = visit;
    }
  }

  final VisitStore _store;
  final Map<String, Visit> _visits = {};
  static const _uuid = Uuid();

  /// Loads everything from disk. A visit left in `syncing` means the app was
  /// killed mid-upload, so it goes back to `pending` and will be retried.
  static Future<VisitRepository> load(VisitStore store) async {
    final visits = await store.loadAll();
    final repository = VisitRepository._(store, visits);
    for (final visit in visits.where((v) => v.syncStatus == SyncStatus.syncing)) {
      await repository._write(visit.copyWith(syncStatus: SyncStatus.pending));
    }
    return repository;
  }

  List<Visit> get all => List.unmodifiable(_visits.values);

  Visit? byId(String id) => _visits[id];

  /// Today's visits, newest first.
  List<Visit> today({DateTime? now}) {
    final day = now ?? DateTime.now();
    return _visits.values
        .where((v) =>
            v.createdAt.year == day.year &&
            v.createdAt.month == day.month &&
            v.createdAt.day == day.day)
        .toList()
      ..sort((a, b) => b.createdAt.compareTo(a.createdAt));
  }

  /// Visits still waiting for the server, oldest first.
  List<Visit> unsynced() => _visits.values.where((v) => v.needsSync).toList()
    ..sort((a, b) => a.createdAt.compareTo(b.createdAt));

  Future<Visit> add({
    required String shopName,
    required Outcome outcome,
    String? note,
    DateTime? now,
  }) async {
    final trimmedNote = note?.trim();
    final visit = Visit(
      id: _uuid.v4(),
      shopName: shopName.trim(),
      outcome: outcome,
      note: (trimmedNote == null || trimmedNote.isEmpty) ? null : trimmedNote,
      createdAt: now ?? DateTime.now(),
    );
    await save(visit);
    return visit;
  }

  Future<void> save(Visit visit) async {
    await _write(visit);
    notifyListeners();
  }

  /// Disk first, memory second: if the write fails, the UI never shows
  /// something that isn't actually saved.
  Future<void> _write(Visit visit) async {
    await _store.put(visit);
    _visits[visit.id] = visit;
  }
}
