import 'package:flutter/material.dart';
import 'package:intl/intl.dart';

import '../helpers/database_helper.dart';
import '../models/transaksi.dart';

class RiwayatTransaksiPage extends StatefulWidget {
  const RiwayatTransaksiPage({super.key});

  @override
  State<RiwayatTransaksiPage> createState() => _RiwayatTransaksiPageState();
}

class _RiwayatTransaksiPageState extends State<RiwayatTransaksiPage> {
  final NumberFormat _rupiah = NumberFormat.currency(
    locale: 'id_ID',
    symbol: 'Rp ',
    decimalDigits: 0,
  );

  final TextEditingController _cariController = TextEditingController();

  List<Transaksi> _semuaTransaksi = [];
  List<Transaksi> _transaksiTampil = [];
  String _filterMetode = 'SEMUA';
  bool _isLoading = true;

  @override
  void initState() {
    super.initState();
    _muatRiwayat();
  }

  @override
  void dispose() {
    _cariController.dispose();
    super.dispose();
  }

  Future<void> _muatRiwayat() async {
    setState(() => _isLoading = true);
    try {
      final db = await DatabaseHelper.instance.database;
      final rows = await db.query(
        'transaksi',
        orderBy: 'id DESC',
      );
      final list = rows.map((m) => Transaksi.fromMap(m)).toList();

      if (!mounted) return;
      setState(() {
        _semuaTransaksi = list;
        _isLoading = false;
      });
      _saringTransaksi();
    } catch (e) {
      if (!mounted) return;
      setState(() => _isLoading = false);
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text('Gagal memuat riwayat transaksi: $e'),
          backgroundColor: Colors.red.shade700,
        ),
      );
    }
  }

  void _saringTransaksi() {
    final q = _cariController.text.trim().toLowerCase();
    setState(() {
      _transaksiTampil = _semuaTransaksi.where((trx) {
        final cocokMetode =
            _filterMetode == 'SEMUA' ||
            trx.metodePembayaran.toUpperCase() == _filterMetode;
        final cocokCari =
            q.isEmpty ||
            trx.nomorFaktur.toLowerCase().contains(q) ||
            trx.tanggalTransaksi.toLowerCase().contains(q);
        return cocokMetode && cocokCari;
      }).toList();
    });
  }

  String _formatTanggal(String raw) {
    final dt = DateTime.tryParse(raw);
    if (dt == null) return raw;
    return DateFormat('dd/MM/yyyy HH:mm').format(dt);
  }

  Future<void> _bukaDetailStruk(Transaksi trx) async {
    List<DetailTransaksi> items = [];
    try {
      if (trx.id != null) {
        final db = await DatabaseHelper.instance.database;
        final rows = await db.query(
          'detail_transaksi',
          where: 'id_transaksi = ?',
          whereArgs: [trx.id],
          orderBy: 'id ASC',
        );
        items = rows.map((m) => DetailTransaksi.fromMap(m)).toList();
      }
    } catch (_) {}

    if (!mounted) return;
    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(16)),
      ),
      builder: (context) {
        return SafeArea(
          child: Padding(
            padding: const EdgeInsets.all(16),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    Text(
                      'Struk ${trx.nomorFaktur}',
                      style: const TextStyle(
                        fontWeight: FontWeight.bold,
                        fontSize: 17,
                      ),
                    ),
                    Chip(label: Text(trx.statusTransaksi)),
                  ],
                ),
                const SizedBox(height: 4),
                Text(
                  'Tanggal: ${_formatTanggal(trx.tanggalTransaksi)} • Metode: ${trx.metodePembayaran}',
                  style: TextStyle(color: Colors.grey.shade700, fontSize: 13),
                ),
                const Divider(height: 20),
                const Text(
                  'Rincian Item',
                  style: TextStyle(fontWeight: FontWeight.w600),
                ),
                const SizedBox(height: 8),
                if (items.isEmpty)
                  const Padding(
                    padding: EdgeInsets.symmetric(vertical: 12),
                    child: Text('Detail item tidak ditemukan.'),
                  )
                else
                  ...items.map(
                    (d) => Padding(
                      padding: const EdgeInsets.symmetric(vertical: 4),
                      child: Row(
                        mainAxisAlignment: MainAxisAlignment.spaceBetween,
                        children: [
                          Expanded(
                            child: Text(
                              '${d.namaProduk} (${d.jumlahQty}x @ ${_rupiah.format(d.hargaSatuan)})',
                            ),
                          ),
                          Text(
                            _rupiah.format(d.subtotal),
                            style: const TextStyle(fontWeight: FontWeight.w500),
                          ),
                        ],
                      ),
                    ),
                  ),
                const Divider(height: 20),
                _barisRingkasan('Total Item', '${trx.totalItem} pcs'),
                _barisRingkasan('Total Belanja', _rupiah.format(trx.totalBelanja), bold: true),
                _barisRingkasan('Nominal Bayar', _rupiah.format(trx.nominalBayar)),
                _barisRingkasan('Kembalian', _rupiah.format(trx.nominalKembali)),
                const SizedBox(height: 12),
                FilledButton(
                  onPressed: () => Navigator.pop(context),
                  child: const Text('Tutup'),
                ),
              ],
            ),
          ),
        );
      },
    );
  }

  Widget _barisRingkasan(String label, String nilai, {bool bold = false}) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 2),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: [
          Text(
            label,
            style: TextStyle(
              fontWeight: bold ? FontWeight.bold : FontWeight.normal,
            ),
          ),
          Text(
            nilai,
            style: TextStyle(
              fontWeight: bold ? FontWeight.bold : FontWeight.w500,
            ),
          ),
        ],
      ),
    );
  }

  double get _totalOmzetTampil {
    return _transaksiTampil.fold(0.0, (sum, t) => sum + t.totalBelanja);
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('Riwayat Transaksi'),
        actions: [
          IconButton(
            onPressed: _muatRiwayat,
            tooltip: 'Segarkan Riwayat',
            icon: const Icon(Icons.refresh),
          ),
        ],
      ),
      body: Column(
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(12, 12, 12, 6),
            child: TextField(
              controller: _cariController,
              onChanged: (_) => _saringTransaksi(),
              decoration: InputDecoration(
                hintText: 'Cari nomor faktur (misal: INV-) atau tanggal...',
                prefixIcon: const Icon(Icons.search),
                border: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(10),
                ),
                isDense: true,
              ),
            ),
          ),
          SingleChildScrollView(
            scrollDirection: Axis.horizontal,
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 4),
            child: Row(
              children: ['SEMUA', 'TUNAI', 'QRIS', 'TRANSFER'].map((metode) {
                final aktif = _filterMetode == metode;
                return Padding(
                  padding: const EdgeInsets.only(right: 8),
                  child: ChoiceChip(
                    label: Text(metode),
                    selected: aktif,
                    onSelected: (_) {
                      setState(() => _filterMetode = metode);
                      _saringTransaksi();
                    },
                  ),
                );
              }).toList(),
            ),
          ),
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
            child: Card(
              color: Colors.teal.shade50,
              child: Padding(
                padding: const EdgeInsets.all(12),
                child: Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    Text(
                      'Jumlah Transaksi: ${_transaksiTampil.length}',
                      style: const TextStyle(fontWeight: FontWeight.w600),
                    ),
                    Text(
                      'Total Omzet: ${_rupiah.format(_totalOmzetTampil)}',
                      style: const TextStyle(
                        fontWeight: FontWeight.bold,
                        color: Colors.teal,
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
          Expanded(
            child: _isLoading
                ? const Center(child: CircularProgressIndicator())
                : _transaksiTampil.isEmpty
                    ? const Center(child: Text('Belum ada riwayat transaksi.'))
                    : ListView.separated(
                        padding: const EdgeInsets.all(12),
                        itemCount: _transaksiTampil.length,
                        separatorBuilder: (_, _) => const SizedBox(height: 8),
                        itemBuilder: (context, index) {
                          final trx = _transaksiTampil[index];
                          return Card(
                            child: ListTile(
                              leading: const CircleAvatar(
                                child: Icon(Icons.receipt_long),
                              ),
                              title: Text(
                                trx.nomorFaktur,
                                style: const TextStyle(
                                  fontWeight: FontWeight.bold,
                                ),
                              ),
                              subtitle: Text(
                                '${_formatTanggal(trx.tanggalTransaksi)} • ${trx.totalItem} item • ${trx.metodePembayaran}',
                              ),
                              trailing: Column(
                                mainAxisAlignment: MainAxisAlignment.center,
                                crossAxisAlignment: CrossAxisAlignment.end,
                                children: [
                                  Text(
                                    _rupiah.format(trx.totalBelanja),
                                    style: const TextStyle(
                                      fontWeight: FontWeight.bold,
                                    ),
                                  ),
                                  Text(
                                    trx.statusTransaksi,
                                    style: const TextStyle(
                                      fontSize: 11,
                                      color: Colors.green,
                                    ),
                                  ),
                                ],
                              ),
                              onTap: () => _bukaDetailStruk(trx),
                            ),
                          );
                        },
                      ),
          ),
        ],
      ),
    );
  }
}