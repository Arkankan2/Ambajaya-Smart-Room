import 'package:flutter/material.dart';
import '../models/sensor_model.dart';
import '../utils/app_theme.dart';

/// Jenis visual status untuk badge indikator.
enum IndicatorTone {
  normal,
  warning,
  danger,
  offline,
  info,
}

/// Badge indikator status dengan titik berwarna dan animasi transisi ringan.
class StatusIndicator extends StatelessWidget {
  const StatusIndicator({
    super.key,
    required this.label,
    required this.tone,
    this.showDot = true,
    this.compact = false,
    this.onDark = false,
  });

  final String label;
  final IndicatorTone tone;
  final bool showDot;
  final bool compact;
  final bool onDark;

  Color get _foreground {
    if (onDark) {
      switch (tone) {
        case IndicatorTone.normal:
        case IndicatorTone.info:
          return AppTheme.cyanBright;
        case IndicatorTone.warning:
          return AppTheme.textOnDarkMuted;
        case IndicatorTone.danger:
          return AppTheme.baseWhite;
        case IndicatorTone.offline:
          return AppTheme.textOnDarkMuted;
      }
    }
    switch (tone) {
      case IndicatorTone.normal:
        return AppTheme.statusNormal;
      case IndicatorTone.warning:
        return AppTheme.statusWarning;
      case IndicatorTone.danger:
        return AppTheme.baseWhite;
      case IndicatorTone.offline:
        return AppTheme.statusOffline;
      case IndicatorTone.info:
        return AppTheme.cyanAccent;
    }
  }

