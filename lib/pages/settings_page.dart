import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:provider/provider.dart';

import '../models/sensor_model.dart';
import '../services/fcm_service.dart';
import '../services/firestore_service.dart';
import '../state/auth_provider.dart';
import '../state/smart_room_provider.dart';
import '../storage/preferences_service.dart';
import '../utils/app_theme.dart';
import '../utils/constants.dart';
import '../widgets/status_indicator.dart';

/// Halaman Pengaturan Ambang Batas, Preferensi, Cloud Firestore Per-Pengguna, FCM, dan Akun.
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
    final result = await context.read<SmartRoomProvider>().saveSettings(
      updated,
    );
    if (!mounted) return;
    setState(() => _hasLocalEdits = false);
    _showSnack(result.message, isError: !result.success);
  }

  void _resetDefaults() {
    setState(() {
      _temperatureLimit = AppConstants.defaultTemperatureLimit;
      _humidityLimit = AppConstants.defaultHumidityLimit;
      _ldrLimit = AppConstants.defaultLdrLimit;
      _hasLocalEdits = true;
    });
  }

  Future<void> _showDeviceFormDialog({UserDeviceRecord? existing}) async {
    final deviceId =
        existing?.id ?? 'device_${DateTime.now().millisecondsSinceEpoch}';

    final result = await showDialog<({String name, String location})>(
      context: context,
      builder: (_) => _DeviceFormDialog(
        initialName: existing?.name ?? 'ESP32 SmartRoom',
        initialLocation: existing?.location ?? 'Lab Komputer',
        isEditing: existing != null,
      ),
    );

    if (result != null && mounted) {
      final res = await context
          .read<SmartRoomProvider>()
          .saveUserDeviceToFirestore(
            deviceId: deviceId,
            name: result.name,
            location: result.location,
          );
      if (mounted) {
        _showSnack(res.message, isError: !res.success);
      }
    }
  }

  Future<void> _deleteDevice(String deviceId) async {
    final res = await context
        .read<SmartRoomProvider>()
        .deleteUserDeviceFromFirestore(deviceId);
    if (mounted) {
      _showSnack(res.message, isError: !res.success);
    }
  }

  Future<void> _copyFcmToken(String token) async {
    await Clipboard.setData(ClipboardData(text: token));
    if (mounted) {
      _showSnack('Token FCM disalin ke clipboard.');
    }
  }

  void _showSnack(String message, {bool isError = false}) {
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(
        SnackBar(
          content: Text(message),
          backgroundColor: isError
              ? AppTheme.statusDanger
              : AppTheme.navyPrimary,
          behavior: SnackBarBehavior.floating,
        ),
      );
  }

  @override
  Widget build(BuildContext context) {
    final provider = context.watch<SmartRoomProvider>();
    final state = provider.roomState;
    final isSaving = provider.isSavingSettings;
    final userEmail = context.select<AuthProvider, String?>(
      (auth) => auth.userEmail,
    );
    final uid = context.select<AuthProvider, String?>((auth) => auth.uid);
    final canSave = !isSaving && state.errorMessage == null;

    return ListView(
      padding: const EdgeInsets.fromLTRB(16, 14, 16, 28),
      children: [
        if (state.isMockup) ...[
          const MockupDataBanner(),
          const SizedBox(height: 14),
        ],
        const _SettingsCategoryHeader(
          icon: Icons.tune_rounded,
          title: 'Ambang Batas Sensor',
          badge: 'RTDB',
        ),
        const SizedBox(height: 8),
        Card(
          child: Padding(
            padding: const EdgeInsets.all(16),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                _ThresholdSectionItem(
                  icon: Icons.thermostat_rounded,
                  accentColor: AppTheme.navyPrimary,
                  title: 'Batas Suhu',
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
                const Divider(height: 20, color: AppTheme.borderSubtle),
                _ThresholdSectionItem(
                  icon: Icons.water_drop_rounded,
                  accentColor: AppTheme.cyanAccent,
                  title: 'Batas Kelembapan',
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
                const Divider(height: 20, color: AppTheme.borderSubtle),
                _ThresholdSectionItem(
                  icon: Icons.light_mode_rounded,
                  accentColor: AppTheme.statusWarning,
                  title: 'Batas Cahaya LDR',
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
                const SizedBox(height: 12),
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
                                  color: AppTheme.baseWhite,
                                ),
                              )
                            : const Icon(Icons.save_rounded),
                        label: Text(
                          isSaving ? 'Menyimpan...' : 'Simpan Pengaturan',
                        ),
                      ),
                    ),
                  ],
                ),
              ],
            ),
          ),
        ),
        const SizedBox(height: 18),
        const _SettingsCategoryHeader(
          icon: Icons.smartphone_rounded,
          title: 'Preferensi Aplikasi',
          badge: 'Lokal',
        ),
        const SizedBox(height: 8),
        _PreferencesCard(
          preferences: provider.preferences,
          onUnitChanged: (unit) =>
              context.read<SmartRoomProvider>().setTemperatureUnit(unit),
          onAlertsChanged: (enabled) =>
              context.read<SmartRoomProvider>().setAlertsEnabled(enabled),
        ),
        const SizedBox(height: 18),
        const _SettingsCategoryHeader(
          icon: Icons.cloud_done_outlined,
          title: 'Layanan Firebase',
          badge: 'Cloud',
        ),
        const SizedBox(height: 8),
        _FirestoreDevicesCard(
          uid: uid,
          streamFactory: () =>
              context.read<SmartRoomProvider>().watchUserDevices(),
          onAddDevice: () => _showDeviceFormDialog(),
          onEditDevice: (device) => _showDeviceFormDialog(existing: device),
          onDeleteDevice: _deleteDevice,
        ),
        const SizedBox(height: 12),
        _FcmStatusCard(
          permissionStatus: provider.fcmPermissionStatus,
          errorMessage: provider.fcmErrorMessage,
          token: provider.fcmToken,
          lastNotification: provider.lastFcmNotification,
          onCopyToken: provider.fcmToken != null
              ? () => _copyFcmToken(provider.fcmToken!)
              : null,
        ),
        const SizedBox(height: 18),
        const _SettingsCategoryHeader(
          icon: Icons.developer_board_rounded,
          title: 'Perangkat & Akun',
          badge: 'Sistem',
        ),
        const SizedBox(height: 8),
        const _HardwarePinInfoCard(),
        const SizedBox(height: 12),
        _AccountSessionCard(
          userEmail: userEmail ?? '-',
          uid: uid ?? '-',
          onSignOut: () => context.read<AuthProvider>().signOut(),
        ),
      ],
    );
  }
}

