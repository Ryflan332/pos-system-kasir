import 'dart:math' as math;
import 'package:flutter/material.dart';
import '../services/api_service.dart';
import '../theme/app_theme.dart';
import '../utils/format_rupiah.dart';
import '../widgets/ui_kit.dart';

class DashboardScreen extends StatefulWidget {
  final Map<String, dynamic> user;
  final ValueChanged<int> onSwitchTab;
  final VoidCallback onOpenShift;
  final VoidCallback onOpenExpenses;
  final VoidCallback onLogout;

  const DashboardScreen({
    super.key,
    required this.user,
    required this.onSwitchTab,
    required this.onOpenShift,
    required this.onOpenExpenses,
    required this.onLogout,
  });

  @override
  State<DashboardScreen> createState() => _DashboardScreenState();
}

class _DashboardScreenState extends State<DashboardScreen> {
  Map<String, dynamic>? _data;
  int _pendingCount = 0;
  List<double> _hourlySales = List.filled(9, 0);
  bool _loading = true;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    setState(() => _loading = true);
    try {
      final dash = (await ApiService.get('/reports/dashboard')) as Map<String, dynamic>;
      final activeShift = dash['activeShift'] as Map<String, dynamic>?;
      final shiftId = activeShift?['id'];

      List<dynamic> pendingList = [];
      List<dynamic> completedList = [];
      if (shiftId != null) {
        final txResults = await Future.wait([
          ApiService.get('/transactions?status=pending&shift_id=$shiftId')
              .catchError((_) => {'transactions': []}),
          ApiService.get('/transactions?status=completed&shift_id=$shiftId')
              .catchError((_) => {'transactions': []}),
        ]);
        pendingList = (txResults[0]['transactions'] as List?) ?? [];
        completedList = (txResults[1]['transactions'] as List?) ?? [];
      }

      // Bucket completed active-shift transactions into 08:00..16:00 (9 buckets)
      final buckets = List<double>.filled(9, 0);
      for (final t in completedList) {
        final created = DateTime.tryParse(t['created_at']?.toString() ?? '')?.toLocal();
        if (created != null) {
          final h = created.hour;
          final idx = (h - 8).clamp(0, 8);
          buckets[idx] += num.tryParse(t['total_amount']?.toString() ?? '0')?.toDouble() ?? 0;
        }
      }

      if (!mounted) return;
      setState(() {
        _data = dash;
        _pendingCount = pendingList.length;
        _hourlySales = buckets;
        _loading = false;
      });
    } catch (_) {
      if (mounted) setState(() => _loading = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    if (_loading && _data == null) {
      return const Center(child: CircularProgressIndicator());
    }
    if (_data == null) {
      return Center(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            const Text('Gagal memuat dashboard', style: TextStyle(color: AppColors.muted)),
            const SizedBox(height: 12),
            FilledButton(onPressed: _load, child: const Text('Coba Lagi')),
          ],
        ),
      );
    }

    final shift = _data!['activeShift'];
    final shiftOpen = shift != null;
    final openedAt = shiftOpen
        ? DateTime.tryParse(shift['opened_at']?.toString() ?? '')?.toLocal()
        : null;
    final openedLabel = openedAt != null
        ? 'Dibuka: ${formatDateId(openedAt)}, ${openedAt.hour.toString().padLeft(2, '0')}:${openedAt.minute.toString().padLeft(2, '0')}'
        : 'Belum ada shift aktif';

    final openingBalance = shiftOpen
        ? (num.tryParse(shift['opening_balance']?.toString() ?? '0') ?? 0)
        : 0;
    final cashSales = num.tryParse(_data!['totalCash']?.toString() ?? '0') ?? 0;
    final qrisSales = num.tryParse(_data!['totalQris']?.toString() ?? '0') ?? 0;
    final cashRefund = num.tryParse(_data!['cashRefund']?.toString() ?? '0') ?? 0;
    final qrisRefund = num.tryParse(_data!['qrisRefund']?.toString() ?? '0') ?? 0;
    final cashNet = cashSales - cashRefund;
    final qrisNet = qrisSales - qrisRefund;
    final totalNet = cashNet + qrisNet;
    final expensesToday = num.tryParse(_data!['expensesToday']?.toString() ?? '0') ?? 0;
    final cashInDrawer = openingBalance + cashNet - expensesToday;

