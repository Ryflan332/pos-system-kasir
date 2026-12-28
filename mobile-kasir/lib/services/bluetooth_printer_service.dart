import 'dart:convert';
import 'dart:io';
import 'package:permission_handler/permission_handler.dart';
import 'package:print_bluetooth_thermal/print_bluetooth_thermal.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'api_service.dart';
import 'offline_service.dart';

class BluetoothPrinterService {
  static const _keyMac = 'printer_mac';
  static const _keyName = 'printer_name';
  static const _keyPaper = 'printer_paper_size';

  static Future<bool> requestBluetoothPermissions() async {
    if (!Platform.isAndroid) return true;
    final statuses = await [
      Permission.bluetoothScan,
      Permission.bluetoothConnect,
      Permission.locationWhenInUse,
    ].request();

    final scanOk = statuses[Permission.bluetoothScan]?.isGranted ?? true;
    final connectOk = statuses[Permission.bluetoothConnect]?.isGranted ?? true;
    return scanOk && connectOk;
  }

  static Future<List<BluetoothInfo>> getPairedDevices() async {
    final granted = await requestBluetoothPermissions();
    if (!granted) {
      throw Exception('Izin Bluetooth Scan/Connect ditolak. Aktifkan di Pengaturan Aplikasi.');
    }
    final enabled = await PrintBluetoothThermal.bluetoothEnabled;
    if (!enabled) {
      throw Exception('Bluetooth HP belum aktif. Silakan nyalakan Bluetooth terlebih dahulu.');
    }
    return await PrintBluetoothThermal.pairedBluetooths;
  }

  static Future<void> savePrinterConfig({
    required String name,
    required String macAddress,
    required String paperSize,
  }) async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(_keyMac, macAddress);
    await prefs.setString(_keyName, name);
    await prefs.setString(_keyPaper, paperSize);

