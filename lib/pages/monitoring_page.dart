import 'package:flutter/material.dart';
import '../models/sensor_model.dart';
import '../utils/app_theme.dart';
import '../utils/constants.dart';
import '../widgets/status_indicator.dart';
import 'sensor_detail_page.dart';

/// Halaman khusus Monitoring Sensor: DHT11, FC-51, dan LDR.
class MonitoringPage extends StatelessWidget {
  const MonitoringPage({
    super.key,
    required this.state,
    this.onUpdateLdrLimit,
    this.onOpenSettings,
    this.onRetryConnection,
  });

  final SmartRoomState state;
  final ValueChanged<int>? onUpdateLdrLimit;
  final VoidCallback? onOpenSettings;
  final VoidCallback? onRetryConnection;

  void _openDetail(BuildContext context, DeviceSensorSummary summary) {
    Navigator.of(context).push(
      MaterialPageRoute<void>(
        builder: (_) => SensorDetailPage(summary: summary),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final sensors = state.sensors;
    final settings = state.settings;

    return ListView(
      padding: const EdgeInsets.fromLTRB(16, 16, 16, 24),
      children: [
        SystemStatusBanner(state: state, onRetry: onRetryConnection),
        if (state.isMockup ||
            state.errorMessage != null ||
            state.isLoading ||
            !state.isEspOnline)
          const SizedBox(height: 14),
        _Dht11MonitoringCard(
          sensors: sensors,
          settings: settings,
          onInspectTemp: () => _openDetail(
            context,
            DeviceSensorSummary.temperatureFromState(state),
          ),
          onInspectHumidity: () => _openDetail(
            context,
            DeviceSensorSummary.humidityFromState(state),
          ),
        ),
        const SizedBox(height: 14),
        _Fc51MonitoringCard(
          sensors: sensors,
          onInspectDetail: () => _openDetail(
            context,
            DeviceSensorSummary.fc51FromState(state),
          ),
        ),
        const SizedBox(height: 14),
        _LdrMonitoringCard(
          sensors: sensors,
          settings: settings,
          onUpdateLdrLimit: onUpdateLdrLimit,
          onOpenSettings: onOpenSettings,
          onInspectDetail: () => _openDetail(
            context,
            DeviceSensorSummary.lightFromState(state),
          ),
        ),
      ],
    );
  }
}

class _Dht11MonitoringCard extends StatelessWidget {
  const _Dht11MonitoringCard({
    required this.sensors,
    required this.settings,
    required this.onInspectTemp,
    required this.onInspectHumidity,
  });

  final SensorData? sensors;
  final RoomSettings settings;
  final VoidCallback onInspectTemp;
  final VoidCallback onInspectHumidity;

  @override
  Widget build(BuildContext context) {
    final temp = sensors?.temperature;
    final hum = sensors?.humidity;
    final tempAlert = temp != null && temp >= settings.temperatureLimit;
    final humAlert = hum != null && hum >= settings.humidityLimit;

    return Card(
      child: Padding(
        padding: const EdgeInsets.all(18),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Container(
                  padding: const EdgeInsets.all(10),
                  decoration: BoxDecoration(
                    color: AppTheme.cyanAccent.withValues(alpha: 0.12),
                    borderRadius: BorderRadius.circular(12),
                  ),
                  child: const Icon(
                    Icons.thermostat_auto_rounded,
                    color: AppTheme.cyanAccent,
                  ),
                ),
                const SizedBox(width: 12),
                const Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        'Sensor DHT11 (Suhu & Kelembapan)',
                        style: TextStyle(
                          fontSize: 15,
                          fontWeight: FontWeight.w800,
                          color: AppTheme.textPrimary,
                        ),
                      ),
                      Text(
                        'Pin Data: ${AppConstants.pinDht11}',
                        style: TextStyle(
                          fontSize: 12,
                          color: AppTheme.textSecondary,
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ),
            const SizedBox(height: 16),
            InkWell(
              borderRadius: BorderRadius.circular(14),
              onTap: onInspectTemp,
              child: _MetricProgressRow(
                label: 'Suhu Ruangan',
                valueText:
                    temp != null ? '${temp.toStringAsFixed(1)} °C' : '-- °C',
                limitText:
                    'Batas: ${settings.temperatureLimit.toStringAsFixed(1)} °C',
                progress: temp != null ? (temp / 50.0).clamp(0.0, 1.0) : 0.0,
                isAlert: tempAlert,
                hasData: temp != null,
                alertColor: AppTheme.statusDanger,
              ),
            ),
            const SizedBox(height: 14),
            InkWell(
              borderRadius: BorderRadius.circular(14),
              onTap: onInspectHumidity,
              child: _MetricProgressRow(
                label: 'Kelembapan Udara',
                valueText:
                    hum != null ? '${hum.toStringAsFixed(1)} %' : '-- %',
                limitText:
                    'Batas: ${settings.humidityLimit.toStringAsFixed(1)} %',
                progress: hum != null ? (hum / 100.0).clamp(0.0, 1.0) : 0.0,
                isAlert: humAlert,
                hasData: hum != null,
                alertColor: AppTheme.statusWarning,
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _MetricProgressRow extends StatelessWidget {
  const _MetricProgressRow({
    required this.label,
    required this.valueText,
    required this.limitText,
    required this.progress,
    required this.isAlert,
    required this.hasData,
    required this.alertColor,
  });

  final String label;
  final String valueText;
  final String limitText;
  final double progress;
  final bool isAlert;
  final bool hasData;
  final Color alertColor;

  @override
  Widget build(BuildContext context) {
    final activeColor = !hasData
        ? AppTheme.statusOffline
        : (isAlert ? alertColor : AppTheme.statusNormal);

    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: AppTheme.background,
        borderRadius: BorderRadius.circular(14),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Text(
                label,
                style: const TextStyle(
                  fontSize: 13.5,
                  fontWeight: FontWeight.w700,
                  color: AppTheme.textPrimary,
                ),
              ),
              StatusIndicator(
                label: !hasData
                    ? 'Belum Tersedia'
                    : (isAlert ? 'Melewati Batas' : 'Normal'),
                tone: !hasData
                    ? IndicatorTone.offline
                    : (isAlert ? IndicatorTone.danger : IndicatorTone.normal),
                compact: true,
              ),
            ],
          ),
          const SizedBox(height: 8),
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            crossAxisAlignment: CrossAxisAlignment.end,
            children: [
              AnimatedSwitcher(
                duration: const Duration(milliseconds: 250),
                child: Text(
                  valueText,
                  key: ValueKey(valueText),
                  style: const TextStyle(
                    fontSize: 24,
                    fontWeight: FontWeight.w800,
                    color: AppTheme.navyPrimary,
                    fontFeatures: [FontFeature.tabularFigures()],
                  ),
                ),
              ),
              Text(
                limitText,
                style: const TextStyle(
                  fontSize: 12,
                  fontWeight: FontWeight.w600,
                  color: AppTheme.textSecondary,
                ),
              ),
            ],
          ),
          const SizedBox(height: 10),
          ClipRRect(
            borderRadius: BorderRadius.circular(999),
            child: TweenAnimationBuilder<double>(
              tween: Tween<double>(begin: 0, end: progress),
              duration: const Duration(milliseconds: 420),
              curve: Curves.easeOutCubic,
              builder: (context, value, _) {
                return LinearProgressIndicator(
                  value: value,
                  minHeight: 8,
                  backgroundColor: AppTheme.borderSubtle,
                  color: activeColor,
                );
              },
            ),
          ),
        ],
      ),
    );
  }
}

class _Fc51MonitoringCard extends StatelessWidget {
  const _Fc51MonitoringCard({
    required this.sensors,
    required this.onInspectDetail,
  });

  final SensorData? sensors;
  final VoidCallback onInspectDetail;

  @override
  Widget build(BuildContext context) {
    final detected = sensors?.irDetected;
    final hasData = detected != null;
    final toneColor = !hasData
        ? AppTheme.statusOffline
        : (detected ? AppTheme.statusWarning : AppTheme.statusNormal);

    return Card(
      child: InkWell(
        borderRadius: BorderRadius.circular(20),
        onTap: onInspectDetail,
        child: Padding(
          padding: const EdgeInsets.all(18),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  Container(
                    padding: const EdgeInsets.all(10),
                    decoration: BoxDecoration(
                      color: AppTheme.navyPrimary.withValues(alpha: 0.1),
                      borderRadius: BorderRadius.circular(12),
                    ),
                    child: const Icon(
                      Icons.sensors_rounded,
                      color: AppTheme.navyPrimary,
                    ),
                  ),
                  const SizedBox(width: 12),
                  const Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          'Sensor FC-51 (Deteksi Objek IR)',
                          style: TextStyle(
                            fontSize: 15,
                            fontWeight: FontWeight.w800,
                            color: AppTheme.textPrimary,
                          ),
                        ),
                        Text(
                          'Pin OUT: ${AppConstants.pinFc51}',
                          style: TextStyle(
                            fontSize: 12,
                            color: AppTheme.textSecondary,
                          ),
                        ),
                      ],
                    ),
                  ),
                  const Icon(
                    Icons.chevron_right_rounded,
                    color: AppTheme.textSecondary,
                  ),
                ],
              ),
              const SizedBox(height: 16),
              AnimatedContainer(
                duration: const Duration(milliseconds: 300),
                padding: const EdgeInsets.all(16),
                decoration: BoxDecoration(
                  color: toneColor.withValues(alpha: 0.08),
                  borderRadius: BorderRadius.circular(16),
                  border: Border.all(
                    color: toneColor.withValues(alpha: 0.35),
                  ),
                ),
                child: Row(
                  children: [
                    AnimatedScale(
                      scale: detected == true ? 1.07 : 1.0,
                      duration: const Duration(milliseconds: 280),
                      curve: Curves.easeOutBack,
                      child: AnimatedContainer(
                        duration: const Duration(milliseconds: 300),
                        width: 60,
                        height: 60,
                        padding: const EdgeInsets.all(6),
                        decoration: BoxDecoration(
                          color: toneColor.withValues(alpha: 0.1),
                          shape: BoxShape.circle,
                          border: Border.all(
                            color: toneColor.withValues(alpha: 0.25),
                          ),
                        ),
                        child: Container(
                          decoration: BoxDecoration(
                            color: toneColor.withValues(alpha: 0.18),
                            shape: BoxShape.circle,
                          ),
                          child: AnimatedSwitcher(
                            duration: const Duration(milliseconds: 220),
                            transitionBuilder: (child, animation) =>
                                ScaleTransition(scale: animation, child: child),
                            child: Icon(
                              !hasData
                                  ? Icons.help_outline_rounded
                                  : (detected
                                      ? Icons.visibility_rounded
                                      : Icons.check_circle_outline_rounded),
                              key: ValueKey(detected),
                              color: toneColor,
                              size: 26,
                            ),
                          ),
                        ),
                      ),
                    ),
                    const SizedBox(width: 14),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            !hasData
                                ? 'Status Belum Tersedia'
                                : (detected
                                    ? 'Objek Terdeteksi'
                                    : 'Tidak Terdeteksi'),
                            style: TextStyle(
                              fontSize: 16.5,
                              fontWeight: FontWeight.w800,
                              color: toneColor,
                            ),
                          ),
                          const SizedBox(height: 4),
                          Text(
                            !hasData
                                ? 'Menunggu pembacaan logika digital dari GPIO 27.'
                                : (detected
                                    ? 'Sensor inframerah mendeteksi objek di sekitar sensor dan mencatatnya ke riwayat.'
                                    : 'Area pantauan sensor FC-51 dalam kondisi bebas objek.'),
                            style: const TextStyle(
                              fontSize: 12.5,
                              color: AppTheme.textSecondary,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _LdrMonitoringCard extends StatelessWidget {
  const _LdrMonitoringCard({
    required this.sensors,
    required this.settings,
    required this.onInspectDetail,
    this.onUpdateLdrLimit,
    this.onOpenSettings,
  });

  final SensorData? sensors;
  final RoomSettings settings;
  final VoidCallback onInspectDetail;
  final ValueChanged<int>? onUpdateLdrLimit;
  final VoidCallback? onOpenSettings;

  @override
  Widget build(BuildContext context) {
    final ldr = sensors?.ldrValue;
    final condition = sensors?.classifyLight(settings.ldrLimit);
    final progress = ldr != null
        ? (ldr / AppConstants.ldrMaxAdc).clamp(0.0, 1.0)
        : 0.0;

    final IndicatorTone tone;
    final Color barColor;
    switch (condition) {
      case LightCondition.bright:
        tone = IndicatorTone.normal;
        barColor = AppTheme.statusNormal;
      case LightCondition.dim:
        tone = IndicatorTone.info;
        barColor = AppTheme.cyanAccent;
      case LightCondition.dark:
        tone = IndicatorTone.warning;
        barColor = AppTheme.statusWarning;
      case null:
        tone = IndicatorTone.offline;
        barColor = AppTheme.statusOffline;
    }

    return Card(
      child: InkWell(
        borderRadius: BorderRadius.circular(20),
        onTap: onInspectDetail,
        child: Padding(
          padding: const EdgeInsets.all(18),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  Container(
                    padding: const EdgeInsets.all(10),
                    decoration: BoxDecoration(
                      color: AppTheme.statusWarning.withValues(alpha: 0.14),
                      borderRadius: BorderRadius.circular(12),
                    ),
                    child: const Icon(
                      Icons.light_mode_rounded,
                      color: AppTheme.statusWarning,
                    ),
                  ),
                  const SizedBox(width: 12),
                  const Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          'Sensor LDR (Intensitas Cahaya Relatif)',
                          style: TextStyle(
                            fontSize: 15,
                            fontWeight: FontWeight.w800,
                            color: AppTheme.textPrimary,
                          ),
                        ),
                        Text(
                          'Pin AO: ${AppConstants.pinLdr} • ADC 12-bit (0–4095)',
                          style: TextStyle(
                            fontSize: 12,
                            color: AppTheme.textSecondary,
                          ),
                        ),
                      ],
                    ),
                  ),
                  const Icon(
                    Icons.chevron_right_rounded,
                    color: AppTheme.textSecondary,
                  ),
                ],
              ),
              const SizedBox(height: 16),
              Container(
                padding: const EdgeInsets.all(14),
                decoration: BoxDecoration(
                  color: AppTheme.background,
                  borderRadius: BorderRadius.circular(14),
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        AnimatedSwitcher(
                          duration: const Duration(milliseconds: 250),
                          child: Text(
                            ldr != null ? '$ldr ADC' : '-- ADC',
                            key: ValueKey(ldr),
                            style: const TextStyle(
                              fontSize: 25,
                              fontWeight: FontWeight.w800,
                              color: AppTheme.navyPrimary,
                              fontFeatures: [FontFeature.tabularFigures()],
                            ),
                          ),
                        ),
                        StatusIndicator(
                          label: condition?.label ?? 'Belum Tersedia',
                          tone: tone,
                        ),
                      ],
                    ),
                    const SizedBox(height: 12),
                    ClipRRect(
                      borderRadius: BorderRadius.circular(999),
                      child: TweenAnimationBuilder<double>(
                        tween: Tween<double>(begin: 0, end: progress),
                        duration: const Duration(milliseconds: 420),
                        curve: Curves.easeOutCubic,
                        builder: (context, value, _) {
                          return LinearProgressIndicator(
                            value: value,
                            minHeight: 10,
                            backgroundColor: AppTheme.borderSubtle,
                            color: barColor,
                          );
                        },
                      ),
                    ),
                    const SizedBox(height: 8),
                    const Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        Text(
                          '0 (Gelap)',
                          style: TextStyle(
                            fontSize: 11.5,
                            color: AppTheme.textSecondary,
                          ),
                        ),
                        Text(
                          '4095 (Terang)',
                          style: TextStyle(
                            fontSize: 11.5,
                            color: AppTheme.textSecondary,
                          ),
                        ),
                      ],
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 12),
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  Expanded(
                    child: Text(
                      'Batas Gelap: < ${settings.ldrLimit} ADC (nilai mentah, belum dikalibrasi)',
                      style: const TextStyle(
                        fontSize: 12,
                        color: AppTheme.textSecondary,
                      ),
                    ),
                  ),
                  TextButton.icon(
                    onPressed: onOpenSettings ??
                        (onUpdateLdrLimit != null
                            ? () => _showQuickLdrDialog(context)
                            : null),
                    icon: const Icon(Icons.tune_rounded, size: 16),
                    label: const Text('Atur Batas'),
                  ),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }

