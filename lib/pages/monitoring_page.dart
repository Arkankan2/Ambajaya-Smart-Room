import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import '../models/sensor_model.dart';
import '../state/smart_room_provider.dart';
import '../utils/app_theme.dart';
import '../utils/constants.dart';
import '../widgets/status_indicator.dart';
import 'sensor_detail_page.dart';

/// Halaman Monitoring Sensor dengan tampilan ringkas: DHT11, FC-51, dan LDR.
class MonitoringPage extends StatelessWidget {
  const MonitoringPage({
    super.key,
    this.onOpenSettings,
  });

  final VoidCallback? onOpenSettings;

  void _openDetail(BuildContext context, DeviceSensorSummary summary) {
    Navigator.of(context).push(
      MaterialPageRoute<void>(
        builder: (_) => SensorDetailPage(summary: summary),
      ),
    );
  }

  Future<void> _handleUpdateLdrLimit(BuildContext context, int newLimit) async {
    final result =
        await context.read<SmartRoomProvider>().updateLdrLimit(newLimit);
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

  @override
  Widget build(BuildContext context) {
    final state =
        context.select<SmartRoomProvider, SmartRoomState>((p) => p.roomState);
    final sensors = state.sensors;
    final settings = state.settings;

    return ListView(
      padding: const EdgeInsets.fromLTRB(16, 14, 16, 24),
      children: [
        SystemStatusBanner(
          state: state,
          onRetry: () => context.read<SmartRoomProvider>().retryConnection(),
        ),
        if (state.isMockup ||
            state.errorMessage != null ||
            state.isLoading ||
            !state.isEspOnline)
          const SizedBox(height: 12),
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
        const SizedBox(height: 12),
        _Fc51MonitoringCard(
          sensors: sensors,
          onInspectDetail: () => _openDetail(
            context,
            DeviceSensorSummary.fc51FromState(state),
          ),
        ),
        const SizedBox(height: 12),
        _LdrMonitoringCard(
          sensors: sensors,
          settings: settings,
          onUpdateLdrLimit: (val) => _handleUpdateLdrLimit(context, val),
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
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            _SensorCardTitle(
              icon: Icons.thermostat_auto_rounded,
              iconColor: AppTheme.cyanAccent,
              title: 'DHT11 • Suhu & Kelembapan',
              subtitle: AppConstants.pinDht11,
            ),
            const SizedBox(height: 14),
            InkWell(
              borderRadius: BorderRadius.circular(14),
              onTap: onInspectTemp,
              child: _MetricProgressRow(
                label: 'Suhu',
                valueText:
                    temp != null ? '${temp.toStringAsFixed(1)} °C' : '-- °C',
                limitText:
                    'Batas ${settings.temperatureLimit.toStringAsFixed(1)} °C',
                progress: temp != null ? (temp / 50.0).clamp(0.0, 1.0) : 0.0,
                isAlert: tempAlert,
                hasData: temp != null,
                alertColor: AppTheme.statusDanger,
              ),
            ),
            const SizedBox(height: 12),
            InkWell(
              borderRadius: BorderRadius.circular(14),
              onTap: onInspectHumidity,
              child: _MetricProgressRow(
                label: 'Kelembapan',
                valueText:
                    hum != null ? '${hum.toStringAsFixed(1)} %' : '-- %',
                limitText:
                    'Batas ${settings.humidityLimit.toStringAsFixed(1)} %',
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
      padding: const EdgeInsets.all(12),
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
                    ? 'Kosong'
                    : (isAlert ? 'Melewati Batas' : 'Normal'),
                tone: !hasData
                    ? IndicatorTone.offline
                    : (isAlert ? IndicatorTone.danger : IndicatorTone.normal),
                compact: true,
              ),
            ],
          ),
          const SizedBox(height: 6),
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
                    fontSize: 22,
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
          const SizedBox(height: 8),
          ClipRRect(
            borderRadius: BorderRadius.circular(999),
            child: TweenAnimationBuilder<double>(
              tween: Tween<double>(begin: 0, end: progress),
              duration: const Duration(milliseconds: 420),
              curve: Curves.easeOutCubic,
              builder: (context, value, _) {
                return LinearProgressIndicator(
                  value: value,
                  minHeight: 7,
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
          padding: const EdgeInsets.all(16),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const _SensorCardTitle(
                icon: Icons.sensors_rounded,
                iconColor: AppTheme.navyPrimary,
                title: 'FC-51 • Deteksi Objek IR',
                subtitle: AppConstants.pinFc51,
                trailing: Icon(
                  Icons.chevron_right_rounded,
                  color: AppTheme.textSecondary,
                ),
              ),
              const SizedBox(height: 12),
              AnimatedContainer(
                duration: const Duration(milliseconds: 280),
                padding: const EdgeInsets.all(14),
                decoration: BoxDecoration(
                  color: toneColor.withValues(alpha: 0.08),
                  borderRadius: BorderRadius.circular(14),
                  border: Border.all(color: toneColor.withValues(alpha: 0.35)),
                ),
                child: Row(
                  children: [
                    AnimatedScale(
                      scale: detected == true ? 1.07 : 1.0,
                      duration: const Duration(milliseconds: 260),
                      curve: Curves.easeOutBack,
                      child: Container(
                        width: 46,
                        height: 46,
                        decoration: BoxDecoration(
                          color: toneColor.withValues(alpha: 0.16),
                          shape: BoxShape.circle,
                        ),
                        child: AnimatedSwitcher(
                          duration: const Duration(milliseconds: 200),
                          child: Icon(
                            !hasData
                                ? Icons.help_outline_rounded
                                : (detected
                                    ? Icons.visibility_rounded
                                    : Icons.check_circle_outline_rounded),
                            key: ValueKey(detected),
                            color: toneColor,
                            size: 24,
                          ),
                        ),
                      ),
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            !hasData
                                ? 'Belum Tersedia'
                                : (detected
                                    ? 'Objek Terdeteksi'
                                    : 'Tidak Terdeteksi'),
                            style: TextStyle(
                              fontSize: 15.5,
                              fontWeight: FontWeight.w800,
                              color: toneColor,
                            ),
                          ),
                          const SizedBox(height: 2),
                          Text(
                            !hasData
                                ? 'Menunggu data sensor IR.'
                                : (detected
                                    ? 'Aktivitas objek dicatat ke riwayat.'
                                    : 'Area sensor bebas objek.'),
                            style: const TextStyle(
                              fontSize: 12,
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
          padding: const EdgeInsets.all(16),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const _SensorCardTitle(
                icon: Icons.light_mode_rounded,
                iconColor: AppTheme.statusWarning,
                title: 'LDR • Cahaya Relatif',
                subtitle: '${AppConstants.pinLdr} • ADC 0–4095',
                trailing: Icon(
                  Icons.chevron_right_rounded,
                  color: AppTheme.textSecondary,
                ),
              ),
              const SizedBox(height: 12),
              Container(
                padding: const EdgeInsets.all(12),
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
                              fontSize: 22,
                              fontWeight: FontWeight.w800,
                              color: AppTheme.navyPrimary,
                              fontFeatures: [FontFeature.tabularFigures()],
                            ),
                          ),
                        ),
                        StatusIndicator(
                          label: condition?.label ?? 'Kosong',
                          tone: tone,
                          compact: true,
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
                            color: barColor,
                          );
                        },
                      ),
                    ),
                    const SizedBox(height: 6),
                    const Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        Text(
                          '0 (Gelap)',
                          style: TextStyle(
                            fontSize: 11,
                            color: AppTheme.textSecondary,
                          ),
                        ),
                        Text(
                          '4095 (Terang)',
                          style: TextStyle(
                            fontSize: 11,
                            color: AppTheme.textSecondary,
                          ),
                        ),
                      ],
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 8),
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  Expanded(
                    child: Text(
                      'Batas Gelap: < ${settings.ldrLimit} ADC (tanpa lux)',
                      style: const TextStyle(
                        fontSize: 12,
                        color: AppTheme.textSecondary,
                      ),
                    ),
                  ),
                  TextButton(
                    onPressed: onOpenSettings ??
                        (onUpdateLdrLimit != null
                            ? () => _showQuickLdrDialog(context)
                            : null),
                    child: const Text('Atur'),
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
              title: const Text('Batas Cahaya LDR'),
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

class _SensorCardTitle extends StatelessWidget {
  const _SensorCardTitle({
    required this.icon,
    required this.iconColor,
    required this.title,
    required this.subtitle,
    this.trailing,
  });

  final IconData icon;
  final Color iconColor;
  final String title;
  final String subtitle;
  final Widget? trailing;

  @override
  Widget build(BuildContext context) {
    return Row(
      children: [
        Container(
          padding: const EdgeInsets.all(9),
          decoration: BoxDecoration(
            color: iconColor.withValues(alpha: 0.12),
            borderRadius: BorderRadius.circular(11),
          ),
          child: Icon(icon, color: iconColor, size: 20),
        ),
        const SizedBox(width: 10),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                title,
                style: const TextStyle(
                  fontSize: 14.5,
                  fontWeight: FontWeight.w800,
                  color: AppTheme.textPrimary,
                ),
              ),
              Text(
                subtitle,
                style: const TextStyle(
                  fontSize: 11.5,
                  color: AppTheme.textSecondary,
                ),
              ),
            ],
          ),
        ),
        ?trailing,
      ],
    );
  }
}
