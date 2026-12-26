import 'package:flutter/material.dart';
import '../services/api_service.dart';
import '../services/bluetooth_printer_service.dart';
import '../utils/format_rupiah.dart';

class DashboardScreen extends StatefulWidget {
  const DashboardScreen({super.key});

  @override
  State<DashboardScreen> createState() => _DashboardScreenState();
}

class _DashboardScreenState extends State<DashboardScreen> {
  Map<String, dynamic>? _data;
  bool _loading = true;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    setState(() => _loading = true);
    try {
      final res = await ApiService.get('/reports/dashboard');
      setState(() {
        _data = res as Map<String, dynamic>;
        _loading = false;
      });
    } catch (_) {
      setState(() => _loading = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    if (_loading) return const Center(child: CircularProgressIndicator());
    if (_data == null) return const Center(child: Text('Gagal memuat dashboard'));
    final shift = _data!['activeShift'];
    final shiftOpen = shift != null;

    return RefreshIndicator(
      onRefresh: _load,
      child: ListView(
        padding: const EdgeInsets.all(14),
        children: [
          // Header Card
          Card(
            child: Padding(
              padding: const EdgeInsets.all(16),
              child: Row(
                children: [
                  Container(
                    height: 44,
                    width: 44,
                    decoration: BoxDecoration(
                      color: const Color(0xFF0F172A),
                      borderRadius: BorderRadius.circular(14),
                    ),
                    child: const Icon(Icons.grid_view_rounded, color: Colors.white),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        const Text('Dashboard Kasir',
                            style: TextStyle(fontSize: 18, fontWeight: FontWeight.w600)),
                        const SizedBox(height: 4),
                        Container(
                          padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                          decoration: BoxDecoration(
                            color: shiftOpen ? const Color(0xFFECFDF5) : const Color(0xFFFFF1F2),
                            borderRadius: BorderRadius.circular(999),
                            border: Border.all(
                              color: shiftOpen ? const Color(0xFFA7F3D0) : const Color(0xFFFECDD3),
                            ),
                          ),
                          child: Text(
                            shiftOpen ? 'Shift Open #${shift['id']}' : 'Shift Closed',
                            style: TextStyle(
                              fontSize: 12,
                              fontWeight: FontWeight.w600,
                              color: shiftOpen ? const Color(0xFF047857) : const Color(0xFFBE123C),
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                  IconButton(onPressed: _load, icon: const Icon(Icons.refresh)),
                ],
              ),
            ),
          ),
          const SizedBox(height: 10),
          _kpiCard('Penjualan Hari Ini', formatRupiah(_data!['salesToday']), const Color(0xFF059669)),
          _kpiCard('Laba Hari Ini', formatRupiah(_data!['profitToday']), const Color(0xFF0F172A)),
          _kpiCard('Pengeluaran Hari Ini', formatRupiah(_data!['expensesToday']), const Color(0xFFE11D48)),
          Card(
            margin: const EdgeInsets.only(bottom: 10),
            child: Column(
              children: [
                ListTile(
                  title: const Text('Total Transaksi', style: TextStyle(fontSize: 13, color: Color(0xFF64748B))),
                  trailing: Text('${_data!['totalTransactionsToday']}',
                      style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 15)),
                ),
                const Divider(height: 1, color: Color(0xFFE2E8F0)),
                ListTile(
                  title: const Text('Dine In / Take Away', style: TextStyle(fontSize: 13, color: Color(0xFF64748B))),
                  trailing: Text(
                    '${formatRupiah(_data!['totalDineIn'])} / ${formatRupiah(_data!['totalTakeAway'])}',
                    style: const TextStyle(fontWeight: FontWeight.w600, fontSize: 13),
                  ),
                ),
                const Divider(height: 1, color: Color(0xFFE2E8F0)),
                ListTile(
                  title: const Text('Cash / QRIS', style: TextStyle(fontSize: 13, color: Color(0xFF64748B))),
                  trailing: Text(
                    '${formatRupiah(_data!['totalCash'])} / ${formatRupiah(_data!['totalQris'])}',
                    style: const TextStyle(fontWeight: FontWeight.w600, fontSize: 13),
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _kpiCard(String title, String value, Color accent) {
    return Card(
      margin: const EdgeInsets.only(bottom: 10),
      clipBehavior: Clip.antiAlias,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Container(height: 4, color: accent),
          Padding(
            padding: const EdgeInsets.all(16),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(title, style: const TextStyle(fontSize: 12, color: Color(0xFF64748B))),
                const SizedBox(height: 6),
                Text(value,
                    style: TextStyle(fontSize: 24, fontWeight: FontWeight.bold, color: accent)),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class ExpenseScreen extends StatefulWidget {
  const ExpenseScreen({super.key});

  @override
  State<ExpenseScreen> createState() => _ExpenseScreenState();
}

class _ExpenseScreenState extends State<ExpenseScreen> {
  List<dynamic> _expenses = [];
  final _titleCtrl = TextEditingController();
  final _amountCtrl = TextEditingController();

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    final res = await ApiService.get('/expenses');
    setState(() => _expenses = res['expenses'] as List<dynamic>);
  }

  Future<void> _addExpense() async {
    try {
      await ApiService.post('/expenses', {
        'title': _titleCtrl.text.trim(),
        'amount': num.tryParse(_amountCtrl.text.trim()) ?? 0,
      });
      _titleCtrl.clear();
      _amountCtrl.clear();
      _load();
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text(e.toString().replaceFirst('Exception: ', ''))),
        );
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    return ListView(
      padding: const EdgeInsets.all(14),
      children: [
        Card(
          margin: const EdgeInsets.only(bottom: 12),
          child: Padding(
            padding: const EdgeInsets.all(16),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                const Text('Catat Pengeluaran',
                    style: TextStyle(fontWeight: FontWeight.w600, fontSize: 15)),
                const SizedBox(height: 10),
                TextField(
                  controller: _titleCtrl,
                  decoration: const InputDecoration(
                    labelText: 'Keperluan Pengeluaran',
                    border: OutlineInputBorder(),
                  ),
                ),
                const SizedBox(height: 10),
                TextField(
                  controller: _amountCtrl,
                  keyboardType: TextInputType.number,
                  decoration: const InputDecoration(
                    labelText: 'Nominal',
                    border: OutlineInputBorder(),
                  ),
                ),
                const SizedBox(height: 12),
                FilledButton(onPressed: _addExpense, child: const Text('Simpan Pengeluaran')),
              ],
            ),
          ),
        ),
        ..._expenses.map((e) => Card(
              margin: const EdgeInsets.only(bottom: 8),
              child: ListTile(
                title: Text(e['title'] ?? '-', style: const TextStyle(fontWeight: FontWeight.w600)),
                subtitle: Text('Oleh: ${e['user_name'] ?? '-'}'),
                trailing: Text(
                  formatRupiah(e['amount']),
                  style: const TextStyle(color: Color(0xFFE11D48), fontWeight: FontWeight.bold),
                ),
              ),
            )),
      ],
    );
  }
}

class ShiftManagementScreen extends StatefulWidget {
  const ShiftManagementScreen({super.key});

  @override
  State<ShiftManagementScreen> createState() => _ShiftManagementScreenState();
}

class _ShiftManagementScreenState extends State<ShiftManagementScreen> {
  Map<String, dynamic>? _activeShift;
  final _balanceCtrl = TextEditingController(text: '100000');

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    final res = await ApiService.get('/shifts/active');
    setState(() => _activeShift = res['shift']);
  }

  Future<void> _openShift() async {
    await ApiService.post('/shifts/open', {
      'opening_balance': num.tryParse(_balanceCtrl.text.trim()) ?? 0,
    });
    _load();
  }

  Future<void> _closeShift() async {
    await ApiService.post('/shifts/close', {});
    _load();
  }

  @override
  Widget build(BuildContext context) {
    final shiftOpen = _activeShift != null;

    return ListView(
      padding: const EdgeInsets.all(14),
      children: [
        Card(
          child: Padding(
            padding: const EdgeInsets.all(16),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Text('Status Shift Penjualan',
                    style: TextStyle(fontSize: 18, fontWeight: FontWeight.w600)),
                const SizedBox(height: 8),
                Container(
                  padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
                  decoration: BoxDecoration(
                    color: shiftOpen ? const Color(0xFFECFDF5) : const Color(0xFFFFF1F2),
                    borderRadius: BorderRadius.circular(999),
                    border: Border.all(
                      color: shiftOpen ? const Color(0xFFA7F3D0) : const Color(0xFFFECDD3),
                    ),
                  ),
                  child: Text(
                    shiftOpen
                        ? 'Shift Open #${_activeShift!['id']} • Saldo Awal ${formatRupiah(_activeShift!['opening_balance'])}'
                        : 'Shift Closed',
                    style: TextStyle(
                      fontWeight: FontWeight.w600,
                      color: shiftOpen ? const Color(0xFF047857) : const Color(0xFFBE123C),
                    ),
                  ),
                ),
                const SizedBox(height: 16),
                if (!shiftOpen) ...[
                  TextField(
                    controller: _balanceCtrl,
                    keyboardType: TextInputType.number,
                    decoration: const InputDecoration(
                      labelText: 'Saldo Awal Shift',
                      border: OutlineInputBorder(),
                    ),
                  ),
                  const SizedBox(height: 12),
                  SizedBox(
                    width: double.infinity,
                    child: FilledButton(
                      style: FilledButton.styleFrom(backgroundColor: const Color(0xFF059669)),
                      onPressed: _openShift,
                      child: const Text('Open Shift'),
                    ),
                  ),
                ] else
                  SizedBox(
                    width: double.infinity,
                    child: FilledButton(
                      style: FilledButton.styleFrom(backgroundColor: const Color(0xFFE11D48)),
                      onPressed: _closeShift,
                      child: const Text('Close Shift'),
                    ),
                  ),
              ],
            ),
          ),
        ),
        const SizedBox(height: 10),
        const Card(
          child: Padding(
            padding: EdgeInsets.all(16),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text('Catatan', style: TextStyle(fontWeight: FontWeight.w600)),
                SizedBox(height: 6),
                Text('• Kasir tidak bisa transaksi jika shift belum dibuka.',
                    style: TextStyle(color: Color(0xFF64748B), fontSize: 13)),
                Text('• Syarat Close Shift: Shift harus dibuka terlebih dahulu.',
                    style: TextStyle(color: Color(0xFF64748B), fontSize: 13)),
              ],
            ),
          ),
        ),
      ],
    );
  }
}

class TransactionManagementScreen extends StatefulWidget {
  const TransactionManagementScreen({super.key});

  @override
  State<TransactionManagementScreen> createState() => _TransactionManagementScreenState();
}

class _TransactionManagementScreenState extends State<TransactionManagementScreen> {
  List<dynamic> _txs = [];

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    final res = await ApiService.get('/transactions');
    setState(() => _txs = res['transactions'] as List<dynamic>);
  }

  Future<void> _reprint(int id) async {
    final res = await ApiService.get('/transactions/$id');
    await BluetoothPrinterService.printTransactionReceipt(res['transaction']);
    if (mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Reprint struk dikirim ke printer')),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    return ListView.builder(
      padding: const EdgeInsets.all(14),
      itemCount: _txs.length,
      itemBuilder: (_, idx) {
        final t = _txs[idx];
        return Card(
          margin: const EdgeInsets.only(bottom: 8),
          child: ListTile(
            title: Text(t['invoice_number'] ?? '-', style: const TextStyle(fontWeight: FontWeight.w600)),
            subtitle: Text('${t['status']} • ${formatRupiah(t['total_amount'])}'),
            trailing: IconButton(
              icon: const Icon(Icons.print),
              tooltip: 'Reprint Receipt',
              onPressed: () => _reprint(t['id']),
            ),
          ),
        );
      },
    );
  }
}

class ReportScreen extends StatefulWidget {
  const ReportScreen({super.key});

  @override
  State<ReportScreen> createState() => _ReportScreenState();
}

class _ReportScreenState extends State<ReportScreen> {
  Map<String, dynamic>? _sales;

  @override
  void initState() {
    super.initState();
    ApiService.get('/reports/sales?range=today').then((res) {
      if (mounted) setState(() => _sales = res);
    });
  }

  @override
  Widget build(BuildContext context) {
    if (_sales == null) return const Center(child: CircularProgressIndicator());
    return ListView(
      padding: const EdgeInsets.all(14),
      children: [
        Card(child: ListTile(title: const Text('Total Transaksi'), trailing: Text('${_sales!['totalTransactions']}', style: const TextStyle(fontWeight: FontWeight.bold)))),
        Card(child: ListTile(title: const Text('Total Penjualan'), trailing: Text(formatRupiah(_sales!['totalSales']), style: const TextStyle(fontWeight: FontWeight.bold, color: Color(0xFF059669))))),
        Card(child: ListTile(title: const Text('Produk Terjual'), trailing: Text('${_sales!['totalProductsSold']}', style: const TextStyle(fontWeight: FontWeight.bold)))),
        Card(child: ListTile(title: const Text('Total Pengeluaran'), trailing: Text(formatRupiah(_sales!['totalExpenses']), style: const TextStyle(fontWeight: FontWeight.bold, color: Color(0xFFE11D48))))),
      ],
    );
  }
}

class MyShiftReportScreen extends StatefulWidget {
  const MyShiftReportScreen({super.key});

  @override
  State<MyShiftReportScreen> createState() => _MyShiftReportScreenState();
}

class _MyShiftReportScreenState extends State<MyShiftReportScreen> {
  Map<String, dynamic>? _data;

  @override
  void initState() {
    super.initState();
    ApiService.get('/reports/my-shift').then((res) {
      if (mounted) setState(() => _data = res);
    });
  }

  @override
  Widget build(BuildContext context) {
    if (_data == null) return const Center(child: CircularProgressIndicator());
    return ListView(
      padding: const EdgeInsets.all(14),
      children: [
        Card(
          child: ListTile(
            title: const Text('Total Pengeluaran Saya (Shift Ini)'),
            trailing: Text(formatRupiah(_data!['totalMyExpenses']),
                style: const TextStyle(fontWeight: FontWeight.bold)),
          ),
        ),
      ],
    );
  }
}

class UserManagementScreen extends StatefulWidget {
  const UserManagementScreen({super.key});

  @override
  State<UserManagementScreen> createState() => _UserManagementScreenState();
}

class _UserManagementScreenState extends State<UserManagementScreen> {
  List<dynamic> _users = [];

  @override
  void initState() {
    super.initState();
    ApiService.get('/users').then((res) {
      if (mounted) setState(() => _users = res['users'] as List<dynamic>);
    });
  }

  @override
  Widget build(BuildContext context) {
    return ListView.builder(
      padding: const EdgeInsets.all(14),
      itemCount: _users.length,
      itemBuilder: (_, idx) {
        final u = _users[idx];
        return Card(
          margin: const EdgeInsets.only(bottom: 8),
          child: ListTile(
            title: Text(u['name'], style: const TextStyle(fontWeight: FontWeight.w600)),
            subtitle: Text('${u['email']} (${u['role']})'),
          ),
        );
      },
    );
  }
}

class ProductManagementScreen extends StatefulWidget {
  const ProductManagementScreen({super.key});

  @override
  State<ProductManagementScreen> createState() => _ProductManagementScreenState();
}

class _ProductManagementScreenState extends State<ProductManagementScreen> {
  List<dynamic> _products = [];

  @override
  void initState() {
    super.initState();
    ApiService.get('/products?includeInactive=true').then((res) {
      if (mounted) setState(() => _products = res['products'] as List<dynamic>);
    });
  }

  @override
  Widget build(BuildContext context) {
    return ListView.builder(
      padding: const EdgeInsets.all(14),
      itemCount: _products.length,
      itemBuilder: (_, idx) {
        final p = _products[idx];
        return Card(
          margin: const EdgeInsets.only(bottom: 8),
          child: ListTile(
            title: Text(p['name'], style: const TextStyle(fontWeight: FontWeight.w600)),
            subtitle: Text(
              'Modal: ${formatRupiah(p['production_cost'])} • Jual: ${formatRupiah(p['selling_price'])}',
            ),
          ),
        );
      },
    );
  }
}
