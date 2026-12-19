import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import '../models/sensor_model.dart';
import '../state/auth_provider.dart';
import '../state/smart_room_provider.dart';
import '../storage/preferences_service.dart';
import '../utils/app_theme.dart';
import '../utils/constants.dart';
import '../widgets/status_indicator.dart';

/// Halaman Pengaturan Ambang Batas & Sesi Akun yang ringkas.
class SettingsPage extends StatefulWidget {
  const SettingsPage({super.key});

  @override
  State<SettingsPage> createState() => _SettingsPageState();
}

class _SettingsPageState extends State<SettingsPage> {
  late double _temperatureLimit;
  late double _humidityLimit;
  late int _ldrLimit;
  bool _hasLocalEdits = false;
  RoomSettings? _lastSyncedSettings;

  @override
  void initState() {
    super.initState();
    final initial = context.read<SmartRoomProvider>().roomState.settings;
    _syncFromState(initial);
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    final incoming = context.read<SmartRoomProvider>().roomState.settings;
    if (!_hasLocalEdits && incoming != _lastSyncedSettings) {
      _syncFromState(incoming);
    }
  }

  void _syncFromState(RoomSettings settings) {
    _lastSyncedSettings = settings;
    _temperatureLimit = settings.temperatureLimit.clamp(15.0, 50.0);
    _humidityLimit = settings.humidityLimit.clamp(20.0, 95.0);
    _ldrLimit = settings.ldrLimit.clamp(200, 3800);
  }

  Future<void> _handleSave() async {
    final updated = RoomSettings(
      temperatureLimit: double.parse(_temperatureLimit.toStringAsFixed(1)),
      humidityLimit: double.parse(_humidityLimit.toStringAsFixed(1)),
      ldrLimit: _ldrLimit,
    );
    final result = await context.read<SmartRoomProvider>().saveSettings(updated);
    if (!mounted) return;
    setState(() => _hasLocalEdits = false);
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

  void _resetDefaults() {
    setState(() {
      _temperatureLimit = AppConstants.defaultTemperatureLimit;
      _humidityLimit = AppConstants.defaultHumidityLimit;
      _ldrLimit = AppConstants.defaultLdrLimit;
      _hasLocalEdits = true;
    });
  }

  @override
  Widget build(BuildContext context) {
    final provider = context.watch<SmartRoomProvider>();
    final state = provider.roomState;
    final isSaving = provider.isSavingSettings;
    final userEmail =
        context.select<AuthProvider, String?>((auth) => auth.userEmail);
    final canSave = !isSaving && state.errorMessage == null;

    return ListView(
      padding: const EdgeInsets.fromLTRB(16, 14, 16, 28),
      children: [
        if (state.isMockup) ...[
          const MockupDataBanner(),
          const SizedBox(height: 12),
        ],
        _ThresholdCard(
          icon: Icons.thermostat_rounded,
          accentColor: AppTheme.statusDanger,
          title: 'Batas Suhu',
          subtitle: 'Aktif saat suhu >= batas',
          valueLabel: '${_temperatureLimit.toStringAsFixed(1)} °C',
          value: _temperatureLimit,
          min: 15,
          max: 50,
          divisions: 70,
          onChanged: (val) {
            setState(() {
              _temperatureLimit = val;
              _hasLocalEdits = true;
            });
          },
        ),
        const SizedBox(height: 12),
        _ThresholdCard(
          icon: Icons.water_drop_rounded,
          accentColor: const Color(0xFF0284C7),
          title: 'Batas Kelembapan',
          subtitle: 'Aktif saat kelembapan >= batas',
          valueLabel: '${_humidityLimit.toStringAsFixed(1)} %',
          value: _humidityLimit,
          min: 20,
          max: 95,
          divisions: 75,
          onChanged: (val) {
            setState(() {
              _humidityLimit = val;
              _hasLocalEdits = true;
            });
          },
        ),
        const SizedBox(height: 12),
        _ThresholdCard(
          icon: Icons.light_mode_rounded,
          accentColor: AppTheme.statusWarning,
          title: 'Batas Cahaya LDR',
          subtitle: 'Gelap jika ADC < batas (tanpa lux)',
          valueLabel: '$_ldrLimit ADC',
          value: _ldrLimit.toDouble(),
          min: 200,
          max: 3800,
          divisions: 72,
          onChanged: (val) {
            setState(() {
              _ldrLimit = val.round();
              _hasLocalEdits = true;
            });
          },
        ),
        const SizedBox(height: 16),
        Row(
          children: [
            Expanded(
              child: OutlinedButton(
                onPressed: isSaving ? null : _resetDefaults,
                child: const Text('Default'),
              ),
            ),
            const SizedBox(width: 10),
            Expanded(
              flex: 2,
              child: ElevatedButton.icon(
                onPressed: canSave ? _handleSave : null,
                icon: isSaving
                    ? const SizedBox(
                        width: 18,
                        height: 18,
                        child: CircularProgressIndicator(
                          strokeWidth: 2,
                          color: Colors.white,
                        ),
                      )
                    : const Icon(Icons.save_rounded),
                label: Text(
                  isSaving ? 'Menyimpan...' : 'Simpan ke Firebase',
                ),
              ),
            ),
          ],
        ),
        const SizedBox(height: 16),
        _PreferencesCard(
          preferences: provider.preferences,
          onUnitChanged: (unit) =>
              context.read<SmartRoomProvider>().setTemperatureUnit(unit),
          onAlertsChanged: (enabled) =>
              context.read<SmartRoomProvider>().setAlertsEnabled(enabled),
        ),
        const SizedBox(height: 12),
        const _HardwarePinInfoCard(),
        const SizedBox(height: 12),
        _AccountSessionCard(
          userEmail: userEmail ?? 'demo@ambajaya.local',
          onSignOut: () => context.read<AuthProvider>().signOut(),
        ),
      ],
    );
  }
}

class _ThresholdCard extends StatelessWidget {
  const _ThresholdCard({
    required this.icon,
    required this.accentColor,
    required this.title,
    required this.subtitle,
    required this.valueLabel,
    required this.value,
    required this.min,
    required this.max,
    required this.divisions,
    required this.onChanged,
  });

