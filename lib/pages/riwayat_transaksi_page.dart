import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import '../helpers/database_helper.dart';
import '../helpers/thermal_receipt_helper.dart';
import '../models/transaksi.dart';

class RiwayatTransaksiPage extends StatefulWidget {
  const RiwayatTransaksiPage({super.key});

  @override
  State<RiwayatTransaksiPage> createState() => _RiwayatTransaksiPageState();
}

class _RiwayatTransaksiPageState extends State<RiwayatTransaksiPage> {
  final _currency = NumberFormat.currency(
    locale: 'id_ID',
    symbol: 'Rp ',
    decimalDigits: 0,
  );

  late Future<List<Transaksi>> _transaksiFuture;
  List<Transaksi> _currentListTransaksi = [];
  List<Map<String, Object?>> _topProduk = [];

  @override
  void initState() {
    super.initState();
    _muatRiwayat();
  }

  void _muatRiwayat() {
    setState(() {
      _transaksiFuture = DatabaseHelper.instance.getAllTransaksi();
    });
    _muatTopProdukTerlaris();
  }

  Future<void> _muatTopProdukTerlaris() async {
    final top = await DatabaseHelper.instance.getTopProdukTerlaris(limit: 5);
    if (!mounted) return;
    setState(() {
      _topProduk = top;
    });
  }

  String _formatTanggal(String isoStr) {
    try {
      final dt = DateTime.parse(isoStr);
      return DateFormat('dd MMM yyyy, HH:mm', 'id_ID').format(dt);
    } catch (_) {
      return isoStr;
    }
  }

