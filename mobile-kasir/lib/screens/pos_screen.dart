import 'package:flutter/material.dart';
import 'package:uuid/uuid.dart';
import '../services/api_service.dart';
import '../services/offline_service.dart';
import '../theme/app_theme.dart';
import '../utils/format_rupiah.dart';
import '../widgets/app_toast.dart';
import '../widgets/ui_kit.dart';
import 'process_payment_screen.dart';

class CartItem {
  final int productId;
  final String name;
  final num originalPrice;
  num priceAtTransaction;
  int qty;

  CartItem({
    required this.productId,
    required this.name,
    required this.originalPrice,
    required this.priceAtTransaction,
    this.qty = 1,
  });

  num get subtotal => priceAtTransaction * qty;
}

class POSScreen extends StatefulWidget {
  final Map<String, dynamic>? initialHoldOrder;
  final VoidCallback? onSuccessToPending;

  const POSScreen({
    super.key,
    this.initialHoldOrder,
    this.onSuccessToPending,
  });

  @override
  State<POSScreen> createState() => _POSScreenState();
}

class _POSScreenState extends State<POSScreen> {
  List<dynamic> _products = [];
  List<dynamic> _apiCategories = [];
  bool _shiftActive = true;
  String _search = '';
  String _selectedCategory = 'Semua';
  final List<CartItem> _cart = [];
  String _orderType = 'take_away';
  final _noteCtrl = TextEditingController();
  final _discountCtrl = TextEditingController();
  final _catScrollCtrl = ScrollController();

  num _discountAmount = 0;
  num _taxPercent = 0;
  num _defaultTaxPercent = 10;
  bool _taxEnabled = false;
  int _pendingSyncCount = 0;
  bool _syncing = false;

  // Inline custom price editor state
  int? _editingPriceProductId;
  final _customPriceCtrl = TextEditingController();

  bool _loading = true;
  bool _submitting = false;
  String? _loadError;
  final _uuid = const Uuid();
  late String _idempotencyKey;

  @override
  void initState() {
    super.initState();
    _idempotencyKey = _uuid.v4();
    if (widget.initialHoldOrder != null) {
      _orderType = widget.initialHoldOrder!['order_type'] ?? 'take_away';
      _noteCtrl.text = (widget.initialHoldOrder!['notes'] ?? '').toString();
      final items = widget.initialHoldOrder!['items'] as List<dynamic>? ?? [];
      for (final i in items) {
        _cart.add(CartItem(
          productId: i['product_id'],
          name: i['product_name'] ?? 'Produk',
          originalPrice: num.parse(i['original_price'].toString()),
          priceAtTransaction: num.parse(i['price_at_transaction'].toString()),
          qty: i['qty'],
        ));
      }
    }
    _loadData();
  }

  @override
  void dispose() {
    _noteCtrl.dispose();
    _discountCtrl.dispose();
    _customPriceCtrl.dispose();
    _catScrollCtrl.dispose();
    super.dispose();
  }

  Future<void> _refreshPendingCount() async {
    final c = await OfflineService.getQueueCount();
    if (mounted) setState(() => _pendingSyncCount = c);
  }

  Future<void> _manualSync() async {
    if (_syncing) return;
    setState(() => _syncing = true);
    try {
      final synced = await OfflineService.syncQueue();
      await _refreshPendingCount();
      if (!mounted) return;
      if (synced > 0) {
        AppToast.success(context, '$synced transaksi offline berhasil disinkronkan!');
      } else {
        AppToast.info(context, 'Belum ada koneksi atau antrean kosong');
      }
    } finally {
      if (mounted) setState(() => _syncing = false);
    }
  }

