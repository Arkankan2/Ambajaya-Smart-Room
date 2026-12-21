import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import '../models/sensor_model.dart';
import '../state/smart_room_provider.dart';
import '../utils/app_theme.dart';
import '../utils/constants.dart';
import '../widgets/app_logo.dart';
import '../widgets/sensor_card.dart';
import '../widgets/status_indicator.dart';
import 'sensor_detail_page.dart';

/// Halaman utama Dashboard Ambajaya SmartRoom dengan tata letak ringkas.
class DashboardPage extends StatelessWidget {
  const DashboardPage({
    super.key,
    this.onNavigateTab,
  });

  final ValueChanged<int>? onNavigateTab;

  void _openSensorDetail(BuildContext context, DeviceSensorSummary summary) {
    Navigator.of(context).push(
      MaterialPageRoute<void>(
        builder: (_) => SensorDetailPage(summary: summary),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Consumer<SmartRoomProvider>(
      builder: (context, provider, _) {
        final state = provider.roomState;
        final sensors = state.sensors;
        final control = state.control;
        final settings = state.settings;

        return RefreshIndicator(
          color: AppTheme.cyanAccent,
          onRefresh: () => context.read<SmartRoomProvider>().retryConnection(),
          child: ListView(
            physics: const AlwaysScrollableScrollPhysics(),
            padding: const EdgeInsets.fromLTRB(16, 14, 16, 24),
            children: [
              _HeroHeaderCard(state: state),
              const SizedBox(height: 12),
              SystemStatusBanner(
                state: state,
                onRetry: () =>
                    context.read<SmartRoomProvider>().retryConnection(),
              ),
              if (state.isMockup ||
                  state.errorMessage != null ||
                  state.isLoading ||
                  !state.isEspOnline)
                const SizedBox(height: 12),
              _SectionHeader(
                title: 'Sensor Ruangan',
                actionLabel: 'Semua',
                onAction: onNavigateTab != null ? () => onNavigateTab!(1) : null,
              ),
              const SizedBox(height: 8),
              LayoutBuilder(
                builder: (context, constraints) {
                  final columns = constraints.maxWidth >= 900 ? 4 : 2;
                  final cards = [
                    _buildTemperatureCard(context, provider, state, sensors, settings),
                    _buildHumidityCard(context, state, sensors, settings),
                    _buildLdrCard(context, state, sensors, settings),
                    _buildFc51Card(context, state, sensors),
                  ];

                  final rows = <Widget>[];
                  for (var i = 0; i < cards.length; i += columns) {
                    final rowItems = cards.sublist(
                      i,
                      (i + columns).clamp(0, cards.length),
                    );
                    rows.add(
                      IntrinsicHeight(
                        child: Row(
                          crossAxisAlignment: CrossAxisAlignment.stretch,
                          children: [
                            for (var j = 0; j < rowItems.length; j++) ...[
                              if (j > 0) const SizedBox(width: 12),
                              Expanded(child: rowItems[j]),
                            ],
                          ],
                        ),
                      ),
                    );
                    if (i + columns < cards.length) {
                      rows.add(const SizedBox(height: 12));
                    }
                  }

                  return Column(children: rows);
                },
              ),
              const SizedBox(height: 16),
              _SectionHeader(
                title: 'Aktuator & Mode',
                actionLabel: 'Kontrol',
                onAction: onNavigateTab != null ? () => onNavigateTab!(2) : null,
              ),
              const SizedBox(height: 8),
              _ActuatorSummaryCard(
                control: control,
                onTapControl:
                    onNavigateTab != null ? () => onNavigateTab!(2) : null,
              ),
            ],
          ),
        );
      },
    );
  }

  Widget _buildTemperatureCard(
    BuildContext context,
    SmartRoomProvider provider,
    SmartRoomState state,
    SensorData? sensors,
    RoomSettings settings,
  ) {
    final temp = sensors?.temperature;
    final hasValue = temp != null;
    final isAlert = hasValue && temp >= settings.temperatureLimit;

    return SensorCard(
      title: 'Suhu Ruangan',
      subtitle: 'DHT11',
      valueText: provider.formatTemperature(temp),
      unit: provider.temperatureUnitSymbol,
      icon: Icons.thermostat_rounded,
      accentColor: isAlert ? AppTheme.statusDanger : AppTheme.cyanAccent,
      statusLabel: !hasValue
          ? 'Kosong'
          : (isAlert ? 'Melewati Batas' : 'Normal'),
      statusTone: !hasValue
          ? IndicatorTone.offline
          : (isAlert ? IndicatorTone.danger : IndicatorTone.normal),
      footer: Text(
        'Batas ${provider.formatTemperature(settings.temperatureLimit)} ${provider.temperatureUnitSymbol}',
        style: const TextStyle(fontSize: 11.5, color: AppTheme.textSecondary),
      ),
      onTap: () => _openSensorDetail(
        context,
        DeviceSensorSummary.temperatureFromState(state),
      ),
    );
  }

  Widget _buildHumidityCard(
    BuildContext context,
    SmartRoomState state,
    SensorData? sensors,
    RoomSettings settings,
  ) {
    final hum = sensors?.humidity;
    final hasValue = hum != null;
    final isAlert = hasValue && hum >= settings.humidityLimit;

    return SensorCard(
      title: 'Kelembapan',
      subtitle: 'DHT11',
      valueText: hasValue ? hum.toStringAsFixed(1) : '--',
      unit: '%',
      icon: Icons.water_drop_rounded,
      accentColor: isAlert ? AppTheme.statusWarning : const Color(0xFF0284C7),
      statusLabel: !hasValue
          ? 'Kosong'
          : (isAlert ? 'Melewati Batas' : 'Normal'),
      statusTone: !hasValue
          ? IndicatorTone.offline
          : (isAlert ? IndicatorTone.warning : IndicatorTone.normal),
      footer: Text(
        'Batas ${settings.humidityLimit.toStringAsFixed(1)} %',
        style: const TextStyle(fontSize: 11.5, color: AppTheme.textSecondary),
      ),
      onTap: () => _openSensorDetail(
        context,
        DeviceSensorSummary.humidityFromState(state),
      ),
    );
  }

  Widget _buildLdrCard(
    BuildContext context,
    SmartRoomState state,
    SensorData? sensors,
    RoomSettings settings,
  ) {
    final ldr = sensors?.ldrValue;
    final condition = sensors?.classifyLight(settings.ldrLimit);
    final isDark = condition == LightCondition.dark;
    final isDim = condition == LightCondition.dim;

    return SensorCard(
      title: 'Cahaya',
      subtitle: 'LDR',
      valueText: ldr != null ? '$ldr' : '--',
      unit: 'ADC',
      icon: Icons.light_mode_rounded,
      accentColor: isDark
          ? AppTheme.statusWarning
          : (isDim ? const Color(0xFF0EA5E9) : AppTheme.statusNormal),
      statusLabel: condition?.label ?? 'Kosong',
      statusTone: condition == null
          ? IndicatorTone.offline
          : (isDark
              ? IndicatorTone.warning
              : (isDim ? IndicatorTone.info : IndicatorTone.normal)),
      footer: Text(
        'Gelap >= ${settings.ldrLimit}',
        style: const TextStyle(fontSize: 11.5, color: AppTheme.textSecondary),
      ),
      onTap: () => _openSensorDetail(
        context,
        DeviceSensorSummary.lightFromState(state),
      ),
    );
  }

  Widget _buildFc51Card(
    BuildContext context,
    SmartRoomState state,
    SensorData? sensors,
  ) {
    final detected = sensors?.irDetected;
    final hasValue = detected != null;

    return SensorCard(
      title: 'Objek IR',
      subtitle: 'FC-51',
      valueText: !hasValue ? '--' : (detected ? 'Ada' : 'Kosong'),
      icon: detected == true
          ? Icons.motion_photos_on_rounded
          : Icons.motion_photos_off_outlined,
      accentColor:
          detected == true ? AppTheme.statusWarning : AppTheme.navyPrimary,
      statusLabel: !hasValue
          ? 'Kosong'
          : (detected ? 'Terdeteksi' : 'Aman'),
      statusTone: !hasValue
          ? IndicatorTone.offline
          : (detected ? IndicatorTone.warning : IndicatorTone.normal),
      footer: const Text(
        'Ketuk detail',
        style: TextStyle(fontSize: 11.5, color: AppTheme.textSecondary),
      ),
      onTap: () => _openSensorDetail(
        context,
        DeviceSensorSummary.fc51FromState(state),
      ),
    );
  }
}

class _HeroHeaderCard extends StatelessWidget {
  const _HeroHeaderCard({required this.state});

  final SmartRoomState state;

  @override
  Widget build(BuildContext context) {
    final espTone = state.espStatus == EspConnectionStatus.online
        ? IndicatorTone.normal
        : (state.espStatus == EspConnectionStatus.waiting
            ? IndicatorTone.warning
            : IndicatorTone.danger);

    return Container(
      padding: const EdgeInsets.all(16),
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
        children: [
          Row(
            children: [
              const AppLogo(size: 46, borderRadius: 13),
              const SizedBox(width: 12),
              const Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      AppConstants.appName,
                      style: TextStyle(
                        color: Colors.white,
                        fontSize: 16.5,
                        fontWeight: FontWeight.w800,
                      ),
                    ),
                    SizedBox(height: 2),
                    Text(
                      'ESP32 • Firebase RTDB',
                      style: TextStyle(
                        color: Color(0xFFBAE6FD),
                        fontSize: 12,
                      ),
                    ),
                  ],
                ),
              ),
              StatusIndicator(
                label: 'ESP32 ${state.espStatus.label}',
                tone: espTone,
                compact: true,
              ),
            ],
          ),
          const SizedBox(height: 12),
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
            decoration: BoxDecoration(
              color: Colors.white.withValues(alpha: 0.08),
              borderRadius: BorderRadius.circular(12),
            ),
            child: Row(
              children: [
                const Icon(
                  Icons.schedule_rounded,
                  color: Color(0xFF7DD3FC),
                  size: 16,
                ),
                const SizedBox(width: 8),
                Expanded(
                  child: Text(
                    formatDateTime(state.effectiveLastUpdate),
                    style: const TextStyle(
                      color: Colors.white,
                      fontSize: 12,
                    ),
                  ),
                ),
                Text(
                  formatRelativeTime(state.effectiveLastUpdate),
                  style: const TextStyle(
                    color: Color(0xFF7DD3FC),
                    fontSize: 11.5,
                    fontWeight: FontWeight.w700,
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _ActuatorSummaryCard extends StatelessWidget {
  const _ActuatorSummaryCard({
    required this.control,
    this.onTapControl,
  });

  final ControlData? control;
  final VoidCallback? onTapControl;

  @override
  Widget build(BuildContext context) {
    final buzzerOn = control?.buzzer ?? false;
    final mode = control?.mode ?? RoomMode.automatic;

    return Container(
      decoration: BoxDecoration(
        color: AppTheme.cardBackground,
        borderRadius: BorderRadius.circular(18),
        border: Border.all(color: AppTheme.borderSubtle),
        boxShadow: AppTheme.softCardShadow,
      ),
      child: Material(
        color: Colors.transparent,
        borderRadius: BorderRadius.circular(18),
        child: InkWell(
          borderRadius: BorderRadius.circular(18),
          onTap: onTapControl,
          child: Padding(
            padding: const EdgeInsets.all(14),
            child: Row(
              children: [
                Container(
                  padding: const EdgeInsets.all(10),
                  decoration: BoxDecoration(
                    color: (buzzerOn
                            ? AppTheme.statusDanger
                            : AppTheme.navyPrimary)
                        .withValues(alpha: 0.1),
                    borderRadius: BorderRadius.circular(12),
                  ),
                  child: Icon(
                    buzzerOn
                        ? Icons.notifications_active_rounded
                        : Icons.notifications_off_outlined,
                    color: buzzerOn
                        ? AppTheme.statusDanger
                        : AppTheme.navyPrimary,
                    size: 22,
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        buzzerOn ? 'Buzzer Aktif' : 'Buzzer Siaga',
                        style: const TextStyle(
                          fontSize: 14,
                          fontWeight: FontWeight.w700,
                          color: AppTheme.textPrimary,
                        ),
                      ),
                      const SizedBox(height: 2),
                      Text(
                        'Mode ${mode.label}',
                        style: const TextStyle(
                          fontSize: 12,
                          color: AppTheme.textSecondary,
                        ),
                      ),
                    ],
                  ),
                ),
                StatusIndicator(
                  label: buzzerOn ? 'Aktif' : 'Nonaktif',
                  tone: buzzerOn
                      ? IndicatorTone.danger
                      : IndicatorTone.normal,
                  compact: true,
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _SectionHeader extends StatelessWidget {
  const _SectionHeader({
    required this.title,
    this.actionLabel,
    this.onAction,
  });

  final String title;
  final String? actionLabel;
  final VoidCallback? onAction;

  @override
  Widget build(BuildContext context) {
    return Row(
      mainAxisAlignment: MainAxisAlignment.spaceBetween,
      children: [
        Text(
          title,
          style: const TextStyle(
            fontSize: 15,
            fontWeight: FontWeight.w800,
            color: AppTheme.navyDark,
          ),
        ),
        if (actionLabel != null && onAction != null)
          TextButton(
            onPressed: onAction,
            child: Text(
              actionLabel!,
              style: const TextStyle(
                color: AppTheme.cyanAccent,
                fontWeight: FontWeight.w700,
                fontSize: 13,
              ),
            ),
          ),
      ],
    );
  }
}