    return RefreshIndicator(
      onRefresh: _load,
      child: ListView(
        padding: const EdgeInsets.fromLTRB(16, 14, 16, 24),
        children: [
          // Header
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text('Kasir Dashboard', style: AppTheme.serifTitle(size: 24)),
                    const SizedBox(height: 2),
                    const Text(
                      'Ringkasan Shift Aktif',
                      style: TextStyle(fontSize: 13, color: AppColors.muted),
                    ),
                  ],
                ),
              ),
              SmallPillButton(
                label: 'Lihat Shift',
                onTap: () {
                  widget.onOpenShift();
                },
              ),
              const SizedBox(width: 6),
              InkWell(
                onTap: widget.onLogout,
                borderRadius: BorderRadius.circular(12),
                child: Container(
                  padding: const EdgeInsets.all(7),
                  decoration: BoxDecoration(
                    color: Colors.white,
                    borderRadius: BorderRadius.circular(12),
                    border: Border.all(color: AppColors.border),
                  ),
                  child: const Icon(Icons.logout_rounded, size: 17, color: AppColors.muted),
                ),
              ),
            ],
          ),
          const SizedBox(height: 10),
          const Divider(height: 1, color: AppColors.border),
          const SizedBox(height: 10),
          Row(
            children: [
              Expanded(
                child: Text(
                  openedLabel,
                  style: const TextStyle(fontSize: 12.5, color: AppColors.muted),
                ),
              ),
              shiftOpen
                  ? StatusPill.green('Shift Open')
                  : StatusPill.red('Shift Closed'),
            ],
          ),
          const SizedBox(height: 14),

          // Total Net Card
          AppCard(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    const Expanded(
                      child: Text(
                        'Total Net (Cash + QRIS)',
                        style: TextStyle(fontSize: 13, color: AppColors.muted),
                      ),
                    ),
                    Container(
                      padding: const EdgeInsets.all(8),
                      decoration: BoxDecoration(
                        color: AppColors.greenBg,
                        borderRadius: BorderRadius.circular(10),
                      ),
                      child: const Icon(Icons.payments_outlined, size: 18, color: AppColors.green),
                    ),
                  ],
                ),
                const SizedBox(height: 4),
                Text(
                  formatRupiah(totalNet),
                  style: const TextStyle(
                    fontSize: 25,
                    fontWeight: FontWeight.w800,
                    color: AppColors.ink,
                  ),
                ),
                const SizedBox(height: 4),
                const Text(
                  'Net = Sales - Refund',
                  style: TextStyle(fontSize: 12, color: AppColors.muted),
                ),
              ],
            ),
          ),
          const SizedBox(height: 10),

          // Cash Net & QRIS Net 2-column
          Row(
            children: [
              Expanded(
                child: AppCard(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      const Text('Cash Net',
                          style: TextStyle(fontSize: 12.5, color: AppColors.muted)),
                      const SizedBox(height: 6),
                      Text(
                        formatRupiah(cashNet),
                        style: const TextStyle(
                          fontSize: 18,
                          fontWeight: FontWeight.w800,
                          color: AppColors.ink,
                        ),
                      ),
                      const SizedBox(height: 6),
                      const Text(
                        'Total = Cash sales - cash refund',
                        style: TextStyle(fontSize: 11, color: AppColors.muted),
                      ),
                    ],
                  ),
                ),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: AppCard(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      const Text('QRIS Net',
                          style: TextStyle(fontSize: 12.5, color: AppColors.muted)),
                      const SizedBox(height: 6),
                      Text(
                        formatRupiah(qrisNet),
                        style: const TextStyle(
                          fontSize: 18,
                          fontWeight: FontWeight.w800,
                          color: AppColors.ink,
                        ),
                      ),
                      const SizedBox(height: 6),
                      const Text(
                        'Total = QRIS sales - QRIS refund',
                        style: TextStyle(fontSize: 11, color: AppColors.muted),
                      ),
                    ],
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 10),

          // Uang di Laci
          AppCard(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    const Expanded(
                      child: Text('Uang di Laci',
                          style: TextStyle(fontSize: 13, color: AppColors.muted)),
                    ),
                    Container(
                      padding: const EdgeInsets.all(8),
                      decoration: BoxDecoration(
                        color: AppColors.bg,
                        borderRadius: BorderRadius.circular(10),
                      ),
                      child: const Icon(Icons.point_of_sale_outlined,
                          size: 18, color: AppColors.ink),
                    ),
                  ],
                ),
                const SizedBox(height: 4),
                Text(
                  formatRupiah(cashInDrawer),
                  style: const TextStyle(
                    fontSize: 24,
                    fontWeight: FontWeight.w800,
                    color: AppColors.ink,
                  ),
                ),
                const SizedBox(height: 4),
                const Text(
                  'Total = Modal + Cash Net - Pengeluaran',
                  style: TextStyle(fontSize: 12, color: AppColors.muted),
                ),
              ],
            ),
          ),
          const SizedBox(height: 12),

          // Net Sales per Jam Chart
          AppCard(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          const Text(
                            'Net Sales per Jam',
                            style: TextStyle(
                              fontSize: 17,
                              fontWeight: FontWeight.w700,
                              color: AppColors.ink,
                            ),
                          ),
                          const SizedBox(height: 2),
                          Text(
                            'Periode: ${formatDateId(DateTime.now())} (08:00 - 17:00)',
                            style: const TextStyle(fontSize: 12, color: AppColors.muted),
                          ),
                        ],
                      ),
                    ),
                    SmallPillButton(
                      label: 'Reload',
                      icon: Icons.refresh_rounded,
                      onTap: _load,
                    ),
                  ],
                ),
                const SizedBox(height: 16),
                SizedBox(
                  height: 200,
                  child: _HourlySalesChart(values: _hourlySales),
                ),
              ],
            ),
          ),
          const SizedBox(height: 10),

          // 3 Horizontal Summary Cards
          _SummaryActionRow(
            title: 'Modal (Opening Cash)',
            value: formatRupiah(openingBalance),
            buttonLabel: 'Shift',
            buttonBg: AppColors.bg,
            buttonBorder: AppColors.border,
            buttonText: AppColors.ink,
            onTap: widget.onOpenShift,
          ),
          const SizedBox(height: 8),
          _SummaryActionRow(
            title: 'Pengeluaran Shift',
            value: formatRupiah(expensesToday),
            buttonLabel: 'Expense',
            buttonBg: AppColors.redBg,
            buttonBorder: AppColors.redBorder,
            buttonText: AppColors.redDark,
            onTap: widget.onOpenExpenses,
          ),
          const SizedBox(height: 8),
          _SummaryActionRow(
            title: 'Pending Orders',
            value: '$_pendingCount Pesanan',
            buttonLabel: 'Queue',
            buttonBg: AppColors.bg,
            buttonBorder: AppColors.border,
            buttonText: AppColors.ink,
            onTap: () => widget.onSwitchTab(2),
          ),
          const SizedBox(height: 10),

          // Cash & QRIS Breakdown Cards
          Row(
            children: [
              Expanded(
                child: _ChannelBreakdownCard(
                  title: 'Cash',
                  icon: Icons.payments_outlined,
                  iconColor: AppColors.green,
                  sales: formatRupiah(cashSales),
                  refund: cashRefund > 0 ? '-${formatRupiah(cashRefund)}' : 'Rp 0',
                  refundRed: cashRefund > 0,
                  net: formatRupiah(cashNet),
                ),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: _ChannelBreakdownCard(
                  title: 'QRIS',
                  icon: Icons.qr_code_2_rounded,
                  iconColor: AppColors.purple,
                  sales: formatRupiah(qrisSales),
                  refund: qrisRefund > 0 ? '-${formatRupiah(qrisRefund)}' : 'Rp 0',
                  refundRed: qrisRefund > 0,
                  net: formatRupiah(qrisNet),
                ),
              ),
            ],
          ),
          const SizedBox(height: 18),

          // Quick Actions
          const Text(
            'Quick Actions',
            style: TextStyle(fontSize: 17, fontWeight: FontWeight.w700, color: AppColors.ink),
          ),
          const SizedBox(height: 2),
          const Text(
            'Akses cepat untuk aktivitas kasir',
            style: TextStyle(fontSize: 12.5, color: AppColors.muted),
          ),
          const SizedBox(height: 12),
          Row(
            children: [
              Expanded(
                child: _QuickActionCard(
                  icon: Icons.shopping_cart_outlined,
                  iconBg: AppColors.purple,
                  iconColor: Colors.white,
                  title: 'New Transaction',
                  subtitle: 'Buat pesanan baru',
                  onTap: () => widget.onSwitchTab(1),
                ),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: _QuickActionCard(
                  icon: Icons.assignment_outlined,
                  iconBg: AppColors.greenBg,
                  iconColor: AppColors.green,
                  title: 'Pending Orders',
                  subtitle: 'Antrean bayar',
                  onTap: () => widget.onSwitchTab(2),
                ),
              ),
            ],
          ),
          const SizedBox(height: 10),
          Row(
            children: [
              Expanded(
                child: _QuickActionCard(
                  icon: Icons.analytics_outlined,
                  iconBg: AppColors.bg,
                  iconColor: AppColors.ink,
                  title: 'Daily Report',
                  subtitle: 'Rekap penjualan',
                  onTap: () => widget.onSwitchTab(3),
                ),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: _QuickActionCard(
                  icon: Icons.receipt_long_outlined,
                  iconBg: AppColors.redBg,
                  iconColor: AppColors.redDark,
                  title: 'Expenses',
                  subtitle: 'Catat pengeluaran',
                  onTap: widget.onOpenExpenses,
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }
}

class _SummaryActionRow extends StatelessWidget {
  final String title;
  final String value;
  final String buttonLabel;
  final Color buttonBg;
  final Color buttonBorder;
  final Color buttonText;
  final VoidCallback onTap;

  const _SummaryActionRow({
    required this.title,
    required this.value,
    required this.buttonLabel,
    required this.buttonBg,
    required this.buttonBorder,
    required this.buttonText,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return AppCard(
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
      child: Row(
        children: [
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(title, style: const TextStyle(fontSize: 12.5, color: AppColors.muted)),
                const SizedBox(height: 3),
                Text(
                  value,
                  style: const TextStyle(
                    fontSize: 18,
                    fontWeight: FontWeight.w800,
                    color: AppColors.ink,
                  ),
                ),
              ],
            ),
          ),
          SmallPillButton(
            label: buttonLabel,
            bgColor: buttonBg,
            borderColor: buttonBorder,
            textColor: buttonText,
            onTap: onTap,
          ),
        ],
      ),
    );
  }
}

