import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import '../models/sensor_model.dart';
import '../state/smart_room_provider.dart';
import '../utils/app_theme.dart';
import '../utils/constants.dart';
import '../widgets/status_indicator.dart';

/// Halaman Kontrol Buzzer dan pemilihan Mode Otomatis / Manual yang ringkas.
class ControlPage extends StatelessWidget {
  const ControlPage({super.key});

  Future<void> _handleModeChanged(BuildContext context, RoomMode mode) async {
    final result = await context.read<SmartRoomProvider>().setMode(mode);
    if (!context.mounted) return;
    _showFeedback(context, result);
  }

  Future<void> _handleBuzzerChanged(BuildContext context, bool active) async {
    final result = await context.read<SmartRoomProvider>().setBuzzer(active);
    if (!context.mounted) return;
    _showFeedback(context, result);
  }

  Future<void> _handleLedChanged(BuildContext context, bool active) async {
    final result = await context.read<SmartRoomProvider>().setLed(active);
    if (!context.mounted) return;
    _showFeedback(context, result);
  }

  void _showFeedback(BuildContext context, ActionResult result) {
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
    return Selector<SmartRoomProvider, ({SmartRoomState state, bool isUpdating})>(
      selector: (_, p) => (state: p.roomState, isUpdating: p.isUpdatingControl),
      builder: (context, data, _) {
        final state = data.state;
        final isSubmitting = data.isUpdating;
        final control = state.control ??
            const ControlData(buzzer: false, mode: RoomMode.automatic);
        final isManual = control.mode == RoomMode.manual;
        final canSendCommand =
            !state.isLoading && state.errorMessage == null && !isSubmitting;

        return ListView(
          padding: const EdgeInsets.fromLTRB(16, 14, 16, 24),
          children: [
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
            _ModeSelectorCard(
              currentMode: control.mode,
              enabled: canSendCommand,
              isSubmitting: isSubmitting,
              onSelectMode: (mode) => _handleModeChanged(context, mode),
            ),
            const SizedBox(height: 14),
            _BuzzerControlCard(
              buzzerActive: control.buzzer,
              isManualMode: isManual,
              canControl: canSendCommand && isManual,
              onTurnOn: () => _handleBuzzerChanged(context, true),
              onTurnOff: () => _handleBuzzerChanged(context, false),
              onSwitchToManual: canSendCommand
                  ? () => _handleModeChanged(context, RoomMode.manual)
                  : null,
            ),
            const SizedBox(height: 14),
            _LedControlCard(
              ledActive: control.led,
              canControl: canSendCommand,
              onTurnOn: () => _handleLedChanged(context, true),
              onTurnOff: () => _handleLedChanged(context, false),
            ),
          ],
        );
      },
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
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                const Expanded(
                  child: Text(
                    'Mode Sistem',
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                      fontSize: 15.5,
                      fontWeight: FontWeight.w800,
                      color: AppTheme.navyDark,
                    ),
                  ),
                ),
                const SizedBox(width: 8),
                StatusIndicator(
                  label: currentMode.label,
                  tone: currentMode == RoomMode.automatic
                      ? IndicatorTone.info
                      : IndicatorTone.warning,
                  compact: true,
                ),
              ],
            ),
            const SizedBox(height: 12),
            Row(
              children: [
                Expanded(
                  child: _ModeOptionTile(
                    title: 'Otomatis',
                    subtitle: 'Ikuti sensor IR FC-51',
                    icon: Icons.auto_awesome_rounded,
                    selected: currentMode == RoomMode.automatic,
                    enabled: enabled,
                    onTap: () => onSelectMode(RoomMode.automatic),
                  ),
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: _ModeOptionTile(
                    title: 'Manual',
                    subtitle: 'Kendali langsung',
                    icon: Icons.touch_app_rounded,
                    selected: currentMode == RoomMode.manual,
                    enabled: enabled,
                    onTap: () => onSelectMode(RoomMode.manual),
                  ),
                ),
              ],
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
        borderRadius: BorderRadius.circular(14),
        onTap: enabled && !selected ? onTap : null,
        child: AnimatedContainer(
          duration: const Duration(milliseconds: 220),
          padding: const EdgeInsets.all(14),
          decoration: BoxDecoration(
            color: selected ? AppTheme.navyPrimary : AppTheme.background,
            borderRadius: BorderRadius.circular(14),
            border: Border.all(
              color: selected ? AppTheme.cyanAccent : AppTheme.borderSubtle,
              width: selected ? 1.6 : 1,
            ),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Icon(
                icon,
                color: selected ? AppTheme.cyanAccent : AppTheme.navyPrimary,
                size: 22,
              ),
              const SizedBox(height: 8),
              Text(
                title,
                style: TextStyle(
                  fontSize: 14,
                  fontWeight: FontWeight.w800,
                  color: selected ? AppTheme.baseWhite : AppTheme.textPrimary,
                ),
              ),
              const SizedBox(height: 2),
              Text(
                subtitle,
                style: TextStyle(
                  fontSize: 11.5,
                  color: selected
                      ? AppTheme.textOnDarkMuted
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
    required this.onTurnOn,
    required this.onTurnOff,
    this.onSwitchToManual,
  });

  final bool buzzerActive;
  final bool isManualMode;
  final bool canControl;
  final VoidCallback onTurnOn;
  final VoidCallback onTurnOff;
  final VoidCallback? onSwitchToManual;

  @override
  Widget build(BuildContext context) {
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                const Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        'Passive Buzzer',
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(
                          fontSize: 15.5,
                          fontWeight: FontWeight.w800,
                          color: AppTheme.navyDark,
                        ),
                      ),
                      Text(
                        AppConstants.pinBuzzer,
                        style: TextStyle(
                          fontSize: 12,
                          color: AppTheme.textSecondary,
                        ),
                      ),
                    ],
                  ),
                ),
                const SizedBox(width: 8),
                StatusIndicator(
                  label: buzzerActive ? 'Aktif' : 'Nonaktif',
                  tone: buzzerActive
                      ? IndicatorTone.danger
                      : IndicatorTone.normal,
                  compact: true,
                ),
              ],
            ),
            const SizedBox(height: 18),
            Center(
              child: AnimatedScale(
                scale: buzzerActive ? 1.06 : 1.0,
                duration: const Duration(milliseconds: 280),
                curve: Curves.easeOutBack,
                child: AnimatedContainer(
                  duration: const Duration(milliseconds: 260),
                  width: 96,
                  height: 96,
                  decoration: BoxDecoration(
                    shape: BoxShape.circle,
                    color: (buzzerActive
                            ? AppTheme.statusDanger
                            : AppTheme.navyPrimary)
                        .withValues(alpha: 0.1),
                    border: Border.all(
                      color: (buzzerActive
                              ? AppTheme.statusDanger
                              : AppTheme.cyanAccent)
                          .withValues(alpha: 0.45),
                      width: 2,
                    ),
                  ),
                  child: AnimatedSwitcher(
                    duration: const Duration(milliseconds: 220),
                    transitionBuilder: (child, animation) => ScaleTransition(
                      scale: animation,
                      child: FadeTransition(opacity: animation, child: child),
                    ),
                    child: Icon(
                      buzzerActive
                          ? Icons.volume_up_rounded
                          : Icons.volume_off_rounded,
                      key: ValueKey(buzzerActive),
                      size: 40,
                      color: buzzerActive
                          ? AppTheme.statusDanger
                          : AppTheme.navyPrimary,
                    ),
                  ),
                ),
              ),
            ),
            const SizedBox(height: 10),
            Center(
              child: Text(
                buzzerActive ? 'Buzzer Menyala' : 'Buzzer Mati',
                style: const TextStyle(
                  fontSize: 14,
                  fontWeight: FontWeight.w700,
                  color: AppTheme.textPrimary,
                ),
              ),
            ),
            const SizedBox(height: 16),
            if (!isManualMode)
              Container(
                width: double.infinity,
                margin: const EdgeInsets.only(bottom: 12),
                padding: const EdgeInsets.symmetric(
                  horizontal: 12,
                  vertical: 8,
                ),
                decoration: BoxDecoration(
                  color: AppTheme.cyanLight,
                  borderRadius: BorderRadius.circular(12),
                ),
                child: Row(
                  children: [
                    const Icon(
                      Icons.lock_outline_rounded,
                      size: 17,
                      color: AppTheme.navyPrimary,
                    ),
                    const SizedBox(width: 8),
                    const Expanded(
                      child: Text(
                        'Tombol dikunci saat Mode Otomatis.',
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
                      backgroundColor: AppTheme.navyDark,
                      disabledBackgroundColor:
                          AppTheme.navyDark.withValues(alpha: 0.22),
                      foregroundColor: AppTheme.baseWhite,
                    ),
                    icon: const Icon(Icons.notifications_active_rounded),
                    label: const Text('Nyalakan'),
                  ),
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: ElevatedButton.icon(
                    onPressed: canControl && buzzerActive ? onTurnOff : null,
                    style: ElevatedButton.styleFrom(
                      backgroundColor: AppTheme.cyanAccent,
                      disabledBackgroundColor:
                          AppTheme.cyanAccent.withValues(alpha: 0.22),
                      foregroundColor: AppTheme.baseWhite,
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

class _LedControlCard extends StatelessWidget {
  const _LedControlCard({
    required this.ledActive,
    required this.canControl,
    required this.onTurnOn,
    required this.onTurnOff,
  });

  final bool ledActive;
  final bool canControl;
  final VoidCallback onTurnOn;
  final VoidCallback onTurnOff;

  @override
  Widget build(BuildContext context) {
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                const Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        'Lampu LED Kecil',
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(
                          fontSize: 15.5,
                          fontWeight: FontWeight.w800,
                          color: AppTheme.navyDark,
                        ),
                      ),
                      Text(
                        AppConstants.pinLed,
                        style: TextStyle(
                          fontSize: 12,
                          color: AppTheme.textSecondary,
                        ),
                      ),
                    ],
                  ),
                ),
                const SizedBox(width: 8),
                StatusIndicator(
                  label: ledActive ? 'Menyala' : 'Mati',
                  tone: ledActive
                      ? IndicatorTone.normal
                      : IndicatorTone.offline,
                  compact: true,
                ),
              ],
            ),
            const SizedBox(height: 18),
            Center(
              child: AnimatedScale(
                scale: ledActive ? 1.06 : 1.0,
                duration: const Duration(milliseconds: 280),
                curve: Curves.easeOutBack,
                child: AnimatedContainer(
                  duration: const Duration(milliseconds: 260),
                  width: 96,
                  height: 96,
                  decoration: BoxDecoration(
                    shape: BoxShape.circle,
                    color: (ledActive
                            ? AppTheme.cyanAccent
                            : AppTheme.navyPrimary)
                        .withValues(alpha: ledActive ? 0.16 : 0.08),
                    border: Border.all(
                      color: (ledActive
                              ? AppTheme.cyanAccent
                              : AppTheme.navyPrimary)
                          .withValues(alpha: ledActive ? 0.75 : 0.25),
                      width: 2,
                    ),
                  ),
                  child: AnimatedSwitcher(
                    duration: const Duration(milliseconds: 220),
                    transitionBuilder: (child, animation) => ScaleTransition(
                      scale: animation,
                      child: FadeTransition(opacity: animation, child: child),
                    ),
                    child: Icon(
                      ledActive
                          ? Icons.lightbulb_rounded
                          : Icons.lightbulb_outline_rounded,
                      key: ValueKey(ledActive),
                      size: 40,
                      color: ledActive
                          ? AppTheme.cyanAccent
                          : AppTheme.navyPrimary,
                    ),
                  ),
                ),
              ),
            ),
            const SizedBox(height: 10),
            Center(
              child: Text(
                ledActive ? 'LED Menyala' : 'LED Padam',
                style: const TextStyle(
                  fontSize: 14,
                  fontWeight: FontWeight.w700,
                  color: AppTheme.textPrimary,
                ),
              ),
            ),
            const SizedBox(height: 16),
            Row(
              children: [
                Expanded(
                  child: ElevatedButton.icon(
                    onPressed: canControl && !ledActive ? onTurnOn : null,
                    style: ElevatedButton.styleFrom(
                      backgroundColor: AppTheme.cyanAccent,
                      disabledBackgroundColor:
                          AppTheme.cyanAccent.withValues(alpha: 0.25),
                      foregroundColor: AppTheme.baseWhite,
                    ),
                    icon: const Icon(Icons.lightbulb_rounded),
                    label: const Text('Hidupkan'),
                  ),
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: ElevatedButton.icon(
                    onPressed: canControl && ledActive ? onTurnOff : null,
                    style: ElevatedButton.styleFrom(
                      backgroundColor: AppTheme.navyPrimary,
                      disabledBackgroundColor:
                          AppTheme.navyPrimary.withValues(alpha: 0.22),
                      foregroundColor: AppTheme.baseWhite,
                    ),
                    icon: const Icon(Icons.power_settings_new_rounded),
                    label: const Text('Padamkan'),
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
