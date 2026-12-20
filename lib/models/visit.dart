/// What happened at the shop. A fixed list keeps the form fast and the data clean.
enum Outcome {
  visited('Visited'),
  orderPlaced('Order placed'),
  shopClosed('Shop closed'),
  followUp('Follow-up needed');

  const Outcome(this.label);
  final String label;
}

/// Where a visit is in its journey to the server.
///
/// pending -> syncing -> synced
///               |  ^
///               v  |  (retry with backoff)
///             failed
enum SyncStatus { pending, syncing, synced, failed }

class Visit {
  const Visit({
    required this.id,
    required this.shopName,
    required this.outcome,
    required this.createdAt,
    this.note,
    this.syncStatus = SyncStatus.pending,
    this.attemptCount = 0,
    this.lastError,
    this.syncedAt,
  });

  /// Client-generated UUID. Also the idempotency key, so a retry can never
  /// create a duplicate on the server.
  final String id;
  final String shopName;
  final Outcome outcome;
  final String? note;
  final DateTime createdAt;
  final SyncStatus syncStatus;
  final int attemptCount;
  final String? lastError;
  final DateTime? syncedAt;

  bool get needsSync =>
      syncStatus == SyncStatus.pending || syncStatus == SyncStatus.failed;

  Visit copyWith({
    SyncStatus? syncStatus,
    int? attemptCount,
    String? lastError,
    bool clearError = false,
    DateTime? syncedAt,
  }) {
    return Visit(
      id: id,
      shopName: shopName,
      outcome: outcome,
      note: note,
      createdAt: createdAt,
      syncStatus: syncStatus ?? this.syncStatus,
      attemptCount: attemptCount ?? this.attemptCount,
      lastError: clearError ? null : (lastError ?? this.lastError),
      syncedAt: syncedAt ?? this.syncedAt,
    );
  }

  /// Plain map so Hive can store it without a generated adapter.
  Map<String, Object?> toMap() => {
        'id': id,
        'shopName': shopName,
        'outcome': outcome.name,
        'note': note,
        'createdAt': createdAt.toIso8601String(),
        'syncStatus': syncStatus.name,
        'attemptCount': attemptCount,
        'lastError': lastError,
        'syncedAt': syncedAt?.toIso8601String(),
      };

  factory Visit.fromMap(Map<dynamic, dynamic> map) {
    final syncedAt = map['syncedAt'] as String?;
    return Visit(
      id: map['id'] as String,
      shopName: map['shopName'] as String,
      outcome: Outcome.values.byName(map['outcome'] as String),
      note: map['note'] as String?,
      createdAt: DateTime.parse(map['createdAt'] as String),
      syncStatus: SyncStatus.values.byName(map['syncStatus'] as String),
      attemptCount: (map['attemptCount'] as num?)?.toInt() ?? 0,
      lastError: map['lastError'] as String?,
      syncedAt: syncedAt == null ? null : DateTime.parse(syncedAt),
    );
  }
}
