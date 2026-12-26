import 'package:flutter/material.dart';
import 'package:print_bluetooth_thermal/print_bluetooth_thermal.dart';
import '../services/bluetooth_printer_service.dart';
import '../theme/app_theme.dart';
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

  @override
  void initState() {
    super.initState();
    _loadSaved();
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
