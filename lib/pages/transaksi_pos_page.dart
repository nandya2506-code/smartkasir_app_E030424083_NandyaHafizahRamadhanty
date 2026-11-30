import 'package:flutter/material.dart';
import 'package:intl/intl.dart';

import '../helpers/database_helper.dart';
import '../models/cart_item.dart';
import '../models/karyawan.dart';
import '../models/pelanggan.dart';
import '../models/produk.dart';
import '../models/transaksi.dart';

class TransaksiPosPage extends StatefulWidget {
  final Karyawan? karyawanAktif;

  const TransaksiPosPage({super.key, this.karyawanAktif});

  @override
  State<TransaksiPosPage> createState() => _TransaksiPosPageState();
}

class _TransaksiPosPageState extends State<TransaksiPosPage> {
  final NumberFormat _rupiah = NumberFormat.currency(
    locale: 'id_ID',
    symbol: 'Rp ',
    decimalDigits: 0,
  );

  final TextEditingController _searchController = TextEditingController();
  final TextEditingController _bayarController = TextEditingController();

  List<Produk> _semuaProduk = [];
  List<Produk> _produkTampil = [];
  List<Pelanggan> _daftarPelanggan = [];
  List<Karyawan> _daftarKaryawan = [];
  final List<CartItem> _keranjang = [];

  String _kategoriTerpilih = 'Semua';
  Pelanggan? _pelangganTerpilih;
  Karyawan? _karyawanTerpilih;
  String _metodePembayaran = 'TUNAI';
  bool _isLoading = true;
  bool _isMenyimpan = false;

  @override
  void initState() {
    super.initState();
    _karyawanTerpilih = widget.karyawanAktif;
    _muatDataAwal();
  }

  @override
  void dispose() {
    _searchController.dispose();
    _bayarController.dispose();
    super.dispose();
  }

  Future<void> _muatDataAwal() async {
    setState(() => _isLoading = true);
    try {
      final produkList = await DatabaseHelper.instance.getAllProduk();
      final pelangganList = await DatabaseHelper.instance.getAllPelanggan();
      final karyawanList = await DatabaseHelper.instance.getAllKaryawan();

      Pelanggan? pelangganCocok;
      if (_pelangganTerpilih != null) {
        for (final p in pelangganList) {
          if (p.id != null && p.id == _pelangganTerpilih!.id) {
            pelangganCocok = p;
            break;
          }
        }
      }

      Karyawan? karyawanCocok;
      final targetKaryawanId = _karyawanTerpilih?.id ?? widget.karyawanAktif?.id;
      if (targetKaryawanId != null) {
        for (final k in karyawanList) {
          if (k.id == targetKaryawanId) {
            karyawanCocok = k;
            break;
          }
        }
      }
      karyawanCocok ??= karyawanList.isNotEmpty ? karyawanList.first : null;

      if (!mounted) return;
      setState(() {
        _semuaProduk = produkList;
        _daftarPelanggan = pelangganList;
        _daftarKaryawan = karyawanList;
        _pelangganTerpilih = pelangganCocok;
        _karyawanTerpilih = karyawanCocok;
        _isLoading = false;
      });
      _saringProduk();
    } catch (e) {
      if (!mounted) return;
      setState(() => _isLoading = false);
      _tampilkanPesan('Gagal memuat data POS: $e', isError: true);
    }
  }

  void _saringProduk() {
    final query = _searchController.text.trim().toLowerCase();
    setState(() {
      _produkTampil = _semuaProduk.where((item) {
        final cocokKategori =
            _kategoriTerpilih == 'Semua' || item.kategori == _kategoriTerpilih;
        final cocokCari =
            query.isEmpty ||
            item.nama.toLowerCase().contains(query) ||
            item.kodeProduk.toLowerCase().contains(query);
        return cocokKategori && cocokCari;
      }).toList();
    });
  }

  double _hargaSetelahDiskon(Produk produk) {
    final diskon = produk.diskonPersen.clamp(0, 100);
    return produk.hargaJual * (1 - (diskon / 100.0));
  }

