import 'package:flutter/material.dart';
import '../services/api_service.dart';
import '../theme/app_theme.dart';
import '../utils/format_rupiah.dart';
import '../widgets/ui_kit.dart';
import 'pos_screen.dart';
import 'process_payment_screen.dart';

class HoldOrderScreen extends StatefulWidget {
  final VoidCallback? onNewTransaction;
  const HoldOrderScreen({super.key, this.onNewTransaction});

  @override
  State<HoldOrderScreen> createState() => _HoldOrderScreenState();
}

class _HoldOrderScreenState extends State<HoldOrderScreen> {
  List<dynamic> _orders = [];
  final Map<int, List<dynamic>> _itemsCache = {};
  final Set<int> _expandedIds = {};
  bool _loading = true;

  @override
  void initState() {
    super.initState();
    _loadOrders();
  }

  Future<void> _loadOrders() async {
    setState(() => _loading = true);
    try {
      final res = await ApiService.get('/transactions?status=pending');
      if (!mounted) return;
      setState(() {
        _orders = res['transactions'] as List<dynamic>;
        _loading = false;
      });
    } catch (_) {
      if (mounted) setState(() => _loading = false);
    }
  }

  Future<void> _toggleDetail(int id) async {
    if (_expandedIds.contains(id)) {
      setState(() => _expandedIds.remove(id));
      return;
    }
    if (!_itemsCache.containsKey(id)) {
      try {
        final res = await ApiService.get('/transactions/$id');
        final tx = res['transaction'] as Map<String, dynamic>;
        _itemsCache[id] = (tx['items'] as List<dynamic>?) ?? [];
      } catch (_) {}
    }
    if (mounted) {
      setState(() => _expandedIds.add(id));
    }
  }

  Future<void> _payOrder(int id) async {
    try {
      final res = await ApiService.get('/transactions/$id');
      final tx = res['transaction'] as Map<String, dynamic>;
      final rawItems = (tx['items'] as List<dynamic>?) ?? [];
      final cartItems = rawItems
          .map((i) => CartItem(
                productId: i['product_id'],
                name: i['product_name'] ?? 'Produk',
                originalPrice: num.parse(i['original_price'].toString()),
                priceAtTransaction: num.parse(i['price_at_transaction'].toString()),
                qty: i['qty'],
              ))
          .toList();

      if (!mounted) return;
      final result = await Navigator.push<String>(
        context,
        MaterialPageRoute(
          builder: (_) => ProcessPaymentScreen(
            items: cartItems,
            orderType: (tx['order_type'] ?? 'take_away').toString(),
            idempotencyKey: (tx['idempotency_key'] ?? '').toString(),
            notes: tx['notes']?.toString(),
            existingTransactionId: tx['id'] as int,
            existingInvoiceNumber: tx['invoice_number']?.toString(),
          ),
        ),
      );
      if (result == 'paid' || result == 'new') {
        _loadOrders();
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text(e.toString().replaceFirst('Exception: ', ''))),
        );
      }
    }
  }

  Future<void> _deleteOrder(int id) async {
    await ApiService.delete('/transactions/$id');
    _loadOrders();
  }

  @override
  Widget build(BuildContext context) {
    return RefreshIndicator(
      onRefresh: _loadOrders,
      child: ListView(
        padding: const EdgeInsets.fromLTRB(16, 14, 16, 24),
        children: [
          Text('Pending Orders', style: AppTheme.serifTitle(size: 25)),
          const SizedBox(height: 4),
          const Text(
            'Daftar transaksi pending • bisa lihat detail item dan lanjut bayar.',
            style: TextStyle(fontSize: 12.5, color: AppColors.muted),
          ),
          const SizedBox(height: 12),
          Row(
            children: [
              StatusPill.amber('Total pending: ${_orders.length}', showDot: true),
              const Spacer(),
              SmallPillButton(
                label: '+ Transaksi Baru',
                bgColor: AppColors.ink,
                borderColor: AppColors.ink,
                textColor: Colors.white,
                onTap: widget.onNewTransaction,
              ),
            ],
          ),
          const SizedBox(height: 14),
          if (_loading)
            const Padding(
              padding: EdgeInsets.symmetric(vertical: 40),
              child: Center(child: CircularProgressIndicator()),
            )
          else if (_orders.isEmpty)
            const AppCard(
              child: Center(
                child: Padding(
                  padding: EdgeInsets.symmetric(vertical: 24),
                  child: Text(
                    'Tidak ada Hold Order pending.',
                    style: TextStyle(color: AppColors.muted),
                  ),
                ),
              ),
            )
          else
            for (final o in _orders) ...[
              _PendingOrderCard(
                order: o as Map<String, dynamic>,
                expanded: _expandedIds.contains(o['id']),
                items: _itemsCache[o['id']] ?? const [],
                onToggleDetail: () => _toggleDetail(o['id'] as int),
                onPay: () => _payOrder(o['id'] as int),
                onCancel: () => _deleteOrder(o['id'] as int),
              ),
              const SizedBox(height: 12),
            ],
        ],
      ),
    );
  }
}

class _PendingOrderCard extends StatelessWidget {
  final Map<String, dynamic> order;
  final bool expanded;
  final List<dynamic> items;
  final VoidCallback onToggleDetail;
  final VoidCallback onPay;
  final VoidCallback onCancel;

  const _PendingOrderCard({
    required this.order,
    required this.expanded,
    required this.items,
    required this.onToggleDetail,
    required this.onPay,
    required this.onCancel,
  });

