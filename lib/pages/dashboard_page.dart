import 'package:flutter/material.dart';
import '../models/sensor_model.dart';
import '../utils/app_theme.dart';
import '../utils/constants.dart';
import '../widgets/sensor_card.dart';
import '../widgets/status_indicator.dart';
import 'sensor_detail_page.dart';

/// Halaman utama Dashboard Ambajaya SmartRoom.
/// Mengetuk salah satu kartu sensor membuka [SensorDetailPage] via Navigator
/// dengan passing object model [DeviceSensorSummary].
class DashboardPage extends StatelessWidget {
  const DashboardPage({
    super.key,
    required this.state,
    this.onNavigateTab,
    this.onRetryConnection,
  });

  final SmartRoomState state;
  final ValueChanged<int>? onNavigateTab;
  final VoidCallback? onRetryConnection;

  void _openSensorDetail(BuildContext context, DeviceSensorSummary summary) {
    Navigator.of(context).push(
      MaterialPageRoute<void>(
        builder: (_) => SensorDetailPage(summary: summary),
      ),
    );
  }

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
                _buildTemperatureCard(context, sensors, settings),
                _buildHumidityCard(context, sensors, settings),
                _buildLdrCard(context, sensors, settings),
                _buildFc51Card(context, sensors),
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

  Widget _buildTemperatureCard(
    BuildContext context,
    SensorData? sensors,
    RoomSettings settings,
  ) {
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
      onTap: () => _openSensorDetail(
        context,
        DeviceSensorSummary.temperatureFromState(state),
      ),
    );
  }

  Widget _buildHumidityCard(
    BuildContext context,
    SensorData? sensors,
    RoomSettings settings,
  ) {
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
      onTap: () => _openSensorDetail(
        context,
        DeviceSensorSummary.humidityFromState(state),
      ),
    );
  }

  Widget _buildLdrCard(
    BuildContext context,
    SensorData? sensors,
    RoomSettings settings,
  ) {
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
      onTap: () => _openSensorDetail(
        context,
        DeviceSensorSummary.lightFromState(state),
      ),
    );
  }

  Widget _buildFc51Card(BuildContext context, SensorData? sensors) {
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
        'Ketuk untuk detail',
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
    final espOnline = state.isEspOnline;
    final espTone = state.espStatus == EspConnectionStatus.online
        ? IndicatorTone.normal
        : (state.espStatus == EspConnectionStatus.waiting
            ? IndicatorTone.warning
            : IndicatorTone.danger);
    final mode = state.control?.mode ?? RoomMode.automatic;
    final buzzerOn = state.control?.buzzer ?? false;
    final hasAlert = state.hasAnySensorAlert;

    return Container(
      clipBehavior: Clip.antiAlias,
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
        borderRadius: BorderRadius.circular(24),
        border: Border.all(
          color: AppTheme.cyanAccent.withValues(alpha: 0.25),
        ),
        boxShadow: [
          BoxShadow(
            color: AppTheme.navyDark.withValues(alpha: 0.24),
            blurRadius: 22,
            offset: const Offset(0, 10),
          ),
        ],
      ),
      child: Stack(
        children: [
          Positioned(
            right: -28,
            top: -28,
            child: Container(
              width: 120,
              height: 120,
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                color: AppTheme.cyanAccent.withValues(alpha: 0.12),
              ),
            ),
          ),
          Positioned(
            left: -20,
            bottom: -36,
            child: Container(
              width: 96,
              height: 96,
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                color: AppTheme.cyanBright.withValues(alpha: 0.07),
              ),
            ),
          ),
          Padding(
            padding: const EdgeInsets.all(18),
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
                        border: Border.all(
                          color: AppTheme.cyanAccent.withValues(alpha: 0.3),
                        ),
                      ),
                      child: const Icon(
                        Icons.home_max_rounded,
                        color: AppTheme.cyanBright,
                        size: 25,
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
                              fontSize: 17.5,
                              fontWeight: FontWeight.w800,
                              letterSpacing: -0.2,
                            ),
                          ),
                          SizedBox(height: 2),
                          Text(
                            'ESP32 DevKit V1 • Firebase RTDB',
                            style: TextStyle(
                              color: Color(0xFFBAE6FD),
                              fontSize: 12,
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
                const SizedBox(height: 14),
                Wrap(
                  spacing: 8,
                  runSpacing: 8,
                  children: [
                    _HeroMiniPill(
                      icon: Icons.auto_mode_rounded,
                      label: 'Mode ${mode.label}',
                    ),
                    _HeroMiniPill(
                      icon: buzzerOn
                          ? Icons.notifications_active_rounded
                          : Icons.notifications_none_rounded,
                      label: buzzerOn ? 'Buzzer Aktif' : 'Buzzer Siaga',
                      highlight: buzzerOn,
                    ),
                    _HeroMiniPill(
                      icon: hasAlert
                          ? Icons.warning_amber_rounded
                          : Icons.verified_user_outlined,
                      label: hasAlert ? 'Ada Peringatan' : 'Ruangan Aman',
                      highlight: hasAlert,
                    ),
                  ],
                ),
                const SizedBox(height: 14),
                Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 12,
                    vertical: 10,
                  ),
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
                        espOnline
                            ? Icons.schedule_rounded
                            : Icons.sync_problem_rounded,
                        color: const Color(0xFF7DD3FC),
                        size: 18,
                      ),
                      const SizedBox(width: 8),
                      Expanded(
                        child: Text(
                          'Pembaruan: ${formatDateTime(state.effectiveLastUpdate)}',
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
          ),
        ],
      ),
    );
  }
}

class _HeroMiniPill extends StatelessWidget {
  const _HeroMiniPill({
    required this.icon,
    required this.label,
    this.highlight = false,
  });

  final IconData icon;
  final String label;
  final bool highlight;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
      decoration: BoxDecoration(
        color: highlight
            ? AppTheme.statusWarning.withValues(alpha: 0.22)
            : Colors.white.withValues(alpha: 0.1),
        borderRadius: BorderRadius.circular(999),
        border: Border.all(
          color: highlight
              ? AppTheme.statusWarning.withValues(alpha: 0.5)
              : Colors.white.withValues(alpha: 0.14),
        ),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(
            icon,
            size: 13.5,
            color: highlight ? const Color(0xFFFDE68A) : AppTheme.cyanBright,
          ),
          const SizedBox(width: 5),
          Text(
            label,
            style: const TextStyle(
              color: Colors.white,
              fontSize: 11.5,
              fontWeight: FontWeight.w600,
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
