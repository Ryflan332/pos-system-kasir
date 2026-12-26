import 'package:flutter/material.dart';
import '../services/api_service.dart';
import '../theme/app_theme.dart';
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

  @override
  Widget build(BuildContext context) {
    final role = (widget.user['role'] ?? 'kasir').toString();

    if (role == 'petugas') {
      final pages = [
        const ExpensesScreen(),
        const MyShiftReportScreen(),
      ];
      return Scaffold(
        backgroundColor: AppColors.bg,
        appBar: AppBar(
          title: Text(_index == 0 ? 'Pengeluaran' : 'Shift Saya'),
          actions: [
            IconButton(icon: const Icon(Icons.logout), onPressed: _logout),
          ],
        ),
        body: pages[_index],
        bottomNavigationBar: _BottomNav(
          currentIndex: _index,
          onTap: _switchTab,
          items: const [
            _NavItem('Expenses', Icons.receipt_long_outlined, Icons.receipt_long),
            _NavItem('Shift Saya', Icons.assignment_ind_outlined, Icons.assignment_ind),
          ],
        ),
      );
    }

    // Kasir & Admin share the 5-tab StarPos bottom navigation
    final pages = <Widget>[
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
      HoldOrderScreen(
        onNewTransaction: () => _switchTab(1),
      ),
      const ReportScreen(),
      const BluetoothPrinterScreen(),
    ];

    final safeIndex = _index >= pages.length ? 0 : _index;

    return Scaffold(
      backgroundColor: AppColors.bg,
      body: SafeArea(
        child: pages[safeIndex],
      ),
      bottomNavigationBar: _BottomNav(
        currentIndex: safeIndex,
        onTap: _switchTab,
        items: const [
          _NavItem('Dashboard', Icons.grid_view_outlined, Icons.grid_view_rounded),
          _NavItem('Kasir', Icons.point_of_sale_outlined, Icons.point_of_sale_rounded),
          _NavItem('Pending', Icons.assignment_outlined, Icons.assignment_rounded),
          _NavItem('Laporan', Icons.analytics_outlined, Icons.analytics_rounded),
          _NavItem('Printer', Icons.print_outlined, Icons.print_rounded),
        ],
      ),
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
        child: SizedBox(
          height: 62,
          child: Row(
            children: [
              for (int i = 0; i < items.length; i++)
                Expanded(
                  child: InkWell(
                    onTap: () => onTap(i),
                    child: Column(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        Icon(
                          i == currentIndex ? items[i].activeIcon : items[i].icon,
                          size: 22,
                          color: i == currentIndex ? AppColors.purple : AppColors.muted,
                        ),
                        const SizedBox(height: 3),
                        Text(
                          items[i].label,
                          style: TextStyle(
                            fontSize: 11,
                            fontWeight: i == currentIndex ? FontWeight.w700 : FontWeight.w500,
                            color: i == currentIndex ? AppColors.purple : AppColors.muted,
                          ),
                        ),
                      ],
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
