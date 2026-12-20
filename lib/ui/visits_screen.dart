import 'dart:async';

import 'package:flutter/material.dart';

import '../data/visit_repository.dart';
import '../models/visit.dart';
import '../sync/sync_service.dart';
import 'log_visit_screen.dart';
import 'outcome_style.dart';
import 'sync_badge.dart';

class VisitsScreen extends StatelessWidget {
  const VisitsScreen({super.key, required this.repository, required this.sync});

  final VisitRepository repository;
  final SyncService sync;

  Future<void> _openLogForm(BuildContext context) {
    return Navigator.of(context).push(
      MaterialPageRoute<void>(
        builder: (_) => LogVisitScreen(
          onSave: (shopName, outcome, note) async {
            // Save locally and return at once; never wait for the network.
            await repository.add(
              shopName: shopName,
              outcome: outcome,
              note: note,
            );
            unawaited(sync.syncNow());
          },
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: repository,
      builder: (context, _) {
        final visits = repository.today();
        final synced =
            visits.where((v) => v.syncStatus == SyncStatus.synced).length;

        return Scaffold(
          body: RefreshIndicator(
            onRefresh: sync.syncNow,
            child: CustomScrollView(
              physics: const AlwaysScrollableScrollPhysics(),
              slivers: [
                SliverAppBar.large(
                  title: const Text("Today's visits"),
                  actions: [
                    IconButton(
                      tooltip: 'Sync now',
                      icon: const Icon(Icons.sync),
                      onPressed: sync.syncNow,
                    ),
                    const SizedBox(width: 8),
                  ],
                ),
                SliverPadding(
                  padding: const EdgeInsets.fromLTRB(16, 0, 16, 16),
                  sliver: SliverToBoxAdapter(
                    child: _SummaryCard(total: visits.length, synced: synced),
                  ),
                ),
                if (visits.isEmpty)
                  const SliverFillRemaining(
                    hasScrollBody: false,
                    child: _EmptyState(),
                  )
                else
                  SliverPadding(
                    padding: const EdgeInsets.fromLTRB(16, 0, 16, 112),
                    sliver: SliverList.separated(
                      itemCount: visits.length,
                      separatorBuilder: (_, __) => const SizedBox(height: 12),
                      itemBuilder: (_, i) => _VisitCard(visit: visits[i]),
                    ),
                  ),
              ],
            ),
          ),
          floatingActionButton: FloatingActionButton.extended(
            onPressed: () => _openLogForm(context),
            icon: const Icon(Icons.add),
            label: const Text('Log visit'),
          ),
        );
      },
    );
  }
}

class _SummaryCard extends StatelessWidget {
  const _SummaryCard({required this.total, required this.synced});

  final int total;
  final int synced;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final waiting = total - synced;
    final progress = total == 0 ? 0.0 : synced / total;
    final onCard = scheme.onPrimary;

    return Container(
      padding: const EdgeInsets.all(20),
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(24),
        gradient: LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [scheme.primary, Color.lerp(scheme.primary, scheme.tertiary, 0.7)!],
        ),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            formatDay(DateTime.now()),
            style: TextStyle(color: onCard.withValues(alpha: 0.85), fontSize: 13),
          ),
          const SizedBox(height: 4),
          Text(
            '$total ${total == 1 ? 'visit' : 'visits'}',
            style: TextStyle(
              color: onCard,
              fontSize: 30,
              fontWeight: FontWeight.w700,
              letterSpacing: -0.5,
            ),
          ),
          const SizedBox(height: 16),
          ClipRRect(
            borderRadius: BorderRadius.circular(8),
            child: TweenAnimationBuilder<double>(
              tween: Tween(end: progress),
              duration: const Duration(milliseconds: 400),
              builder: (_, value, __) => LinearProgressIndicator(
                value: value,
                minHeight: 8,
                color: onCard,
                backgroundColor: onCard.withValues(alpha: 0.25),
              ),
            ),
          ),
          const SizedBox(height: 12),
          Row(
            children: [
              _Stat(icon: Icons.cloud_done, text: '$synced synced', color: onCard),
              const SizedBox(width: 16),
              _Stat(
                icon: Icons.cloud_upload_outlined,
                text: '$waiting waiting',
                color: onCard,
              ),
            ],
          ),
        ],
      ),
    );
  }
}

class _Stat extends StatelessWidget {
  const _Stat({required this.icon, required this.text, required this.color});

  final IconData icon;
  final String text;
  final Color color;

  @override
  Widget build(BuildContext context) {
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Icon(icon, size: 16, color: color),
        const SizedBox(width: 6),
        Text(text, style: TextStyle(color: color, fontWeight: FontWeight.w600)),
      ],
    );
  }
}

class _VisitCard extends StatelessWidget {
  const _VisitCard({required this.visit});

  final Visit visit;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final note = visit.note;
    final color = visit.outcome.color;

    return Card(
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Container(
              width: 44,
              height: 44,
              decoration: BoxDecoration(
                color: color.withValues(alpha: 0.12),
                borderRadius: BorderRadius.circular(14),
              ),
              child: Icon(visit.outcome.icon, color: color),
            ),
            const SizedBox(width: 14),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    visit.shopName,
                    style: theme.textTheme.titleMedium
                        ?.copyWith(fontWeight: FontWeight.w600),
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                  ),
                  const SizedBox(height: 2),
                  Text(
                    '${visit.outcome.label} · ${formatTime(visit.createdAt)}',
                    style: theme.textTheme.bodySmall
                        ?.copyWith(color: theme.colorScheme.onSurfaceVariant),
                  ),
                  if (note != null) ...[
                    const SizedBox(height: 8),
                    Text(
                      note,
                      style: theme.textTheme.bodyMedium,
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                    ),
                  ],
                ],
              ),
            ),
            const SizedBox(width: 8),
            SyncBadge(visit: visit),
          ],
        ),
      ),
    );
  }
}

class _EmptyState extends StatelessWidget {
  const _EmptyState();

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Padding(
      padding: const EdgeInsets.fromLTRB(32, 24, 32, 120),
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          Container(
            width: 88,
            height: 88,
            decoration: BoxDecoration(
              color: theme.colorScheme.primaryContainer,
              shape: BoxShape.circle,
            ),
            child: Icon(
              Icons.storefront,
              size: 40,
              color: theme.colorScheme.onPrimaryContainer,
            ),
          ),
          const SizedBox(height: 20),
          Text('No visits yet today', style: theme.textTheme.titleLarge),
          const SizedBox(height: 8),
          Text(
            'Tap "Log visit" after each shop.\nIt works even without signal.',
            textAlign: TextAlign.center,
            style: theme.textTheme.bodyMedium
                ?.copyWith(color: theme.colorScheme.onSurfaceVariant),
          ),
        ],
      ),
    );
  }
}
