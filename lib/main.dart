import 'package:connectivity_plus/connectivity_plus.dart';
import 'package:flutter/material.dart';

import 'app.dart';
import 'data/visit_repository.dart';
import 'data/visit_store.dart';
import 'sync/sync_api.dart';
import 'sync/sync_service.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();

  final repository = await VisitRepository.load(await HiveVisitStore.open());
  final connectivity = Connectivity();

  bool hasNetwork(List<ConnectivityResult> results) =>
      !results.contains(ConnectivityResult.none);

  Future<bool> isOnline() async =>
      hasNetwork(await connectivity.checkConnectivity());

  final sync = SyncService(
    repository: repository,
    // Offline: visits stay Pending and no upload is attempted.
    isOnline: isOnline,
    // Stub server: also fails if the network drops mid-upload, and ~30% of
    // the time anyway, so retries are visible. Replace with a real client.
    api: FakeSyncApi(isOnline: isOnline),
  );
  sync.start(onlineEvents: connectivity.onConnectivityChanged.where(hasNetwork));

  runApp(FieldVisitsApp(repository: repository, sync: sync));
}
