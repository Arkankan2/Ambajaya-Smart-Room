import 'package:flutter/material.dart';
import '../models/sensor_model.dart';
import '../utils/app_theme.dart';
import '../utils/constants.dart';
import '../widgets/status_indicator.dart';

/// Halaman Kontrol Buzzer dan pemilihan Mode Otomatis / Manual.
class ControlScreen extends StatelessWidget {
  const ControlScreen({
    super.key,
    required this.state,
    this.isSubmitting = false,
    this.onModeChanged,
    this.onBuzzerChanged,
    this.onRetryConnection,
  });

  final SmartRoomState state;
  final bool isSubmitting;
  final ValueChanged<RoomMode>? onModeChanged;
  final ValueChanged<bool>? onBuzzerChanged;
  final VoidCallback? onRetryConnection;

  @override
  Widget build(BuildContext context) {
    final control = state.control ??
        const ControlData(buzzer: false, mode: RoomMode.automatic);
    final isManual = control.mode == RoomMode.manual;
    final canSendCommand =
        !state.isLoading && state.errorMessage == null && !isSubmitting;

    return ListView(
      padding: const EdgeInsets.fromLTRB(16, 16, 16, 24),
      children: [
        SystemStatusBanner(state: state, onRetry: onRetryConnection),
        if (state.isMockup ||
            state.errorMessage != null ||
            state.isLoading ||
            !state.isEspOnline)
          const SizedBox(height: 14),
        _ModeSelectorCard(
          currentMode: control.mode,
          enabled: canSendCommand && onModeChanged != null,
          isSubmitting: isSubmitting,
          onSelectMode: (mode) => onModeChanged?.call(mode),
        ),
        const SizedBox(height: 16),
        _BuzzerControlCard(
          buzzerActive: control.buzzer,
          isManualMode: isManual,
          canControl: canSendCommand && isManual && onBuzzerChanged != null,
          isSubmitting: isSubmitting,
          onTurnOn: () => onBuzzerChanged?.call(true),
          onTurnOff: () => onBuzzerChanged?.call(false),
          onSwitchToManual: canSendCommand && onModeChanged != null
              ? () => onModeChanged!(RoomMode.manual)
              : null,
        ),
      ],
    );
  }
}

class _ModeSelectorCard extends StatelessWidget {
  const _ModeSelectorCard({
    required this.currentMode,
    required this.enabled,
    required this.isSubmitting,
    required this.onSelectMode,
  });

  final RoomMode currentMode;
  final bool enabled;
  final bool isSubmitting;
  final ValueChanged<RoomMode> onSelectMode;

  @override
  Widget build(BuildContext context) {
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(18),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                const Text(
                  'Mode Operasi Sistem',
                  style: TextStyle(
                    fontSize: 16,
                    fontWeight: FontWeight.w800,
                    color: AppTheme.navyDark,
                  ),
                ),
                StatusIndicator(
                  label: currentMode.label,
                  tone: currentMode == RoomMode.automatic
                      ? IndicatorTone.info
                      : IndicatorTone.warning,
                  compact: true,
                ),
              ],
            ),
            const SizedBox(height: 8),
            const Text(
              'Pilih bagaimana sistem menentukan aktivasi buzzer peringatan.',
              style: TextStyle(fontSize: 12.5, color: AppTheme.textSecondary),
            ),
            const SizedBox(height: 14),
            Row(
              children: [
                Expanded(
                  child: _ModeOptionTile(
                    title: 'Otomatis',
                    subtitle: 'Berdasarkan ambang batas sensor',
                    icon: Icons.auto_awesome_rounded,
                    selected: currentMode == RoomMode.automatic,
                    enabled: enabled,
                    onTap: () => onSelectMode(RoomMode.automatic),
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: _ModeOptionTile(
                    title: 'Manual',
                    subtitle: 'Kendali langsung dari aplikasi',
                    icon: Icons.touch_app_rounded,
                    selected: currentMode == RoomMode.manual,
                    enabled: enabled,
                    onTap: () => onSelectMode(RoomMode.manual),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 14),
            Container(
              padding: const EdgeInsets.all(12),
              decoration: BoxDecoration(
                color: AppTheme.background,
                borderRadius: BorderRadius.circular(12),
              ),
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const Icon(
                    Icons.info_outline_rounded,
                    size: 18,
                    color: AppTheme.navyPrimary,
                  ),
                  const SizedBox(width: 8),
                  Expanded(
                    child: Text(
                      currentMode == RoomMode.automatic
                          ? 'Mode Otomatis aktif: ESP32 menyalakan buzzer jika suhu, kelembapan, atau cahaya melewati batas. Deteksi objek FC-51 dicatat di riwayat.'
                          : 'Mode Manual aktif: Perintah nyalakan/matikan buzzer dikirim ke Firebase dan dieksekusi langsung oleh ESP32.',
                      style: const TextStyle(
                        fontSize: 12,
                        color: AppTheme.textSecondary,
                      ),
                    ),
                  ),
                ],
              ),
            ),
            if (isSubmitting) ...[
              const SizedBox(height: 10),
              const LinearProgressIndicator(
                minHeight: 3,
                color: AppTheme.cyanAccent,
              ),
            ],
          ],
        ),
      ),
    );
  }
}