  int _jumlahDiKeranjang(int? produkId) {
    if (produkId == null) return 0;
    for (final item in _keranjang) {
      if (item.produk.id == produkId) {
        return item.kuantiti;
      }
    }
    return 0;
  }

  void _tambahKeKeranjang(Produk produk) {
    final idProduk = produk.id;
    if (idProduk == null) return;

    final jumlahSaatIni = _jumlahDiKeranjang(idProduk);
    if (produk.stok <= 0 || jumlahSaatIni >= produk.stok) {
      _tampilkanPesan(
        'Stok "${produk.nama}" tidak mencukupi (tersisa ${produk.stok}).',
        isError: true,
      );
      return;
    }

    final hargaSatuan = _hargaSetelahDiskon(produk);
    setState(() {
      final index = _keranjang.indexWhere((c) => c.produk.id == idProduk);
      if (index >= 0) {
        final item = _keranjang[index];
        _keranjang[index] = CartItem(
          produk: produk,
          kuantiti: item.kuantiti + 1,
          hargaSatuan: item.hargaSatuan,
        );
      } else {
        _keranjang.add(
          CartItem(produk: produk, kuantiti: 1, hargaSatuan: hargaSatuan),
        );
      }
      if (_metodePembayaran != 'TUNAI') {
        _bayarController.text = _totalBelanja.round().toString();
      }
    });
  }

  void _ubahJumlahItem(int index, int delta) {
    if (index < 0 || index >= _keranjang.length) return;
    final item = _keranjang[index];
    final jumlahBaru = item.kuantiti + delta;

    if (jumlahBaru <= 0) {
      setState(() {
        _keranjang.removeAt(index);
      });
      return;
    }

    if (jumlahBaru > item.produk.stok) {
      _tampilkanPesan(
        'Maksimal jumlah "${item.produk.nama}" adalah ${item.produk.stok}.',
        isError: true,
      );
      return;
    }

    setState(() {
      _keranjang[index] = CartItem(
        produk: item.produk,
        kuantiti: jumlahBaru,
        hargaSatuan: item.hargaSatuan,
      );
      if (_metodePembayaran != 'TUNAI') {
        _bayarController.text = _totalBelanja.round().toString();
      }
    });
  }

  int get _totalItem {
    return _keranjang.fold(0, (sum, item) => sum + item.kuantiti);
  }

  double get _totalBelanja {
    return _keranjang.fold(0.0, (sum, item) => sum + item.subtotal);
  }

  double get _nominalBayar {
    final bersih = _bayarController.text.replaceAll(RegExp(r'[^0-9.]'), '');
    return double.tryParse(bersih) ?? 0.0;
  }

  double get _nominalKembali {
    final selisih = _nominalBayar - _totalBelanja;
    return selisih < 0 ? 0.0 : selisih;
  }

  void _pilihUangPas(double nominal) {
    setState(() {
      _bayarController.text = nominal.round().toString();
    });
  }