  Future<void> _loadData() async {
    setState(() {
      _loading = true;
      _loadError = null;
    });
    try {
      await OfflineService.syncQueue().catchError((_) => 0);
      final results = await Future.wait([
        ApiService.get('/products'),
        ApiService.get('/shifts/active').catchError((_) => {'shift': null}),
        ApiService.get('/categories').catchError((_) => {'categories': []}),
        ApiService.get('/settings').catchError((_) => {'settings': {}}),
      ]);
      final products = results[0]['products'] as List<dynamic>;
      final shiftOpen = results[1]['shift'] != null;
      final apiCats = (results[2]['categories'] as List?) ?? [];
      final settings = (results[3]['settings'] as Map<String, dynamic>?) ?? {};
      final defTax = num.tryParse(settings['default_tax_percent']?.toString() ?? '0') ?? 0;

      await OfflineService.cacheProducts(products);
      await OfflineService.cacheCategories(apiCats);
      await OfflineService.cacheStoreSettings(settings);
      await OfflineService.cacheShiftStatus(shiftOpen);
      final qCount = await OfflineService.getQueueCount();
      if (!mounted) return;
      setState(() {
        _products = products;
        _apiCategories = apiCats;
        _shiftActive = shiftOpen;
        _pendingSyncCount = qCount;
        if (defTax > 0) {
          _defaultTaxPercent = defTax;
          if (!_taxEnabled && _taxPercent == 0) {
            _taxEnabled = true;
            _taxPercent = defTax;
          }
        }
        _loading = false;
      });
    } catch (e) {
      final cached = await OfflineService.getCachedProducts();
      final cachedCats = await OfflineService.getCachedCategories();
      final cachedShift = await OfflineService.getCachedShiftStatus();
      if (!mounted) return;
      if (cached.isNotEmpty) {
        setState(() {
          _products = cached;
          _apiCategories = cachedCats;
          _shiftActive = cachedShift;
          _loading = false;
          _loadError = null;
        });
        AppToast.info(context, 'Mode Offline: memakai cache produk lokal');
        return;
      }
      final msg = e.toString().replaceFirst('Exception: ', '');
      setState(() {
        _loading = false;
        _loadError = msg;
      });
      AppToast.error(context, msg);
    }
  }

  String _productCategory(dynamic p) {
    final explicit = (p['category_name'] ?? p['category'] ?? '').toString().trim();
    if (explicit.isNotEmpty) return explicit;
    final name = (p['name'] ?? '').toString().toLowerCase();
    const drinkKeywords = ['es ', 'teh', 'kopi', 'jus', 'air ', 'susu', 'minum', 'latte', 'matcha'];
    for (final kw in drinkKeywords) {
      if (name.contains(kw)) return 'Minuman';
    }
    return 'Makanan';
  }

  List<String> get _categories {
    final cats = <String>{'Semua'};
    for (final c in _apiCategories) {
      if (c['is_active'] != false) {
        final name = (c['name'] ?? '').toString().trim();
        if (name.isNotEmpty) cats.add(name);
      }
    }
    for (final p in _products) {
      cats.add(_productCategory(p));
    }
    if (cats.length == 1) {
      cats.addAll(['Makanan', 'Minuman']);
    }
    return cats.toList();
  }

  int _cartQty(int productId) {
    final idx = _cart.indexWhere((c) => c.productId == productId);
    return idx >= 0 ? _cart[idx].qty : 0;
  }

  void _addToCart(Map<String, dynamic> product) {
    final pid = product['id'] as int;
    final price = num.parse(product['selling_price'].toString());
    setState(() {
      final idx = _cart.indexWhere((c) => c.productId == pid);
      if (idx >= 0) {
        _cart[idx].qty++;
      } else {
        _cart.add(CartItem(
          productId: pid,
          name: product['name'],
          originalPrice: price,
          priceAtTransaction: price,
        ));
      }
    });
  }

  void _changeQty(int productId, int delta) {
    setState(() {
      final idx = _cart.indexWhere((c) => c.productId == productId);
      if (idx < 0) return;
      _cart[idx].qty += delta;
      if (_cart[idx].qty <= 0) {
        _cart.removeAt(idx);
        if (_editingPriceProductId == productId) {
          _editingPriceProductId = null;
        }
      }
    });
  }

  void _removeFromCart(int productId) {
    setState(() {
      _cart.removeWhere((c) => c.productId == productId);
      if (_editingPriceProductId == productId) {
        _editingPriceProductId = null;
      }
    });
  }

  num get _subtotalAmount => _cart.fold(0, (sum, item) => sum + item.subtotal);
  num get _effectiveDiscount =>
      _discountAmount > _subtotalAmount ? _subtotalAmount : _discountAmount;
  num get _afterDiscount =>
      (_subtotalAmount - _effectiveDiscount).clamp(0, double.infinity);
  num get _taxAmount =>
      _taxEnabled ? (_afterDiscount * (_taxPercent / 100)).round() : 0;
  num get _totalAmount => _afterDiscount + _taxAmount;