  @override
  Widget build(BuildContext context) {
    final fg = _foreground;
    final isDangerLight = !onDark && tone == IndicatorTone.danger;
    final bgColor = isDangerLight
        ? AppTheme.navyDark
        : fg.withValues(alpha: onDark ? 0.16 : 0.12);
    final borderColor = isDangerLight
        ? AppTheme.navyDark
        : fg.withValues(alpha: onDark ? 0.45 : 0.35);
    final dotColor = isDangerLight ? AppTheme.cyanAccent : fg;

    return AnimatedContainer(
      duration: const Duration(milliseconds: 250),
      padding: EdgeInsets.symmetric(
        horizontal: compact ? 9 : 12,
        vertical: compact ? 4 : 6,
      ),
      decoration: BoxDecoration(
        color: bgColor,
        borderRadius: BorderRadius.circular(999),
        border: Border.all(color: borderColor, width: 1),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          if (showDot) ...[
            AnimatedContainer(
              duration: const Duration(milliseconds: 250),
              width: compact ? 7 : 8,
              height: compact ? 7 : 8,
              decoration: BoxDecoration(
                color: dotColor,
                shape: BoxShape.circle,
              ),
            ),
            SizedBox(width: compact ? 5 : 7),
          ],
          Flexible(
            child: AnimatedSwitcher(
              duration: const Duration(milliseconds: 220),
              transitionBuilder: (child, animation) => FadeTransition(
                opacity: animation,
                child: ScaleTransition(
                  scale: Tween<double>(begin: 0.94, end: 1.0).animate(animation),
                  child: child,
                ),
              ),
              child: Text(
                label,
                key: ValueKey(label),
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: TextStyle(
                  color: fg,
                  fontSize: compact ? 11.5 : 12.5,
                  fontWeight: FontWeight.w700,
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

/// Banner penanda eksplisit bahwa halaman sedang menampilkan data mockup (Tahap 1).
class MockupDataBanner extends StatelessWidget {
  const MockupDataBanner({super.key});

  @override
  Widget build(BuildContext context) {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
      decoration: BoxDecoration(
        color: AppTheme.statusWarning.withValues(alpha: 0.14),
        borderRadius: BorderRadius.circular(14),
        border: Border.all(
          color: AppTheme.statusWarning.withValues(alpha: 0.45),
        ),
      ),
      child: const Row(
        children: [
          Icon(
            Icons.science_outlined,
            color: AppTheme.statusWarning,
            size: 20,
          ),
          SizedBox(width: 10),
          Expanded(
            child: Text(
              'DATA MOCKUP (Tahap 1): Nilai sensor sementara untuk pratinjau UI sebelum integrasi Firebase.',
              style: TextStyle(
                fontSize: 12.5,
                fontWeight: FontWeight.w600,
                color: AppTheme.textPrimary,
              ),
            ),
          ),
        ],
      ),
    );
  }
}

/// Banner status sistem untuk menampilkan loading, error Firebase, atau ESP32 offline.
class SystemStatusBanner extends StatelessWidget {
  const SystemStatusBanner({
    super.key,
    required this.state,
    this.onRetry,
  });

  final SmartRoomState state;
  final VoidCallback? onRetry;

  @override
  Widget build(BuildContext context) {
    if (state.isMockup) {
      return const MockupDataBanner();
    }

    if (state.errorMessage != null) {
      return Container(
        width: double.infinity,
        padding: const EdgeInsets.all(14),
        decoration: BoxDecoration(
          color: AppTheme.statusDanger.withValues(alpha: 0.1),
          borderRadius: BorderRadius.circular(14),
          border: Border.all(
            color: AppTheme.statusDanger.withValues(alpha: 0.4),
          ),
        ),
        child: Row(
          children: [
            const Icon(
              Icons.cloud_off_rounded,
              color: AppTheme.statusDanger,
              size: 22,
            ),
            const SizedBox(width: 10),
            Expanded(
              child: Text(
                state.errorMessage!,
                style: const TextStyle(
                  fontSize: 12.5,
                  fontWeight: FontWeight.w600,
                  color: AppTheme.textPrimary,
                ),
              ),
            ),
            if (onRetry != null)
              TextButton(
                onPressed: onRetry,
                child: const Text('Coba Lagi'),
              ),
          ],
        ),
      );
    }

    if (state.isLoading) {
      return Container(
        width: double.infinity,
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
        decoration: BoxDecoration(
          color: AppTheme.cyanAccent.withValues(alpha: 0.1),
          borderRadius: BorderRadius.circular(14),
          border: Border.all(
            color: AppTheme.cyanAccent.withValues(alpha: 0.35),
          ),
        ),
        child: const Row(
          children: [
            SizedBox(
              width: 18,
              height: 18,
              child: CircularProgressIndicator(
                strokeWidth: 2.2,
                color: AppTheme.cyanAccent,
              ),
            ),
            SizedBox(width: 12),
            Expanded(
              child: Text(
                'Memuat data Firebase...',
                style: TextStyle(
                  fontSize: 12.5,
                  fontWeight: FontWeight.w600,
                  color: AppTheme.textPrimary,
                ),
              ),
            ),
          ],
        ),
      );
    }

    if (!state.isEspOnline) {
      final isWaiting = state.espStatus == EspConnectionStatus.waiting;
      final labelText = state.isCachedOffline
          ? 'Mode Offline: Menampilkan data cache SQLite lokal.'
          : (isWaiting
              ? 'Menunggu data awal dari ESP32.'
              : 'ESP32 Offline: Tidak ada pembaruan baru.');
      return Container(
        width: double.infinity,
        padding: const EdgeInsets.all(14),
        decoration: BoxDecoration(
          color: AppTheme.statusWarning.withValues(alpha: 0.12),
          borderRadius: BorderRadius.circular(14),
          border: Border.all(
            color: AppTheme.statusWarning.withValues(alpha: 0.45),
          ),
        ),
        child: Row(
          children: [
            Icon(
              state.isCachedOffline
                  ? Icons.offline_pin_outlined
                  : Icons.sensors_off_rounded,
              color: AppTheme.statusWarning,
              size: 22,
            ),
            const SizedBox(width: 10),
            Expanded(
              child: Text(
                labelText,
                style: const TextStyle(
                  fontSize: 12.5,
                  fontWeight: FontWeight.w600,
                  color: AppTheme.textPrimary,
                ),
              ),
            ),
          ],
        ),
      );
    }

    return const SizedBox.shrink();
  }
}

/// Utilitas pemformatan tanggal/waktu yang konsisten untuk dashboard dan riwayat.
String formatDateTime(DateTime? dt) {
  if (dt == null) return 'Belum tersedia';
  String two(int n) => n.toString().padLeft(2, '0');
  return '${two(dt.day)}/${two(dt.month)}/${dt.year} ${two(dt.hour)}:${two(dt.minute)}:${two(dt.second)}';
}

String formatRelativeTime(DateTime? dt) {
  if (dt == null) return 'Tidak ada pembaruan';
  final diff = DateTime.now().difference(dt);
  if (diff.isNegative || diff.inSeconds < 5) return 'Baru saja';
  if (diff.inSeconds < 60) return '${diff.inSeconds} detik lalu';
  if (diff.inMinutes < 60) return '${diff.inMinutes} menit lalu';
  if (diff.inHours < 24) return '${diff.inHours} jam lalu';
  return '${diff.inDays} hari lalu';
}
