import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../models/sensor_model.dart';
import '../models/weather_model.dart';
import '../state/smart_room_provider.dart';
import '../state/weather_provider.dart';
import '../utils/app_theme.dart';
import '../utils/constants.dart';
import '../widgets/status_indicator.dart';
import 'sensor_detail_page.dart';

/// Halaman Monitoring Sensor dengan tampilan ringkas: DHT11, FC-51, dan LDR.
class MonitoringPage extends StatelessWidget {
  const MonitoringPage({super.key, this.onOpenSettings});

  final VoidCallback? onOpenSettings;

  void _openDetail(BuildContext context, DeviceSensorSummary summary) {
    Navigator.of(context).push(
      MaterialPageRoute<void>(
        builder: (_) => SensorDetailPage(summary: summary),
      ),
    );
  }

  Future<void> _handleUpdateLdrLimit(BuildContext context, int newLimit) async {
    final result = await context.read<SmartRoomProvider>().updateLdrLimit(
      newLimit,
    );
    if (!context.mounted) return;
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(
        SnackBar(
          content: Text(result.message),
          backgroundColor: result.success
              ? AppTheme.navyPrimary
              : AppTheme.statusDanger,
          behavior: SnackBarBehavior.floating,
        ),
      );
  }

  @override
  Widget build(BuildContext context) {
    final state = context.select<SmartRoomProvider, SmartRoomState>(
      (p) => p.roomState,
    );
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
          onInspectDetail: () =>
              _openDetail(context, DeviceSensorSummary.fc51FromState(state)),
        ),
        const SizedBox(height: 12),
        _LdrMonitoringCard(
          sensors: sensors,
          settings: settings,
          onUpdateLdrLimit: (val) => _handleUpdateLdrLimit(context, val),
          onOpenSettings: onOpenSettings,
          onInspectDetail: () =>
              _openDetail(context, DeviceSensorSummary.lightFromState(state)),
        ),
        const SizedBox(height: 12),
        _OutdoorComparisonCard(roomState: state),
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
                valueText: temp != null
                    ? '${temp.toStringAsFixed(1)} °C'
                    : '-- °C',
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
                valueText: hum != null ? '${hum.toStringAsFixed(1)} %' : '-- %',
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
            children: [
              Expanded(
                child: Text(
                  label,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(
                    fontSize: 13.5,
                    fontWeight: FontWeight.w700,
                    color: AppTheme.textPrimary,
                  ),
                ),
              ),
              const SizedBox(width: 8),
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
              const SizedBox(width: 8),
              Expanded(
                child: Text(
                  limitText,
                  textAlign: TextAlign.end,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(
                    fontSize: 12,
                    fontWeight: FontWeight.w600,
                    color: AppTheme.textSecondary,
                  ),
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
                      children: [
                        Expanded(
                          child: AnimatedSwitcher(
                            duration: const Duration(milliseconds: 250),
                            child: Align(
                              alignment: Alignment.centerLeft,
                              child: Text(
                                ldr != null ? '$ldr ADC' : '-- ADC',
                                key: ValueKey(ldr),
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: const TextStyle(
                                  fontSize: 22,
                                  fontWeight: FontWeight.w800,
                                  color: AppTheme.navyPrimary,
                                  fontFeatures: [FontFeature.tabularFigures()],
                                ),
                              ),
                            ),
                          ),
                        ),
                        const SizedBox(width: 8),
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
                      children: [
                        Expanded(
                          child: Text(
                            '0 (Terang)',
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: TextStyle(
                              fontSize: 11,
                              color: AppTheme.textSecondary,
                            ),
                          ),
                        ),
                        SizedBox(width: 8),
                        Text(
                          '4095 (Gelap)',
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          textAlign: TextAlign.end,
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
                      'Batas Gelap: >= ${settings.ldrLimit} ADC (tanpa lux)',
                      style: const TextStyle(
                        fontSize: 12,
                        color: AppTheme.textSecondary,
                      ),
                    ),
                  ),
                  TextButton(
                    onPressed:
                        onOpenSettings ??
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

class _OutdoorComparisonCard extends StatelessWidget {
  const _OutdoorComparisonCard({required this.roomState});

  final SmartRoomState roomState;

  Future<void> _sendReport(BuildContext context) async {
    final weatherProvider = context.read<WeatherProvider>();
    final ok = await weatherProvider.sendRoomReport(
      indoorTemp: roomState.sensors?.temperature,
      indoorHumidity: roomState.sensors?.humidity,
      isEspOnline: roomState.isEspOnline,
    );
    if (!context.mounted) return;
    final msg = ok
        ? 'Laporan terkirim (ID #${weatherProvider.lastReport?.id ?? '-'})'
        : (weatherProvider.reportError ?? 'Gagal mengirim laporan.');
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(
        SnackBar(
          content: Text(msg),
          backgroundColor: ok ? AppTheme.navyPrimary : AppTheme.statusDanger,
          behavior: SnackBarBehavior.floating,
        ),
      );
  }

  @override
  Widget build(BuildContext context) {
    final weatherProvider = context.watch<WeatherProvider>();
    final selectedCity = weatherProvider.selectedCity;

    return Card(
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            _SensorCardTitle(
              icon: Icons.cloud_outlined,
              iconColor: AppTheme.cyanAccent,
              title: 'Cuaca Luar',
              subtitle: 'Pembanding suhu ruangan',
              trailing: IconButton(
                onPressed: weatherProvider.refreshWeather,
                tooltip: 'Muat Ulang',
                icon: const Icon(
                  Icons.refresh_rounded,
                  color: AppTheme.navyPrimary,
                ),
              ),
            ),
            const SizedBox(height: 10),
            SingleChildScrollView(
              scrollDirection: Axis.horizontal,
              child: Row(
                children: CityLocation.presets.map((city) {
                  final selected = city.name == selectedCity.name;
                  return Padding(
                    padding: const EdgeInsets.only(right: 8),
                    child: ChoiceChip(
                      label: Text(city.name),
                      selected: selected,
                      onSelected: (_) =>
                          context.read<WeatherProvider>().selectCity(city),
                      selectedColor: AppTheme.navyPrimary,
                      backgroundColor: AppTheme.background,
                      labelStyle: TextStyle(
                        color: selected ? AppTheme.baseWhite : AppTheme.textPrimary,
                        fontSize: 12,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                  );
                }).toList(),
              ),
            ),
            const SizedBox(height: 12),
            FutureBuilder<WeatherModel?>(
              future: weatherProvider.weatherFuture,
              builder: (context, snapshot) {
                if (snapshot.connectionState == ConnectionState.waiting) {
                  return const _WeatherStatusBox(
                    child: Row(
                      children: [
                        SizedBox(
                          width: 18,
                          height: 18,
                          child: CircularProgressIndicator(
                            strokeWidth: 2,
                            color: AppTheme.cyanAccent,
                          ),
                        ),
                        SizedBox(width: 10),
                        Expanded(
                          child: Text(
                            'Memuat suhu luar ruangan...',
                            style: TextStyle(
                              fontSize: 12.5,
                              color: AppTheme.textSecondary,
                              fontWeight: FontWeight.w600,
                            ),
                          ),
                        ),
                      ],
                    ),
                  );
                }

                if (snapshot.hasError) {
                  final cached = weatherProvider.cachedWeather;
                  return Column(
                    children: [
                      _WeatherStatusBox(
                        toneColor: AppTheme.statusDanger,
                        child: Row(
                          children: [
                            const Icon(
                              Icons.error_outline_rounded,
                              color: AppTheme.statusDanger,
                              size: 20,
                            ),
                            const SizedBox(width: 10),
                            Expanded(
                              child: Text(
                                snapshot.error.toString(),
                                style: const TextStyle(
                                  fontSize: 12,
                                  color: AppTheme.textPrimary,
                                  fontWeight: FontWeight.w600,
                                ),
                              ),
                            ),
                            TextButton(
                              onPressed: weatherProvider.refreshWeather,
                              child: const Text('Coba Lagi'),
                            ),
                          ],
                        ),
                      ),
                      if (cached != null) ...[
                        const SizedBox(height: 8),
                        _OutdoorWeatherSummaryBox(
                          weather: cached,
                          indoorTemp: roomState.sensors?.temperature,
                          isCachedFallback: true,
                        ),
                      ],
                    ],
                  );
                }

                final weather = snapshot.data;
                if (weather == null) {
                  return _WeatherStatusBox(
                    toneColor: AppTheme.statusWarning,
                    child: Row(
                      children: [
                        const Icon(
                          Icons.cloud_off_outlined,
                          color: AppTheme.statusWarning,
                          size: 20,
                        ),
                        const SizedBox(width: 10),
                        const Expanded(
                          child: Text(
                            'Data cuaca kosong.',
                            style: TextStyle(
                              fontSize: 12.5,
                              color: AppTheme.textPrimary,
                              fontWeight: FontWeight.w600,
                            ),
                          ),
                        ),
                        TextButton(
                          onPressed: weatherProvider.refreshWeather,
                          child: const Text('Muat Ulang'),
                        ),
                      ],
                    ),
                  );
                }

                return _OutdoorWeatherSummaryBox(
                  weather: weather,
                  indoorTemp: roomState.sensors?.temperature,
                );
              },
            ),
            const SizedBox(height: 12),
            SizedBox(
              width: double.infinity,
              child: OutlinedButton.icon(
                onPressed: weatherProvider.isSendingReport
                    ? null
                    : () => _sendReport(context),
                icon: weatherProvider.isSendingReport
                    ? const SizedBox(
                        width: 16,
                        height: 16,
                        child: CircularProgressIndicator(strokeWidth: 2),
                      )
                    : const Icon(Icons.send_rounded, size: 17),
                label: Text(
                  weatherProvider.isSendingReport
                      ? 'Mengirim...'
                      : 'Kirim Laporan (POST)',
                ),
              ),
            ),
            if (weatherProvider.lastReport != null) ...[
              const SizedBox(height: 8),
              Text(
                'Laporan terakhir terkirim (#${weatherProvider.lastReport!.id})',
                style: const TextStyle(
                  fontSize: 11.5,
                  fontWeight: FontWeight.w600,
                  color: AppTheme.statusNormal,
                ),
              ),
            ],
          ],
        ),
      ),
    );
  }
}

class _OutdoorWeatherSummaryBox extends StatelessWidget {
  const _OutdoorWeatherSummaryBox({
    required this.weather,
    required this.indoorTemp,
    this.isCachedFallback = false,
  });

  final WeatherModel weather;
  final double? indoorTemp;
  final bool isCachedFallback;

  @override
  Widget build(BuildContext context) {
    final diff = indoorTemp != null ? indoorTemp! - weather.outdoorTemp : null;
    final diffText = diff == null
        ? '--'
        : '${diff >= 0 ? '+' : ''}${diff.toStringAsFixed(1)} °C';

    return Container(
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: AppTheme.background,
        borderRadius: BorderRadius.circular(14),
      ),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: [
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  '${weather.outdoorTemp.toStringAsFixed(1)} °C',
                  style: const TextStyle(
                    fontSize: 22,
                    fontWeight: FontWeight.w800,
                    color: AppTheme.navyPrimary,
                    fontFeatures: [FontFeature.tabularFigures()],
                  ),
                ),
                Text(
                  isCachedFallback
                      ? 'Cache SQLite (${weather.locationName} • ${weather.outdoorHumidity}%)'
                      : '${weather.locationName} • ${weather.weatherLabel} • ${weather.outdoorHumidity}%',
                  style: const TextStyle(
                    fontSize: 12,
                    color: AppTheme.textSecondary,
                  ),
                  overflow: TextOverflow.ellipsis,
                ),
              ],
            ),
          ),
          const SizedBox(width: 8),
          StatusIndicator(
            label: 'Selisih $diffText',
            tone: diff != null && diff > 2
                ? IndicatorTone.warning
                : IndicatorTone.info,
            compact: true,
          ),
        ],
      ),
    );
  }
}

class _WeatherStatusBox extends StatelessWidget {
  const _WeatherStatusBox({required this.child, this.toneColor});

  final Widget child;
  final Color? toneColor;

  @override
  Widget build(BuildContext context) {
    final border = toneColor?.withValues(alpha: 0.35) ?? AppTheme.borderSubtle;
    final bg = toneColor?.withValues(alpha: 0.08) ?? AppTheme.background;
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: bg,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: border),
      ),
      child: child,
    );
  }
}