  Future<void> _prosesSimpanTransaksi() async {
    if (_keranjang.isEmpty) {
      _tampilkanPesan('Keranjang belanja masih kosong.', isError: true);
      return;
    }

    final idKaryawan = _karyawanTerpilih?.id;
    if (idKaryawan == null) {
      _tampilkanPesan('Data karyawan kasir belum tersedia.', isError: true);
      return;
    }

    final bayar = _nominalBayar;
    if (bayar < _totalBelanja) {
      _tampilkanPesan(
        'Nominal bayar masih kurang dari total belanja (${_rupiah.format(_totalBelanja)}).',
        isError: true,
      );
      return;
    }

    setState(() => _isMenyimpan = true);
    try {
      final nomorFaktur = await DatabaseHelper.instance.generateNomorFaktur();
      final sekarang = DateTime.now().toIso8601String();
      final kembali = bayar - _totalBelanja;

      final transaksiBaru = Transaksi(
        nomorFaktur: nomorFaktur,
        tanggalTransaksi: sekarang,
        idKaryawan: idKaryawan,
        idPelanggan: _pelangganTerpilih?.id,
        totalItem: _totalItem,
        totalBelanja: _totalBelanja,
        nominalBayar: bayar,
        nominalKembali: kembali,
        metodePembayaran: _metodePembayaran,
        statusTransaksi: 'SELESAI',
      );

      final detailList = _keranjang.map((item) {
        return DetailTransaksi(
          idTransaksi: 0,
          idProduk: item.produk.id ?? 0,
          namaProduk: item.produk.nama,
          hargaSatuan: item.hargaSatuan,
          jumlahQty: item.kuantiti,
          subtotal: item.subtotal,
        );
      }).toList();

      await DatabaseHelper.instance.simpanTransaksi(transaksiBaru, detailList);

      if (!mounted) return;
      setState(() {
        _keranjang.clear();
        _bayarController.clear();
        _pelangganTerpilih = null;
        _isMenyimpan = false;
      });

      await _muatDataAwal();
      if (!mounted) return;

      _tampilkanPesan(
        'Transaksi $nomorFaktur berhasil disimpan! Kembalian: ${_rupiah.format(kembali)}',
      );
    } catch (e) {
      if (!mounted) return;
      setState(() => _isMenyimpan = false);
      _tampilkanPesan('Gagal menyimpan transaksi: $e', isError: true);
    }
  }

