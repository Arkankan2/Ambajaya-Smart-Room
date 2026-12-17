import 'package:flutter/material.dart';
import '../models/sensor_model.dart';
import '../utils/app_theme.dart';
import '../utils/constants.dart';
import '../widgets/sensor_card.dart';
import '../widgets/status_indicator.dart';

/// Halaman utama Dashboard Smart Room Monitoring.
class DashboardScreen extends StatelessWidget {
  const DashboardScreen({
    super.key,
    required this.state,
    this.onNavigateTab,
    this.onRetryConnection,
  });

  final SmartRoomState state;
  final ValueChanged<int>? onNavigateTab;
  final VoidCallback? onRetryConnection;

  @override
  Widget build(BuildContext context) {
    final sensors = state.sensors;
    final control = state.control;
    final settings = state.settings;

    return RefreshIndicator(
      color: AppTheme.cyanAccent,
      onRefresh: () async {
        onRetryConnection?.call();
      },
      child: ListView(
        physics: const AlwaysScrollableScrollPhysics(),
        padding: const EdgeInsets.fromLTRB(16, 16, 16, 24),
        children: [
          _HeroHeaderCard(state: state),
          const SizedBox(height: 12),
          SystemStatusBanner(state: state, onRetry: onRetryConnection),
          if (state.isMockup ||
              state.errorMessage != null ||
              state.isLoading ||
              !state.isEspOnline)
            const SizedBox(height: 14),
          _SectionHeader(
            title: 'Ringkasan Kondisi Ruangan',
            actionLabel: 'Detail Sensor',
            onAction: onNavigateTab != null ? () => onNavigateTab!(1) : null,
          ),
          const SizedBox(height: 10),
          LayoutBuilder(
            builder: (context, constraints) {
              final columns = constraints.maxWidth >= 900 ? 4 : 2;
              final cards = [
                _buildTemperatureCard(sensors, settings),
                _buildHumidityCard(sensors, settings),
                _buildLdrCard(sensors, settings),
                _buildFc51Card(sensors),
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
            title: 'Status Aktuator & Sistem',
            actionLabel: 'Buka Kontrol',
            onAction: onNavigateTab != null ? () => onNavigateTab!(2) : null,
          ),
          const SizedBox(height: 10),
          _ActuatorSummaryCard(
            control: control,
            lastUpdate: state.effectiveLastUpdate,
            onTapControl: onNavigateTab != null ? () => onNavigateTab!(2) : null,
          ),
        ],
      ),
    );
  }

  Widget _buildTemperatureCard(SensorData? sensors, RoomSettings settings) {
    final temp = sensors?.temperature;
    final hasValue = temp != null;
    final isAlert = hasValue && temp >= settings.temperatureLimit;

    return SensorCard(
      title: 'Suhu Ruangan',
      subtitle: 'DHT11 • ${AppConstants.pinDht11}',
      valueText: hasValue ? temp.toStringAsFixed(1) : '--',
      unit: '°C',
      icon: Icons.thermostat_rounded,
      accentColor: isAlert ? AppTheme.statusDanger : AppTheme.cyanAccent,
      statusLabel: !hasValue
          ? 'Belum Ada Data'
          : (isAlert ? 'Melewati Batas' : 'Normal'),
      statusTone: !hasValue
          ? IndicatorTone.offline
          : (isAlert ? IndicatorTone.danger : IndicatorTone.normal),
      footer: Text(
        'Batas: ${settings.temperatureLimit.toStringAsFixed(1)} °C',
        style: const TextStyle(fontSize: 11.5, color: AppTheme.textSecondary),
      ),
      onTap: onNavigateTab != null ? () => onNavigateTab!(1) : null,
    );
  }

  Widget _buildHumidityCard(SensorData? sensors, RoomSettings settings) {
    final hum = sensors?.humidity;
    final hasValue = hum != null;
    final isAlert = hasValue && hum >= settings.humidityLimit;

    return SensorCard(
      title: 'Kelembapan',
      subtitle: 'DHT11 • ${AppConstants.pinDht11}',
      valueText: hasValue ? hum.toStringAsFixed(1) : '--',
      unit: '%',
      icon: Icons.water_drop_rounded,
      accentColor: isAlert ? AppTheme.statusWarning : const Color(0xFF0284C7),
      statusLabel: !hasValue
          ? 'Belum Ada Data'
          : (isAlert ? 'Melewati Batas' : 'Normal'),
      statusTone: !hasValue
          ? IndicatorTone.offline
          : (isAlert ? IndicatorTone.warning : IndicatorTone.normal),
      footer: Text(
        'Batas: ${settings.humidityLimit.toStringAsFixed(1)} %',
        style: const TextStyle(fontSize: 11.5, color: AppTheme.textSecondary),
      ),
      onTap: onNavigateTab != null ? () => onNavigateTab!(1) : null,
    );
  }

  Widget _buildLdrCard(SensorData? sensors, RoomSettings settings) {
    final ldr = sensors?.ldrValue;
    final condition = sensors?.classifyLight(settings.ldrLimit);
    final isDark = condition == LightCondition.dark;
    final isDim = condition == LightCondition.dim;

    return SensorCard(
      title: 'Cahaya (LDR)',
      subtitle: 'ADC Mentah • ${AppConstants.pinLdr}',
      valueText: ldr != null ? '$ldr' : '--',
      unit: 'ADC',
      icon: Icons.light_mode_rounded,
      accentColor: isDark
          ? AppTheme.statusWarning
          : (isDim ? const Color(0xFF0EA5E9) : AppTheme.statusNormal),
      statusLabel: condition?.label ?? 'Belum Ada Data',
      statusTone: condition == null
          ? IndicatorTone.offline
          : (isDark
              ? IndicatorTone.warning
              : (isDim ? IndicatorTone.info : IndicatorTone.normal)),
      footer: Text(
        'Batas gelap: < ${settings.ldrLimit}',
        style: const TextStyle(fontSize: 11.5, color: AppTheme.textSecondary),
      ),
      onTap: onNavigateTab != null ? () => onNavigateTab!(1) : null,
    );
  }

  Widget _buildFc51Card(SensorData? sensors) {
    final detected = sensors?.irDetected;
    final hasValue = detected != null;

    return SensorCard(
      title: 'Deteksi Objek',
      subtitle: 'FC-51 IR • ${AppConstants.pinFc51}',
      valueText: !hasValue ? '--' : (detected ? 'Ada' : 'Kosong'),
      icon: detected == true
          ? Icons.motion_photos_on_rounded
          : Icons.motion_photos_off_outlined,
      accentColor:
          detected == true ? AppTheme.statusWarning : AppTheme.navyPrimary,
      statusLabel: !hasValue
          ? 'Belum Ada Data'
          : (detected ? 'Objek Terdeteksi' : 'Tidak Terdeteksi'),
      statusTone: !hasValue
          ? IndicatorTone.offline
          : (detected ? IndicatorTone.warning : IndicatorTone.normal),
      footer: const Text(
        'Status sensor IR',
        style: TextStyle(fontSize: 11.5, color: AppTheme.textSecondary),
      ),
      onTap: onNavigateTab != null ? () => onNavigateTab!(1) : null,
    );
  }
}

class _HeroHeaderCard extends StatelessWidget {
  const _HeroHeaderCard({required this.state});

  final SmartRoomState state;

  @override
  Widget build(BuildContext context) {
    final espOnline = state.isEspOnline;
    final espTone = state.espStatus == EspConnectionStatus.online
        ? IndicatorTone.normal
        : (state.espStatus == EspConnectionStatus.waiting
            ? IndicatorTone.warning
            : IndicatorTone.danger);

    return Container(
      padding: const EdgeInsets.all(18),
      decoration: BoxDecoration(
        gradient: const LinearGradient(
          colors: [AppTheme.navyDark, AppTheme.navySurface],
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
        ),
        borderRadius: BorderRadius.circular(22),
        boxShadow: [
          BoxShadow(
            color: AppTheme.navyDark.withValues(alpha: 0.22),
            blurRadius: 18,
            offset: const Offset(0, 8),
          ),
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Container(
                padding: const EdgeInsets.all(10),
                decoration: BoxDecoration(
                  color: AppTheme.cyanAccent.withValues(alpha: 0.18),
                  borderRadius: BorderRadius.circular(14),
                ),
                child: const Icon(
                  Icons.home_max_rounded,
                  color: AppTheme.cyanAccent,
                  size: 26,
                ),
              ),
              const SizedBox(width: 12),
              const Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      AppConstants.appName,
                      style: TextStyle(
                        color: Colors.white,
                        fontSize: 18,
                        fontWeight: FontWeight.w800,
                      ),
                    ),
                    SizedBox(height: 2),
                    Text(
                      'ESP32 DevKit V1 • Firebase RTDB',
                      style: TextStyle(
                        color: Color(0xFFBAE6FD),
                        fontSize: 12.5,
                        fontWeight: FontWeight.w500,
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
          const SizedBox(height: 16),
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
            decoration: BoxDecoration(
              color: Colors.white.withValues(alpha: 0.08),
              borderRadius: BorderRadius.circular(14),
              border: Border.all(
                color: Colors.white.withValues(alpha: 0.12),
              ),
            ),
            child: Row(
              children: [
                Icon(
                  espOnline ? Icons.schedule_rounded : Icons.sync_problem_rounded,
                  color: const Color(0xFF7DD3FC),
                  size: 18,
                ),
                const SizedBox(width: 8),
                Expanded(
                  child: Text(
                    'Pembaruan terakhir: ${formatDateTime(state.effectiveLastUpdate)}',
                    style: const TextStyle(
                      color: Colors.white,
                      fontSize: 12,
                      fontWeight: FontWeight.w500,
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
    required this.lastUpdate,
    this.onTapControl,
  });

  final ControlData? control;
  final DateTime? lastUpdate;
  final VoidCallback? onTapControl;

  @override
  Widget build(BuildContext context) {
    final buzzerOn = control?.buzzer ?? false;
    final mode = control?.mode ?? RoomMode.automatic;

    return Container(
      decoration: BoxDecoration(
        color: AppTheme.cardBackground,
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: AppTheme.borderSubtle),
        boxShadow: AppTheme.softCardShadow,
      ),
      child: Material(
        color: Colors.transparent,
        borderRadius: BorderRadius.circular(20),
        child: InkWell(
          borderRadius: BorderRadius.circular(20),
          onTap: onTapControl,
          child: Padding(
            padding: const EdgeInsets.all(16),
            child: Column(
              children: [
                Row(
                  children: [
                    AnimatedContainer(
                      duration: const Duration(milliseconds: 250),
                      padding: const EdgeInsets.all(12),
                      decoration: BoxDecoration(
                        color: (buzzerOn
                                ? AppTheme.statusDanger
                                : AppTheme.navyPrimary)
                            .withValues(alpha: 0.1),
                        borderRadius: BorderRadius.circular(14),
                      ),
                      child: Icon(
                        buzzerOn
                            ? Icons.notifications_active_rounded
                            : Icons.notifications_off_outlined,
                        color: buzzerOn
                            ? AppTheme.statusDanger
                            : AppTheme.navyPrimary,
                        size: 26,
                      ),
                    ),
                    const SizedBox(width: 14),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          const Text(
                            'Status Buzzer (${AppConstants.pinBuzzer})',
                            style: TextStyle(
                              fontSize: 14,
                              fontWeight: FontWeight.w700,
                              color: AppTheme.textPrimary,
                            ),
                          ),
                          const SizedBox(height: 3),
                          Text(
                            buzzerOn
                                ? 'Peringatan aktif berbunyi di ESP32'
                                : 'Buzzer dalam kondisi nonaktif / siaga',
                            style: const TextStyle(
                              fontSize: 12.5,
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
                const Padding(
                  padding: EdgeInsets.symmetric(vertical: 12),
                  child: Divider(height: 1, color: AppTheme.borderSubtle),
                ),
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    Row(
                      children: [
                        const Icon(
                          Icons.auto_mode_rounded,
                          size: 18,
                          color: AppTheme.cyanAccent,
                        ),
                        const SizedBox(width: 8),
                        Text(
                          'Mode Sistem: ${mode.label}',
                          style: const TextStyle(
                            fontSize: 13,
                            fontWeight: FontWeight.w700,
                            color: AppTheme.textPrimary,
                          ),
                        ),
                      ],
                    ),
                    Text(
                      lastUpdate != null ? 'Sinkron' : 'Menunggu',
                      style: const TextStyle(
                        fontSize: 12,
                        fontWeight: FontWeight.w600,
                        color: AppTheme.cyanAccent,
                      ),
                    ),
                  ],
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
            fontSize: 15.5,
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
