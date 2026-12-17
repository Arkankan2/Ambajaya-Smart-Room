import 'package:flutter/material.dart';
import '../models/sensor_model.dart';
import '../utils/app_theme.dart';
import '../utils/constants.dart';
import '../widgets/status_indicator.dart';

/// Halaman Pengaturan Ambang Batas sensor (suhu, kelembapan, LDR) dan akun.
class SettingsPage extends StatefulWidget {
  const SettingsPage({
    super.key,
    required this.state,
    this.userEmail,
    this.isSaving = false,
    this.onSaveSettings,
    this.onSignOut,
  });

  final SmartRoomState state;
  final String? userEmail;
  final bool isSaving;
  final Future<void> Function(RoomSettings settings)? onSaveSettings;
  final VoidCallback? onSignOut;

  @override
  State<SettingsPage> createState() => _SettingsPageState();
}

class _SettingsPageState extends State<SettingsPage> {
  late double _temperatureLimit;
  late double _humidityLimit;
  late int _ldrLimit;
  bool _hasLocalEdits = false;

  @override
  void initState() {
    super.initState();
    _syncFromState(widget.state.settings);
  }

  @override
  void didUpdateWidget(covariant SettingsPage oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (!_hasLocalEdits &&
        (oldWidget.state.settings.temperatureLimit !=
                widget.state.settings.temperatureLimit ||
            oldWidget.state.settings.humidityLimit !=
                widget.state.settings.humidityLimit ||
            oldWidget.state.settings.ldrLimit !=
                widget.state.settings.ldrLimit)) {
      _syncFromState(widget.state.settings);
    }
  }

  void _syncFromState(RoomSettings settings) {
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
    await widget.onSaveSettings?.call(updated);
    if (mounted) {
      setState(() => _hasLocalEdits = false);
    }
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
    final canSave = !widget.isSaving &&
        widget.state.errorMessage == null &&
        widget.onSaveSettings != null;

    return ListView(
      padding: const EdgeInsets.fromLTRB(16, 16, 16, 28),
      children: [
        if (widget.state.isMockup) ...[
          const MockupDataBanner(),
          const SizedBox(height: 14),
        ],
        _ThresholdCard(
          icon: Icons.thermostat_rounded,
          accentColor: AppTheme.statusDanger,
          title: 'Batas Suhu Ruangan',
          subtitle: 'Buzzer aktif otomatis saat suhu >= batas ini.',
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
        const SizedBox(height: 14),
        _ThresholdCard(
          icon: Icons.water_drop_rounded,
          accentColor: const Color(0xFF0284C7),
          title: 'Batas Kelembapan',
          subtitle: 'Peringatan aktif saat kelembapan >= batas ini.',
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
        const SizedBox(height: 14),
        _ThresholdCard(
          icon: Icons.light_mode_rounded,
          accentColor: AppTheme.statusWarning,
          title: 'Batas Cahaya LDR (ADC)',
          subtitle:
              'Kondisi dianggap Gelap jika ADC mentah (0–4095) < batas ini. Tidak memakai satuan lux.',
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
        const SizedBox(height: 18),
        Row(
          children: [
            Expanded(
              child: OutlinedButton.icon(
                onPressed: widget.isSaving ? null : _resetDefaults,
                icon: const Icon(Icons.restart_alt_rounded),
                label: const Text('Default'),
              ),
            ),
            const SizedBox(width: 12),
            Expanded(
              flex: 2,
              child: ElevatedButton.icon(
                onPressed: canSave ? _handleSave : null,
                icon: widget.isSaving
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
                  widget.isSaving ? 'Menyimpan...' : 'Simpan ke Firebase',
                ),
              ),
            ),
          ],
        ),
        const SizedBox(height: 20),
        const _HardwarePinInfoCard(),
        if (widget.onSignOut != null) ...[
          const SizedBox(height: 16),
          _AccountSessionCard(
            userEmail: widget.userEmail ?? 'demo@ambajaya.local',
            onSignOut: widget.onSignOut!,
          ),
        ],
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
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Container(
                  padding: const EdgeInsets.all(10),
                  decoration: BoxDecoration(
                    color: accentColor.withValues(alpha: 0.12),
                    borderRadius: BorderRadius.circular(12),
                  ),
                  child: Icon(icon, color: accentColor),
                ),
                const SizedBox(width: 12),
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
                      const SizedBox(height: 2),
                      Text(
                        subtitle,
                        style: const TextStyle(
                          fontSize: 12,
                          color: AppTheme.textSecondary,
                        ),
                      ),
                    ],
                  ),
                ),
                const SizedBox(width: 8),
                Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 11,
                    vertical: 6,
                  ),
                  decoration: BoxDecoration(
                    color: AppTheme.navyPrimary.withValues(alpha: 0.08),
                    borderRadius: BorderRadius.circular(999),
                    border: Border.all(
                      color: AppTheme.navyPrimary.withValues(alpha: 0.14),
                    ),
                  ),
                  child: AnimatedSwitcher(
                    duration: const Duration(milliseconds: 180),
                    child: Text(
                      valueLabel,
                      key: ValueKey(valueLabel),
                      style: const TextStyle(
                        fontSize: 14,
                        fontWeight: FontWeight.w800,
                        color: AppTheme.navyPrimary,
                        fontFeatures: [FontFeature.tabularFigures()],
                      ),
                    ),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 10),
            Slider(
              value: value,
              min: min,
              max: max,
              divisions: divisions,
              activeColor: AppTheme.cyanAccent,
              inactiveColor: AppTheme.borderSubtle,
              onChanged: onChanged,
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
        padding: EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              'Konfigurasi Pin ESP32 DevKit V1',
              style: TextStyle(
                fontSize: 14.5,
                fontWeight: FontWeight.w800,
                color: AppTheme.navyDark,
              ),
            ),
            SizedBox(height: 10),
            _PinRow(name: 'Sensor FC-51 (OUT)', pin: AppConstants.pinFc51),
            _PinRow(name: 'Sensor DHT11 (DATA)', pin: AppConstants.pinDht11),
            _PinRow(name: 'Sensor LDR (AO)', pin: AppConstants.pinLdr),
            _PinRow(name: 'Passive Buzzer', pin: AppConstants.pinBuzzer),
          ],
        ),
      ),
    );
  }
}