class _DeviceFormDialog extends StatefulWidget {
  const _DeviceFormDialog({
    required this.initialName,
    required this.initialLocation,
    required this.isEditing,
  });

  final String initialName;
  final String initialLocation;
  final bool isEditing;

  @override
  State<_DeviceFormDialog> createState() => _DeviceFormDialogState();
}

class _DeviceFormDialogState extends State<_DeviceFormDialog> {
  late final TextEditingController _nameController;
  late final TextEditingController _locationController;

  @override
  void initState() {
    super.initState();
    _nameController = TextEditingController(text: widget.initialName);
    _locationController = TextEditingController(text: widget.initialLocation);
  }

  @override
  void dispose() {
    _nameController.dispose();
    _locationController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      title: Text(widget.isEditing ? 'Edit Perangkat' : 'Tambah Perangkat'),
      content: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          TextField(
            controller: _nameController,
            decoration: const InputDecoration(labelText: 'Nama Perangkat'),
          ),
          const SizedBox(height: 10),
          TextField(
            controller: _locationController,
            decoration: const InputDecoration(labelText: 'Lokasi Ruangan'),
          ),
        ],
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.of(context).pop(),
          child: const Text('Batal'),
        ),
        ElevatedButton(
          onPressed: () => Navigator.of(context).pop((
            name: _nameController.text,
            location: _locationController.text,
          )),
          child: const Text('Simpan'),
        ),
      ],
    );
  }
}

