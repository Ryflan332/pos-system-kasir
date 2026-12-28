import 'dart:async';
import 'package:flutter/material.dart';
import '../../services/api_service.dart';
import '../../theme/app_theme.dart';
import '../../utils/format_rupiah.dart';
import '../../widgets/line_chart_card.dart';
import '../../widgets/ui_kit.dart';

class AdminDashboardScreen extends StatefulWidget {
  final Map<String, dynamic> user;
  final ValueChanged<int> onSwitchTab;
  final VoidCallback onOpenShift;
  final VoidCallback onOpenPosMode;
  final VoidCallback onLogout;

  const AdminDashboardScreen({
    super.key,
    required this.user,
    required this.onSwitchTab,
    required this.onOpenShift,
    required this.onOpenPosMode,
    required this.onLogout,
  });

  @override
  State<AdminDashboardScreen> createState() => _AdminDashboardScreenState();
}

class _AdminDashboardScreenState extends State<AdminDashboardScreen> {
  Map<String, dynamic>? _data;
  bool _loading = true;
  bool _showBanner = true;
  String _lastSync = '—';
  Timer? _timer;

  @override
  void initState() {
    super.initState();
    _load();
    _timer = Timer.periodic(const Duration(seconds: 10), (_) => _load(silent: true));
  }

  @override
  void dispose() {
    _timer?.cancel();
    super.dispose();
  }

  Future<void> _load({bool silent = false}) async {
    if (!silent) setState(() => _loading = true);
    try {
      final res = await ApiService.get('/reports/admin-dashboard');
      if (!mounted) return;
      final now = DateTime.now();
      setState(() {
        _data = res as Map<String, dynamic>;
        _loading = false;
        _lastSync =
            '${now.hour.toString().padLeft(2, '0')}:${now.minute.toString().padLeft(2, '0')}:${now.second.toString().padLeft(2, '0')}';
      });
    } catch (_) {
      if (mounted && !silent) setState(() => _loading = false);
    }
  }

  List<ChartPoint> _toPoints(dynamic raw, {bool dayOnly = false}) {
    final list = (raw as List?) ?? [];
    return list.map((e) {
      final label = (e['label'] ?? '').toString();
      final shortLabel = dayOnly && label.length >= 10 ? label.substring(8, 10) : label;
      final val = num.tryParse(e['value']?.toString() ?? '0')?.toDouble() ?? 0;
      return ChartPoint(shortLabel, val);
    }).toList();
  }

