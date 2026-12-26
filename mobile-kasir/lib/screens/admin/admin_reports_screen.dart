import 'package:flutter/material.dart';
import '../../services/api_service.dart';
import '../../theme/app_theme.dart';
import '../../utils/format_rupiah.dart';
import '../../widgets/line_chart_card.dart';
import '../../widgets/ui_kit.dart';

class AdminReportsScreen extends StatefulWidget {
  const AdminReportsScreen({super.key});

  @override
  State<AdminReportsScreen> createState() => _AdminReportsScreenState();
}

class _AdminReportsScreenState extends State<AdminReportsScreen> {
  DateTime _selectedDate = DateTime.now();
  int _selectedMonths = 12;
  Map<String, dynamic>? _summary;
  List<ChartPoint> _chartPoints = [];
  bool _loading = true;

  @override
  void initState() {
    super.initState();
    _loadAll();
  }

  String get _dateStr =>
      '${_selectedDate.year}-${_selectedDate.month.toString().padLeft(2, '0')}-${_selectedDate.day.toString().padLeft(2, '0')}';

  String get _monthStr =>
      '${_selectedDate.year}-${_selectedDate.month.toString().padLeft(2, '0')}';

  Future<void> _loadAll() async {
    setState(() => _loading = true);
    try {
      final results = await Future.wait([
        ApiService.get('/reports/admin-summary?date=$_dateStr&month=$_monthStr'),
        ApiService.get('/reports/monthly-net?months=$_selectedMonths'),
      ]);
      if (!mounted) return;
      final series = (results[1]['series'] as List?) ?? [];
      setState(() {
        _summary = results[0] as Map<String, dynamic>;
        _chartPoints = series
            .map((e) => ChartPoint(
                  (e['label'] ?? '').toString(),
                  num.tryParse(e['value']?.toString() ?? '0')?.toDouble() ?? 0,
                ))
            .toList();
        _loading = false;
      });
    } catch (_) {
      if (mounted) setState(() => _loading = false);
    }
  }

  Future<void> _pickDate() async {
    final picked = await showDatePicker(
      context: context,
      initialDate: _selectedDate,
      firstDate: DateTime(2024),
      lastDate: DateTime(2030),
    );
    if (picked != null) {
      setState(() => _selectedDate = picked);
    }
  }