class _PinRow extends StatelessWidget {
  const _PinRow({required this.name, required this.pin});

  final String name;
  final String pin;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 4),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: [
          Text(
            name,
            style: const TextStyle(
              fontSize: 12.5,
              color: AppTheme.textSecondary,
            ),
          ),
          Text(
            pin,
            style: const TextStyle(
              fontSize: 12.5,
              fontWeight: FontWeight.w700,
              color: AppTheme.navyPrimary,
            ),
          ),
        ],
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
        padding: const EdgeInsets.all(16),
        child: Row(
          children: [
            Container(
              padding: const EdgeInsets.all(10),
              decoration: BoxDecoration(
                color: AppTheme.navyPrimary.withValues(alpha: 0.08),
                borderRadius: BorderRadius.circular(12),
              ),
              child: const Icon(
                Icons.account_circle_outlined,
                color: AppTheme.navyPrimary,
              ),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const Text(
                    'Sesi Pengguna',
                    style: TextStyle(
                      fontSize: 13.5,
                      fontWeight: FontWeight.w800,
                      color: AppTheme.textPrimary,
                    ),
                  ),
                  const SizedBox(height: 2),
                  Text(
                    userEmail,
                    style: const TextStyle(
                      fontSize: 12,
                      color: AppTheme.textSecondary,
                    ),
                    overflow: TextOverflow.ellipsis,
                  ),
                ],
              ),
            ),
            OutlinedButton.icon(
              onPressed: onSignOut,
              icon: const Icon(Icons.logout_rounded, size: 18),
              label: const Text('Keluar'),
            ),
          ],
        ),
      ),
    );
  }
}