class _SettingsCategoryHeader extends StatelessWidget {
  const _SettingsCategoryHeader({
    required this.icon,
    required this.title,
    required this.badge,
  });

  final IconData icon;
  final String title;
  final String badge;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 2),
      child: Row(
        children: [
          Container(
            padding: const EdgeInsets.all(7),
            decoration: BoxDecoration(
              color: AppTheme.navyPrimary.withValues(alpha: 0.08),
              borderRadius: BorderRadius.circular(10),
            ),
            child: Icon(icon, size: 17, color: AppTheme.navyPrimary),
          ),
          const SizedBox(width: 10),
          Expanded(
            child: Text(
              title,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: const TextStyle(
                fontSize: 14.5,
                fontWeight: FontWeight.w800,
                color: AppTheme.navyDark,
              ),
            ),
          ),
          const SizedBox(width: 8),
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 4),
            decoration: BoxDecoration(
              color: AppTheme.cyanLight,
              borderRadius: BorderRadius.circular(999),
              border: Border.all(
                color: AppTheme.cyanAccent.withValues(alpha: 0.35),
              ),
            ),
            child: Text(
              badge,
              style: const TextStyle(
                fontSize: 10.5,
                fontWeight: FontWeight.w800,
                color: AppTheme.navyPrimary,
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _ThresholdSectionItem extends StatelessWidget {
  const _ThresholdSectionItem({
    required this.icon,
    required this.accentColor,
    required this.title,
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
  final String valueLabel;
  final double value;
  final double min;
  final double max;
  final int divisions;
  final ValueChanged<double> onChanged;

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          children: [
            Container(
              padding: const EdgeInsets.all(8),
              decoration: BoxDecoration(
                color: accentColor.withValues(alpha: 0.12),
                borderRadius: BorderRadius.circular(11),
              ),
              child: Icon(icon, color: accentColor, size: 19),
            ),
            const SizedBox(width: 10),
            Expanded(
              child: Text(
                title,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: const TextStyle(
                  fontSize: 13.5,
                  fontWeight: FontWeight.w800,
                  color: AppTheme.textPrimary,
                ),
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
                    fontSize: 13,
                    fontWeight: FontWeight.w800,
                    color: AppTheme.navyPrimary,
                    fontFeatures: [FontFeature.tabularFigures()],
                  ),
                ),
              ),
            ),
          ],
        ),
        const SizedBox(height: 2),
        Slider(
          value: value,
          min: min,
          max: max,
          divisions: divisions,
          onChanged: onChanged,
        ),
      ],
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
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                const Expanded(
                  child: Text(
                    'Satuan Suhu',
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                      fontSize: 13.5,
                      fontWeight: FontWeight.w700,
                      color: AppTheme.textPrimary,
                    ),
                  ),
                ),
                const SizedBox(width: 8),
                Wrap(
                  spacing: 8,
                  children: TemperatureUnit.values.map((unit) {
                    final selected = preferences.temperatureUnit == unit;
                    return ChoiceChip(
                      label: Text(unit.symbol),
                      selected: selected,
                      onSelected: (_) => onUnitChanged(unit),
                      selectedColor: AppTheme.navyPrimary,
                      backgroundColor: AppTheme.background,
                      labelStyle: TextStyle(
                        color: selected ? AppTheme.baseWhite : AppTheme.textPrimary,
                        fontWeight: FontWeight.w700,
                        fontSize: 12,
                      ),
                    );
                  }).toList(),
                ),
              ],
            ),
            const Divider(height: 18, color: AppTheme.borderSubtle),
            Row(
              children: [
                const Expanded(
                  child: Text(
                    'Kota Cuaca',
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                      fontSize: 13.5,
                      fontWeight: FontWeight.w700,
                      color: AppTheme.textPrimary,
                    ),
                  ),
                ),
                const SizedBox(width: 8),
                Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 10,
                    vertical: 5,
                  ),
                  decoration: BoxDecoration(
                    color: AppTheme.background,
                    borderRadius: BorderRadius.circular(10),
                    border: Border.all(color: AppTheme.borderSubtle),
                  ),
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      const Icon(
                        Icons.location_on_outlined,
                        size: 14,
                        color: AppTheme.cyanAccent,
                      ),
                      const SizedBox(width: 4),
                      Text(
                        preferences.weatherCity,
                        style: const TextStyle(
                          fontSize: 12,
                          fontWeight: FontWeight.w700,
                          color: AppTheme.navyPrimary,
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ),
            const Divider(height: 14, color: AppTheme.borderSubtle),
            SwitchListTile.adaptive(
              contentPadding: EdgeInsets.zero,
              title: const Text(
                'Peringatan Suhu & Kelembapan',
                style: TextStyle(
                  fontSize: 13.5,
                  fontWeight: FontWeight.w700,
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

class _FirestoreDevicesCard extends StatefulWidget {
  const _FirestoreDevicesCard({
    required this.uid,
    required this.streamFactory,
    required this.onAddDevice,
    required this.onEditDevice,
    required this.onDeleteDevice,
  });

  final String? uid;
  final Stream<List<UserDeviceRecord>> Function() streamFactory;
  final VoidCallback onAddDevice;
  final ValueChanged<UserDeviceRecord> onEditDevice;
  final ValueChanged<String> onDeleteDevice;

  @override
  State<_FirestoreDevicesCard> createState() => _FirestoreDevicesCardState();
}

class _FirestoreDevicesCardState extends State<_FirestoreDevicesCard> {
  late Stream<List<UserDeviceRecord>> _devicesStream;

  @override
  void initState() {
    super.initState();
    _devicesStream = widget.streamFactory();
  }

  @override
  void didUpdateWidget(covariant _FirestoreDevicesCard oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.uid != widget.uid) {
      _devicesStream = widget.streamFactory();
    }
  }

  @override
  Widget build(BuildContext context) {
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(14),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                const Expanded(
                  child: Text(
                    'Perangkat Cloud Firestore',
                    style: TextStyle(
                      fontSize: 14,
                      fontWeight: FontWeight.w800,
                      color: AppTheme.navyDark,
                    ),
                  ),
                ),
                TextButton.icon(
                  onPressed: widget.uid != null ? widget.onAddDevice : null,
                  icon: const Icon(Icons.add_rounded, size: 18),
                  label: const Text('Tambah'),
                ),
              ],
            ),
            StreamBuilder<List<UserDeviceRecord>>(
              stream: _devicesStream,
              builder: (context, snapshot) {
                if (snapshot.connectionState == ConnectionState.waiting &&
                    !snapshot.hasData) {
                  return const Padding(
                    padding: EdgeInsets.symmetric(vertical: 10),
                    child: Center(
                      child: SizedBox(
                        width: 20,
                        height: 20,
                        child: CircularProgressIndicator(strokeWidth: 2),
                      ),
                    ),
                  );
                }
                if (snapshot.hasError) {
                  return Text(
                    'Gagal membaca Firestore: ${snapshot.error}',
                    style: const TextStyle(
                      fontSize: 12,
                      color: AppTheme.statusDanger,
                    ),
                  );
                }
                final devices = snapshot.data ?? const [];
                if (devices.isEmpty) {
                  return Container(
                    width: double.infinity,
                    margin: const EdgeInsets.only(top: 6),
                    padding: const EdgeInsets.all(12),
                    decoration: BoxDecoration(
                      color: AppTheme.background,
                      borderRadius: BorderRadius.circular(12),
                      border: Border.all(color: AppTheme.borderSubtle),
                    ),
                    child: const Text(
                      'Belum ada perangkat.',
                      style: TextStyle(
                        fontSize: 12,
                        color: AppTheme.textSecondary,
                      ),
                    ),
                  );
                }
                return Column(
                  children: devices.map((device) {
                    return Container(
                      margin: const EdgeInsets.only(top: 8),
                      padding: const EdgeInsets.symmetric(
                        horizontal: 12,
                        vertical: 8,
                      ),
                      decoration: BoxDecoration(
                        color: AppTheme.background,
                        borderRadius: BorderRadius.circular(12),
                      ),
                      child: Row(
                        children: [
                          const Icon(
                            Icons.memory_rounded,
                            size: 20,
                            color: AppTheme.navyPrimary,
                          ),
                          const SizedBox(width: 10),
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                  device.name,
                                  style: const TextStyle(
                                    fontSize: 13,
                                    fontWeight: FontWeight.w700,
                                    color: AppTheme.textPrimary,
                                  ),
                                ),
                                Text(
                                  '${device.location} • ${device.espStatus}',
                                  style: const TextStyle(
                                    fontSize: 11.5,
                                    color: AppTheme.textSecondary,
                                  ),
                                ),
                              ],
                            ),
                          ),
                          IconButton(
                            onPressed: () => widget.onEditDevice(device),
                            tooltip: 'Edit Perangkat',
                            icon: const Icon(
                              Icons.edit_outlined,
                              size: 18,
                              color: AppTheme.navyPrimary,
                            ),
                          ),
                          IconButton(
                            onPressed: () => widget.onDeleteDevice(device.id),
                            tooltip: 'Hapus Perangkat',
                            icon: const Icon(
                              Icons.delete_outline_rounded,
                              size: 18,
                              color: AppTheme.statusDanger,
                            ),
                          ),
                        ],
                      ),
                    );
                  }).toList(),
                );
              },
            ),
          ],
        ),
      ),
    );
  }
}