  Widget _buildTopProdukCard() {
    if (_topProduk.isEmpty) {
      return const SizedBox.shrink();
    }

    return Container(
      margin: const EdgeInsets.fromLTRB(16, 12, 16, 4),
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: const Color(0xFFBFDBFE)),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withValues(alpha: 0.04),
            blurRadius: 6,
            offset: const Offset(0, 2),
          ),
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Row(
            children: [
              Icon(Icons.trending_up, color: Color(0xFF1E3A8A), size: 20),
              SizedBox(width: 8),
              Text(
                'Analitik Top Produk Terlaris (SQL GROUP BY)',
                style: TextStyle(
                  fontSize: 13,
                  fontWeight: FontWeight.bold,
                  color: Color(0xFF1E3A8A),
                ),
              ),
            ],
          ),
          const SizedBox(height: 10),
          ...List.generate(_topProduk.length, (i) {
            final row = _topProduk[i];
            final nama = (row['nama_produk'] ?? '-').toString();
            final qty = (row['total_qty'] as num?)?.toInt() ?? 0;
            final omzet = (row['total_omzet'] as num?)?.toDouble() ?? 0.0;

            return Padding(
              padding: const EdgeInsets.symmetric(vertical: 4),
              child: Row(
                children: [
                  CircleAvatar(
                    radius: 12,
                    backgroundColor: i == 0
                        ? const Color(0xFF1E3A8A)
                        : Colors.blue.shade50,
                    child: Text(
                      '${i + 1}',
                      style: TextStyle(
                        fontSize: 11,
                        fontWeight: FontWeight.bold,
                        color: i == 0 ? Colors.white : const Color(0xFF1E3A8A),
                      ),
                    ),
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: Text(
                      nama,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(
                        fontSize: 12.5,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                  ),
                  const SizedBox(width: 8),
                  Text(
                    '$qty terjual',
                    style: TextStyle(
                      fontSize: 11.5,
                      color: Colors.grey.shade700,
                      fontWeight: FontWeight.w500,
                    ),
                  ),
                  const SizedBox(width: 10),
                  Text(
                    _currency.format(omzet),
                    style: const TextStyle(
                      fontSize: 12,
                      fontWeight: FontWeight.bold,
                      color: Color(0xFF1E3A8A),
                    ),
                  ),
                ],
              ),
            );
          }),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: Colors.grey.shade50,
      appBar: AppBar(
        title: const Text('Riwayat Transaksi & Analitik'),
        centerTitle: true,
        actions: [
          IconButton(
            icon: const Icon(Icons.table_view),
            tooltip: 'Ekspor Rekap CSV',
            onPressed: _currentListTransaksi.isEmpty
                ? null
                : () {
                    ThermalReceiptHelper.showCsvExportDialog(
                      context,
                      listTransaksi: _currentListTransaksi,
                    );
                  },
          ),
          IconButton(
            icon: const Icon(Icons.refresh),
            tooltip: 'Muat Ulang Riwayat',
            onPressed: _muatRiwayat,
          ),
        ],
      ),
      body: FutureBuilder<List<Transaksi>>(
        future: _transaksiFuture,
        builder: (context, snapshot) {
          if (snapshot.connectionState == ConnectionState.waiting) {
            return const Center(child: CircularProgressIndicator());
          }
          if (snapshot.hasError) {
            return Center(
              child: Text('Terjadi kesalahan: ${snapshot.error}'),
            );
          }

          final listTransaksi = snapshot.data ?? [];
          _currentListTransaksi = listTransaksi;

          if (listTransaksi.isEmpty) {
            return Column(
              children: [
                _buildTopProdukCard(),
                Expanded(
                  child: Center(
                    child: Column(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        Icon(
                          Icons.receipt_long_outlined,
                          size: 64,
                          color: Colors.grey.shade400,
                        ),
                        const SizedBox(height: 12),
                        const Text(
                          'Belum ada riwayat transaksi tersimpan',
                          style: TextStyle(color: Colors.grey, fontSize: 14),
                        ),
                      ],
                    ),
                  ),
                ),
              ],
            );
          }

          final totalOmzet = listTransaksi.fold<double>(
            0.0,
            (sum, item) => sum + item.totalBelanja,
          );

          return Column(
            children: [
              // 1. KARTU RINGKASAN TOTAL OMZET & JUMLAH FAKTUR
              Container(
                width: double.infinity,
                margin: const EdgeInsets.fromLTRB(16, 16, 16, 4),
                padding: const EdgeInsets.all(16),
                decoration: BoxDecoration(
                  gradient: const LinearGradient(
                    colors: [Color(0xFF1E3A8A), Color(0xFF2563EB)],
                  ),
                  borderRadius: BorderRadius.circular(14),
                ),
                child: Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        const Text(
                          'Akumulasi Pendapatan',
                          style: TextStyle(color: Colors.white70, fontSize: 12),
                        ),
                        const SizedBox(height: 4),
                        Text(
                          _currency.format(totalOmzet),
                          style: const TextStyle(
                            color: Colors.white,
                            fontSize: 20,
                            fontWeight: FontWeight.bold,
                          ),
                        ),
                      ],
                    ),
                    Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 10,
                        vertical: 6,
                      ),
                      decoration: BoxDecoration(
                        color: Colors.white24,
                        borderRadius: BorderRadius.circular(8),
                      ),
                      child: Text(
                        '${listTransaksi.length} Faktur',
                        style: const TextStyle(
                          color: Colors.white,
                          fontWeight: FontWeight.bold,
                          fontSize: 12,
                        ),
                      ),
                    ),
                  ],
                ),
              ),

              // 2. KARTU ANALITIK TOP PRODUK TERLARIS
              _buildTopProdukCard(),

              // 3. DAFTAR RIWAYAT TRANSAKSI
              Expanded(
                child: ListView.builder(
                  padding: const EdgeInsets.fromLTRB(16, 8, 16, 20),
                  itemCount: listTransaksi.length,
                  itemBuilder: (context, index) {
                    final trx = listTransaksi[index];
                    return Card(
                      elevation: 1,
                      color: Colors.white,
                      margin: const EdgeInsets.only(bottom: 10),
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(12),
                      ),
                      child: ListTile(
                        contentPadding: const EdgeInsets.symmetric(
                          horizontal: 14,
                          vertical: 8,
                        ),
                        leading: CircleAvatar(
                          backgroundColor:
                              const Color(0xFF1E3A8A).withValues(alpha: 0.1),
                          child: const Icon(
                            Icons.receipt_long,
                            color: Color(0xFF1E3A8A),
                          ),
                        ),
                        title: Text(
                          trx.nomorFaktur,
                          style: const TextStyle(
                            fontWeight: FontWeight.bold,
                            fontSize: 14,
                          ),
                        ),
                        subtitle: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            const SizedBox(height: 2),
                            Text(
                              _formatTanggal(trx.tanggalTransaksi),
                              style: const TextStyle(fontSize: 11),
                            ),
                            Text(
                              'Kasir: ${trx.namaKaryawan ?? "Ahmad Kasir"} • ${trx.metodePembayaran} • ${trx.totalItem} Item',
                              style: const TextStyle(
                                fontSize: 11,
                                color: Colors.grey,
                              ),
                            ),
                          ],
                        ),
                        trailing: Text(
                          _currency.format(trx.totalBelanja),
                          style: const TextStyle(
                            fontWeight: FontWeight.bold,
                            color: Color(0xFF1E3A8A),
                            fontSize: 14,
                          ),
                        ),
                        onTap: () => _tampilkanRincianFaktur(trx),
                      ),
                    );
                  },
                ),
              ),
            ],
          );
        },
      ),
    );
  }

  Future<void> _tampilkanRincianFaktur(Transaksi trx) async {
    final details = await DatabaseHelper.instance.getDetailTransaksi(trx.id!);
    if (!mounted) return;

    showDialog(
      context: context,
      builder: (ctx) => AlertDialog(
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
        title: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              trx.nomorFaktur,
              style: const TextStyle(fontSize: 16, fontWeight: FontWeight.bold),
            ),
            Text(
              _formatTanggal(trx.tanggalTransaksi),
              style: const TextStyle(fontSize: 12, color: Colors.grey),
            ),
          ],
        ),
        content: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                'Kasir: ${trx.namaKaryawan ?? "Ahmad Kasir"}',
                style: const TextStyle(fontSize: 12),
              ),
              Text(
                'Pelanggan: ${trx.namaPelanggan ?? "Pelanggan Umum"}',
                style: const TextStyle(fontSize: 12),
              ),
              Text(
                'Metode Bayar: ${trx.metodePembayaran}',
                style: const TextStyle(fontSize: 12),
              ),
              const Divider(height: 16),
              const Text(
                'Rincian Barang:',
                style: TextStyle(fontWeight: FontWeight.bold, fontSize: 13),
              ),
              const SizedBox(height: 6),
              ...details.map(
                (d) => Padding(
                  padding: const EdgeInsets.symmetric(vertical: 3),
                  child: Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      Expanded(
                        child: Text(
                          '${d.namaProduk} (${d.jumlahQty}x)',
                          style: const TextStyle(fontSize: 12),
                        ),
                      ),
                      Text(
                        _currency.format(d.subtotal),
                        style: const TextStyle(
                          fontSize: 12,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                    ],
                  ),
                ),
              ),
              const Divider(height: 16),
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  const Text(
                    'Total Belanja:',
                    style: TextStyle(fontWeight: FontWeight.bold),
                  ),
                  Text(
                    _currency.format(trx.totalBelanja),
                    style: const TextStyle(
                      fontWeight: FontWeight.bold,
                      color: Color(0xFF1E3A8A),
                    ),
                  ),
                ],
              ),
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  const Text('Nominal Bayar:', style: TextStyle(fontSize: 12)),
                  Text(
                    _currency.format(trx.nominalBayar),
                    style: const TextStyle(fontSize: 12),
                  ),
                ],
              ),
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  const Text('Kembalian:', style: TextStyle(fontSize: 12)),
                  Text(
                    _currency.format(trx.nominalKembali),
                    style: const TextStyle(
                      fontSize: 12,
                      color: Colors.green,
                      fontWeight: FontWeight.bold,
                    ),
                  ),
                ],
              ),
            ],
          ),
        ),
        actions: [
          OutlinedButton.icon(
            icon: const Icon(Icons.print_outlined, size: 16),
            label: const Text(
              'Struk Thermal 58mm',
              style: TextStyle(fontSize: 12),
            ),
            style: OutlinedButton.styleFrom(
              foregroundColor: const Color(0xFF1E3A8A),
              side: const BorderSide(color: Color(0xFF1E3A8A)),
            ),
            onPressed: () {
              ThermalReceiptHelper.showThermalPreviewDialog(
                context,
                transaksi: trx,
                details: details,
              );
            },
          ),
          TextButton(
            onPressed: () => Navigator.pop(ctx),
            child: const Text('Tutup'),
          ),
        ],
      ),
    );
  }
}