import 'package:flutter/material.dart';
import 'package:print_bluetooth_thermal/print_bluetooth_thermal.dart';
import '../services/api_service.dart';
import '../services/bluetooth_printer_service.dart';
import '../services/offline_service.dart';
import '../theme/app_theme.dart';
import '../widgets/app_toast.dart';
import '../widgets/ui_kit.dart';

class BluetoothPrinterScreen extends StatefulWidget {
  const BluetoothPrinterScreen({super.key});

  @override
  State<BluetoothPrinterScreen> createState() => _BluetoothPrinterScreenState();
}

class _BluetoothPrinterScreenState extends State<BluetoothPrinterScreen> {
  List<BluetoothInfo> _devices = [];
  String _paperSize = '58mm';
  String? _savedMac;
  String? _savedName;
  bool _loading = false;
  bool _hasScanned = false;
  bool _savingDesign = false;

  final _storeNameCtrl = TextEditingController(text: 'POS Kasir UMKM');
  final _storeAddrCtrl = TextEditingController();
  final _storePhoneCtrl = TextEditingController();
  final _footerCtrl = TextEditingController(text: 'Terima kasih atas kunjungan Anda!');

  @override
  void initState() {
    super.initState();
    _loadSaved();
    _loadReceiptDesign();
  }

  @override
  void dispose() {
    _storeNameCtrl.dispose();
    _storeAddrCtrl.dispose();
    _storePhoneCtrl.dispose();
    _footerCtrl.dispose();
    super.dispose();
  }

  Future<void> _loadReceiptDesign() async {
    var s = await OfflineService.getCachedStoreSettings();
    try {
      final res = await ApiService.get('/settings');
      if (res['settings'] is Map) {
        s = Map<String, dynamic>.from(res['settings'] as Map);
        await OfflineService.cacheStoreSettings(s);
      }
    } catch (_) {}

    if (!mounted) return;
    setState(() {
      if ((s['store_name'] ?? '').toString().isNotEmpty) {
        _storeNameCtrl.text = s['store_name'].toString();
      }
      _storeAddrCtrl.text = (s['store_address'] ?? '').toString();
      _storePhoneCtrl.text = (s['store_phone'] ?? '').toString();
      if ((s['receipt_footer'] ?? '').toString().isNotEmpty) {
        _footerCtrl.text = s['receipt_footer'].toString();
      }
    });
  }

  Future<void> _saveReceiptDesign() async {
    setState(() => _savingDesign = true);
    try {
      final existing = await OfflineService.getCachedStoreSettings();
      final payload = {
        'store_name': _storeNameCtrl.text.trim().isEmpty
            ? 'POS Kasir UMKM'
            : _storeNameCtrl.text.trim(),
        'store_address': _storeAddrCtrl.text.trim(),
        'store_phone': _storePhoneCtrl.text.trim(),
        'receipt_footer': _footerCtrl.text.trim().isEmpty
            ? 'Terima kasih atas kunjungan Anda!'
            : _footerCtrl.text.trim(),
        'default_tax_percent':
            num.tryParse(existing['default_tax_percent']?.toString() ?? '0') ?? 0,
      };
      await OfflineService.cacheStoreSettings(payload);

      final user = await ApiService.getSavedUser();
      if (user?['role'] == 'admin') {
        await ApiService.put('/settings', payload).catchError((_) => null);
      }
      if (mounted) {
        AppToast.success(context, 'Desain & info struk berhasil disimpan');
      }
    } finally {
      if (mounted) setState(() => _savingDesign = false);
    }
  }

  Future<void> _loadSaved() async {
    final cfg = await BluetoothPrinterService.getSavedPrinterConfig();
    setState(() {
      _savedMac = cfg['mac'];
      _savedName = cfg['name'];
      _paperSize = cfg['paper'] ?? '58mm';
    });
  }