class _ChannelBreakdownCard extends StatelessWidget {
  final String title;
  final IconData icon;
  final Color iconColor;
  final String sales;
  final String refund;
  final bool refundRed;
  final String net;

  const _ChannelBreakdownCard({
    required this.title,
    required this.icon,
    required this.iconColor,
    required this.sales,
    required this.refund,
    this.refundRed = false,
    required this.net,
  });

  @override
  Widget build(BuildContext context) {
    return AppCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Text(
                title,
                style: const TextStyle(
                  fontSize: 16,
                  fontWeight: FontWeight.w800,
                  color: AppColors.ink,
                ),
              ),
              const Spacer(),
              Icon(icon, size: 18, color: iconColor),
            ],
          ),
          const SizedBox(height: 10),
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              const Text('Sales', style: TextStyle(fontSize: 12, color: AppColors.muted)),
              Text(sales, style: const TextStyle(fontSize: 12.5, color: AppColors.ink)),
            ],
          ),
          const SizedBox(height: 4),
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              const Text('Refund', style: TextStyle(fontSize: 12, color: AppColors.muted)),
              Text(
                refund,
                style: TextStyle(
                  fontSize: 12.5,
                  color: refundRed ? AppColors.redDark : AppColors.muted,
                  fontWeight: refundRed ? FontWeight.w600 : FontWeight.w400,
                ),
              ),
            ],
          ),
          const Divider(height: 16, color: AppColors.borderLight),
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              const Text('Net',
                  style: TextStyle(fontSize: 12.5, fontWeight: FontWeight.w700, color: AppColors.ink)),
              Text(net,
                  style: const TextStyle(
                      fontSize: 13.5, fontWeight: FontWeight.w800, color: AppColors.ink)),
            ],
          ),
        ],
      ),
    );
  }
}

