import 'package:flutter/material.dart';
import '../utils/app_theme.dart';

/// Bottom Navigation Bar modern dengan sudut membulat lembut dan indikator cyan.
class CustomBottomNav extends StatelessWidget {
  const CustomBottomNav({
    super.key,
    required this.currentIndex,
    required this.onTap,
  });

  final int currentIndex;
  final ValueChanged<int> onTap;

  @override
  Widget build(BuildContext context) {
    return Container(
      decoration: BoxDecoration(
        color: AppTheme.cardBackground,
        borderRadius: const BorderRadius.vertical(top: Radius.circular(22)),
        border: const Border(
          top: BorderSide(color: AppTheme.borderSubtle, width: 1),
        ),
        boxShadow: [
          BoxShadow(
            color: AppTheme.navyDark.withValues(alpha: 0.08),
            blurRadius: 20,
            offset: const Offset(0, -6),
          ),
        ],
      ),
      child: ClipRRect(
        borderRadius: const BorderRadius.vertical(top: Radius.circular(22)),
        child: NavigationBar(
          selectedIndex: currentIndex,
          onDestinationSelected: onTap,
          backgroundColor: AppTheme.cardBackground,
          surfaceTintColor: Colors.transparent,
          indicatorColor: AppTheme.cyanAccent.withValues(alpha: 0.16),
          labelBehavior: NavigationDestinationLabelBehavior.alwaysShow,
          height: 70,
          destinations: const [
            NavigationDestination(
              icon: Icon(Icons.space_dashboard_outlined,
                  color: AppTheme.textSecondary),
              selectedIcon: Icon(Icons.space_dashboard_rounded,
                  color: AppTheme.navyPrimary),
              label: 'Dashboard',
            ),
            NavigationDestination(
              icon: Icon(Icons.sensors_outlined, color: AppTheme.textSecondary),
              selectedIcon:
                  Icon(Icons.sensors_rounded, color: AppTheme.navyPrimary),
              label: 'Sensor',
            ),
            NavigationDestination(
              icon: Icon(Icons.tune_outlined, color: AppTheme.textSecondary),
              selectedIcon:
                  Icon(Icons.tune_rounded, color: AppTheme.navyPrimary),
              label: 'Kontrol',
            ),
            NavigationDestination(
              icon: Icon(Icons.history_outlined, color: AppTheme.textSecondary),
              selectedIcon:
                  Icon(Icons.history_rounded, color: AppTheme.navyPrimary),
              label: 'Riwayat',
            ),
            NavigationDestination(
              icon: Icon(Icons.settings_outlined, color: AppTheme.textSecondary),
              selectedIcon:
                  Icon(Icons.settings_rounded, color: AppTheme.navyPrimary),
              label: 'Batas',
            ),
          ],
        ),
      ),
    );
  }
}
