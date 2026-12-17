import 'package:flutter/material.dart';
import '../models/sensor_model.dart';
import '../utils/app_theme.dart';
import '../widgets/status_indicator.dart';

/// Halaman Riwayat Aktivitas sensor, buzzer, dan perubahan mode.
class HistoryScreen extends StatefulWidget {
  const HistoryScreen({
    super.key,
    required this.state,
    required this.entries,
    this.isLoadingHistory = false,
    this.onClearHistory,
  });

  final SmartRoomState state;
  final List<HistoryEntry> entries;
  final bool isLoadingHistory;
  final Future<void> Function()? onClearHistory;

  @override
  State<HistoryScreen> createState() => _HistoryScreenState();
}

class _HistoryScreenState extends State<HistoryScreen> {
  HistoryCategory? _selectedCategory;
  List<HistoryEntry> _cachedFiltered = const [];
  List<HistoryEntry>? _lastSourceEntries;
  HistoryCategory? _lastFilteredCategory;

  List<HistoryEntry> get _filteredEntries {
    if (identical(_lastSourceEntries, widget.entries) &&
        _lastFilteredCategory == _selectedCategory) {
      return _cachedFiltered;
    }
    _lastSourceEntries = widget.entries;
    _lastFilteredCategory = _selectedCategory;
    _cachedFiltered = _selectedCategory == null
        ? widget.entries
        : widget.entries
            .where((item) => item.category == _selectedCategory)
            .toList(growable: false);
    return _cachedFiltered;
  }

  @override
  Widget build(BuildContext context) {
    final filtered = _filteredEntries;

    return Column(
      children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(16, 16, 16, 8),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              if (widget.state.isMockup) ...[
                const MockupDataBanner(),
                const SizedBox(height: 12),
              ],
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  const Text(
                    'Log Aktivitas Sistem',
                    style: TextStyle(
                      fontSize: 16,
                      fontWeight: FontWeight.w800,
                      color: AppTheme.navyDark,
                    ),
                  ),
                  if (widget.onClearHistory != null &&
                      widget.entries.isNotEmpty)
                    TextButton.icon(
                      onPressed: () => _confirmClear(context),
                      icon: const Icon(Icons.delete_outline_rounded, size: 18),
                      label: const Text('Bersihkan'),
                    ),
                ],
              ),
              const SizedBox(height: 8),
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
            child: widget.isLoadingHistory
                ? const Center(
                    key: ValueKey('loading'),
                    child: CircularProgressIndicator(color: AppTheme.cyanAccent),
                  )
                : filtered.isEmpty
                    ? const _EmptyHistoryView(key: ValueKey('empty'))
                    : ListView.separated(
                        key: ValueKey(_selectedCategory?.name ?? 'all'),
                        padding: const EdgeInsets.fromLTRB(16, 8, 16, 24),
                        itemCount: filtered.length,
                        separatorBuilder: (_, _) => const SizedBox(height: 10),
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
  }

  Future<void> _confirmClear(BuildContext context) async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Hapus Riwayat?'),
        content: const Text(
          'Seluruh catatan log aktivitas pada node riwayat akan dihapus.',
        ),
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
    if (confirmed == true) {
      await widget.onClearHistory?.call();
    }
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
        color: selected ? Colors.white : AppTheme.textPrimary,
        fontWeight: FontWeight.w600,
        fontSize: 12.5,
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
        borderRadius: BorderRadius.circular(18),
        border: Border.all(color: AppTheme.borderSubtle),
        boxShadow: AppTheme.softCardShadow,
      ),
      child: IntrinsicHeight(
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Container(
              width: 5,
              decoration: BoxDecoration(
                color: color,
                borderRadius: const BorderRadius.horizontal(
                  left: Radius.circular(18),
                ),
              ),
            ),
            Expanded(
              child: Padding(
                padding: const EdgeInsets.all(14),
                child: Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Container(
                      padding: const EdgeInsets.all(10),
                      decoration: BoxDecoration(
                        color: color.withValues(alpha: 0.12),
                        borderRadius: BorderRadius.circular(12),
                      ),
                      child: Icon(icon, color: color, size: 22),
                    ),
                    const SizedBox(width: 12),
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
                                    fontSize: 14,
                                    fontWeight: FontWeight.w700,
                                    color: AppTheme.textPrimary,
                                  ),
                                ),
                              ),
                              const SizedBox(width: 6),
                              Container(
                                padding: const EdgeInsets.symmetric(
                                  horizontal: 8,
                                  vertical: 3,
                                ),
                                decoration: BoxDecoration(
                                  color: color.withValues(alpha: 0.1),
                                  borderRadius: BorderRadius.circular(999),
                                ),
                                child: Text(
                                  entry.category.label,
                                  style: TextStyle(
                                    fontSize: 10.5,
                                    fontWeight: FontWeight.w700,
                                    color: color,
                                  ),
                                ),
                              ),
                            ],
                          ),
                          const SizedBox(height: 4),
                          Text(
                            entry.description,
                            style: const TextStyle(
                              fontSize: 12.5,
                              color: AppTheme.textSecondary,
                            ),
                          ),
                          const SizedBox(height: 8),
                          Row(
                            children: [
                              const Icon(
                                Icons.access_time_rounded,
                                size: 13.5,
                                color: AppTheme.textSecondary,
                              ),
                              const SizedBox(width: 4),
                              Text(
                                formatDateTime(entry.timestamp),
                                style: const TextStyle(
                                  fontSize: 11.5,
                                  fontWeight: FontWeight.w600,
                                  color: AppTheme.textSecondary,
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
              size: 54,
              color: AppTheme.statusOffline.withValues(alpha: 0.7),
            ),
            const SizedBox(height: 12),
            const Text(
              'Belum ada riwayat aktivitas',
              style: TextStyle(
                fontSize: 15,
                fontWeight: FontWeight.w700,
                color: AppTheme.textPrimary,
              ),
            ),
            const SizedBox(height: 4),
            const Text(
              'Perubahan ambang sensor, deteksi FC-51, cahaya, buzzer, dan mode akan tercatat di sini.',
              textAlign: TextAlign.center,
              style: TextStyle(
                fontSize: 12.5,
                color: AppTheme.textSecondary,
              ),
            ),
          ],
        ),
      ),
    );
  }
}