class _QuickActionCard extends StatelessWidget {
  final IconData icon;
  final Color iconBg;
  final Color iconColor;
  final String title;
  final String subtitle;
  final VoidCallback onTap;

  const _QuickActionCard({
    required this.icon,
    required this.iconBg,
    required this.iconColor,
    required this.title,
    required this.subtitle,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(20),
      child: AppCard(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Container(
              width: 38,
              height: 38,
              decoration: BoxDecoration(
                color: iconBg,
                borderRadius: BorderRadius.circular(11),
              ),
              child: Icon(icon, size: 20, color: iconColor),
            ),
            const SizedBox(height: 12),
            Text(
              title,
              style: const TextStyle(
                fontSize: 14.5,
                fontWeight: FontWeight.w700,
                color: AppColors.ink,
              ),
            ),
            const SizedBox(height: 2),
            Text(
              subtitle,
              style: const TextStyle(fontSize: 12, color: AppColors.muted),
            ),
          ],
        ),
      ),
    );
  }
}

class _HourlySalesChart extends StatelessWidget {
  final List<double> values;
  const _HourlySalesChart({required this.values});

  @override
  Widget build(BuildContext context) {
    final maxVal = math.max(500000.0, values.reduce(math.max));
    return CustomPaint(
      painter: _HourlyChartPainter(values: values, maxValue: maxVal),
      child: const SizedBox.expand(),
    );
  }
}

