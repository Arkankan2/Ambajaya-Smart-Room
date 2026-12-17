import 'package:flutter/material.dart';
import '../models/sensor_model.dart';
import '../utils/app_theme.dart';
import '../widgets/status_indicator.dart';

/// Halaman detail sensor/perangkat yang menerima passing object model [DeviceSensorSummary].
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
        return AppTheme.statusNormal;
      case SensorHealth.warning:
        return AppTheme.statusWarning;
      case SensorHealth.danger:
        return AppTheme.statusDanger;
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
      appBar: AppBar(
        title: Text(summary.title),
      ),
      body: SafeArea(
        child: ListView(
          padding: const EdgeInsets.fromLTRB(16, 16, 16, 28),
          children: [
            Container(
              padding: const EdgeInsets.all(20),
              decoration: BoxDecoration(
                gradient: const LinearGradient(
                  colors: [
                    AppTheme.navyDark,
                    AppTheme.navyPrimary,
                    AppTheme.navySurface,
                  ],
                  begin: Alignment.topLeft,
                  end: Alignment.bottomRight,
                ),
                borderRadius: BorderRadius.circular(22),
                boxShadow: AppTheme.softCardShadow,
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      Container(
                        padding: const EdgeInsets.all(12),
                        decoration: BoxDecoration(
                          color: accent.withValues(alpha: 0.2),
                          borderRadius: BorderRadius.circular(14),
                          border: Border.all(
                            color: accent.withValues(alpha: 0.45),
                          ),
                        ),
                        child: Icon(_icon, color: Colors.white, size: 28),
                      ),
                      const SizedBox(width: 12),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              summary.moduleName,
                              style: const TextStyle(
                                color: Colors.white,
                                fontSize: 17,
                                fontWeight: FontWeight.w800,
                              ),
                            ),
                            const SizedBox(height: 2),
                            Text(
                              'Pin ESP32: ${summary.pinLabel}',
                              style: const TextStyle(
                                color: Color(0xFFBAE6FD),
                                fontSize: 12.5,
                              ),
                            ),
                          ],
                        ),
                      ),
                      StatusIndicator(
                        label: summary.statusLabel,
                        tone: _tone,
                      ),
                    ],
                  ),
                  const SizedBox(height: 20),
                  Row(
                    crossAxisAlignment: CrossAxisAlignment.baseline,
                    textBaseline: TextBaseline.alphabetic,
                    children: [
                      Text(
                        summary.valueText,
                        style: const TextStyle(
                          color: Colors.white,
                          fontSize: 40,
                          fontWeight: FontWeight.w800,
                          fontFeatures: [FontFeature.tabularFigures()],
                        ),
                      ),
                      if (summary.unit.isNotEmpty) ...[
                        const SizedBox(width: 8),
                        Text(
                          summary.unit,
                          style: const TextStyle(
                            color: Color(0xFF7DD3FC),
                            fontSize: 18,
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                      ],
                    ],
                  ),
                  if (summary.progress != null) ...[
                    const SizedBox(height: 14),
                    ClipRRect(
                      borderRadius: BorderRadius.circular(999),
                      child: TweenAnimationBuilder<double>(
                        tween: Tween<double>(begin: 0, end: summary.progress!),
                        duration: const Duration(milliseconds: 420),
                        curve: Curves.easeOutCubic,
                        builder: (context, value, _) {
                          return LinearProgressIndicator(
                            value: value,
                            minHeight: 8,
                            backgroundColor:
                                Colors.white.withValues(alpha: 0.16),
                            color: accent,
                          );
                        },
                      ),
                    ),
                  ],
                ],
              ),
            ),
            const SizedBox(height: 16),
            _DetailInfoCard(
              title: 'Ringkasan Kondisi',
              children: [
                _InfoRow(label: 'ID Sensor', value: summary.id),
                _InfoRow(label: 'Ambang Batas', value: summary.thresholdText),
                _InfoRow(
                  label: 'Pembaruan Terakhir',
                  value: formatDateTime(summary.lastUpdate),
                ),
                const SizedBox(height: 10),
                Text(
                  summary.description,
                  style: const TextStyle(
                    fontSize: 13,
                    color: AppTheme.textPrimary,
                    height: 1.45,
                  ),
                ),
              ],
            ),
            const SizedBox(height: 14),
            _DetailInfoCard(
              title: 'Catatan Teknis Perangkat Keras',
              children: [
                Text(
                  summary.technicalNotes,
                  style: const TextStyle(
                    fontSize: 13,
                    color: AppTheme.textSecondary,
                    height: 1.45,
                  ),
                ),
              ],
            ),
            const SizedBox(height: 18),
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

class _DetailInfoCard extends StatelessWidget {
  const _DetailInfoCard({
    required this.title,
    required this.children,
  });

  final String title;
  final List<Widget> children;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(18),
      decoration: BoxDecoration(
        color: AppTheme.cardBackground,
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: AppTheme.borderSubtle),
        boxShadow: AppTheme.softCardShadow,
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            title,
            style: const TextStyle(
              fontSize: 15,
              fontWeight: FontWeight.w800,
              color: AppTheme.navyDark,
            ),
          ),
          const SizedBox(height: 12),
          ...children,
        ],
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
      padding: const EdgeInsets.symmetric(vertical: 5),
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