    try {
      await ApiService.post('/printers', {
        'name': name,
        'mac_address': macAddress,
        'paper_size': paperSize,
        'is_default': true,
      });
    } catch (_) {
      // Tetap tersimpan lokal jika offline sementara
    }
  }

  static Future<Map<String, String?>> getSavedPrinterConfig() async {
    final prefs = await SharedPreferences.getInstance();
    return {
      'mac': prefs.getString(_keyMac),
      'name': prefs.getString(_keyName),
      'paper': prefs.getString(_keyPaper) ?? '58mm',
    };
  }

  static Future<bool> connectSavedPrinter() async {
    final config = await getSavedPrinterConfig();
    final mac = config['mac'];
    if (mac == null || mac.isEmpty) return false;

    final isConnected = await PrintBluetoothThermal.connectionStatus;
    if (isConnected) return true;

    return await PrintBluetoothThermal.connect(macPrinterAddress: mac);
  }

  static Future<void> printTest({String paperSize = '58mm'}) async {
    final connected = await connectSavedPrinter();
    if (!connected) {
      throw Exception('Printer Bluetooth belum terhubung.');
    }

    final width = paperSize == '80mm' ? 48 : 32;
    final store = await OfflineService.getCachedStoreSettings();
    final storeName = (store['store_name'] ?? 'POS KASIR UMKM').toString().trim();
    final storeAddr = (store['store_address'] ?? '').toString().trim();
    final storePhone = (store['store_phone'] ?? '').toString().trim();
    final storeFooter =
        (store['receipt_footer'] ?? 'Printer siap digunakan!').toString().trim();

    final bytes = _buildEscPosReceipt(
      paperWidth: width,
      title: storeName.isEmpty ? 'TEST PRINT POS KASIR' : storeName.toUpperCase(),
      subtitle: 'TEST PRINT ($paperSize)',
      lines: [
        if (storeAddr.isNotEmpty) storeAddr,
        if (storePhone.isNotEmpty) 'Telp: $storePhone',
        if (storeAddr.isNotEmpty || storePhone.isNotEmpty) '-' * width,
        _row('Status', 'TERHUBUNG', width),
        _row('Mode', 'ESC/POS Bawaan', width),
      ],
      total: 15000,
      footer: storeFooter.isEmpty ? 'Printer siap digunakan!' : storeFooter,
    );

    await PrintBluetoothThermal.writeBytes(bytes);
  }

  static Future<void> printTransactionReceipt(Map<String, dynamic> tx) async {
    final config = await getSavedPrinterConfig();
    final connected = await connectSavedPrinter();
    if (!connected) return; // Jangan crash jika printer belum diset

    final paperSize = config['paper'] ?? '58mm';
    final width = paperSize == '80mm' ? 48 : 32;
    final items = (tx['items'] as List<dynamic>? ?? []);
    final store = await OfflineService.getCachedStoreSettings();
    final storeName = (store['store_name'] ?? 'POS KASIR UMKM').toString().trim();
    final storeAddr = (store['store_address'] ?? '').toString().trim();
    final storePhone = (store['store_phone'] ?? '').toString().trim();
    final storeFooter =
        (store['receipt_footer'] ?? 'Terima kasih atas kunjungan Anda!').toString().trim();

    final lines = <String>[
      if (storeAddr.isNotEmpty) storeAddr,
      if (storePhone.isNotEmpty) 'Telp: $storePhone',
      if (storeAddr.isNotEmpty || storePhone.isNotEmpty) '-' * width,
      'No: ${tx['invoice_number'] ?? '-'}',
      'Tipe: ${tx['order_type'] == 'dine_in' ? 'Dine In' : 'Take Away'}',
      'Bayar: ${(tx['payment_method'] ?? '-').toString().toUpperCase()}',
      '-' * width,
    ];

    for (final item in items) {
      final name = (item['product_name'] ?? 'Item').toString();
      final qty = item['qty'] ?? 1;
      final price = _fmtNum(item['price_at_transaction']);
      final sub = _fmtNum(item['subtotal']);
      lines.add(name.length > width ? name.substring(0, width) : name);
      lines.add(_row('  $qty x $price', sub, width));
    }

    lines.add('-' * width);
    final discount = num.tryParse((tx['discount_amount'] ?? 0).toString()) ?? 0;
    final tax = num.tryParse((tx['tax_amount'] ?? 0).toString()) ?? 0;
    final taxPct = num.tryParse((tx['tax_percent'] ?? 0).toString()) ?? 0;
    if (discount > 0) {
      lines.add(_row('Diskon', '-${_fmtNum(discount)}', width));
    }
    if (tax > 0) {
      lines.add(_row('Pajak (${taxPct.toStringAsFixed(0)}%)', _fmtNum(tax), width));
    }
    final total = num.tryParse((tx['total_amount'] ?? 0).toString()) ?? 0;

    if (tx['payment_method'] == 'cash') {
      lines.add(_row('Tunai', _fmtNum(tx['cash_received']), width));
      lines.add(_row('Kembali', _fmtNum(tx['change_amount']), width));
    }

    final bytes = _buildEscPosReceipt(
      paperWidth: width,
      title: storeName.isEmpty ? 'STRUK PEMBAYARAN' : storeName.toUpperCase(),
      subtitle: 'STRUK PEMBAYARAN',
      lines: lines,
      total: total,
      footer: storeFooter.isEmpty ? 'Terima kasih atas kunjungan Anda!' : storeFooter,
    );

    await PrintBluetoothThermal.writeBytes(bytes);
  }

  static List<int> _buildEscPosReceipt({
    required int paperWidth,
    required String title,
    required String subtitle,
    required List<String> lines,
    required num total,
    required String footer,
  }) {
    final bytes = <int>[];
    // ESC @ (Initialize printer)
    bytes.addAll([0x1B, 0x40]);
    // Center align + Bold
    bytes.addAll([0x1B, 0x61, 0x01, 0x1B, 0x45, 0x01]);
    bytes.addAll(utf8.encode('$title\n'));
    bytes.addAll([0x1B, 0x45, 0x00]);
    bytes.addAll(utf8.encode('$subtitle\n'));
    bytes.addAll(utf8.encode('${'=' * paperWidth}\n'));

    // Left align
    bytes.addAll([0x1B, 0x61, 0x00]);
    for (final line in lines) {
      bytes.addAll(utf8.encode('$line\n'));
    }

    if (total > 0) {
      bytes.addAll([0x1B, 0x45, 0x01]);
      bytes.addAll(utf8.encode('${_row('TOTAL', 'Rp.${_fmtNum(total)}', paperWidth)}\n'));
      bytes.addAll([0x1B, 0x45, 0x00]);
    }

    // Center footer + Feed & Partial Cut
    bytes.addAll([0x1B, 0x61, 0x01]);
    bytes.addAll(utf8.encode('\n$footer\n\n\n'));
    bytes.addAll([0x1D, 0x56, 0x42, 0x00]);
    return bytes;
  }

  static String _row(String left, String right, int width) {
    final space = width - left.length - right.length;
    if (space <= 1) return '$left $right';
    return '$left${' ' * space}$right';
  }

  static String _fmtNum(dynamic value) {
    final n = num.tryParse(value?.toString() ?? '0')?.round() ?? 0;
    final s = n.toString();
    final buf = StringBuffer();
    for (int i = 0; i < s.length; i++) {
      if (i > 0 && (s.length - i) % 3 == 0) buf.write('.');
      buf.write(s[i]);
    }
    return buf.toString();
  }
}
