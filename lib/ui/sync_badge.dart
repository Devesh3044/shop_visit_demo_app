import 'package:flutter/material.dart';

import '../models/visit.dart';

/// Shows at a glance whether a visit has reached the server.
class SyncBadge extends StatelessWidget {
  const SyncBadge({super.key, required this.visit});

  final Visit visit;

  @override
  Widget build(BuildContext context) {
    final (IconData icon, String label, Color color) = switch (visit.syncStatus) {
      SyncStatus.pending => (Icons.schedule, 'Pending', Colors.orange.shade800),
      SyncStatus.syncing => (Icons.sync, 'Syncing', Colors.blue.shade700),
      SyncStatus.synced => (Icons.cloud_done, 'Synced', Colors.green.shade700),
      SyncStatus.failed => (Icons.error_outline, 'Failed', Colors.red.shade700),
    };

    return Tooltip(
      message: _explain(),
      child: Semantics(
        label: 'Sync status: $label',
        child: AnimatedSwitcher(
          duration: const Duration(milliseconds: 250),
          transitionBuilder: (child, animation) => FadeTransition(
            opacity: animation,
            child: ScaleTransition(scale: animation, child: child),
          ),
          child: Container(
            key: ValueKey(visit.syncStatus),
            padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
            decoration: BoxDecoration(
              color: color.withValues(alpha: 0.12),
              borderRadius: BorderRadius.circular(20),
            ),
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                if (visit.syncStatus == SyncStatus.syncing)
                  SizedBox(
                    width: 14,
                    height: 14,
                    child: CircularProgressIndicator(strokeWidth: 2, color: color),
                  )
                else
                  Icon(icon, size: 15, color: color),
                const SizedBox(width: 5),
                Text(
                  label,
                  style: TextStyle(
                    color: color,
                    fontSize: 12,
                    fontWeight: FontWeight.w600,
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  String _explain() => switch (visit.syncStatus) {
        SyncStatus.pending => 'Saved on this phone. Uploads when there is signal.',
        SyncStatus.syncing => 'Uploading now.',
        SyncStatus.synced => 'Uploaded at ${formatTime(visit.syncedAt!)}.',
        SyncStatus.failed =>
          'Attempt ${visit.attemptCount} failed: ${visit.lastError}. '
              'Retrying automatically.',
      };
}

String formatTime(DateTime time) =>
    '${time.hour.toString().padLeft(2, '0')}:'
    '${time.minute.toString().padLeft(2, '0')}';

String formatDay(DateTime day) {
  const weekdays = ['Monday', 'Tuesday', 'Wednesday', 'Thursday', 'Friday', 'Saturday', 'Sunday'];
  const months = ['Jan', 'Feb', 'Mar', 'Apr', 'May', 'Jun', 'Jul', 'Aug', 'Sep', 'Oct', 'Nov', 'Dec'];
  return '${weekdays.elementAt(day.weekday - 1)}, ${day.day} ${months.elementAt(day.month - 1)}';
}