  final IconData icon;
  final Color accentColor;
  final String title;
  final String subtitle;
  final String valueLabel;
  final double value;
  final double min;
  final double max;
  final int divisions;
  final ValueChanged<double> onChanged;

  @override
  Widget build(BuildContext context) {
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(14),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Container(
                  padding: const EdgeInsets.all(9),
                  decoration: BoxDecoration(
                    color: accentColor.withValues(alpha: 0.12),
                    borderRadius: BorderRadius.circular(11),
                  ),
                  child: Icon(icon, color: accentColor, size: 20),
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        title,
                        style: const TextStyle(
                          fontSize: 14,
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
                const SizedBox(width: 8),
                Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 10,
                    vertical: 5,
                  ),
                  decoration: BoxDecoration(
                    color: AppTheme.navyPrimary.withValues(alpha: 0.08),
                    borderRadius: BorderRadius.circular(999),
                  ),
                  child: AnimatedSwitcher(
                    duration: const Duration(milliseconds: 180),
                    child: Text(
                      valueLabel,
                      key: ValueKey(valueLabel),
                      style: const TextStyle(
                        fontSize: 13.5,
                        fontWeight: FontWeight.w800,
                        color: AppTheme.navyPrimary,
                        fontFeatures: [FontFeature.tabularFigures()],
                      ),
                    ),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 6),
            Slider(
              value: value,
              min: min,
              max: max,
              divisions: divisions,
              onChanged: onChanged,
            ),
          ],
        ),
      ),
    );
  }
}

class _PreferencesCard extends StatelessWidget {
  const _PreferencesCard({
    required this.preferences,
    required this.onUnitChanged,
    required this.onAlertsChanged,
  });

  final UserPreferencesData preferences;
  final ValueChanged<TemperatureUnit> onUnitChanged;
  final ValueChanged<bool> onAlertsChanged;