class _ModeOptionTile extends StatelessWidget {
  const _ModeOptionTile({
    required this.title,
    required this.subtitle,
    required this.icon,
    required this.selected,
    required this.enabled,
    required this.onTap,
  });

  final String title;
  final String subtitle;
  final IconData icon;
  final bool selected;
  final bool enabled;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return AnimatedScale(
      scale: selected ? 1.0 : 0.98,
      duration: const Duration(milliseconds: 180),
      curve: Curves.easeOutCubic,
      child: InkWell(
        borderRadius: BorderRadius.circular(16),
        onTap: enabled && !selected ? onTap : null,
        child: AnimatedContainer(
        duration: const Duration(milliseconds: 220),
        padding: const EdgeInsets.all(14),
        decoration: BoxDecoration(
          color: selected
              ? AppTheme.navyPrimary
              : AppTheme.background,
          borderRadius: BorderRadius.circular(16),
          border: Border.all(
            color: selected ? AppTheme.cyanAccent : AppTheme.borderSubtle,
            width: selected ? 1.8 : 1,
          ),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Icon(
              icon,
              color: selected ? AppTheme.cyanAccent : AppTheme.navyPrimary,
              size: 24,
            ),
            const SizedBox(height: 10),
            Text(
              title,
              style: TextStyle(
                fontSize: 14.5,
                fontWeight: FontWeight.w800,
                color: selected ? Colors.white : AppTheme.textPrimary,
              ),
            ),
            const SizedBox(height: 3),
            Text(
              subtitle,
              style: TextStyle(
                fontSize: 11.5,
                color: selected
                    ? const Color(0xFFCBD5E1)
                    : AppTheme.textSecondary,
              ),
            ),
          ],
        ),
      ),
      ),
    );
  }
}

class _BuzzerControlCard extends StatelessWidget {
  const _BuzzerControlCard({
    required this.buzzerActive,
    required this.isManualMode,
    required this.canControl,
    required this.isSubmitting,
    required this.onTurnOn,
    required this.onTurnOff,
    this.onSwitchToManual,
  });

  final bool buzzerActive;
  final bool isManualMode;
  final bool canControl;
  final bool isSubmitting;
  final VoidCallback onTurnOn;
  final VoidCallback onTurnOff;
  final VoidCallback? onSwitchToManual;

