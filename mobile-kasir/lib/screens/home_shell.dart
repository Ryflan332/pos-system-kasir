import 'package:flutter/material.dart';
import '../services/api_service.dart';
import '../theme/app_theme.dart';
import 'admin/admin_categories_screen.dart';
import 'admin/admin_dashboard_screen.dart';
import 'admin/admin_products_screen.dart';
import 'admin/admin_reports_screen.dart';
import 'admin/admin_users_screen.dart';
import 'bluetooth_printer_screen.dart';
import 'dashboard_screen.dart';
import 'expenses_screen.dart';
import 'hold_order_screen.dart';
import 'login_screen.dart';
import 'other_screens.dart' show MyShiftReportScreen;
import 'pos_screen.dart';
import 'report_screen.dart';
import 'shift_screen.dart';

class HomeShell extends StatefulWidget {
  final Map<String, dynamic> user;
  const HomeShell({super.key, required this.user});

  @override
  State<HomeShell> createState() => _HomeShellState();
}

class _HomeShellState extends State<HomeShell> {
  int _index = 0;
  bool _adminPosMode = false;

  void _switchTab(int index) {
    setState(() => _index = index);
  }

  Future<void> _logout() async {
    await ApiService.clearSession();
    if (!mounted) return;
    Navigator.of(context).pushReplacement(
      MaterialPageRoute(builder: (_) => const LoginScreen()),
    );
  }

  void _openExpenses() {
    Navigator.of(context).push(
      MaterialPageRoute(
        builder: (_) => Scaffold(
          backgroundColor: AppColors.bg,
          body: SafeArea(
            child: ExpensesScreen(
              onBack: () => Navigator.of(context).pop(),
            ),
          ),
        ),
      ),
    );
  }

  void _openShiftStatus() {
    Navigator.of(context).push(
      MaterialPageRoute(
        builder: (_) => ShiftStatusScreen(user: widget.user),
      ),
    );
  }