class _FcmStatusCard extends StatelessWidget {
  const _FcmStatusCard({
    required this.permissionStatus,
    this.errorMessage,
    required this.token,
    required this.lastNotification,
    this.onCopyToken,
  });

  final String permissionStatus;
  final String? errorMessage;
  final String? token;
  final FcmNotificationEvent? lastNotification;
  final VoidCallback? onCopyToken;

  @override
  Widget build(BuildContext context) {
    final tokenPreview = token == null
        ? 'Belum tersedia'
        : (token!.length > 24
              ? '${token!.substring(0, 14)}...${token!.substring(token!.length - 8)}'
              : token!);

    final tone = permissionStatus == 'Diizinkan'
        ? IndicatorTone.normal
        : (permissionStatus == 'Gagal'
              ? IndicatorTone.danger
              : IndicatorTone.info);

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
                    'Notifikasi FCM',
                    style: TextStyle(
                      fontSize: 14,
                      fontWeight: FontWeight.w800,
                      color: AppTheme.navyDark,
                    ),
                  ),
                ),
                const SizedBox(width: 8),
                StatusIndicator(
                  label: permissionStatus,
                  tone: tone,
                  compact: true,
                ),
              ],
            ),
            if (errorMessage != null) ...[
              const SizedBox(height: 8),
              Container(
                width: double.infinity,
                padding: const EdgeInsets.all(10),
                decoration: BoxDecoration(
                  color: AppTheme.navyDark.withValues(alpha: 0.05),
                  borderRadius: BorderRadius.circular(10),
                  border: Border.all(color: AppTheme.borderSubtle),
                ),
                child: Text(
                  errorMessage!,
                  style: const TextStyle(
                    fontSize: 11.5,
                    color: AppTheme.statusDanger,
                  ),
                ),
              ),
            ],
            const SizedBox(height: 10),
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
              decoration: BoxDecoration(
                color: AppTheme.background,
                borderRadius: BorderRadius.circular(10),
                border: Border.all(color: AppTheme.borderSubtle),
              ),
              child: Row(
                children: [
                  Expanded(
                    child: Text(
                      'Token: $tokenPreview',
                      style: const TextStyle(
                        fontSize: 12,
                        color: AppTheme.textSecondary,
                      ),
                      overflow: TextOverflow.ellipsis,
                    ),
                  ),
                  if (onCopyToken != null)
                    TextButton.icon(
                      onPressed: onCopyToken,
                      icon: const Icon(Icons.copy_rounded, size: 15),
                      label: const Text('Salin'),
                    ),
                ],
              ),
            ),
            if (lastNotification != null) ...[
              const Divider(height: 16, color: AppTheme.borderSubtle),
              Text(
                'Terakhir (${lastNotification!.deliveryState.label}): ${lastNotification!.title}',
                style: const TextStyle(
                  fontSize: 12,
                  fontWeight: FontWeight.w700,
                  color: AppTheme.textPrimary,
                ),
              ),
              Text(
                lastNotification!.body,
                style: const TextStyle(
                  fontSize: 11.5,
                  color: AppTheme.textSecondary,
                ),
              ),
            ],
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
              'Pin ESP32 DevKit V1',
              style: TextStyle(
                fontSize: 14,
                fontWeight: FontWeight.w800,
                color: AppTheme.navyDark,
              ),
            ),
            SizedBox(height: 10),
            Wrap(
              spacing: 8,
              runSpacing: 8,
              children: [
                _PinChip(
                  icon: Icons.sensors_rounded,
                  label: 'FC-51: ${AppConstants.pinFc51}',
                ),
                _PinChip(
                  icon: Icons.thermostat_rounded,
                  label: 'DHT11: ${AppConstants.pinDht11}',
                ),
                _PinChip(
                  icon: Icons.light_mode_rounded,
                  label: 'LDR: ${AppConstants.pinLdr}',
                ),
                _PinChip(
                  icon: Icons.volume_up_rounded,
                  label: 'Buzzer: ${AppConstants.pinBuzzer}',
                ),
                _PinChip(
                  icon: Icons.lightbulb_rounded,
                  label: 'LED: ${AppConstants.pinLed}',
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}

class _PinChip extends StatelessWidget {
  const _PinChip({
    required this.icon,
    required this.label,
  });

  final IconData icon;
  final String label;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 7),
      decoration: BoxDecoration(
        color: AppTheme.background,
        borderRadius: BorderRadius.circular(10),
        border: Border.all(color: AppTheme.borderSubtle),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(icon, size: 14, color: AppTheme.cyanAccent),
          const SizedBox(width: 6),
          Text(
            label,
            style: const TextStyle(
              fontSize: 12,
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
    required this.uid,
    required this.onSignOut,
  });

  final String userEmail;
  final String uid;
  final VoidCallback onSignOut;

  @override
  Widget build(BuildContext context) {
    final initial = userEmail.isNotEmpty && userEmail != '-'
        ? userEmail[0].toUpperCase()
        : 'U';

    return Card(
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Row(
          children: [
            CircleAvatar(
              radius: 20,
              backgroundColor: AppTheme.navyPrimary,
              child: Text(
                initial,
                style: const TextStyle(
                  color: AppTheme.baseWhite,
                  fontWeight: FontWeight.w800,
                  fontSize: 15,
                ),
              ),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    userEmail,
                    style: const TextStyle(
                      fontSize: 13,
                      fontWeight: FontWeight.w700,
                      color: AppTheme.textPrimary,
                    ),
                    overflow: TextOverflow.ellipsis,
                  ),
                  Text(
                    'UID: $uid',
                    style: const TextStyle(
                      fontSize: 11,
                      color: AppTheme.textSecondary,
                    ),
                    overflow: TextOverflow.ellipsis,
                  ),
                ],
              ),
            ),
            const SizedBox(width: 8),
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