  @override
  Widget build(BuildContext context) {
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(18),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                const Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      'Kontrol Passive Buzzer',
                      style: TextStyle(
                        fontSize: 16,
                        fontWeight: FontWeight.w800,
                        color: AppTheme.navyDark,
                      ),
                    ),
                    SizedBox(height: 2),
                    Text(
                      'Pin ESP32: ${AppConstants.pinBuzzer}',
                      style: TextStyle(
                        fontSize: 12,
                        color: AppTheme.textSecondary,
                      ),
                    ),
                  ],
                ),
                StatusIndicator(
                  label: buzzerActive ? 'Aktif' : 'Nonaktif',
                  tone: buzzerActive
                      ? IndicatorTone.danger
                      : IndicatorTone.normal,
                ),
              ],
            ),
            const SizedBox(height: 20),
            Center(
              child: AnimatedScale(
                scale: buzzerActive ? 1.06 : 1.0,
                duration: const Duration(milliseconds: 280),
                curve: Curves.easeOutBack,
                child: AnimatedContainer(
                  duration: const Duration(milliseconds: 300),
                  width: 118,
                  height: 118,
                  padding: const EdgeInsets.all(10),
                  decoration: BoxDecoration(
                    shape: BoxShape.circle,
                    color: (buzzerActive
                            ? AppTheme.statusDanger
                            : AppTheme.cyanAccent)
                        .withValues(alpha: buzzerActive ? 0.1 : 0.06),
                    boxShadow: buzzerActive
                        ? [
                            BoxShadow(
                              color:
                                  AppTheme.statusDanger.withValues(alpha: 0.22),
                              blurRadius: 24,
                              spreadRadius: 2,
                            ),
                          ]
                        : null,
                  ),
                  child: AnimatedContainer(
                    duration: const Duration(milliseconds: 300),
                    decoration: BoxDecoration(
                      shape: BoxShape.circle,
                      color: (buzzerActive
                              ? AppTheme.statusDanger
                              : AppTheme.navyPrimary)
                          .withValues(alpha: 0.12),
                      border: Border.all(
                        color: (buzzerActive
                                ? AppTheme.statusDanger
                                : AppTheme.cyanAccent)
                            .withValues(alpha: 0.5),
                        width: 2,
                      ),
                    ),
                    child: AnimatedSwitcher(
                      duration: const Duration(milliseconds: 240),
                      transitionBuilder: (child, animation) => ScaleTransition(
                        scale: animation,
                        child: FadeTransition(opacity: animation, child: child),
                      ),
                      child: Icon(
                        buzzerActive
                            ? Icons.volume_up_rounded
                            : Icons.volume_off_rounded,
                        key: ValueKey(buzzerActive),
                        size: 46,
                        color: buzzerActive
                            ? AppTheme.statusDanger
                            : AppTheme.navyPrimary,
                      ),
                    ),
                  ),
                ),
              ),
            ),
            const SizedBox(height: 12),
            Center(
              child: Text(
                buzzerActive
                    ? 'Buzzer Sedang Menyala'
                    : 'Buzzer Dalam Kondisi Mati',
                style: const TextStyle(
                  fontSize: 14.5,
                  fontWeight: FontWeight.w700,
                  color: AppTheme.textPrimary,
                ),
              ),
            ),
            const SizedBox(height: 18),
            if (!isManualMode)
              Container(
                width: double.infinity,
                margin: const EdgeInsets.only(bottom: 14),
                padding: const EdgeInsets.all(12),
                decoration: BoxDecoration(
                  color: AppTheme.cyanLight,
                  borderRadius: BorderRadius.circular(12),
                  border: Border.all(
                    color: AppTheme.cyanAccent.withValues(alpha: 0.4),
                  ),
                ),
                child: Row(
                  children: [
                    const Icon(
                      Icons.lock_outline_rounded,
                      size: 18,
                      color: AppTheme.navyPrimary,
                    ),
                    const SizedBox(width: 8),
                    const Expanded(
                      child: Text(
                        'Tombol manual dikunci saat Mode Otomatis untuk mencegah konflik kontrol.',
                        style: TextStyle(
                          fontSize: 12,
                          fontWeight: FontWeight.w600,
                          color: AppTheme.navyPrimary,
                        ),
                      ),
                    ),
                    if (onSwitchToManual != null)
                      TextButton(
                        onPressed: onSwitchToManual,
                        child: const Text('Ke Manual'),
                      ),
                  ],
                ),
              ),
            Row(
              children: [
                Expanded(
                  child: ElevatedButton.icon(
                    onPressed: canControl && !buzzerActive ? onTurnOn : null,
                    style: ElevatedButton.styleFrom(
                      backgroundColor: AppTheme.statusDanger,
                      disabledBackgroundColor:
                          AppTheme.statusDanger.withValues(alpha: 0.25),
                      foregroundColor: Colors.white,
                    ),
                    icon: const Icon(Icons.notifications_active_rounded),
                    label: const Text('Nyalakan'),
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: ElevatedButton.icon(
                    onPressed: canControl && buzzerActive ? onTurnOff : null,
                    style: ElevatedButton.styleFrom(
                      backgroundColor: AppTheme.navyPrimary,
                      disabledBackgroundColor:
                          AppTheme.navyPrimary.withValues(alpha: 0.22),
                      foregroundColor: Colors.white,
                    ),
                    icon: const Icon(Icons.notifications_off_rounded),
                    label: const Text('Matikan'),
                  ),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}