  Widget _buildResponsiveScaffold({
    required int currentIndex,
    required List<Widget> pages,
    required List<_NavItem> items,
    bool centerConstrained = true,
    int? fullWidthTabIndex,
    PreferredSizeWidget? appBar,
    Widget? fab,
  }) {
    final safeIdx = currentIndex.clamp(0, pages.length - 1);
    final isFullWidth = fullWidthTabIndex != null && safeIdx == fullWidthTabIndex;

    return LayoutBuilder(
      builder: (context, constraints) {
        final isTablet = constraints.maxWidth >= 720;
        final isDesktop = constraints.maxWidth >= 1080;

        Widget bodyContent = pages[safeIdx];
        if (centerConstrained && !isFullWidth && constraints.maxWidth >= 900) {
          bodyContent = Center(
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 960),
              child: bodyContent,
            ),
          );
        }

        if (isTablet) {
          return Scaffold(
            backgroundColor: AppColors.bg,
            appBar: appBar,
            floatingActionButton: fab,
            body: SafeArea(
              child: Row(
                children: [
                  NavigationRail(
                    selectedIndex: safeIdx,
                    onDestinationSelected: _switchTab,
                    extended: isDesktop,
                    backgroundColor: Colors.white,
                    indicatorColor: AppColors.borderLight,
                    selectedIconTheme: const IconThemeData(color: AppColors.ink),
                    unselectedIconTheme: const IconThemeData(color: AppColors.muted),
                    selectedLabelTextStyle: const TextStyle(
                      color: AppColors.ink,
                      fontWeight: FontWeight.w700,
                      fontSize: 12.5,
                    ),
                    unselectedLabelTextStyle: const TextStyle(
                      color: AppColors.muted,
                      fontWeight: FontWeight.w500,
                      fontSize: 12.5,
                    ),
                    leading: Padding(
                      padding: const EdgeInsets.symmetric(vertical: 12),
                      child: Container(
                        width: 40,
                        height: 40,
                        decoration: BoxDecoration(
                          color: AppColors.ink,
                          borderRadius: BorderRadius.circular(12),
                        ),
                        child: const Icon(Icons.storefront, color: Colors.white, size: 20),
                      ),
                    ),
                    destinations: items
                        .map((item) => NavigationRailDestination(
                              icon: Icon(item.icon),
                              selectedIcon: Icon(item.activeIcon),
                              label: Text(item.label),
                            ))
                        .toList(),
                  ),
                  const VerticalDivider(width: 1, thickness: 1, color: AppColors.border),
                  Expanded(child: bodyContent),
                ],
              ),
            ),
          );
        }

        return Scaffold(
          backgroundColor: AppColors.bg,
          appBar: appBar,
          floatingActionButton: fab,
          body: SafeArea(child: bodyContent),
          bottomNavigationBar: _BottomNav(
            currentIndex: safeIdx,
            onTap: _switchTab,
            items: items,
          ),
        );
      },
    );
  }

  @override
  Widget build(BuildContext context) {
    final role = (widget.user['role'] ?? 'kasir').toString();

    if (role == 'petugas') {
      return _buildResponsiveScaffold(
        currentIndex: _index,
        appBar: AppBar(
          title: Text(_index == 0 ? 'Pengeluaran' : 'Shift Saya'),
          actions: [
            IconButton(icon: const Icon(Icons.logout), onPressed: _logout),
          ],
        ),
        pages: const [
          ExpensesScreen(),
          MyShiftReportScreen(),
        ],
        items: const [
          _NavItem('Expenses', Icons.receipt_long_outlined, Icons.receipt_long),
          _NavItem('Shift Saya', Icons.assignment_ind_outlined, Icons.assignment_ind),
        ],
      );
    }

    if (role == 'admin' && !_adminPosMode) {
      return _buildResponsiveScaffold(
        currentIndex: _index,
        pages: [
          AdminDashboardScreen(
            user: widget.user,
            onSwitchTab: _switchTab,
            onOpenShift: _openShiftStatus,
            onOpenPosMode: () => setState(() {
              _adminPosMode = true;
              _index = 0;
            }),
            onLogout: _logout,
          ),
          AdminCategoriesScreen(onBack: () => _switchTab(0)),
          const AdminProductsScreen(),
          const AdminUsersScreen(),
          const AdminReportsScreen(),
        ],
        items: const [
          _NavItem('Dashboard', Icons.grid_view_outlined, Icons.grid_view_rounded),
          _NavItem('Categories', Icons.layers_outlined, Icons.layers),
          _NavItem('Produk', Icons.apps_outlined, Icons.apps),
          _NavItem('Users', Icons.person_outline, Icons.person),
          _NavItem('Reports', Icons.show_chart, Icons.trending_up),
        ],
      );
    }

    return _buildResponsiveScaffold(
      currentIndex: _index,
      fullWidthTabIndex: 1, // POS tab uses full width on tablet for split-pane left/right
      fab: (role == 'admin' && _adminPosMode)
          ? FloatingActionButton.small(
              onPressed: () => setState(() {
                _adminPosMode = false;
                _index = 0;
              }),
              tooltip: 'Kembali ke Admin UI',
              child: const Icon(Icons.admin_panel_settings),
            )
          : null,
      pages: [
        DashboardScreen(
          user: widget.user,
          onSwitchTab: _switchTab,
          onOpenShift: _openShiftStatus,
          onOpenExpenses: _openExpenses,
          onLogout: _logout,
        ),
        POSScreen(
          onSuccessToPending: () => _switchTab(2),
        ),
        const HoldOrderScreen(),
        const ReportScreen(),
        const BluetoothPrinterScreen(),
      ],
      items: const [
        _NavItem('Dashboard', Icons.grid_view_outlined, Icons.grid_view_rounded),
        _NavItem('POS', Icons.shopping_cart_outlined, Icons.shopping_cart),
        _NavItem('Pending', Icons.schedule_outlined, Icons.schedule),
        _NavItem('Laporan', Icons.bar_chart_outlined, Icons.bar_chart),
        _NavItem('Printer', Icons.print_outlined, Icons.print),
      ],
    );
  }
}

class _NavItem {
  final String label;
  final IconData icon;
  final IconData activeIcon;
  const _NavItem(this.label, this.icon, this.activeIcon);
}

class _BottomNav extends StatelessWidget {
  final int currentIndex;
  final ValueChanged<int> onTap;
  final List<_NavItem> items;

  const _BottomNav({
    required this.currentIndex,
    required this.onTap,
    required this.items,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      decoration: const BoxDecoration(
        color: Colors.white,
        border: Border(top: BorderSide(color: AppColors.border)),
      ),
      child: SafeArea(
        top: false,
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 6),
          child: Row(
            children: [
              for (int i = 0; i < items.length; i++)
                Expanded(
                  child: InkWell(
                    onTap: () => onTap(i),
                    borderRadius: BorderRadius.circular(14),
                    child: Container(
                      padding: const EdgeInsets.symmetric(vertical: 6),
                      decoration: BoxDecoration(
                        color: i == currentIndex ? AppColors.borderLight : Colors.transparent,
                        borderRadius: BorderRadius.circular(14),
                      ),
                      child: Column(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Icon(
                            i == currentIndex ? items[i].activeIcon : items[i].icon,
                            size: 21,
                            color: i == currentIndex ? AppColors.ink : AppColors.muted,
                          ),
                          const SizedBox(height: 3),
                          Text(
                            items[i].label,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: TextStyle(
                              fontSize: 11,
                              fontWeight:
                                  i == currentIndex ? FontWeight.w700 : FontWeight.w500,
                              color: i == currentIndex ? AppColors.ink : AppColors.muted,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                ),
            ],
          ),
        ),
      ),
    );
  }
}