  @override
  Widget build(BuildContext context) {
    final created = DateTime.tryParse(order['created_at']?.toString() ?? '')?.toLocal();
    final timeStr = created != null ? formatTimeWib(created) : '-';
    final cashier = (order['cashier_name'] ?? 'kasir').toString();
    final orderTypeLabel = order['order_type'] == 'dine_in' ? 'Dine In' : 'Take Away';

    return AppCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                decoration: BoxDecoration(
                  color: AppColors.bg,
                  borderRadius: BorderRadius.circular(999),
                  border: Border.all(color: AppColors.border),
                ),
                child: Text(
                  (order['invoice_number'] ?? '-').toString(),
                  style: AppTheme.mono(size: 11.5, color: AppColors.ink, weight: FontWeight.w700),
                ),
              ),
              const SizedBox(width: 6),
              StatusPill.amber('Pending'),
              const Spacer(),
              Text(
                formatRupiah(order['total_amount']),
                style: const TextStyle(
                  fontSize: 17,
                  fontWeight: FontWeight.w800,
                  color: AppColors.ink,
                ),
              ),
            ],
          ),
          const SizedBox(height: 6),
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Text(
                '$cashier • $timeStr',
                style: const TextStyle(fontSize: 12, color: AppColors.muted),
              ),
              Text(
                orderTypeLabel,
                style: const TextStyle(fontSize: 12, color: AppColors.muted),
              ),
            ],
          ),
          const SizedBox(height: 10),
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
            decoration: BoxDecoration(
              color: AppColors.bg,
              borderRadius: BorderRadius.circular(12),
              border: Border.all(color: AppColors.border),
            ),
            child: Row(
              children: [
                const Icon(Icons.description_outlined, size: 15, color: AppColors.muted),
                const SizedBox(width: 8),
                Expanded(
                  child: Text(
                    (order['notes'] ?? '').toString().trim().isNotEmpty
                        ? order['notes'].toString()
                        : '$orderTypeLabel • Menunggu pembayaran',
                    style: const TextStyle(fontSize: 12.5, color: AppColors.ink),
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 12),
          Row(
            children: [
              SmallPillButton(
                label: 'Detail Item',
                icon: expanded ? Icons.keyboard_arrow_up : Icons.keyboard_arrow_down,
                onTap: onToggleDetail,
              ),
              const Spacer(),
              SmallPillButton(
                label: 'Pay',
                icon: Icons.payments_outlined,
                bgColor: AppColors.greenDark,
                borderColor: AppColors.greenDark,
                textColor: Colors.white,
                onTap: onPay,
              ),
              const SizedBox(width: 6),
              SmallPillButton(
                label: 'Cancel',
                icon: Icons.close,
                bgColor: AppColors.red,
                borderColor: AppColors.red,
                textColor: Colors.white,
                onTap: onCancel,
              ),
            ],
          ),
          if (expanded) ...[
            const Divider(height: 22, color: AppColors.borderLight),
            const Row(
              children: [
                Expanded(
                    flex: 4,
                    child: Text('Produk', style: TextStyle(fontSize: 11.5, color: AppColors.muted))),
                Expanded(
                    flex: 1,
                    child: Text('Qty',
                        textAlign: TextAlign.center,
                        style: TextStyle(fontSize: 11.5, color: AppColors.muted))),
                Expanded(
                    flex: 2,
                    child: Text('Harga',
                        textAlign: TextAlign.right,
                        style: TextStyle(fontSize: 11.5, color: AppColors.muted))),
                Expanded(
                    flex: 2,
                    child: Text('Subtotal',
                        textAlign: TextAlign.right,
                        style: TextStyle(fontSize: 11.5, color: AppColors.muted))),
              ],
            ),
            const Divider(height: 12, color: AppColors.borderLight),
            for (final item in items)
              Padding(
                padding: const EdgeInsets.symmetric(vertical: 5),
                child: Row(
                  children: [
                    Expanded(
                      flex: 4,
                      child: Text(
                        (item['product_name'] ?? '-').toString(),
                        style: const TextStyle(fontSize: 12.5, color: AppColors.ink),
                      ),
                    ),
                    Expanded(
                      flex: 1,
                      child: Text(
                        '${item['qty']}',
                        textAlign: TextAlign.center,
                        style: const TextStyle(fontSize: 12.5, color: AppColors.ink),
                      ),
                    ),
                    Expanded(
                      flex: 2,
                      child: Text(
                        formatRupiah(item['price_at_transaction']),
                        textAlign: TextAlign.right,
                        style: const TextStyle(fontSize: 12, color: AppColors.muted),
                      ),
                    ),
                    Expanded(
                      flex: 2,
                      child: Text(
                        formatRupiah(item['subtotal']),
                        textAlign: TextAlign.right,
                        style: const TextStyle(
                          fontSize: 12.5,
                          fontWeight: FontWeight.w700,
                          color: AppColors.ink,
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            const Divider(height: 16, color: AppColors.borderLight),
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                const Text('Total', style: TextStyle(fontSize: 13, color: AppColors.muted)),
                Text(
                  formatRupiah(order['total_amount']),
                  style: const TextStyle(
                    fontSize: 14.5,
                    fontWeight: FontWeight.w800,
                    color: AppColors.ink,
                  ),
                ),
              ],
            ),
          ],
        ],
      ),
    );
  }
}