  @override
  Widget build(BuildContext context) {
    final now = DateTime.now();
    final dateBadge =
        '${now.day.toString().padLeft(2, '0')}/${now.month.toString().padLeft(2, '0')}';
    final name = (widget.user['name'] ?? 'Admin').toString();

    return RefreshIndicator(
      onRefresh: () => _load(),
      child: ListView(
        padding: const EdgeInsets.fromLTRB(16, 14, 16, 24),
        children: [
          // Header Card (Admin Dashboard.png)
          Container(
            decoration: BoxDecoration(
              color: Colors.white,
              borderRadius: BorderRadius.circular(24),
              border: Border.all(color: AppColors.border),
            ),
            clipBehavior: Clip.antiAlias,
            child: Column(
              children: [
                Padding(
                  padding: const EdgeInsets.all(16),
                  child: Column(
                    children: [
                      Row(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Container(
                            width: 46,
                            height: 46,
                            decoration: BoxDecoration(
                              color: AppColors.ink,
                              borderRadius: BorderRadius.circular(14),
                            ),
                            child: Column(
                              mainAxisAlignment: MainAxisAlignment.center,
                              children: [
                                Text(name.isNotEmpty ? name[0].toUpperCase() : 'A',
                                    style: const TextStyle(
                                        color: Colors.white,
                                        fontWeight: FontWeight.w700,
                                        fontSize: 15)),
                                Text(dateBadge,
                                    style: const TextStyle(
                                        color: Color(0xFF94A3B8), fontSize: 10)),
                              ],
                            ),
                          ),
                          const SizedBox(width: 12),
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text('Admin Dashboard', style: AppTheme.serifTitle(size: 22)),
                                const SizedBox(height: 4),
                                const Text(
                                  'Pendapatan Realtime • Users • Laporan • Pending Orders',
                                  style: TextStyle(fontSize: 12, color: AppColors.muted),
                                ),
                              ],
                            ),
                          ),
                          PopupMenuButton<String>(
                            onSelected: (v) {
                              if (v == 'pos') widget.onOpenPosMode();
                              if (v == 'shift') widget.onOpenShift();
                              if (v == 'logout') widget.onLogout();
                            },
                            itemBuilder: (_) => const [
                              PopupMenuItem(value: 'pos', child: Text('Mode Kasir (POS)')),
                              PopupMenuItem(value: 'shift', child: Text('Status Shift')),
                              PopupMenuItem(value: 'logout', child: Text('Keluar')),
                            ],
                            child: Container(
                              padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
                              decoration: BoxDecoration(
                                borderRadius: BorderRadius.circular(999),
                                border: Border.all(color: AppColors.border),
                                color: Colors.white,
                              ),
                              child: Row(
                                mainAxisSize: MainAxisSize.min,
                                children: [
                                  CircleAvatar(
                                    radius: 10,
                                    backgroundColor: AppColors.ink,
                                    child: Text(
                                      name.isNotEmpty ? name[0].toUpperCase() : 'A',
                                      style: const TextStyle(fontSize: 10, color: Colors.white),
                                    ),
                                  ),
                                  const SizedBox(width: 6),
                                  const Text('Admin',
                                      style: TextStyle(fontSize: 12, fontWeight: FontWeight.w600)),
                                  const Icon(Icons.keyboard_arrow_down, size: 16),
                                ],
                              ),
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 14),
                      SizedBox(
                        width: double.infinity,
                        child: FilledButton.icon(
                          onPressed: () => _load(),
                          icon: const Icon(Icons.refresh, size: 18),
                          label: const Text('Refresh'),
                        ),
                      ),
                    ],
                  ),
                ),
                Container(
                  padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
                  decoration: const BoxDecoration(
                    color: AppColors.bg,
                    border: Border(top: BorderSide(color: AppColors.border)),
                  ),
                  child: Row(
                    children: [
                      Container(
                        width: 8,
                        height: 8,
                        decoration: const BoxDecoration(
                          color: AppColors.greenChart,
                          shape: BoxShape.circle,
                        ),
                      ),
                      const SizedBox(width: 8),
                      const Expanded(
                        child: Text('Auto refresh pendapatan: 10 detik',
                            style: TextStyle(fontSize: 11, color: AppColors.slate700)),
                      ),
                      Text('Last sync: $_lastSync',
                          style: const TextStyle(fontSize: 11, color: AppColors.muted)),
                    ],
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 12),

          if (_showBanner) ...[
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
              decoration: BoxDecoration(
                color: AppColors.greenBg,
                borderRadius: BorderRadius.circular(14),
                border: Border.all(color: AppColors.greenBorder),
              ),
              child: Row(
                children: [
                  const Icon(Icons.check_circle_outline, color: AppColors.green, size: 18),
                  const SizedBox(width: 8),
                  const Expanded(
                    child: Text(
                      'Ringkasan kasir & stok produk siap dipantau.',
                      style: TextStyle(fontSize: 12.5, color: AppColors.greenDark),
                    ),
                  ),
                  InkWell(
                    onTap: () => setState(() => _showBanner = false),
                    child: const Icon(Icons.close, size: 18, color: AppColors.green),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 12),
          ],

          if (_loading && _data == null)
            const Padding(
              padding: EdgeInsets.all(32),
              child: Center(child: CircularProgressIndicator()),
            )
          else ...[
            // KPI 1: Total Produk
            AppCard(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      const Text('Total Produk',
                          style: TextStyle(fontSize: 13, color: AppColors.muted)),
                      Container(
                        padding: const EdgeInsets.all(6),
                        decoration: BoxDecoration(
                          border: Border.all(color: AppColors.border),
                          borderRadius: BorderRadius.circular(10),
                        ),
                        child: const Icon(Icons.inventory_2_outlined, size: 16),
                      ),
                    ],
                  ),
                  const SizedBox(height: 6),
                  Text(
                    '${_data?['productCount'] ?? 0}',
                    style: const TextStyle(fontSize: 28, fontWeight: FontWeight.w800),
                  ),
                  const SizedBox(height: 2),
                  const Text('Jumlah item produk terdaftar',
                      style: TextStyle(fontSize: 12, color: AppColors.muted)),
                  const Divider(height: 22, color: AppColors.borderLight),
                  InkWell(
                    onTap: () => widget.onSwitchTab(2),
                    child: const Text('Kelola Produk  →',
                        style: TextStyle(fontWeight: FontWeight.w600, fontSize: 13)),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 12),

            // KPI 2: Pendapatan Hari Ini (Realtime)
            AppCard(
              topAccentColor: AppColors.green,
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      const Expanded(
                        child: Text('Pendapatan Hari Ini (Realtime)',
                            style: TextStyle(fontSize: 13, color: AppColors.muted)),
                      ),
                      StatusPill.green('Auto refresh', showDot: false),
                    ],
                  ),
                  const SizedBox(height: 6),
                  Text(
                    formatRupiah(_data?['salesToday'] ?? 0),
                    style: const TextStyle(fontSize: 28, fontWeight: FontWeight.w800),
                  ),
                  const SizedBox(height: 2),
                  const Text('Akumulasi transaksi lunas hari ini',
                      style: TextStyle(fontSize: 12, color: AppColors.muted)),
                  const Divider(height: 22, color: AppColors.borderLight),
                  InkWell(
                    onTap: () => widget.onSwitchTab(4),
                    child: const Text('Lihat Laporan  →',
                        style: TextStyle(
                            fontWeight: FontWeight.w600,
                            fontSize: 13,
                            color: AppColors.green)),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 12),

            // KPI 3: Pending Orders
            AppCard(
              topAccentColor: AppColors.amber,
              backgroundColor: const Color(0xFFFFFBEB),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      const Text('Pending Orders',
                          style: TextStyle(fontSize: 13, color: AppColors.muted)),
                      Container(
                        padding: const EdgeInsets.all(6),
                        decoration: BoxDecoration(
                          border: Border.all(color: AppColors.amberBorder),
                          borderRadius: BorderRadius.circular(10),
                          color: Colors.white,
                        ),
                        child: const Icon(Icons.receipt_long_outlined,
                            size: 16, color: AppColors.amber),
                      ),
                    ],
                  ),
                  const SizedBox(height: 6),
                  Text(
                    '${_data?['pendingOrders'] ?? 0}',
                    style: const TextStyle(fontSize: 28, fontWeight: FontWeight.w800),
                  ),
                  const SizedBox(height: 2),
                  const Text('Transaksi belum selesai',
                      style: TextStyle(fontSize: 12, color: AppColors.muted)),
                  const Divider(height: 22, color: AppColors.amberBorder),
                  InkWell(
                    onTap: () => widget.onSwitchTab(3),
                    child: const Text('Kelola Users  →',
                        style: TextStyle(fontWeight: FontWeight.w600, fontSize: 13)),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 12),

            // 3 Charts
            LineChartCard(
              title: 'Pendapatan Harian',
              badge: '30 hari terakhir',
              points: _toPoints(_data?['dailySeries'], dayOnly: true),
              lineColor: AppColors.greenChart,
            ),
            const SizedBox(height: 12),
            LineChartCard(
              title: 'Pendapatan Bulanan',
              badge: '12 bulan terakhir',
              points: _toPoints(_data?['monthlySeries']),
              lineColor: AppColors.ink,
            ),
            const SizedBox(height: 12),
            LineChartCard(
              title: 'Pendapatan Tahunan',
              badge: '5 tahun terakhir',
              points: _toPoints(_data?['yearlySeries']),
              lineColor: AppColors.green,
            ),
            if (((_data?['lowStockProducts'] as List?) ?? []).isNotEmpty) ...[
              const SizedBox(height: 12),
              AppCard(
                topAccentColor: AppColors.amber,
                backgroundColor: AppColors.amberBg,
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        const Text('Peringatan Stok Menipis',
                            style: TextStyle(
                                fontSize: 15,
                                fontWeight: FontWeight.w700,
                                color: AppColors.ink)),
                        StatusPill.amber(
                            '${((_data?['lowStockProducts'] as List?) ?? []).length} item'),
                      ],
                    ),
                    const SizedBox(height: 8),
                    ...((_data?['lowStockProducts'] as List?) ?? []).map((p) => Padding(
                          padding: const EdgeInsets.only(bottom: 6),
                          child: Row(
                            children: [
                              Expanded(
                                child: Text('${p['name']} (Min ${p['min_stock']})',
                                    style: const TextStyle(
                                        fontSize: 13, fontWeight: FontWeight.w600)),
                              ),
                              StatusPill.red('Sisa ${p['stock']}', showDot: false),
                            ],
                          ),
                        )),
                    const Divider(height: 18, color: AppColors.amberBorder),
                    InkWell(
                      onTap: () => widget.onSwitchTab(2),
                      child: const Text('Restock di Manage Products  →',
                          style: TextStyle(fontWeight: FontWeight.w600, fontSize: 13)),
                    ),
                  ],
                ),
              ),
            ],
            const SizedBox(height: 16),

            // Quick Actions 2x2
            const Text('Quick Actions',
                style: TextStyle(fontSize: 17, fontWeight: FontWeight.w700)),
            const SizedBox(height: 2),
            const Text('Shortcut ke menu admin',
                style: TextStyle(fontSize: 12, color: AppColors.muted)),
            const SizedBox(height: 10),
            GridView.count(
              crossAxisCount: 2,
              shrinkWrap: true,
              physics: const NeverScrollableScrollPhysics(),
              crossAxisSpacing: 10,
              mainAxisSpacing: 10,
              childAspectRatio: 1.45,
              children: [
                _QuickActionTile(
                  icon: Icons.inventory_2_outlined,
                  title: 'Manage Products',
                  subtitle: 'CRUD Produk',
                  onTap: () => widget.onSwitchTab(2),
                ),
                _QuickActionTile(
                  icon: Icons.group_outlined,
                  title: 'Manage Users',
                  subtitle: 'CRUD User & Role',
                  onTap: () => widget.onSwitchTab(3),
                ),
                _QuickActionTile(
                  icon: Icons.layers_outlined,
                  title: 'Manage Categories',
                  subtitle: 'CRUD Kategori',
                  onTap: () => widget.onSwitchTab(1),
                ),
                _QuickActionTile(
                  icon: Icons.bar_chart_rounded,
                  title: 'Reports',
                  subtitle: 'Stat + Profit/Loss',
                  iconBg: AppColors.greenBg,
                  iconColor: AppColors.green,
                  onTap: () => widget.onSwitchTab(4),
                ),
              ],
            ),
          ],
        ],
      ),
    );
  }
}

class _QuickActionTile extends StatelessWidget {
  final IconData icon;
  final String title;
  final String subtitle;
  final Color? iconBg;
  final Color? iconColor;
  final VoidCallback onTap;

  const _QuickActionTile({
    required this.icon,
    required this.title,
    required this.subtitle,
    this.iconBg,
    this.iconColor,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(20),
      child: AppCard(
        padding: const EdgeInsets.all(14),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: [
            Container(
              padding: const EdgeInsets.all(8),
              decoration: BoxDecoration(
                color: iconBg ?? AppColors.bg,
                borderRadius: BorderRadius.circular(10),
                border: Border.all(color: AppColors.border),
              ),
              child: Icon(icon, size: 18, color: iconColor ?? AppColors.ink),
            ),
            Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(title,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 13.5)),
                Text(subtitle,
                    style: const TextStyle(fontSize: 11.5, color: AppColors.muted)),
              ],
            ),
          ],
        ),
      ),
    );
  }
}
