import 'package:flutter/material.dart';
import '../models/sensor_model.dart';
import '../utils/app_theme.dart';
import '../widgets/status_indicator.dart';

/// Halaman detail sensor ringkas dengan passing object model [DeviceSensorSummary].
class SensorDetailPage extends StatelessWidget {
  const SensorDetailPage({
    super.key,
    required this.summary,
  });

  final DeviceSensorSummary summary;

  IndicatorTone get _tone {
    switch (summary.health) {
      case SensorHealth.normal:
        return IndicatorTone.normal;
      case SensorHealth.warning:
        return IndicatorTone.warning;
      case SensorHealth.danger:
        return IndicatorTone.danger;
      case SensorHealth.offline:
        return IndicatorTone.offline;
      case SensorHealth.info:
        return IndicatorTone.info;
    }
  }

  Color get _accentColor {
    switch (summary.health) {
      case SensorHealth.normal:
        return AppTheme.cyanAccent;
      case SensorHealth.warning:
        return AppTheme.statusWarning;
      case SensorHealth.danger:
        return AppTheme.navyDark;
      case SensorHealth.offline:
        return AppTheme.statusOffline;
      case SensorHealth.info:
        return AppTheme.cyanAccent;
    }
  }

  IconData get _icon {
    switch (summary.kind) {
      case SensorKind.temperature:
        return Icons.thermostat_rounded;
      case SensorKind.humidity:
        return Icons.water_drop_rounded;
      case SensorKind.light:
        return Icons.light_mode_rounded;
      case SensorKind.irObject:
        return Icons.sensors_rounded;
    }
  }

  @override
  Widget build(BuildContext context) {
    final accent = _accentColor;

    return Scaffold(
      appBar: AppBar(title: Text(summary.title)),
      body: SafeArea(
        child: ListView(
          padding: const EdgeInsets.fromLTRB(16, 16, 16, 24),
          children: [
            Container(
              padding: const EdgeInsets.all(18),
              decoration: BoxDecoration(
                gradient: const LinearGradient(
                  colors: [AppTheme.navyDark, AppTheme.navyPrimary],
                  begin: Alignment.topLeft,
                  end: Alignment.bottomRight,
                ),
                borderRadius: BorderRadius.circular(20),
                boxShadow: AppTheme.softCardShadow,
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      Container(
                        padding: const EdgeInsets.all(10),
                        decoration: BoxDecoration(
                          color: accent.withValues(alpha: 0.2),
                          borderRadius: BorderRadius.circular(12),
                        ),
                        child: Icon(_icon, color: AppTheme.baseWhite, size: 24),
                      ),
                      const SizedBox(width: 12),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              summary.moduleName,
                              style: const TextStyle(
                                color: AppTheme.baseWhite,
                                fontSize: 16,
                                fontWeight: FontWeight.w800,
                              ),
                            ),
                            Text(
                              'Pin ESP32: ${summary.pinLabel}',
                              style: const TextStyle(
                                color: AppTheme.textOnDarkMuted,
                                fontSize: 12,
                              ),
                            ),
                          ],
                        ),
                      ),
                      StatusIndicator(
                        label: summary.statusLabel,
                        tone: _tone,
                        compact: true,
                        onDark: true,
                      ),
                    ],
                  ),
                  const SizedBox(height: 16),
                  Row(
                    crossAxisAlignment: CrossAxisAlignment.baseline,
                    textBaseline: TextBaseline.alphabetic,
                    children: [
                      Text(
                        summary.valueText,
                        style: const TextStyle(
                          color: AppTheme.baseWhite,
                          fontSize: 36,
                          fontWeight: FontWeight.w800,
                          fontFeatures: [FontFeature.tabularFigures()],
                        ),
                      ),
                      if (summary.unit.isNotEmpty) ...[
                        const SizedBox(width: 6),
                        Text(
                          summary.unit,
                          style: const TextStyle(
                            color: AppTheme.cyanBright,
                            fontSize: 16,
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                      ],
                    ],
                  ),
                  if (summary.progress != null) ...[
                    const SizedBox(height: 12),
                    ClipRRect(
                      borderRadius: BorderRadius.circular(999),
                      child: LinearProgressIndicator(
                        value: summary.progress,
                        minHeight: 7,
                        backgroundColor: AppTheme.baseWhite.withValues(alpha: 0.16),
                        color: AppTheme.cyanAccent,
                      ),
                    ),
                  ],
                ],
              ),
            ),
            const SizedBox(height: 14),
            Card(
              child: Padding(
                padding: const EdgeInsets.all(16),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    _InfoRow(label: 'ID', value: summary.id),
                    _InfoRow(label: 'Ambang Batas', value: summary.thresholdText),
                    _InfoRow(
                      label: 'Update',
                      value: formatDateTime(summary.lastUpdate),
                    ),
                    const Divider(height: 20, color: AppTheme.borderSubtle),
                    Text(
                      summary.description,
                      style: const TextStyle(
                        fontSize: 13,
                        color: AppTheme.textPrimary,
                      ),
                    ),
                    const SizedBox(height: 8),
                    Text(
                      summary.technicalNotes,
                      style: const TextStyle(
                        fontSize: 12,
                        color: AppTheme.textSecondary,
                      ),
                    ),
                  ],
                ),
              ),
            ),
            const SizedBox(height: 16),
            ElevatedButton.icon(
              onPressed: () => Navigator.of(context).pop(),
              icon: const Icon(Icons.arrow_back_rounded),
              label: const Text('Kembali'),
            ),
          ],
        ),
      ),
    );
  }
}

class _InfoRow extends StatelessWidget {
  const _InfoRow({
    required this.label,
    required this.value,
  });

  final String label;
  final String value;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 4),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: [
          Text(
            label,
            style: const TextStyle(
              fontSize: 12.5,
              color: AppTheme.textSecondary,
            ),
          ),
          const SizedBox(width: 12),
          Flexible(
            child: Text(
              value,
              textAlign: TextAlign.end,
              style: const TextStyle(
                fontSize: 12.5,
                fontWeight: FontWeight.w700,
                color: AppTheme.navyPrimary,
              ),
            ),
          ),
        ],
      ),
    );
  }
}
