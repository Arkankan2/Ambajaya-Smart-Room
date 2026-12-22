import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import '../models/sensor_model.dart';
import '../state/smart_room_provider.dart';
import '../utils/app_theme.dart';
import '../widgets/status_indicator.dart';

/// Halaman Riwayat Aktivitas dengan tampilan ringkas.
class HistoryPage extends StatefulWidget {
  const HistoryPage({super.key});

  @override
  State<HistoryPage> createState() => _HistoryPageState();
}

class _HistoryPageState extends State<HistoryPage> {
  HistoryCategory? _selectedCategory;
  List<HistoryEntry> _cachedFiltered = const [];
  List<HistoryEntry>? _lastSourceEntries;
  HistoryCategory? _lastFilteredCategory;

  List<HistoryEntry> _filterEntries(List<HistoryEntry> entries) {
    if (identical(_lastSourceEntries, entries) &&
        _lastFilteredCategory == _selectedCategory) {
      return _cachedFiltered;
    }
    _lastSourceEntries = entries;
    _lastFilteredCategory = _selectedCategory;
    _cachedFiltered = _selectedCategory == null
        ? entries
        : entries
            .where((item) => item.category == _selectedCategory)
            .toList(growable: false);
    return _cachedFiltered;
  }

  @override
  Widget build(BuildContext context) {
    return Selector<SmartRoomProvider,
        ({
          bool isMockup,
          List<HistoryEntry> entries,
          bool isLoading,
          int pendingCount,
          bool isSyncing,
          bool isConnected,
        })>(
      selector: (_, p) => (
        isMockup: p.roomState.isMockup,
        entries: p.historyEntries,
        isLoading: p.isLoadingHistory,
        pendingCount: p.pendingSyncCount,
        isSyncing: p.isSyncing,
        isConnected: p.roomState.isFirebaseConnected,
      ),
      builder: (context, data, _) {
        final filtered = _filterEntries(data.entries);

        return Column(
          children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 14, 16, 8),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  if (data.isMockup) ...[
                    const MockupDataBanner(),
                    const SizedBox(height: 10),
                  ],
                  if (data.pendingCount > 0) ...[
                    Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 12,
                        vertical: 8,
                      ),
                      decoration: BoxDecoration(
                        color: AppTheme.statusWarning.withValues(alpha: 0.12),
                        borderRadius: BorderRadius.circular(12),
                        border: Border.all(
                          color: AppTheme.statusWarning.withValues(alpha: 0.35),
                        ),
                      ),
                      child: Row(
                        children: [
                          const Icon(
                            Icons.sync_problem_rounded,
                            size: 18,
                            color: AppTheme.statusWarning,
                          ),
                          const SizedBox(width: 8),
                          Expanded(
                            child: Text(
                              '${data.pendingCount} data offline menunggu sinkronisasi.',
                              style: const TextStyle(
                                fontSize: 12,
                                fontWeight: FontWeight.w600,
                                color: AppTheme.textPrimary,
                              ),
                            ),
                          ),
                          TextButton(
                            onPressed: data.isSyncing || !data.isConnected
                                ? null
                                : () => _syncNow(context),
                            child: Text(
                              data.isSyncing ? 'Proses...' : 'Sinkronkan',
                            ),
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(height: 10),
                  ],
                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      const Text(
                        'Log Aktivitas',
                        style: TextStyle(
                          fontSize: 15.5,
                          fontWeight: FontWeight.w800,
                          color: AppTheme.navyDark,
                        ),
                      ),
                      if (data.entries.isNotEmpty)
                        TextButton.icon(
                          onPressed: () => _confirmClear(context),
                          icon:
                              const Icon(Icons.delete_outline_rounded, size: 18),
                          label: const Text('Hapus'),
                        ),
                    ],
                  ),
                  const SizedBox(height: 6),
                  SingleChildScrollView(
                    scrollDirection: Axis.horizontal,
                    child: Row(
                      children: [
                        _FilterChipItem(
                          label: 'Semua',
                          selected: _selectedCategory == null,
                          onSelected: () =>
                              setState(() => _selectedCategory = null),
                        ),
                        ...HistoryCategory.values.map(
                          (category) => Padding(
                            padding: const EdgeInsets.only(left: 8),
                            child: _FilterChipItem(
                              label: category.label,
                              selected: _selectedCategory == category,
                              onSelected: () =>
                                  setState(() => _selectedCategory = category),
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            ),
            Expanded(
              child: AnimatedSwitcher(
                duration: const Duration(milliseconds: 220),
                child: data.isLoading
                    ? const Center(
                        key: ValueKey('loading'),
                        child: CircularProgressIndicator(
                          color: AppTheme.cyanAccent,
                        ),
                      )
                    : filtered.isEmpty
                        ? const _EmptyHistoryView(key: ValueKey('empty'))
                        : ListView.separated(
                            key: ValueKey(_selectedCategory?.name ?? 'all'),
                            padding: const EdgeInsets.fromLTRB(16, 6, 16, 24),
                            itemCount: filtered.length,
                            separatorBuilder: (_, _) =>
                                const SizedBox(height: 10),
                            itemBuilder: (context, index) {
                              final entry = filtered[index];
                              return RepaintBoundary(
                                child: _HistoryTile(
                                  key: ValueKey(entry.id),
                                  entry: entry,
                                ),
                              );
                            },
                          ),
              ),
            ),
          ],
        );
      },
    );
  }

  Future<void> _confirmClear(BuildContext context) async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Hapus Riwayat?'),
        content: const Text('Semua catatan aktivitas akan dihapus.'),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(ctx).pop(false),
            child: const Text('Batal'),
          ),
          ElevatedButton(
            onPressed: () => Navigator.of(ctx).pop(true),
            style: ElevatedButton.styleFrom(
              backgroundColor: AppTheme.statusDanger,
            ),
            child: const Text('Hapus'),
          ),
        ],
      ),
    );
    if (confirmed == true && context.mounted) {
      final result = await context.read<SmartRoomProvider>().clearHistory();
      if (!context.mounted) return;
      ScaffoldMessenger.of(context)
        ..hideCurrentSnackBar()
        ..showSnackBar(
          SnackBar(
            content: Text(result.message),
            backgroundColor:
                result.success ? AppTheme.navyPrimary : AppTheme.statusDanger,
            behavior: SnackBarBehavior.floating,
          ),
        );
    }
  }

  Future<void> _syncNow(BuildContext context) async {
    final result = await context.read<SmartRoomProvider>().syncPendingEvents();
    if (!context.mounted) return;
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(
        SnackBar(
          content: Text(result.message),
          backgroundColor:
              result.success ? AppTheme.navyPrimary : AppTheme.statusDanger,
          behavior: SnackBarBehavior.floating,
        ),
      );
  }
}