class _HourlyChartPainter extends CustomPainter {
  final List<double> values;
  final double maxValue;

  _HourlyChartPainter({required this.values, required this.maxValue});

  @override
  void paint(Canvas canvas, Size size) {
    const leftPad = 48.0;
    const rightPad = 10.0;
    const topPad = 8.0;
    const bottomPad = 28.0;

    final chartW = size.width - leftPad - rightPad;
    final chartH = size.height - topPad - bottomPad;

    final gridPaint = Paint()
      ..color = AppColors.borderLight
      ..strokeWidth = 1;

    final labelStyle = const TextStyle(color: AppColors.muted, fontSize: 10);

    // 5 horizontal gridlines
    for (int i = 0; i <= 4; i++) {
      final y = topPad + chartH - (chartH * i / 4);
      canvas.drawLine(Offset(leftPad, y), Offset(size.width - rightPad, y), gridPaint);
      final kVal = ((maxValue * i / 4) / 1000).round();
      final tp = TextPainter(
        text: TextSpan(text: 'Rp ${kVal}k', style: labelStyle),
        textDirection: TextDirection.ltr,
      )..layout();
      tp.paint(canvas, Offset(0, y - tp.height / 2));
    }

    // X-axis labels (08:00 .. 16:00)
    final points = <Offset>[];
    for (int i = 0; i < values.length; i++) {
      final x = leftPad + (chartW * i / (values.length - 1));
      final ratio = (values[i] / maxValue).clamp(0.0, 1.0);
      final y = topPad + chartH - (chartH * ratio);
      points.add(Offset(x, y));

      final hourLabel = '${(8 + i).toString().padLeft(2, '0')}:00';
      final tp = TextPainter(
        text: TextSpan(text: hourLabel, style: labelStyle),
        textDirection: TextDirection.ltr,
      )..layout();
      tp.paint(canvas, Offset(x - tp.width / 2, size.height - bottomPad + 8));
    }

    if (points.length < 2) return;

    final linePath = Path()..moveTo(points.first.dx, points.first.dy);
    for (int i = 0; i < points.length - 1; i++) {
      final p0 = points[i];
      final p1 = points[i + 1];
      final cx = (p0.dx + p1.dx) / 2;
      linePath.cubicTo(cx, p0.dy, cx, p1.dy, p1.dx, p1.dy);
    }

    final fillPath = Path.from(linePath)
      ..lineTo(points.last.dx, topPad + chartH)
      ..lineTo(points.first.dx, topPad + chartH)
      ..close();

    final fillPaint = Paint()
      ..shader = LinearGradient(
        begin: Alignment.topCenter,
        end: Alignment.bottomCenter,
        colors: [
          AppColors.greenChart.withValues(alpha: 0.22),
          AppColors.greenChart.withValues(alpha: 0.02),
        ],
      ).createShader(Rect.fromLTWH(leftPad, topPad, chartW, chartH));

    canvas.drawPath(fillPath, fillPaint);

    final linePaint = Paint()
      ..color = AppColors.green
      ..strokeWidth = 2.4
      ..style = PaintingStyle.stroke;
    canvas.drawPath(linePath, linePaint);

    for (final p in points) {
      canvas.drawCircle(p, 4.2, Paint()..color = Colors.white);
      canvas.drawCircle(p, 3.0, Paint()..color = AppColors.green);
    }
  }

  @override
  bool shouldRepaint(covariant _HourlyChartPainter oldDelegate) =>
      oldDelegate.values != values || oldDelegate.maxValue != maxValue;
}