  void _tampilkanPesan(String pesan, {bool isError = false}) {
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(pesan),
        backgroundColor: isError ? Colors.red.shade700 : Colors.green.shade700,
        behavior: SnackBarBehavior.floating,
      ),
    );
  }

  List<String> get _daftarKategori {
    final setKategori = <String>{'Semua'};
    for (final p in _semuaProduk) {
      if (p.kategori.trim().isNotEmpty) {
        setKategori.add(p.kategori.trim());
      }
    }
    return setKategori.toList();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('Kasir / POS Smart Kasir'),
        actions: [
          IconButton(
            onPressed: _muatDataAwal,
            tooltip: 'Muat Ulang Data',
            icon: const Icon(Icons.refresh),
          ),
        ],
      ),
      body: _isLoading
          ? const Center(child: CircularProgressIndicator())
          : LayoutBuilder(
              builder: (context, constraints) {
                final isWide = constraints.maxWidth >= 820;
                if (isWide) {
                  return Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Expanded(flex: 6, child: _buildPanelProduk()),
                      const VerticalDivider(width: 1),
                      Expanded(flex: 4, child: _buildPanelKeranjang()),
                    ],
                  );
                }

                return Column(
                  children: [
                    Expanded(flex: 5, child: _buildPanelProduk()),
                    const Divider(height: 1),
                    Expanded(flex: 6, child: _buildPanelKeranjang()),
                  ],
                );
              },
            ),
    );
  }

  Widget _buildPanelProduk() {
    return Column(
      children: [
        Padding(
          padding: const EdgeInsets.all(12),
          child: TextField(
            controller: _searchController,
            onChanged: (_) => _saringProduk(),
            decoration: InputDecoration(
              hintText: 'Cari nama atau kode produk...',
              prefixIcon: const Icon(Icons.search),
              suffixIcon: _searchController.text.isEmpty
                  ? null
                  : IconButton(
                      icon: const Icon(Icons.clear),
                      onPressed: () {
                        _searchController.clear();
                        _saringProduk();
                      },
                    ),
              border: OutlineInputBorder(
                borderRadius: BorderRadius.circular(10),
              ),
              isDense: true,
            ),
          ),
        ),
        SizedBox(
          height: 40,
          child: ListView.separated(
            padding: const EdgeInsets.symmetric(horizontal: 12),
            scrollDirection: Axis.horizontal,
            itemCount: _daftarKategori.length,
            separatorBuilder: (_, _) => const SizedBox(width: 8),
            itemBuilder: (context, index) {
              final kategori = _daftarKategori[index];
              final terpilih = kategori == _kategoriTerpilih;
              return ChoiceChip(
                label: Text(kategori),
                selected: terpilih,
                onSelected: (_) {
                  setState(() => _kategoriTerpilih = kategori);
                  _saringProduk();
                },
              );
            },
          ),
        ),
        const SizedBox(height: 8),
        Expanded(
          child: _produkTampil.isEmpty
              ? const Center(child: Text('Produk tidak ditemukan.'))
              : ListView.separated(
                  padding: const EdgeInsets.all(12),
                  itemCount: _produkTampil.length,
                  separatorBuilder: (_, _) => const SizedBox(height: 8),
                  itemBuilder: (context, index) {
                    final produk = _produkTampil[index];
                    final hargaNet = _hargaSetelahDiskon(produk);
                    final stokHabis = produk.stok <= 0;
                    final qtyKeranjang = _jumlahDiKeranjang(produk.id);

                    return Card(
                      elevation: 1,
                      child: ListTile(
                        title: Text(
                          produk.nama,
                          style: const TextStyle(fontWeight: FontWeight.w600),
                        ),
                        subtitle: Text(
                          '${produk.kategori} • Stok: ${produk.stok}'
                          '${produk.diskonPersen > 0 ? ' • Diskon ${produk.diskonPersen}%' : ''}'
                          '${qtyKeranjang > 0 ? ' • Di keranjang: $qtyKeranjang' : ''}',
                        ),
                        trailing: Column(
                          mainAxisAlignment: MainAxisAlignment.center,
                          crossAxisAlignment: CrossAxisAlignment.end,
                          children: [
                            Text(
                              _rupiah.format(hargaNet),
                              style: const TextStyle(
                                fontWeight: FontWeight.bold,
                              ),
                            ),
                            const SizedBox(height: 2),
                            Text(
                              stokHabis ? 'Habis' : '+ Tambah',
                              style: TextStyle(
                                fontSize: 12,
                                color: stokHabis ? Colors.red : Colors.teal,
                              ),
                            ),
                          ],
                        ),
                        onTap: stokHabis
                            ? null
                            : () => _tambahKeKeranjang(produk),
                      ),
                    );
                  },
                ),
        ),
      ],
    );
  }

  Widget _buildPanelKeranjang() {
    return Container(
      padding: const EdgeInsets.all(12),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              Expanded(
                child: DropdownButtonFormField<Pelanggan?>(
                  value: _pelangganTerpilih,
                  decoration: const InputDecoration(
                    labelText: 'Pelanggan (Opsional)',
                    border: OutlineInputBorder(),
                    isDense: true,
                  ),
                  items: [
                    const DropdownMenuItem<Pelanggan?>(
                      value: null,
                      child: Text('Pelanggan Umum'),
                    ),
                    ..._daftarPelanggan.map(
                      (p) => DropdownMenuItem<Pelanggan?>(
                        value: p,
                        child: Text(
                          '${p.namaPelanggan} (${p.kodePelanggan})',
                          overflow: TextOverflow.ellipsis,
                        ),
                      ),
                    ),
                  ],
                  onChanged: (val) => setState(() => _pelangganTerpilih = val),
                ),
              ),
              const SizedBox(width: 8),
              Expanded(
                child: DropdownButtonFormField<Karyawan>(
                  value: _karyawanTerpilih,
                  decoration: const InputDecoration(
                    labelText: 'Kasir',
                    border: OutlineInputBorder(),
                    isDense: true,
                  ),
                  items: _daftarKaryawan
                      .map(
                        (k) => DropdownMenuItem<Karyawan>(
                          value: k,
                          child: Text(
                            k.namaKaryawan,
                            overflow: TextOverflow.ellipsis,
                          ),
                        ),
                      )
                      .toList(),
                  onChanged: (val) => setState(() => _karyawanTerpilih = val),
                ),
              ),
            ],
          ),
          const SizedBox(height: 10),
          Text(
            'Keranjang ($_totalItem item)',
            style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 15),
          ),
          const SizedBox(height: 6),
          Expanded(
            child: _keranjang.isEmpty
                ? const Center(
                    child: Text(
                      'Belum ada item di keranjang.\nKlik produk untuk menambahkan.',
                    ),
                  )
                : ListView.builder(
                    itemCount: _keranjang.length,
                    itemBuilder: (context, index) {
                      final item = _keranjang[index];
                      return Card(
                        margin: const EdgeInsets.only(bottom: 6),
                        child: Padding(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 10,
                            vertical: 6,
                          ),
                          child: Row(
                            children: [
                              Expanded(
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    Text(
                                      item.produk.nama,
                                      style: const TextStyle(
                                        fontWeight: FontWeight.w600,
                                      ),
                                    ),
                                    Text(
                                      '${_rupiah.format(item.hargaSatuan)} x ${item.kuantiti} = ${_rupiah.format(item.subtotal)}',
                                      style: const TextStyle(fontSize: 12),
                                    ),
                                  ],
                                ),
                              ),
                              IconButton(
                                icon: const Icon(Icons.remove_circle_outline),
                                onPressed: () => _ubahJumlahItem(index, -1),
                              ),
                              Text(
                                '${item.kuantiti}',
                                style: const TextStyle(
                                  fontWeight: FontWeight.bold,
                                ),
                              ),
                              IconButton(
                                icon: const Icon(Icons.add_circle_outline),
                                onPressed: () => _ubahJumlahItem(index, 1),
                              ),
                            ],
                          ),
                        ),
                      );
                    },
                  ),
          ),
          const Divider(),
          Row(
            children: [
              const Text('Metode: '),
              const SizedBox(width: 8),
              DropdownButton<String>(
                value: _metodePembayaran,
                items: const [
                  DropdownMenuItem(value: 'TUNAI', child: Text('TUNAI')),
                  DropdownMenuItem(value: 'QRIS', child: Text('QRIS')),
                  DropdownMenuItem(value: 'TRANSFER', child: Text('TRANSFER')),
                ],
                onChanged: (val) {
                  if (val == null) return;
                  setState(() {
                    _metodePembayaran = val;
                    if (val != 'TUNAI') {
                      _bayarController.text = _totalBelanja.round().toString();
                    }
                  });
                },
              ),
              const Spacer(),
              Text(
                'Total: ${_rupiah.format(_totalBelanja)}',
                style: const TextStyle(
                  fontWeight: FontWeight.bold,
                  fontSize: 16,
                ),
              ),
            ],
          ),
          const SizedBox(height: 8),
          TextField(
            controller: _bayarController,
            keyboardType: TextInputType.number,
            onChanged: (_) => setState(() {}),
            decoration: const InputDecoration(
              labelText: 'Nominal Bayar (Rp)',
              border: OutlineInputBorder(),
              isDense: true,
            ),
          ),
          const SizedBox(height: 6),
          Wrap(
            spacing: 6,
            runSpacing: 4,
            children: [
              ActionChip(
                label: const Text('Uang Pas'),
                onPressed: () => _pilihUangPas(_totalBelanja),
              ),
              ActionChip(
                label: const Text('Rp 20.000'),
                onPressed: () => _pilihUangPas(20000),
              ),
              ActionChip(
                label: const Text('Rp 50.000'),
                onPressed: () => _pilihUangPas(50000),
              ),
              ActionChip(
                label: const Text('Rp 100.000'),
                onPressed: () => _pilihUangPas(100000),
              ),
            ],
          ),
          const SizedBox(height: 8),
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              const Text('Kembalian:'),
              Text(
                _rupiah.format(_nominalKembali),
                style: const TextStyle(
                  fontWeight: FontWeight.bold,
                  fontSize: 15,
                  color: Colors.teal,
                ),
              ),
            ],
          ),
          const SizedBox(height: 10),
          FilledButton.icon(
            onPressed: _isMenyimpan ? null : _prosesSimpanTransaksi,
            icon: _isMenyimpan
                ? const SizedBox(
                    width: 18,
                    height: 18,
                    child: CircularProgressIndicator(strokeWidth: 2),
                  )
                : const Icon(Icons.check_circle_outline),
            label: Text(_isMenyimpan ? 'Menyimpan...' : 'Simpan Transaksi'),
          ),
        ],
      ),
    );
  }
}