class _FilterChipItem extends StatelessWidget {
  const _FilterChipItem({
    required this.label,
    required this.selected,
    required this.onSelected,
  });

  final String label;
  final bool selected;
  final VoidCallback onSelected;

  @override
  Widget build(BuildContext context) {
    return ChoiceChip(
      label: Text(label),
      selected: selected,
      onSelected: (_) => onSelected(),
      selectedColor: AppTheme.navyPrimary,
      backgroundColor: AppTheme.cardBackground,
      labelStyle: TextStyle(
        color: selected ? AppTheme.baseWhite : AppTheme.textPrimary,
        fontWeight: FontWeight.w600,
        fontSize: 12,
      ),
      side: BorderSide(
        color: selected ? AppTheme.navyPrimary : AppTheme.borderSubtle,
      ),
    );
  }
}

class _HistoryTile extends StatelessWidget {
  const _HistoryTile({super.key, required this.entry});

  final HistoryEntry entry;

  @override
  Widget build(BuildContext context) {
    final color = _severityColor(entry.severity);
    final icon = _categoryIcon(entry.category);

    return Container(
      decoration: BoxDecoration(
        color: AppTheme.cardBackground,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: AppTheme.borderSubtle),
        boxShadow: AppTheme.softCardShadow,
      ),
      child: IntrinsicHeight(
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Container(
              width: 4,
              decoration: BoxDecoration(
                color: color,
                borderRadius: const BorderRadius.horizontal(
                  left: Radius.circular(16),
                ),
              ),
            ),
            Expanded(
              child: Padding(
                padding: const EdgeInsets.all(12),
                child: Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Container(
                      padding: const EdgeInsets.all(9),
                      decoration: BoxDecoration(
                        color: color.withValues(alpha: 0.12),
                        borderRadius: BorderRadius.circular(11),
                      ),
                      child: Icon(icon, color: color, size: 20),
                    ),
                    const SizedBox(width: 10),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Row(
                            children: [
                              Expanded(
                                child: Text(
                                  entry.title,
                                  style: const TextStyle(
                                    fontSize: 13.5,
                                    fontWeight: FontWeight.w700,
                                    color: AppTheme.textPrimary,
                                  ),
                                ),
                              ),
                              const SizedBox(width: 6),
                              Text(
                                entry.category.label,
                                style: TextStyle(
                                  fontSize: 11,
                                  fontWeight: FontWeight.w700,
                                  color: color,
                                ),
                              ),
                            ],
                          ),
                          const SizedBox(height: 3),
                          Text(
                            entry.description,
                            style: const TextStyle(
                              fontSize: 12,
                              color: AppTheme.textSecondary,
                            ),
                          ),
                          const SizedBox(height: 6),
                          Row(
                            mainAxisAlignment: MainAxisAlignment.spaceBetween,
                            children: [
                              Text(
                                formatDateTime(entry.timestamp),
                                style: const TextStyle(
                                  fontSize: 11,
                                  fontWeight: FontWeight.w600,
                                  color: AppTheme.textSecondary,
                                ),
                              ),
                              if (!entry.isSynced)
                                const Text(
                                  'Belum Sinkron',
                                  style: TextStyle(
                                    fontSize: 10.5,
                                    fontWeight: FontWeight.w700,
                                    color: AppTheme.statusWarning,
                                  ),
                                ),
                            ],
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Color _severityColor(HistorySeverity severity) {
    switch (severity) {
      case HistorySeverity.info:
        return AppTheme.cyanAccent;
      case HistorySeverity.warning:
        return AppTheme.statusWarning;
      case HistorySeverity.alert:
        return AppTheme.statusDanger;
    }
  }

  IconData _categoryIcon(HistoryCategory category) {
    switch (category) {
      case HistoryCategory.temperature:
        return Icons.thermostat_rounded;
      case HistoryCategory.humidity:
        return Icons.water_drop_rounded;
      case HistoryCategory.irObject:
        return Icons.sensors_rounded;
      case HistoryCategory.light:
        return Icons.light_mode_rounded;
      case HistoryCategory.buzzer:
        return Icons.notifications_active_rounded;
      case HistoryCategory.led:
        return Icons.lightbulb_rounded;
      case HistoryCategory.mode:
        return Icons.auto_mode_rounded;
      case HistoryCategory.settings:
        return Icons.tune_rounded;
    }
  }
}

class _EmptyHistoryView extends StatelessWidget {
  const _EmptyHistoryView({super.key});

  @override
  Widget build(BuildContext context) {
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(24),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(
              Icons.history_toggle_off_rounded,
              size: 48,
              color: AppTheme.statusOffline.withValues(alpha: 0.7),
            ),
            const SizedBox(height: 10),
            const Text(
              'Belum ada riwayat',
              style: TextStyle(
                fontSize: 14.5,
                fontWeight: FontWeight.w700,
                color: AppTheme.textPrimary,
              ),
            ),
          ],
        ),
      ),
    );
  }
}
