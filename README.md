# Field Visits

A Flutter app for field agents who log shop visits where the network comes and goes.
Every visit is saved on the phone first, shows whether it has synced, and is retried automatically until the server accepts it.

## How to run

### Prerequisites

- **Flutter 3.35 or newer** (Dart 3.9). Check with `flutter --version`.
- **An Android emulator or phone.** Create an emulator in Android Studio under Device Manager, or plug in a phone with USB debugging on. An iOS Simulator also works on a Mac.
- Run `flutter doctor` and fix anything marked with a red cross before you start.

No API keys, accounts or backend are needed: the server is a stub inside the app.

### Steps

```bash
# 1. Get the code
git clone https://github.com/Devesh3044/shop_visit_demo_app.git
cd <shop_visit_demo_app>

# 2. Start an emulator (or connect a phone), then check Flutter can see it
flutter devices

# 3. Run the app (it fetches the packages itself)
flutter run
```

If more than one device is connected, choose one with `flutter run -d <device-id>`, using an ID from `flutter devices`.

### Run the tests

```bash
flutter test
```

This runs 9 sync tests (save, sync, failure, retry with no duplicates, two syncs at once, offline, restart recovery, today filter, backoff) and 1 form widget test. No device is needed.

### Try the offline behaviour

1. Turn on **airplane mode** on the emulator or phone.
2. Tap **Log visit** and save two visits. Both show **Pending**.
3. Close the app completely (swipe it away), then open it again. Both visits are still there.
4. Turn airplane mode **off**. After about 1.5 seconds both turn **Synced** on their own.

The stub server also fails about 30% of uploads on purpose, so you may see **Failed** briefly before an automatic retry succeeds. Long-press a badge to see the reason.

### Build an APK (optional)

```bash
flutter build apk --split-per-abi
```

The APK for most phones is `build/app/outputs/flutter-apk/app-arm64-v8a-release.apk`.

### Troubleshooting

| Problem | Fix |
| --- | --- |
| `No devices found` | Start an emulator in Android Studio (Device Manager), then run `flutter devices` again |
| Package errors after cloning | Run `flutter clean && flutter pub get` |
| `The current Dart SDK version is ...` | Upgrade with `flutter upgrade` (the app needs Dart 3.9 or newer) |

## How it works

```
UI (2 screens) ──reads──> VisitRepository ──writes──> Hive (on the phone)
                               ^
                               │ marks syncing / synced / failed
                          SyncService ──upload──> SyncApi (FakeSyncApi stub)
```

- **Local first.** Saving writes to Hive with status `pending` and returns at once. The UI only ever reads the local database, never the network.
- **Honest status.** Pending = saved on the phone, waiting for network. Syncing = uploading. Failed = the network was there but the upload failed; it retries on its own. Synced = the server confirmed it. Offline is not an error, so it never shows as Failed.
- **Retry.** When the phone is offline, `SyncService` doesn't try at all and waits for connectivity to return. Otherwise it uploads pending and failed visits on app start, after each save, when connectivity returns, on pull-to-refresh, and on a backoff timer (2s, 4s, 8s, 16s, then every 32s).
- **No duplicates.** Each visit has a UUID made on the phone. The server keys on it, so a retry after a timeout can't create a second copy.
- **Crash-safe.** If the app is killed mid-upload, the visit is reset from Syncing to Pending on the next launch.
- **The stub.** `FakeSyncApi` fails when the phone is offline, and about 30% of the time anyway, so you can watch retries happen. It sits behind the `SyncApi` interface, so a real HTTP client can replace it without touching the UI or the sync logic.

```
lib/
  main.dart                  wiring: Hive, sync service, connectivity
  app.dart
  models/visit.dart          Visit, Outcome, SyncStatus
  data/visit_store.dart      VisitStore: Hive on device, memory in tests
  data/visit_repository.dart single source of truth for the UI
  sync/sync_api.dart         SyncApi interface + FakeSyncApi
  sync/sync_service.dart     sync loop, offline check, backoff, triggers
  ui/                        today's visits, log form, sync badge
test/
  sync_service_test.dart     sync, offline, retry, no duplicates, restart, backoff
  widget_test.dart           form validation
```

## What I checked

- `flutter test` passes.
- Manual run on an emulator: airplane mode on → logged 2 visits → both stayed Pending → killed and reopened the app → both still there, still Pending → airplane mode off → both turned Synced on their own (sometimes via Failed first, from the stub's simulated server errors).

## How I built it

<!-- Describe the AI tool(s) you actually used, what plan it proposed, and where you pushed back.
     For example: "it called the API straight from the form; I moved uploads into a separate SyncService". -->

## Where I stopped

The core is done. I skipped the optional shop photo on purpose, to keep the core solid in the time.
<!-- Add the screen recording link here if you make one. -->

## What I'd do next

- Background sync with WorkManager, so visits upload even when the app is closed.
- Shop photo: save the file locally, and upload it separately from the visit record.
- A real `HttpSyncApi` with timeouts, plus a "retry now" action on a failed visit.

## One thing I'd change

Sync only runs while the app is open. Field agents close the app between shops, so a visit logged offline waits until they open it again.
I'd move the sync loop into a WorkManager job with a network constraint, so Android uploads it as soon as there is signal, app open or not.