  Future<void> _holdOrder() async {
    if (_cart.isEmpty || _submitting) return;
    setState(() => _submitting = true);
    try {
      final payload = {
        'idempotency_key': _idempotencyKey,
        'order_type': _orderType,
        'hold': true,
        'discount_amount': _effectiveDiscount,
        'tax_percent': _taxEnabled ? _taxPercent : 0,
        'notes': _noteCtrl.text.trim().isEmpty ? null : _noteCtrl.text.trim(),
        'items': _cart
            .map((c) => {
                  'product_id': c.productId,
                  'qty': c.qty,
                  'price_at_transaction': c.priceAtTransaction,
                })
            .toList(),
      };
      if (widget.initialHoldOrder != null) {
        await ApiService.put('/transactions/${widget.initialHoldOrder!['id']}', payload);
      } else {
        await ApiService.post('/transactions', payload);
      }
      setState(() {
        _cart.clear();
        _noteCtrl.clear();
        _discountCtrl.clear();
        _discountAmount = 0;
        _editingPriceProductId = null;
        _idempotencyKey = _uuid.v4();
      });
      if (mounted) {
        AppToast.success(context, 'Order berhasil disimpan ke Pending Orders');
      }
    } catch (e) {
      final online = await OfflineService.hasInternet();
      if (!online && widget.initialHoldOrder == null) {
        await OfflineService.enqueueTransaction({
          'idempotency_key': _idempotencyKey,
          'order_type': _orderType,
          'hold': true,
          'discount_amount': _effectiveDiscount,
          'tax_percent': _taxEnabled ? _taxPercent : 0,
          'notes': _noteCtrl.text.trim().isEmpty ? null : _noteCtrl.text.trim(),
          'items': _cart
              .map((c) => {
                    'product_id': c.productId,
                    'qty': c.qty,
                    'price_at_transaction': c.priceAtTransaction,
                  })
              .toList(),
        });
        await _refreshPendingCount();
        if (!mounted) return;
        setState(() {
          _cart.clear();
          _noteCtrl.clear();
          _editingPriceProductId = null;
          _idempotencyKey = _uuid.v4();
        });
        AppToast.info(context, 'Mode Offline: Hold Order disimpan lokal & akan sync otomatis');
      } else if (mounted) {
        AppToast.error(context, e.toString().replaceFirst('Exception: ', ''));
      }
    } finally {
      if (mounted) setState(() => _submitting = false);
    }
  }

  Future<void> _goToCheckout() async {
    if (_cart.isEmpty || _submitting) return;
      final result = await Navigator.push<String>(
        context,
        MaterialPageRoute(
          builder: (_) => ProcessPaymentScreen(
            items: List<CartItem>.from(_cart),
            orderType: _orderType,
            idempotencyKey: _idempotencyKey,
            notes: _noteCtrl.text.trim().isEmpty ? null : _noteCtrl.text.trim(),
            discountAmount: _effectiveDiscount,
            taxPercent: _taxEnabled ? _taxPercent : 0,
            existingTransactionId: widget.initialHoldOrder?['id'],
            existingInvoiceNumber: widget.initialHoldOrder?['invoice_number'],
          ),
        ),
      );
      await _refreshPendingCount();
    if (!mounted) return;
    if (result == 'paid' || result == 'new') {
      setState(() {
        _cart.clear();
        _noteCtrl.clear();
        _discountCtrl.clear();
        _discountAmount = 0;
        _editingPriceProductId = null;
        _idempotencyKey = _uuid.v4();
      });
      if (widget.initialHoldOrder != null) {
        Navigator.pop(context);
      }
    } else if (result == 'pending') {
      widget.onSuccessToPending?.call();
    }
  }