  Future<void> _scanDevices() async {
    setState(() {
      _loading = true;
      _hasScanned = true;
    });
    try {
      final list = await BluetoothPrinterService.getPairedDevices();
      setState(() => _devices = list);
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text(e.toString().replaceFirst('Exception: ', ''))),
        );
      }
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  Future<void> _selectDevice(BluetoothInfo d) async {
    await BluetoothPrinterService.savePrinterConfig(
      name: d.name,
      macAddress: d.macAdress,
      paperSize: _paperSize,
    );
    await _loadSaved();
    if (mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Printer ${d.name} (${d.macAdress}) disimpan')),
      );
    }
  }

  Future<void> _testPrint() async {
    try {
      await BluetoothPrinterService.printTest(paperSize: _paperSize);
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Test print berhasil dikirim!')),
        );
      }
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
      padding: const EdgeInsets.fromLTRB(16, 14, 16, 24),
      children: [
        Row(
          children: [
            Expanded(child: Text('Printer Thermal', style: AppTheme.serifTitle(size: 25))),
            _savedMac != null
                ? StatusPill.green('Terhubung')
                : StatusPill.amber('Belum Dipilih'),
          ],
        ),
        const SizedBox(height: 4),
        const Text(
          'Modul Bluetooth Thermal ESC/POS (58mm & 80mm)',
          style: TextStyle(fontSize: 12.5, color: AppColors.muted),
        ),
        const SizedBox(height: 14),
        AppCard(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const Text('Konfigurasi Printer',
                  style: TextStyle(fontWeight: FontWeight.w700, fontSize: 16, color: AppColors.ink)),
              const SizedBox(height: 6),
              Text(
                'Printer Tersimpan: ${_savedName ?? '-'} (${_savedMac ?? 'Belum dipilih'})',
                style: const TextStyle(fontSize: 13, color: AppColors.muted),
              ),
              const SizedBox(height: 12),
              SegmentedButton<String>(
                segments: const [
                  ButtonSegment(value: '58mm', label: Text('58mm (32 char)')),
                  ButtonSegment(value: '80mm', label: Text('80mm (48 char)')),
                ],
                selected: {_paperSize},
                onSelectionChanged: (s) => setState(() => _paperSize = s.first),
              ),
              const SizedBox(height: 14),
              Row(
                children: [
                  Expanded(
                    child: OutlinedButton.icon(
                      onPressed: _loading ? null : _scanDevices,
                      icon: const Icon(Icons.bluetooth_searching, size: 18),
                      label: Text(_loading ? 'Memindai...' : 'Scan Printer'),
                    ),
                  ),
                  const SizedBox(width: 8),
                  Expanded(
                    child: FilledButton.icon(
                      onPressed: _savedMac == null ? null : _testPrint,
                      icon: const Icon(Icons.print_outlined, size: 18),
                      label: const Text('Test Print'),
                    ),
                  ),
                ],
              ),
            ],
          ),
        ),
        const SizedBox(height: 12),
        AppCard(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              const Text(
                'Desain & Info Struk',
                style: TextStyle(fontWeight: FontWeight.w700, fontSize: 16, color: AppColors.ink),
              ),
              const SizedBox(height: 2),
              const Text(
                'Atur nama toko, alamat, no. HP & footer yang tercetak di struk',
                style: TextStyle(fontSize: 12, color: AppColors.muted),
              ),
              const SizedBox(height: 12),
              TextField(
                controller: _storeNameCtrl,
                onChanged: (_) => setState(() {}),
                decoration: const InputDecoration(labelText: 'Nama Toko / Header Struk'),
              ),
              const SizedBox(height: 10),
              TextField(
                controller: _storeAddrCtrl,
                onChanged: (_) => setState(() {}),
                decoration: const InputDecoration(labelText: 'Alamat Toko'),
              ),
              const SizedBox(height: 10),
              TextField(
                controller: _storePhoneCtrl,
                onChanged: (_) => setState(() {}),
                decoration: const InputDecoration(labelText: 'No. HP / WhatsApp'),
              ),
              const SizedBox(height: 10),
              TextField(
                controller: _footerCtrl,
                onChanged: (_) => setState(() {}),
                maxLines: 2,
                decoration: const InputDecoration(labelText: 'Pesan Footer Struk (WiFi / IG)'),
              ),
              const SizedBox(height: 12),
              // Live mini receipt preview
              Container(
                padding: const EdgeInsets.all(12),
                decoration: BoxDecoration(
                  color: AppColors.bg,
                  borderRadius: BorderRadius.circular(14),
                  border: Border.all(color: AppColors.border),
                ),
                child: Column(
                  children: [
                    Text(
                      (_storeNameCtrl.text.trim().isEmpty
                              ? 'POS KASIR UMKM'
                              : _storeNameCtrl.text.trim())
                          .toUpperCase(),
                      textAlign: TextAlign.center,
                      style: AppTheme.mono(
                          size: 13, color: AppColors.ink, weight: FontWeight.w700),
                    ),
                    if (_storeAddrCtrl.text.trim().isNotEmpty)
                      Text(_storeAddrCtrl.text.trim(),
                          textAlign: TextAlign.center, style: AppTheme.mono(size: 11)),
                    if (_storePhoneCtrl.text.trim().isNotEmpty)
                      Text('Telp: ${_storePhoneCtrl.text.trim()}',
                          textAlign: TextAlign.center, style: AppTheme.mono(size: 11)),
                    Text('--------------------------------', style: AppTheme.mono(size: 11)),
                    Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        Text('Nasi Ayam x1', style: AppTheme.mono(size: 11, color: AppColors.ink)),
                        Text('15.000', style: AppTheme.mono(size: 11, color: AppColors.ink)),
                      ],
                    ),
                    Text('--------------------------------', style: AppTheme.mono(size: 11)),
                    Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        Text('TOTAL',
                            style: AppTheme.mono(
                                size: 12, color: AppColors.ink, weight: FontWeight.w700)),
                        Text('Rp 15.000',
                            style: AppTheme.mono(
                                size: 12, color: AppColors.ink, weight: FontWeight.w700)),
                      ],
                    ),
                    const SizedBox(height: 6),
                    Text(
                      _footerCtrl.text.trim().isEmpty
                          ? 'Terima kasih atas kunjungan Anda!'
                          : _footerCtrl.text.trim(),
                      textAlign: TextAlign.center,
                      style: AppTheme.mono(size: 11),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 12),
              FilledButton.icon(
                onPressed: _savingDesign ? null : _saveReceiptDesign,
                icon: const Icon(Icons.save_outlined, size: 18),
                label: Text(_savingDesign ? 'Menyimpan...' : 'Simpan Desain Struk'),
              ),
            ],
          ),
        ),
        const SizedBox(height: 12),
        if (_hasScanned && !_loading && _devices.isEmpty)
          const AppCard(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  'Tidak ada printer ditemukan',
                  style: TextStyle(fontWeight: FontWeight.w700, color: AppColors.ink),
                ),
                SizedBox(height: 4),
                Text(
                  'Pastikan Bluetooth HP aktif dan printer thermal sudah di-pair di Pengaturan Bluetooth HP Anda terlebih dahulu.',
                  style: TextStyle(fontSize: 12.5, color: AppColors.muted),
                ),
              ],
            ),
          ),
        ..._devices.map(
          (d) => Padding(
            padding: const EdgeInsets.only(bottom: 8),
            child: AppCard(
              padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
              child: Row(
                children: [
                  const Icon(Icons.print_outlined, color: AppColors.ink),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(d.name,
                            style: const TextStyle(
                                fontWeight: FontWeight.w700, color: AppColors.ink)),
                        Text(d.macAdress, style: AppTheme.mono(size: 11.5)),
                      ],
                    ),
                  ),
                  SmallPillButton(
                    label: 'Pilih',
                    bgColor: AppColors.ink,
                    borderColor: AppColors.ink,
                    textColor: Colors.white,
                    onTap: () => _selectDevice(d),
                  ),
                ],
              ),
            ),
          ),
        ),
      ],
    );
  }
}