  @override
  Widget build(BuildContext context) {
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(14),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const Text(
              'Preferensi Aplikasi',
              style: TextStyle(
                fontSize: 14,
                fontWeight: FontWeight.w800,
                color: AppTheme.navyDark,
              ),
            ),
            const SizedBox(height: 10),
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                const Text(
                  'Satuan Suhu',
                  style: TextStyle(
                    fontSize: 13,
                    fontWeight: FontWeight.w600,
                    color: AppTheme.textPrimary,
                  ),
                ),
                Wrap(
                  spacing: 8,
                  children: TemperatureUnit.values.map((unit) {
                    final selected = preferences.temperatureUnit == unit;
                    return ChoiceChip(
                      label: Text(unit.symbol),
                      selected: selected,
                      onSelected: (_) => onUnitChanged(unit),
                      selectedColor: AppTheme.navyPrimary,
                      labelStyle: TextStyle(
                        color: selected ? Colors.white : AppTheme.textPrimary,
                        fontWeight: FontWeight.w700,
                        fontSize: 12,
                      ),
                    );
                  }).toList(),
                ),
              ],
            ),
            const Divider(height: 16, color: AppTheme.borderSubtle),
            SwitchListTile.adaptive(
              contentPadding: EdgeInsets.zero,
              title: const Text(
                'Peringatan Suhu & Kelembapan',
                style: TextStyle(
                  fontSize: 13,
                  fontWeight: FontWeight.w600,
                  color: AppTheme.textPrimary,
                ),
              ),
              value: preferences.alertsEnabled,
              activeTrackColor: AppTheme.cyanAccent,
              onChanged: onAlertsChanged,
            ),
          ],
        ),
      ),
    );
  }
}

class _HardwarePinInfoCard extends StatelessWidget {
  const _HardwarePinInfoCard();

  @override
  Widget build(BuildContext context) {
    return const Card(
      child: Padding(
        padding: EdgeInsets.all(14),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              'Pin ESP32 DevKit V1',
              style: TextStyle(
                fontSize: 14,
                fontWeight: FontWeight.w800,
                color: AppTheme.navyDark,
              ),
            ),
            SizedBox(height: 8),
            Wrap(
              spacing: 8,
              runSpacing: 8,
              children: [
                _PinChip(label: 'FC-51: ${AppConstants.pinFc51}'),
                _PinChip(label: 'DHT11: ${AppConstants.pinDht11}'),
                _PinChip(label: 'LDR: ${AppConstants.pinLdr}'),
                _PinChip(label: 'Buzzer: ${AppConstants.pinBuzzer}'),
              ],
            ),
          ],
        ),
      ),
    );
  }
}

class _PinChip extends StatelessWidget {
  const _PinChip({required this.label});

  final String label;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
      decoration: BoxDecoration(
        color: AppTheme.background,
        borderRadius: BorderRadius.circular(10),
        border: Border.all(color: AppTheme.borderSubtle),
      ),
      child: Text(
        label,
        style: const TextStyle(
          fontSize: 12,
          fontWeight: FontWeight.w700,
          color: AppTheme.navyPrimary,
        ),
      ),
    );
  }
}

class _AccountSessionCard extends StatelessWidget {
  const _AccountSessionCard({
    required this.userEmail,
    required this.onSignOut,
  });

  final String userEmail;
  final VoidCallback onSignOut;

  @override
  Widget build(BuildContext context) {
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(14),
        child: Row(
          children: [
            const Icon(
              Icons.account_circle_outlined,
              color: AppTheme.navyPrimary,
              size: 26,
            ),
            const SizedBox(width: 10),
            Expanded(
              child: Text(
                userEmail,
                style: const TextStyle(
                  fontSize: 12.5,
                  fontWeight: FontWeight.w700,
                  color: AppTheme.textPrimary,
                ),
                overflow: TextOverflow.ellipsis,
              ),
            ),
            OutlinedButton.icon(
              onPressed: onSignOut,
              icon: const Icon(Icons.logout_rounded, size: 17),
              label: const Text('Keluar'),
            ),
          ],
        ),
      ),
    );
  }
}