  @override
  Widget build(BuildContext context) {
    final filtered = _products.where((p) {
      final matchesSearch = _search.isEmpty ||
          p['name'].toString().toLowerCase().contains(_search.toLowerCase()) ||
          (p['sku'] ?? '').toString().toLowerCase().contains(_search.toLowerCase());
      final matchesCat = _selectedCategory == 'Semua' ||
          _productCategory(p).toLowerCase() == _selectedCategory.toLowerCase();
      return matchesSearch && matchesCat;
    }).toList();

    return LayoutBuilder(
      builder: (context, constraints) {
        final isTablet = constraints.maxWidth >= 700;
        final gridCols = constraints.maxWidth >= 1080
            ? 4
            : (isTablet ? 3 : 2);

        if (isTablet) {
          final cartWidth = constraints.maxWidth >= 1080 ? 410.0 : 340.0;
          return Row(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              // Left Pane: Products
              Expanded(
                child: ListView(
                  padding: const EdgeInsets.fromLTRB(16, 14, 14, 24),
                  children: _buildProductPaneChildren(filtered, gridCols),
                ),
              ),
              const VerticalDivider(width: 1, thickness: 1, color: AppColors.border),
              // Right Pane: Cart & Input
              SizedBox(
                width: cartWidth,
                child: SingleChildScrollView(
                  padding: const EdgeInsets.fromLTRB(14, 14, 16, 24),
                  child: _buildCartCard(),
                ),
              ),
            ],
          );
        }

        // Phone Layout: vertical stack
        return ListView(
          padding: const EdgeInsets.fromLTRB(16, 14, 16, 24),
          children: [
            ..._buildProductPaneChildren(filtered, gridCols),
            const SizedBox(height: 16),
            _buildCartCard(),
          ],
        );
      },
    );
  }

  List<Widget> _buildProductPaneChildren(List<dynamic> filtered, int gridCols) {
    return [
        // Header
        Row(
          children: [
            Expanded(
              child: Text('Transaksi Baru', style: AppTheme.serifTitle(size: 25)),
            ),
            _shiftActive
                ? StatusPill.green('Shift Aktif')
                : StatusPill.red('Shift Closed'),
          ],
        ),
        const SizedBox(height: 4),
        const Text(
          'Live search server-side • ringan untuk produk banyak',
          style: TextStyle(fontSize: 12.5, color: AppColors.muted),
        ),
        if (_pendingSyncCount > 0) ...[
          const SizedBox(height: 10),
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 9),
            decoration: BoxDecoration(
              color: AppColors.amberBg,
              borderRadius: BorderRadius.circular(14),
              border: Border.all(color: AppColors.amberBorder),
            ),
            child: Row(
              children: [
                const Icon(Icons.cloud_off_rounded, size: 18, color: AppColors.amber),
                const SizedBox(width: 8),
                Expanded(
                  child: Text(
                    '$_pendingSyncCount transaksi offline menunggu sync',
                    style: const TextStyle(
                      fontSize: 12.5,
                      fontWeight: FontWeight.w600,
                      color: AppColors.ink,
                    ),
                  ),
                ),
                SmallPillButton(
                  label: _syncing ? 'Sync...' : 'Sync Sekarang',
                  icon: Icons.sync,
                  onTap: _manualSync,
                ),
              ],
            ),
          ),
        ],
        const SizedBox(height: 12),

        // Search Bar
        TextField(
          onChanged: (v) => setState(() => _search = v),
          decoration: InputDecoration(
            hintText: 'Cari produk (nama / SKU / barcode)...',
            prefixIcon: const Icon(Icons.search, color: AppColors.muted),
            contentPadding: const EdgeInsets.symmetric(horizontal: 18, vertical: 14),
            border: OutlineInputBorder(
              borderRadius: BorderRadius.circular(28),
              borderSide: const BorderSide(color: AppColors.border),
            ),
            enabledBorder: OutlineInputBorder(
              borderRadius: BorderRadius.circular(28),
              borderSide: const BorderSide(color: AppColors.border),
            ),
            focusedBorder: OutlineInputBorder(
              borderRadius: BorderRadius.circular(28),
              borderSide: const BorderSide(color: AppColors.ink, width: 1.4),
            ),
          ),
        ),
        const SizedBox(height: 6),
        const Text(
          'Ketik -> hasil update otomatis (tanpa enter)',
          style: TextStyle(fontSize: 11.5, color: AppColors.muted),
        ),
        const SizedBox(height: 12),

        // Category Bar with < and >
        Row(
          children: [
            _arrowCircle(Icons.chevron_left, () {
              _catScrollCtrl.animateTo(
                (_catScrollCtrl.offset - 120).clamp(0, _catScrollCtrl.position.maxScrollExtent),
                duration: const Duration(milliseconds: 220),
                curve: Curves.easeOut,
              );
            }),
            const SizedBox(width: 6),
            Expanded(
              child: SizedBox(
                height: 36,
                child: ListView.separated(
                  controller: _catScrollCtrl,
                  scrollDirection: Axis.horizontal,
                  itemCount: _categories.length,
                  separatorBuilder: (_, __) => const SizedBox(width: 8),
                  itemBuilder: (_, idx) {
                    final cat = _categories[idx];
                    final active = cat == _selectedCategory;
                    return InkWell(
                      onTap: () => setState(() => _selectedCategory = cat),
                      borderRadius: BorderRadius.circular(999),
                      child: Container(
                        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 7),
                        decoration: BoxDecoration(
                          color: active ? AppColors.ink : Colors.white,
                          borderRadius: BorderRadius.circular(999),
                          border: Border.all(color: active ? AppColors.ink : AppColors.border),
                        ),
                        child: Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            if (active) ...[
                              Container(
                                width: 6,
                                height: 6,
                                decoration: const BoxDecoration(
                                  color: AppColors.greenChart,
                                  shape: BoxShape.circle,
                                ),
                              ),
                              const SizedBox(width: 6),
                            ],
                            Text(
                              cat,
                              style: TextStyle(
                                fontSize: 12.5,
                                fontWeight: FontWeight.w600,
                                color: active ? Colors.white : AppColors.ink,
                              ),
                            ),
                          ],
                        ),
                      ),
                    );
                  },
                ),
              ),
            ),
            const SizedBox(width: 6),
            _arrowCircle(Icons.chevron_right, () {
              _catScrollCtrl.animateTo(
                (_catScrollCtrl.offset + 120).clamp(0, _catScrollCtrl.position.maxScrollExtent),
                duration: const Duration(milliseconds: 220),
                curve: Curves.easeOut,
              );
            }),
          ],
        ),
        const SizedBox(height: 14),

        // Produk header
        Row(
          children: [
            Text(
              'Produk • $_selectedCategory',
              style: const TextStyle(
                fontSize: 14.5,
                fontWeight: FontWeight.w700,
                color: AppColors.ink,
              ),
            ),
            const Spacer(),
            Container(
              width: 7,
              height: 7,
              decoration: const BoxDecoration(
                color: AppColors.greenChart,
                shape: BoxShape.circle,
              ),
            ),
            const SizedBox(width: 6),
            Text(
              '${filtered.length} item',
              style: const TextStyle(fontSize: 12.5, color: AppColors.muted),
            ),
          ],
        ),
        const SizedBox(height: 10),

        // Product Grid
        if (_loading)
          const Padding(
            padding: EdgeInsets.symmetric(vertical: 32),
            child: Center(child: CircularProgressIndicator()),
          )
        else if (_loadError != null)
          AppCard(
            child: Column(
              children: [
                Text(
                  'Gagal memuat produk: $_loadError',
                  textAlign: TextAlign.center,
                  style: const TextStyle(color: AppColors.redDark, fontSize: 13),
                ),
                const SizedBox(height: 10),
                SmallPillButton(
                  label: 'Coba Lagi',
                  icon: Icons.refresh,
                  onTap: _loadData,
                ),
              ],
            ),
          )
        else if (filtered.isEmpty)
          const AppCard(
            child: Center(
              child: Text('Produk tidak ditemukan', style: TextStyle(color: AppColors.muted)),
            ),
          )
        else
          GridView.builder(
            shrinkWrap: true,
            physics: const NeverScrollableScrollPhysics(),
            gridDelegate: SliverGridDelegateWithFixedCrossAxisCount(
              crossAxisCount: gridCols,
              crossAxisSpacing: 10,
              mainAxisSpacing: 10,
              childAspectRatio: 1.15,
            ),
            itemCount: filtered.length,
            itemBuilder: (_, idx) {
              final p = filtered[idx] as Map<String, dynamic>;
              final pid = p['id'] as int;
              final qty = _cartQty(pid);
              final sku = (p['sku'] ?? 'PRD-${pid.toString().padLeft(2, '0')}').toString();

              return AppCard(
                radius: 16,
                padding: const EdgeInsets.all(12),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(sku, style: AppTheme.mono(size: 11)),
                    const SizedBox(height: 4),
                    Text(
                      p['name'] ?? '-',
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(
                        fontSize: 13.5,
                        fontWeight: FontWeight.w700,
                        color: AppColors.ink,
                      ),
                    ),
                    const SizedBox(height: 4),
                    Text(
                      formatRupiah(p['selling_price']),
                      style: const TextStyle(
                        fontSize: 13.5,
                        fontWeight: FontWeight.w700,
                        color: AppColors.green,
                      ),
                    ),
                    const Spacer(),
                    if (qty > 0)
                      Row(
                        mainAxisAlignment: MainAxisAlignment.spaceBetween,
                        children: [
                          _circleBtn(Icons.remove, () => _changeQty(pid, -1), dark: false),
                          Text(
                            '$qty',
                            style: const TextStyle(
                              fontSize: 14,
                              fontWeight: FontWeight.w700,
                              color: AppColors.ink,
                            ),
                          ),
                          _circleBtn(Icons.add, () => _addToCart(p), dark: true),
                        ],
                      )
                    else
                      SizedBox(
                        width: double.infinity,
                        height: 34,
                        child: OutlinedButton(
                          onPressed: () => _addToCart(p),
                          style: OutlinedButton.styleFrom(
                            padding: EdgeInsets.zero,
                            shape: RoundedRectangleBorder(
                              borderRadius: BorderRadius.circular(999),
                            ),
                          ),
                          child: const Text('+ Tambah', style: TextStyle(fontSize: 12.5)),
                        ),
                      ),
                  ],
                ),
              );
            },
          ),
    ];
  }

  Widget _buildCartCard() {
    return AppCard(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  const Icon(Icons.shopping_cart_outlined, size: 20, color: AppColors.ink),
                  const SizedBox(width: 8),
                  const Text(
                    'Keranjang',
                    style: TextStyle(
                      fontSize: 16,
                      fontWeight: FontWeight.w800,
                      color: AppColors.ink,
                    ),
                  ),
                  const SizedBox(width: 8),
                  Container(
                    padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
                    decoration: BoxDecoration(
                      color: AppColors.bg,
                      borderRadius: BorderRadius.circular(999),
                      border: Border.all(color: AppColors.border),
                    ),
                    child: Text(
                      '${_cart.length}',
                      style: const TextStyle(
                        fontSize: 12,
                        fontWeight: FontWeight.w700,
                        color: AppColors.ink,
                      ),
                    ),
                  ),
                  const Spacer(),
                  if (_cart.isNotEmpty)
                    SmallPillButton(
                      label: 'Kosongkan',
                      icon: Icons.delete_sweep_outlined,
                      bgColor: AppColors.redBg,
                      borderColor: AppColors.redBorder,
                      textColor: AppColors.redDark,
                      onTap: () => setState(() {
                        _cart.clear();
                        _editingPriceProductId = null;
                      }),
                    ),
                ],
              ),
              const SizedBox(height: 10),

              // Order Type chips
              Row(
                children: [
                  _orderTypeChip('Take Away', 'take_away'),
                  const SizedBox(width: 8),
                  _orderTypeChip('Dine In', 'dine_in'),
                ],
              ),
              const Divider(height: 22, color: AppColors.borderLight),

              if (_cart.isEmpty)
                const Padding(
                  padding: EdgeInsets.symmetric(vertical: 16),
                  child: Center(
                    child: Text(
                      'Keranjang masih kosong. Pilih produk di atas.',
                      style: TextStyle(fontSize: 13, color: AppColors.muted),
                    ),
                  ),
                )
              else
                for (final item in _cart) ...[
                  Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              item.name,
                              style: const TextStyle(
                                fontSize: 14,
                                fontWeight: FontWeight.w700,
                                color: AppColors.ink,
                              ),
                            ),
                            Text(
                              '${formatRupiah(item.priceAtTransaction)} × ${item.qty}',
                              style: const TextStyle(fontSize: 12, color: AppColors.muted),
                            ),
                          ],
                        ),
                      ),
                      Text(
                        formatRupiah(item.subtotal),
                        style: const TextStyle(
                          fontSize: 14,
                          fontWeight: FontWeight.w700,
                          color: AppColors.ink,
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 8),
                  Row(
                    children: [
                      _circleBtn(Icons.remove, () => _changeQty(item.productId, -1), dark: false),
                      Padding(
                        padding: const EdgeInsets.symmetric(horizontal: 14),
                        child: Text(
                          '${item.qty}',
                          style: const TextStyle(fontWeight: FontWeight.w700, color: AppColors.ink),
                        ),
                      ),
                      _circleBtn(Icons.add, () => _changeQty(item.productId, 1), dark: false),
                      const Spacer(),
                      InkWell(
                        onTap: () => _removeFromCart(item.productId),
                        child: const Row(
                          children: [
                            Icon(Icons.delete_outline, size: 16, color: AppColors.redDark),
                            SizedBox(width: 4),
                            Text(
                              'Hapus',
                              style: TextStyle(
                                fontSize: 12.5,
                                fontWeight: FontWeight.w600,
                                color: AppColors.redDark,
                              ),
                            ),
                          ],
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 8),
                  if (_editingPriceProductId == item.productId)
                    Container(
                      margin: const EdgeInsets.only(bottom: 10),
                      padding: const EdgeInsets.all(12),
                      decoration: BoxDecoration(
                        color: AppColors.bg,
                        borderRadius: BorderRadius.circular(14),
                        border: Border.all(color: AppColors.border),
                      ),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          const Row(
                            mainAxisAlignment: MainAxisAlignment.spaceBetween,
                            children: [
                              Text('Harga (custom)',
                                  style: TextStyle(
                                      fontSize: 12.5,
                                      fontWeight: FontWeight.w700,
                                      color: AppColors.ink)),
                              Text('Hanya transaksi ini',
                                  style: TextStyle(fontSize: 11.5, color: AppColors.muted)),
                            ],
                          ),
                          const SizedBox(height: 8),
                          Row(
                            children: [
                              Expanded(
                                child: TextField(
                                  controller: _customPriceCtrl,
                                  keyboardType: TextInputType.number,
                                  inputFormatters: [IdrInputFormatter()],
                                  decoration: const InputDecoration(
                                    prefixText: 'Rp ',
                                    contentPadding:
                                        EdgeInsets.symmetric(horizontal: 12, vertical: 10),
                                  ),
                                ),
                              ),
                              const SizedBox(width: 6),
                              FilledButton(
                                onPressed: () {
                                  final parsed = num.tryParse(
                                      _customPriceCtrl.text.replaceAll(RegExp(r'[^0-9]'), ''));
                                  if (parsed != null && parsed >= 0) {
                                    setState(() {
                                      item.priceAtTransaction = parsed;
                                      _editingPriceProductId = null;
                                    });
                                  }
                                },
                                style: FilledButton.styleFrom(
                                  padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
                                ),
                                child: const Text('OK'),
                              ),
                              const SizedBox(width: 6),
                              OutlinedButton(
                                onPressed: () => setState(() => _editingPriceProductId = null),
                                style: OutlinedButton.styleFrom(
                                  padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 12),
                                ),
                                child: const Text('Batal'),
                              ),
                            ],
                          ),
                        ],
                      ),
                    )
                  else
                    Padding(
                      padding: const EdgeInsets.only(bottom: 8),
                      child: InkWell(
                        onTap: () {
                          setState(() {
                            _editingPriceProductId = item.productId;
                            _customPriceCtrl.text = item.priceAtTransaction.round().toString();
                          });
                        },
                        child: const Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            Icon(Icons.edit_outlined, size: 14, color: AppColors.purple),
                            SizedBox(width: 4),
                            Text(
                              'Ubah harga',
                              style: TextStyle(
                                fontSize: 12.5,
                                fontWeight: FontWeight.w600,
                                color: AppColors.purple,
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                  const Divider(height: 16, color: AppColors.borderLight),
                ],

              // Diskon & Pajak Opsional
              Row(
                children: [
                  Expanded(
                    child: TextField(
                      controller: _discountCtrl,
                      keyboardType: TextInputType.number,
                      inputFormatters: [IdrInputFormatter()],
                      onChanged: (v) {
                        final val = num.tryParse(v.replaceAll(RegExp(r'[^0-9]'), '')) ?? 0;
                        setState(() => _discountAmount = val);
                      },
                      decoration: const InputDecoration(
                        labelText: 'Diskon',
                        prefixText: 'Rp ',
                        hintText: '0',
                        contentPadding: EdgeInsets.symmetric(horizontal: 12, vertical: 10),
                      ),
                    ),
                  ),
                  const SizedBox(width: 8),
                  InkWell(
                    onTap: () {
                      setState(() {
                        _taxEnabled = !_taxEnabled;
                        _taxPercent = _taxEnabled ? _defaultTaxPercent : 0;
                      });
                    },
                    borderRadius: BorderRadius.circular(14),
                    child: Container(
                      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 12),
                      decoration: BoxDecoration(
                        color: _taxEnabled ? AppColors.greenBg : Colors.white,
                        borderRadius: BorderRadius.circular(14),
                        border: Border.all(
                          color: _taxEnabled ? AppColors.greenBorder : AppColors.border,
                        ),
                      ),
                      child: Text(
                        _taxEnabled ? 'Pajak ${_taxPercent.toStringAsFixed(0)}%' : 'Pajak 0%',
                        style: TextStyle(
                          fontSize: 12.5,
                          fontWeight: FontWeight.w700,
                          color: _taxEnabled ? AppColors.greenDark : AppColors.muted,
                        ),
                      ),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 10),
              if (_effectiveDiscount > 0 || _taxAmount > 0) ...[
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    const Text('Subtotal', style: TextStyle(fontSize: 12.5, color: AppColors.muted)),
                    Text(formatRupiah(_subtotalAmount),
                        style: const TextStyle(fontSize: 12.5, color: AppColors.muted)),
                  ],
                ),
                if (_effectiveDiscount > 0)
                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      const Text('Diskon', style: TextStyle(fontSize: 12.5, color: AppColors.redDark)),
                      Text('-${formatRupiah(_effectiveDiscount)}',
                          style: const TextStyle(fontSize: 12.5, color: AppColors.redDark)),
                    ],
                  ),
                if (_taxAmount > 0)
                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      Text('Pajak (${_taxPercent.toStringAsFixed(0)}%)',
                          style: const TextStyle(fontSize: 12.5, color: AppColors.muted)),
                      Text(formatRupiah(_taxAmount),
                          style: const TextStyle(fontSize: 12.5, color: AppColors.muted)),
                    ],
                  ),
                const SizedBox(height: 6),
              ],
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  const Text(
                    'Total',
                    style: TextStyle(fontSize: 15, color: AppColors.muted),
                  ),
                  Text(
                    formatRupiah(_totalAmount),
                    style: const TextStyle(
                      fontSize: 22,
                      fontWeight: FontWeight.w800,
                      color: AppColors.ink,
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 14),
              const Text(
                'Catatan (opsional)',
                style: TextStyle(fontSize: 12.5, color: AppColors.muted),
              ),
              const SizedBox(height: 6),
              TextField(
                controller: _noteCtrl,
                maxLines: 2,
                decoration: const InputDecoration(
                  hintText: 'Catatan pesanan, nomor meja, atau request...',
                ),
              ),
              const SizedBox(height: 14),
              Row(
                children: [
                  Expanded(
                    child: OutlinedButton.icon(
                      onPressed: _cart.isEmpty || _submitting ? null : _holdOrder,
                      icon: const Icon(Icons.pause_circle_outline, size: 18),
                      label: const Text(
                        'Simpan\nPending',
                        textAlign: TextAlign.center,
                        style: TextStyle(fontSize: 12.5, height: 1.15),
                      ),
                    ),
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: SizedBox(
                      height: 48,
                      child: FilledButton.icon(
                        onPressed: _cart.isEmpty || _submitting ? null : _goToCheckout,
                        style: FilledButton.styleFrom(backgroundColor: AppColors.greenDark),
                        icon: const Icon(Icons.payments_outlined, size: 18),
                        label: const Text('Checkout'),
                      ),
                    ),
                  ),
                ],
              ),
            ],
          ),
        );
  }

  Widget _arrowCircle(IconData icon, VoidCallback onTap) {
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(999),
      child: Container(
        width: 32,
        height: 32,
        decoration: BoxDecoration(
          color: Colors.white,
          shape: BoxShape.circle,
          border: Border.all(color: AppColors.border),
        ),
        child: Icon(icon, size: 18, color: AppColors.ink),
      ),
    );
  }

  Widget _circleBtn(IconData icon, VoidCallback onTap, {required bool dark}) {
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(999),
      child: Container(
        width: 32,
        height: 32,
        decoration: BoxDecoration(
          color: dark ? AppColors.ink : Colors.white,
          shape: BoxShape.circle,
          border: Border.all(color: dark ? AppColors.ink : AppColors.border),
        ),
        child: Icon(icon, size: 16, color: dark ? Colors.white : AppColors.ink),
      ),
    );
  }

  Widget _orderTypeChip(String label, String value) {
    final active = _orderType == value;
    return InkWell(
      onTap: () => setState(() => _orderType = value),
      borderRadius: BorderRadius.circular(999),
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 5),
        decoration: BoxDecoration(
          color: active ? AppColors.ink : Colors.white,
          borderRadius: BorderRadius.circular(999),
          border: Border.all(color: active ? AppColors.ink : AppColors.border),
        ),
        child: Text(
          label,
          style: TextStyle(
            fontSize: 12,
            fontWeight: FontWeight.w600,
            color: active ? Colors.white : AppColors.muted,
          ),
        ),
      ),
    );
  }
}
