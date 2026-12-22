import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:provider/provider.dart';

import '../state/auth_provider.dart';
import '../state/smart_room_provider.dart';
import '../utils/app_theme.dart';
import '../utils/constants.dart';
import 'app_logo.dart';
import 'status_indicator.dart';

/// Drawer samping yang memuat informasi akun Firebase pengguna dan navigasi cepat.
class AccountDrawer extends StatelessWidget {
  const AccountDrawer({
    super.key,
    required this.currentIndex,
    required this.onSelectTab,
  });

  final int currentIndex;
  final ValueChanged<int> onSelectTab;

  String _resolveDisplayName(String? displayName, String email) {
    final trimmed = displayName?.trim() ?? '';
    if (trimmed.isNotEmpty) return trimmed;
    final atIndex = email.indexOf('@');
    if (atIndex > 0) {
      final raw = email.substring(0, atIndex);
      return raw[0].toUpperCase() + raw.substring(1);
    }
    return 'Pengguna SmartRoom';
  }

  String _avatarInitial(String name, String email) {
    final source = name.isNotEmpty ? name : email;
    if (source.isEmpty) return 'U';
    return source[0].toUpperCase();
  }

  Future<void> _copyUid(BuildContext context, String uid) async {
    await Clipboard.setData(ClipboardData(text: uid));
    if (!context.mounted) return;
    Navigator.of(context).pop();
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(
        const SnackBar(
          content: Text('UID Firebase disalin ke clipboard.'),
          backgroundColor: AppTheme.navyPrimary,
          behavior: SnackBarBehavior.floating,
        ),
      );
  }

  Future<void> _handleSignOut(BuildContext context) async {
    Navigator.of(context).pop();
    await context.read<AuthProvider>().signOut();
  }