  @override
  Widget build(BuildContext context) {
    final daily = (_summary?['daily'] as Map<String, dynamic>?) ?? {};
    final monthly = (_summary?['monthly'] as Map<String, dynamic>?) ?? {};

    return RefreshIndicator(
      onRefresh: _loadAll,
      child: ListView(
        padding: const EdgeInsets.fromLTRB(16, 14, 16, 24),
        children: [
          // Header Card (Laporan Admin.png)
          AppCard(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text('Laporan Admin', style: AppTheme.serifTitle(size: 24)),
                const SizedBox(height: 4),
                Text('Laporan -> Query -> Database', style: AppTheme.mono(size: 12)),
              ],
            ),
          ),
          const SizedBox(height: 12),

          // Filter Card
          AppCard(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Row(
                  children: [
                    Expanded(
                      child: InkWell(
                        onTap: _pickDate,
                        borderRadius: BorderRadius.circular(14),
                        child: InputDecorator(
                          decoration: const InputDecoration(labelText: 'Tanggal (Harian)'),
                          child: Text(_dateStr, style: const TextStyle(fontWeight: FontWeight.w600)),
                        ),
                      ),
                    ),
                    const SizedBox(width: 10),
                    Expanded(
                      child: InkWell(
                        onTap: _pickDate,
                        borderRadius: BorderRadius.circular(14),
                        child: InputDecorator(
                          decoration: const InputDecoration(labelText: 'Bulan (Bulanan)'),
                          child: Text(_monthStr, style: const TextStyle(fontWeight: FontWeight.w600)),
                        ),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 12),
                FilledButton(onPressed: _loadAll, child: const Text('Terapkan')),
                const SizedBox(height: 8),
                const Text(
                  '*Pilih tanggal untuk laporan harian & ringkasan bulanan.',
                  style: TextStyle(fontSize: 11.5, color: AppColors.muted),
                ),
              ],
            ),
          ),
          const SizedBox(height: 12),

          if (_loading && _summary == null)
            const Padding(
              padding: EdgeInsets.all(24),
              child: Center(child: CircularProgressIndicator()),
            )
          else ...[
            // Ringkasan Umum
            AppCard(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      const Text('Ringkasan Umum',
                          style: TextStyle(fontSize: 16, fontWeight: FontWeight.w700)),
                      StatusPill.neutral(_dateStr),
                    ],
                  ),
                  const SizedBox(height: 12),
                  Row(
                    children: [
                      Expanded(
                        child: _MiniStatBox(
                          label: 'Jumlah Produk',
                          value: '${_summary?['productCount'] ?? 0}',
                        ),
                      ),
                      const SizedBox(width: 10),
                      Expanded(
                        child: _MiniStatBox(
                          label: 'Transaksi Pending',
                          value: '${_summary?['pendingOrders'] ?? 0}',
                          bgColor: AppColors.amberBg,
                          borderColor: AppColors.amberBorder,
                          labelColor: AppColors.amber,
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 10),
                  Container(
                    width: double.infinity,
                    padding: const EdgeInsets.all(14),
                    decoration: BoxDecoration(
                      color: AppColors.greenBg,
                      borderRadius: BorderRadius.circular(14),
                      border: Border.all(color: AppColors.greenBorder),
                    ),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        const Text('Pendapatan Harian (Ringkas)',
                            style: TextStyle(fontSize: 12, color: AppColors.greenDark)),
                        const SizedBox(height: 4),
                        Text(formatRupiah(daily['grossRevenue'] ?? 0),
                            style: const TextStyle(fontSize: 22, fontWeight: FontWeight.w800)),
                        const SizedBox(height: 2),
                        const Text('Statistik ringkas dari transaksi lunas',
                            style: TextStyle(fontSize: 11.5, color: AppColors.green)),
                      ],
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 12),

            // Pendapatan Harian
            AppCard(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      const Text('Pendapatan Harian',
                          style: TextStyle(fontSize: 16, fontWeight: FontWeight.w700)),
                      StatusPill.green('Harian', showDot: false),
                    ],
                  ),
                  const SizedBox(height: 12),
                  Row(
                    children: [
                      Expanded(
                        child: _MiniStatBox(
                          label: 'Pendapatan Kotor',
                          value: formatRupiah(daily['grossRevenue'] ?? 0),
                        ),
                      ),
                      const SizedBox(width: 10),
                      Expanded(
                        child: _MiniStatBox(
                          label: 'Pendapatan Bersih',
                          value: formatRupiah(daily['netRevenue'] ?? 0),
                          bgColor: AppColors.greenBg,
                          borderColor: AppColors.greenBorder,
                          labelColor: AppColors.greenDark,
                          valueColor: AppColors.green,
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 10),
                  Row(
                    children: [
                      Expanded(
                        child: _MiniStatBox(
                          label: 'HPP (COGS)',
                          value: formatRupiah(daily['cogs'] ?? 0),
                        ),
                      ),
                      const SizedBox(width: 10),
                      Expanded(
                        child: _MiniStatBox(
                          label: 'Pengeluaran',
                          value: formatRupiah(daily['expenses'] ?? 0),
                          valueColor: AppColors.red,
                        ),
                      ),
                    ],
                  ),
                  const Divider(height: 22, color: AppColors.borderLight),
                  Text('Profit = Revenue - COGS - Expenses', style: AppTheme.mono(size: 11.5)),
                ],
              ),
            ),
            const SizedBox(height: 12),

            // Pendapatan Bulanan
            AppCard(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      const Text('Pendapatan Bulanan',
                          style: TextStyle(fontSize: 16, fontWeight: FontWeight.w700)),
                      StatusPill.neutral('Bulanan'),
                    ],
                  ),
                  const SizedBox(height: 2),
                  Text('Periode: $_monthStr', style: AppTheme.mono(size: 11.5)),
                  const SizedBox(height: 12),
                  Row(
                    children: [
                      Expanded(
                        child: _MiniStatBox(
                          label: 'Pendapatan Kotor',
                          value: formatRupiah(monthly['grossRevenue'] ?? 0),
                        ),
                      ),
                      const SizedBox(width: 10),
                      Expanded(
                        child: _MiniStatBox(
                          label: 'Pendapatan Bersih',
                          value: formatRupiah(monthly['netRevenue'] ?? 0),
                          bgColor: AppColors.greenBg,
                          borderColor: AppColors.greenBorder,
                          labelColor: AppColors.greenDark,
                          valueColor: AppColors.green,
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 10),
                  Row(
                    children: [
                      Expanded(
                        child: _MiniStatBox(
                          label: 'Refund',
                          value: formatRupiah(monthly['refunds'] ?? 0),
                          valueColor: AppColors.red,
                        ),
                      ),
                      const SizedBox(width: 10),
                      Expanded(
                        child: _MiniStatBox(
                          label: 'Net Sales',
                          value: formatRupiah(monthly['netSales'] ?? 0),
                        ),
                      ),
                    ],
                  ),
                ],
              ),
            ),
            const SizedBox(height: 12),

            // Grafik Pendapatan Bulanan (Bersih)
            LineChartCard(
              title: 'Grafik Pendapatan Bulanan (Bersih)',
              subtitle: 'Endpoint: GET /api/reports/monthly-net?months=$_selectedMonths',
              points: _chartPoints,
              lineColor: AppColors.greenChart,
              headerExtra: Row(
                children: [
                  Expanded(
                    child: DropdownButtonFormField<int>(
                      initialValue: _selectedMonths,
                      items: const [
                        DropdownMenuItem(value: 6, child: Text('6 bulan')),
                        DropdownMenuItem(value: 12, child: Text('12 bulan')),
                        DropdownMenuItem(value: 24, child: Text('24 bulan')),
                      ],
                      onChanged: (v) {
                        if (v != null) {
                          setState(() => _selectedMonths = v);
                          _loadAll();
                        }
                      },
                    ),
                  ),
                  const SizedBox(width: 10),
                  FilledButton.icon(
                    onPressed: _loadAll,
                    icon: const Icon(Icons.refresh, size: 16),
                    label: const Text('Muat Ulang'),
                  ),
                ],
              ),
            ),
          ],
        ],
      ),
    );
  }
}

class _MiniStatBox extends StatelessWidget {
  final String label;
  final String value;
  final Color? bgColor;
  final Color? borderColor;
  final Color? labelColor;
  final Color? valueColor;

  const _MiniStatBox({
    required this.label,
    required this.value,
    this.bgColor,
    this.borderColor,
    this.labelColor,
    this.valueColor,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: bgColor ?? Colors.white,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: borderColor ?? AppColors.border),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(label,
              style: TextStyle(fontSize: 11.5, color: labelColor ?? AppColors.muted)),
          const SizedBox(height: 4),
          Text(
            value,
            style: TextStyle(
              fontSize: 16,
              fontWeight: FontWeight.w800,
              color: valueColor ?? AppColors.ink,
            ),
          ),
        ],
      ),
    );
  }
}
