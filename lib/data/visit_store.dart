import 'package:hive_flutter/hive_flutter.dart';

import '../models/visit.dart';

/// Where visits live on the phone. An interface so tests can use memory
/// instead of Hive.
abstract class VisitStore {
  Future<List<Visit>> loadAll();
  Future<void> put(Visit visit);
}

/// Hive box on disk. Survives app restarts and kills.
class HiveVisitStore implements VisitStore {
  HiveVisitStore._(this._box);

  final Box<dynamic> _box;

  static Future<HiveVisitStore> open({String boxName = 'visits'}) async {
    await Hive.initFlutter();
    return HiveVisitStore._(await Hive.openBox<dynamic>(boxName));
  }

  @override
  Future<List<Visit>> loadAll() async =>
      _box.values.map((row) => Visit.fromMap(row as Map)).toList();

  @override
  Future<void> put(Visit visit) => _box.put(visit.id, visit.toMap());
}

/// In-memory store for tests. Stores maps, not objects, so a reload goes
/// through the same toMap/fromMap round trip as Hive.
class MemoryVisitStore implements VisitStore {
  final Map<String, Map<String, Object?>> _rows = {};

  @override
  Future<List<Visit>> loadAll() async =>
      _rows.values.map((row) => Visit.fromMap(row)).toList();

  @override
  Future<void> put(Visit visit) async {
    _rows[visit.id] = visit.toMap();
  }
}