  @override
  Widget build(BuildContext context) {
    final auth = context.watch<AuthProvider>();
    final room = context.watch<SmartRoomProvider>();

    final email = auth.userEmail ?? '-';
    final uid = auth.uid ?? '-';
    final displayName = _resolveDisplayName(auth.displayName, email);
    final initial = _avatarInitial(displayName, email);
    final isVerified = auth.emailVerified;
    final isRtdbConnected = room.roomState.isFirebaseConnected;

    const navItems = <({IconData icon, String label})>[
      (icon: Icons.space_dashboard_rounded, label: 'Dashboard'),
      (icon: Icons.sensors_rounded, label: 'Monitoring Sensor'),
      (icon: Icons.tune_rounded, label: 'Kontrol & Mode'),
      (icon: Icons.history_rounded, label: 'Riwayat Aktivitas'),
      (icon: Icons.settings_rounded, label: 'Pengaturan Batas'),
    ];

    return Drawer(
      backgroundColor: AppTheme.baseWhite,
      child: SafeArea(
        top: false,
        child: Column(
          children: [
            Container(
              width: double.infinity,
              padding: EdgeInsets.fromLTRB(
                18,
                MediaQuery.paddingOf(context).top + 20,
                18,
                18,
              ),
              decoration: const BoxDecoration(
                gradient: LinearGradient(
                  colors: [AppTheme.navyDark, AppTheme.navyPrimary],
                  begin: Alignment.topLeft,
                  end: Alignment.bottomRight,
                ),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      CircleAvatar(
                        radius: 26,
                        backgroundColor: AppTheme.cyanAccent,
                        child: Text(
                          initial,
                          style: const TextStyle(
                            color: AppTheme.baseWhite,
                            fontSize: 20,
                            fontWeight: FontWeight.w800,
                          ),
                        ),
                      ),
                      const SizedBox(width: 12),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              displayName,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: const TextStyle(
                                color: AppTheme.baseWhite,
                                fontSize: 16,
                                fontWeight: FontWeight.w800,
                              ),
                            ),
                            const SizedBox(height: 2),
                            Text(
                              email,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: const TextStyle(
                                color: AppTheme.textOnDarkMuted,
                                fontSize: 12,
                              ),
                            ),
                          ],
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 12),
                  Wrap(
                    spacing: 8,
                    runSpacing: 6,
                    children: [
                      const StatusIndicator(
                        label: 'Firebase Auth Aktif',
                        tone: IndicatorTone.normal,
                        compact: true,
                        onDark: true,
                      ),
                      StatusIndicator(
                        label: isVerified ? 'Terverifikasi' : 'Standar',
                        tone: isVerified
                            ? IndicatorTone.info
                            : IndicatorTone.warning,
                        compact: true,
                        onDark: true,
                      ),
                    ],
                  ),
                ],
              ),
            ),
            Expanded(
              child: ListView(
                padding: const EdgeInsets.fromLTRB(14, 14, 14, 12),
                children: [
                  Container(
                    padding: const EdgeInsets.all(14),
                    decoration: BoxDecoration(
                      color: AppTheme.surfaceMuted,
                      borderRadius: BorderRadius.circular(16),
                      border: Border.all(color: AppTheme.borderSubtle),
                    ),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Row(
                          children: [
                            const Icon(
                              Icons.verified_user_outlined,
                              size: 17,
                              color: AppTheme.navyPrimary,
                            ),
                            const SizedBox(width: 6),
                            const Expanded(
                              child: Text(
                                'Informasi Akun Firebase',
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: TextStyle(
                                  fontSize: 13,
                                  fontWeight: FontWeight.w800,
                                  color: AppTheme.navyDark,
                                ),
                              ),
                            ),
                            IconButton(
                              onPressed: uid != '-'
                                  ? () => _copyUid(context, uid)
                                  : null,
                              tooltip: 'Salin UID',
                              visualDensity: VisualDensity.compact,
                              icon: const Icon(
                                Icons.copy_rounded,
                                size: 16,
                                color: AppTheme.cyanAccent,
                              ),
                            ),
                          ],
                        ),
                        const Divider(height: 14, color: AppTheme.borderSubtle),
                        _AccountMetaRow(label: 'Email', value: email),
                        _AccountMetaRow(label: 'UID', value: uid),
                        _AccountMetaRow(
                          label: 'Verifikasi',
                          value: isVerified
                              ? 'Email Terverifikasi'
                              : 'Belum Verifikasi',
                        ),
                        _AccountMetaRow(
                          label: 'Realtime DB',
                          value: isRtdbConnected ? 'Terhubung' : 'Terputus',
                        ),
                        _AccountMetaRow(
                          label: 'Notifikasi FCM',
                          value: room.fcmPermissionStatus,
                        ),
                        if (auth.lastSignInAt != null)
                          _AccountMetaRow(
                            label: 'Masuk Terakhir',
                            value: formatDateTime(auth.lastSignInAt),
                          ),
                        if (auth.createdAt != null)
                          _AccountMetaRow(
                            label: 'Akun Dibuat',
                            value: formatDateTime(auth.createdAt),
                          ),
                      ],
                    ),
                  ),
                  const SizedBox(height: 14),
                  const Padding(
                    padding: EdgeInsets.symmetric(horizontal: 6, vertical: 4),
                    child: Text(
                      'Navigasi Halaman',
                      style: TextStyle(
                        fontSize: 12,
                        fontWeight: FontWeight.w800,
                        color: AppTheme.textSecondary,
                      ),
                    ),
                  ),
                  ...List<Widget>.generate(navItems.length, (i) {
                    final item = navItems[i];
                    final selected = i == currentIndex;
                    return Padding(
                      padding: const EdgeInsets.only(top: 4),
                      child: ListTile(
                        dense: true,
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(12),
                        ),
                        selected: selected,
                        selectedTileColor: AppTheme.cyanLight,
                        leading: Icon(
                          item.icon,
                          size: 20,
                          color: selected
                              ? AppTheme.navyPrimary
                              : AppTheme.textSecondary,
                        ),
                        title: Text(
                          item.label,
                          style: TextStyle(
                            fontSize: 13.5,
                            fontWeight: selected
                                ? FontWeight.w800
                                : FontWeight.w600,
                            color: selected
                                ? AppTheme.navyDark
                                : AppTheme.textPrimary,
                          ),
                        ),
                        onTap: () {
                          Navigator.of(context).pop();
                          onSelectTab(i);
                        },
                      ),
                    );
                  }),
                ],
              ),
            ),
            Container(
              padding: const EdgeInsets.fromLTRB(14, 10, 14, 14),
              decoration: const BoxDecoration(
                border: Border(
                  top: BorderSide(color: AppTheme.borderSubtle),
                ),
              ),
              child: Column(
                children: [
                  SizedBox(
                    width: double.infinity,
                    child: OutlinedButton.icon(
                      onPressed: () => _handleSignOut(context),
                      icon: const Icon(Icons.logout_rounded, size: 18),
                      label: const Text('Keluar Akun'),
                    ),
                  ),
                  const SizedBox(height: 10),
                  const Row(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      AppLogo(size: 18, borderRadius: 5),
                      SizedBox(width: 6),
                      Flexible(
                        child: Text(
                          AppConstants.appName,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: TextStyle(
                            fontSize: 11.5,
                            fontWeight: FontWeight.w700,
                            color: AppTheme.textSecondary,
                          ),
                        ),
                      ),
                    ],
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _AccountMetaRow extends StatelessWidget {
  const _AccountMetaRow({
    required this.label,
    required this.value,
  });

  final String label;
  final String value;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 3),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          SizedBox(
            width: 92,
            child: Text(
              label,
              style: const TextStyle(
                fontSize: 11.5,
                color: AppTheme.textSecondary,
              ),
            ),
          ),
          const SizedBox(width: 6),
          Expanded(
            child: Text(
              value,
              textAlign: TextAlign.end,
              style: const TextStyle(
                fontSize: 11.5,
                fontWeight: FontWeight.w700,
                color: AppTheme.textPrimary,
              ),
            ),
          ),
        ],
      ),
    );
  }
}