  Future<void> _showQuickLdrDialog(BuildContext context) async {
    int tempLimit = settings.ldrLimit;
    await showDialog<void>(
      context: context,
      builder: (ctx) {
        return StatefulBuilder(
          builder: (ctx, setModalState) {
            return AlertDialog(
              title: const Text('Atur Batas Cahaya LDR'),
              content: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Text(
                    '$tempLimit ADC',
                    style: const TextStyle(
                      fontSize: 22,
                      fontWeight: FontWeight.w800,
                      color: AppTheme.navyPrimary,
                    ),
                  ),
                  Slider(
                    value: tempLimit.toDouble(),
                    min: 200,
                    max: 3800,
                    divisions: 72,
                    onChanged: (val) {
                      setModalState(() => tempLimit = val.round());
                    },
                  ),
                  const Text(
                    'Kondisi dianggap Gelap jika nilai ADC mentah di bawah batas.',
                    style: TextStyle(
                      fontSize: 12,
                      color: AppTheme.textSecondary,
                    ),
                  ),
                ],
              ),
              actions: [
                TextButton(
                  onPressed: () => Navigator.of(ctx).pop(),
                  child: const Text('Batal'),
                ),
                ElevatedButton(
                  onPressed: () {
                    onUpdateLdrLimit?.call(tempLimit);
                    Navigator.of(ctx).pop();
                  },
                  child: const Text('Simpan'),
                ),
              ],
            );
          },
        );
      },
    );
  }
}
