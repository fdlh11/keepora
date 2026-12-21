import 'dart:async';

import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';

import '../services/asset_service.dart';
import '../utils/animated_category_switcher.dart';
import '../utils/maintenance_types.dart';
import '../utils/sliding_category_pills.dart';
import 'edit_riwayat_screen.dart';

class RiwayatScreen extends StatefulWidget {
  const RiwayatScreen({super.key});

  @override
  State<RiwayatScreen> createState() => _RiwayatScreenState();
}

class _RiwayatScreenState extends State<RiwayatScreen> {
  final AssetService _assetService = AssetService();
  late Stream<List<QueryDocumentSnapshot>> _historyStream;
  StreamSubscription<User?>? _userSub;
  String? _lastUserEmail;

  late DateTime _selectedMonthYear;
  String _selectedFilter = 'Semua';

  final List<String> _filters = const [
    'Semua',
    'Perawatan',
    'Perbaikan',
    'Pembersihan',
    'Penggantian Komponen',
    'Pengecekan Rutin',
  ];

  static const List<String> _bulanLengkap = [
    '',
    'Januari',
    'Februari',
    'Maret',
    'April',
    'Mei',
    'Juni',
    'Juli',
    'Agustus',
    'September',
    'Oktober',
    'November',
    'Desember',
  ];

  static const List<String> _bulanSingkat = [
    '',
    'Jan',
    'Feb',
    'Mar',
    'Apr',
    'Mei',
    'Jun',
    'Jul',
    'Agu',
    'Sep',
    'Okt',
    'Nov',
    'Des',
  ];

  @override
  void initState() {
    super.initState();
    final now = DateTime.now();
    _selectedMonthYear = DateTime(now.year, now.month);
    _lastUserEmail = FirebaseAuth.instance.currentUser?.email;
    _historyStream = _assetService.getAllMaintenanceHistoryStream();

    _userSub = FirebaseAuth.instance.userChanges().listen((user) {
      if (!mounted || user == null) return;
      if (user.email != _lastUserEmail) {
        _lastUserEmail = user.email;
        setState(() {
          _historyStream = _assetService.getAllMaintenanceHistoryStream();
        });
      }
    });
  }

  @override
  void dispose() {
    _userSub?.cancel();
    super.dispose();
  }

  List<DateTime> _generateMonthOptions(List<QueryDocumentSnapshot> docs) {
    final Set<String> keys = {};
    final List<DateTime> result = [];

    void addMonth(DateTime dt) {
      final key = '${dt.year}-${dt.month}';
      if (keys.add(key)) {
        result.add(DateTime(dt.year, dt.month));
      }
    }

    final now = DateTime.now();
    for (int i = 0; i < 12; i++) {
      addMonth(DateTime(now.year, now.month - i));
    }

    for (final doc in docs) {
      final data = doc.data() as Map<String, dynamic>? ?? {};
      final dt = _extractDate(data);
      addMonth(dt);
    }

    result.sort((a, b) => a.compareTo(b));
    return result;
  }

  DateTime _extractDate(Map<String, dynamic> data) {
    final completedTs = data['completedAt'] as Timestamp?;
    if (completedTs != null) return completedTs.toDate();

    final createdTs = data['createdAt'] as Timestamp?;
    if (createdTs != null) return createdTs.toDate();

    return DateTime.now();
  }

  int _parseCostToInt(dynamic rawCost) {
    if (rawCost == null) return 0;
    if (rawCost is num) return rawCost.round();
    final digits = rawCost.toString().replaceAll(RegExp(r'[^0-9]'), '');
    return int.tryParse(digits) ?? 0;
  }

  String _formatRupiah(int amount) {
    final str = amount.toString();
    final buffer = StringBuffer();
    for (int i = 0; i < str.length; i++) {
      final posFromEnd = str.length - i;
      if (i > 0 && posFromEnd % 3 == 0) buffer.write('.');
      buffer.write(str[i]);
    }
    return 'Rp $buffer';
  }

  String _formatBadgeDateTime(DateTime dt) {
    final jam = dt.hour.toString().padLeft(2, '0');
    final menit = dt.minute.toString().padLeft(2, '0');
    return '${dt.day} ${_bulanSingkat[dt.month]} ${dt.year} / $jam.$menit WIB';
  }

  String _formatBulanTahun(DateTime dt) {
    return '${_bulanLengkap[dt.month]} ${dt.year}';
  }

  List<String> _parseCategories(Map<String, dynamic> data) {
    final rawCategories = MaintenanceTypes.parse(data);
    final categoryOrder =
        _filters.where((option) => option != 'Semua').toList();
    final normalized = rawCategories.map((raw) {
      for (final option in categoryOrder) {
        if (option.toLowerCase() == raw.toLowerCase()) {
          return option;
        }
      }
      return raw;
    }).toList();

    normalized.sort((a, b) {
      final indexA = categoryOrder.indexOf(a);
      final indexB = categoryOrder.indexOf(b);
      if (indexA == -1 && indexB == -1) return 0;
      if (indexA == -1) return 1;
      if (indexB == -1) return -1;
      return indexA.compareTo(indexB);
    });
    return normalized;
  }

  void _bukaHalamanEdit(
    String assetId,
    String historyId,
    Map<String, dynamic> data,
  ) {
    Navigator.push(
      context,
      MaterialPageRoute(
        builder: (_) => EditRiwayatScreen(
          assetId: assetId,
          historyId: historyId,
          data: data,
          assetService: _assetService,
        ),
      ),
    );
  }

  Widget _buildHistoryCard(
    QueryDocumentSnapshot doc, {
    required Color cardColor,
    required Color borderColor,
    required bool isDark,
    required Color primaryBlue,
    required Color textPrimary,
    required Color textSecondary,
    required Color accentBlue,
  }) {
    final data = doc.data() as Map<String, dynamic>? ?? {};

    final String assetId =
        (data['assetId'] ?? doc.reference.parent.parent?.id ?? '').toString();
    final String assetName = (data['assetName'] ?? 'Barang').toString();
    final String rawTitle = (data['title'] ?? '').toString().trim();
    final String detail =
        (data['detail'] ?? data['notes'] ?? '').toString().trim();
    final String displayTitle = rawTitle.isNotEmpty
        ? rawTitle
        : (detail.isNotEmpty ? detail : 'Perawatan $assetName');
    final List<String> categoryLabels = _parseCategories(data);
    final DateTime completedDate = _extractDate(data);
    final int costValue = _parseCostToInt(data['cost']);

    return Container(
      padding: const EdgeInsets.fromLTRB(14, 12, 14, 14),
      decoration: BoxDecoration(
        color: cardColor,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(
          color: borderColor,
        ),
        boxShadow: [
          if (!isDark)
            BoxShadow(
              color: Colors.black.withValues(alpha: 0.03),
              blurRadius: 8,
              offset: const Offset(0, 2),
            ),
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Container(
                padding: const EdgeInsets.symmetric(
                  horizontal: 12,
                  vertical: 5,
                ),
                decoration: BoxDecoration(
                  color: primaryBlue,
                  borderRadius: BorderRadius.circular(20),
                ),
                child: Text(
                  _formatBadgeDateTime(completedDate),
                  style: const TextStyle(
                    fontSize: 11.5,
                    fontWeight: FontWeight.w600,
                    color: Colors.white,
                  ),
                ),
              ),
              InkWell(
                onTap: assetId.isEmpty
                    ? null
                    : () => _bukaHalamanEdit(
                          assetId,
                          doc.id,
                          data,
                        ),
                borderRadius: BorderRadius.circular(8),
                child: Padding(
                  padding: const EdgeInsets.all(4),
                  child: Icon(
                    Icons.edit_outlined,
                    size: 24,
                    color: textPrimary,
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 10),
          Row(
            crossAxisAlignment: CrossAxisAlignment.center,
            children: [
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      displayTitle,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: GoogleFonts.montserrat(
                        fontSize: 15,
                        fontWeight: FontWeight.bold,
                        color: textPrimary,
                      ),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      assetName,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        fontSize: 12.5,
                        color: textSecondary,
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(width: 12),
              RichText(
                text: TextSpan(
                  children: [
                    TextSpan(
                      text: 'Biaya ',
                      style: TextStyle(
                        fontSize: 12,
                        fontWeight: FontWeight.w500,
                        color: textSecondary,
                      ),
                    ),
                    TextSpan(
                      text: _formatRupiah(costValue),
                      style: GoogleFonts.montserrat(
                        fontSize: 14.5,
                        fontWeight: FontWeight.bold,
                        color: textPrimary,
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
          const SizedBox(height: 10),
          Wrap(
            spacing: 6,
            runSpacing: 6,
            children: categoryLabels.map((category) {
              return Container(
                padding: const EdgeInsets.symmetric(
                  horizontal: 12,
                  vertical: 4,
                ),
                decoration: BoxDecoration(
                  color: isDark
                      ? const Color(0xFF172554)
                      : const Color(0xFFDBEAFE),
                  borderRadius: BorderRadius.circular(20),
                ),
                child: Text(
                  category,
                  style: TextStyle(
                    fontSize: 11.5,
                    fontWeight: FontWeight.w600,
                    color: accentBlue,
                  ),
                ),
              );
            }).toList(),
          ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final isDark = theme.brightness == Brightness.dark;
    const primaryBlue = Color(0xFF004AAD);

    final bgColor = theme.scaffoldBackgroundColor;
    final cardColor = isDark ? theme.colorScheme.surface : Colors.white;
    final textPrimary = isDark ? Colors.white : Colors.black;
    final textSecondary = isDark ? Colors.grey.shade400 : Colors.grey.shade600;
    final borderColor = isDark ? Colors.grey.shade800 : Colors.grey.shade300;
    final chipBorderUnselected =
        isDark ? Colors.grey.shade700 : Colors.grey.shade400;
    final accentBlue = isDark ? const Color(0xFF60A5FA) : primaryBlue;

    return Scaffold(
      backgroundColor: bgColor,
      // AppBar Riwayat
      appBar: AppBar(
        backgroundColor: bgColor,
        elevation: 0,
        scrolledUnderElevation: 0,
        centerTitle: true,
        automaticallyImplyLeading: false,
        title: Text(
          'Riwayat Biaya & Perawatan',
          style: GoogleFonts.montserrat(
            fontSize: 18,
            fontWeight: FontWeight.bold,
            color: textPrimary,
          ),
        ),
      ),
      body: StreamBuilder<List<QueryDocumentSnapshot>>(
        stream: _historyStream,
        builder: (context, snapshot) {
          if (snapshot.connectionState == ConnectionState.waiting &&
              !snapshot.hasData) {
            return const Center(
              child: CircularProgressIndicator(color: primaryBlue),
            );
          }

          if (snapshot.hasError) {
            return Center(
              child: Padding(
                padding: const EdgeInsets.all(24),
                child: Text(
                  'Gagal memuat riwayat: ${snapshot.error}',
                  textAlign: TextAlign.center,
                  style: const TextStyle(color: Colors.redAccent),
                ),
              ),
            );
          }

          final List<QueryDocumentSnapshot> allDocs =
              List<QueryDocumentSnapshot>.from(snapshot.data ?? [])
                ..sort((a, b) {
                  final dataA = a.data() as Map<String, dynamic>? ?? {};
                  final dataB = b.data() as Map<String, dynamic>? ?? {};
                  return _extractDate(dataB).compareTo(_extractDate(dataA));
                });

          final monthOptions = _generateMonthOptions(allDocs);
          if (!monthOptions.any(
            (m) =>
                m.year == _selectedMonthYear.year &&
                m.month == _selectedMonthYear.month,
          )) {
            _selectedMonthYear = monthOptions.last;
          }

          final monthlyDocs = allDocs.where((doc) {
            final data = doc.data() as Map<String, dynamic>? ?? {};
            final dt = _extractDate(data);
            return dt.year == _selectedMonthYear.year &&
                dt.month == _selectedMonthYear.month;
          }).toList();

          int totalMonthlySpend = 0;
          for (final doc in monthlyDocs) {
            final data = doc.data() as Map<String, dynamic>? ?? {};
            totalMonthlySpend += _parseCostToInt(data['cost']);
          }

          final filteredDocs = monthlyDocs.where((doc) {
            if (_selectedFilter == 'Semua') return true;
            final data = doc.data() as Map<String, dynamic>? ?? {};
            final categories = _parseCategories(data);
            return categories.any(
              (category) =>
                  category.toLowerCase() == _selectedFilter.toLowerCase(),
            );
          }).toList();

          final selectedMonthLabel = _formatBulanTahun(_selectedMonthYear);

          return CustomScrollView(
            physics: const BouncingScrollPhysics(
              parent: AlwaysScrollableScrollPhysics(),
            ),
            slivers: [
              // Kartu Biru Ringkasan Pengeluaran
              SliverToBoxAdapter(
                child: Padding(
                  padding: const EdgeInsets.fromLTRB(16, 6, 16, 18),
                  child: Container(
                    width: double.infinity,
                    padding: const EdgeInsets.fromLTRB(18, 16, 16, 22),
                    decoration: BoxDecoration(
                      color: primaryBlue,
                      borderRadius: BorderRadius.circular(18),
                      boxShadow: [
                        BoxShadow(
                          color:
                              primaryBlue.withValues(alpha: isDark ? 0.35 : 0.22),
                          blurRadius: 12,
                          offset: const Offset(0, 4),
                        ),
                      ],
                    ),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Row(
                          children: [
                            const Expanded(
                              child: Text(
                                'Total Pengeluaran bulan ini',
                                style: TextStyle(
                                  fontSize: 12.5,
                                  color: Colors.white,
                                  fontWeight: FontWeight.w500,
                                ),
                              ),
                            ),
                            // Dropdown Bulan Riwayat
                            DropdownButtonHideUnderline(
                              child: DropdownButton<DateTime>(
                                value: monthOptions.firstWhere(
                                  (m) =>
                                      m.year == _selectedMonthYear.year &&
                                      m.month == _selectedMonthYear.month,
                                ),
                                menuMaxHeight: 380,
                                itemHeight: 48,
                                borderRadius: BorderRadius.circular(14),
                                dropdownColor: primaryBlue,
                                icon: const Icon(
                                  Icons.keyboard_arrow_down_rounded,
                                  color: Colors.white,
                                  size: 20,
                                ),
                                isDense: true,
                                style: const TextStyle(
                                  fontSize: 12.5,
                                  fontWeight: FontWeight.w600,
                                  color: Colors.white,
                                ),
                                items: monthOptions.map((monthDate) {
                                  return DropdownMenuItem<DateTime>(
                                    value: monthDate,
                                    child: Text(
                                      _formatBulanTahun(monthDate),
                                      style: const TextStyle(
                                        fontSize: 12.5,
                                        fontWeight: FontWeight.w600,
                                        color: Colors.white,
                                      ),
                                    ),
                                  );
                                }).toList(),
                                onChanged: (val) {
                                  if (val != null) {
                                    setState(() => _selectedMonthYear = val);
                                  }
                                },
                              ),
                            ),
                          ],
                        ),
                        const SizedBox(height: 12),
                        Text(
                          _formatRupiah(totalMonthlySpend),
                          style: GoogleFonts.montserrat(
                            fontSize: 28,
                            fontWeight: FontWeight.bold,
                            color: Colors.white,
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              ),

              // Judul Section & Sliding Pill Indicator Filter Chips
              SliverToBoxAdapter(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Padding(
                      padding: const EdgeInsets.symmetric(horizontal: 16),
                      child: Text(
                        'Riwayat Perbaikan/Perawatan Terakhir',
                        style: GoogleFonts.montserrat(
                          fontSize: 14.5,
                          fontWeight: FontWeight.bold,
                          color: textPrimary,
                        ),
                      ),
                    ),
                    const SizedBox(height: 10),
                    SlidingCategoryPills(
                      items: _filters,
                      selectedItem: _selectedFilter,
                      onSelected: (filter) {
                        setState(() => _selectedFilter = filter);
                      },
                      padding: const EdgeInsets.symmetric(horizontal: 16),
                      height: 36,
                      spacing: 8,
                      horizontalItemPadding: 14,
                      activeColor: primaryBlue,
                      inactiveColor: cardColor,
                      activeTextColor: Colors.white,
                      inactiveTextColor: textPrimary,
                      borderColor: chipBorderUnselected,
                    ),
                    const SizedBox(height: 12),
                  ],
                ),
              ),

              // Daftar Kartu Riwayat atau Empty State
              SliverFillRemaining(
                hasScrollBody: false,
                child: AnimatedCategorySwitcher(
                  category: _selectedFilter,
                  child: filteredDocs.isEmpty
                      ? Align(
                          alignment: Alignment.center,
                          child: Padding(
                            padding: const EdgeInsets.fromLTRB(32, 16, 32, 95),
                            child: Column(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                Icon(
                                  Icons.watch_later_outlined,
                                  size: 54,
                                  color: isDark
                                      ? Colors.grey.shade600
                                      : Colors.grey.shade400,
                                ),
                                const SizedBox(height: 12),
                                Text(
                                  'Belum Ada Riwayat di $selectedMonthLabel',
                                  textAlign: TextAlign.center,
                                  style: GoogleFonts.montserrat(
                                    fontSize: 15.5,
                                    fontWeight: FontWeight.bold,
                                    color: textPrimary,
                                  ),
                                ),
                                const SizedBox(height: 6),
                                Text(
                                  _selectedFilter == 'Semua'
                                      ? 'Tidak ada catatan perawatan atau perbaikan pada bulan $selectedMonthLabel.'
                                      : 'Tidak ada riwayat kategori "$_selectedFilter" pada bulan $selectedMonthLabel.',
                                  textAlign: TextAlign.center,
                                  style: TextStyle(
                                    fontSize: 13,
                                    color: textSecondary,
                                    height: 1.4,
                                  ),
                                ),
                              ],
                            ),
                          ),
                        )
                      : Padding(
                          padding: const EdgeInsets.fromLTRB(16, 2, 16, 110),
                          child: Column(
                            mainAxisSize: MainAxisSize.min,
                            crossAxisAlignment: CrossAxisAlignment.stretch,
                            children: [
                              for (int i = 0;
                                  i < filteredDocs.length;
                                  i++) ...[
                                if (i > 0) const SizedBox(height: 12),
                                _buildHistoryCard(
                                  filteredDocs[i],
                                  cardColor: cardColor,
                                  borderColor: borderColor,
                                  isDark: isDark,
                                  primaryBlue: primaryBlue,
                                  textPrimary: textPrimary,
                                  textSecondary: textSecondary,
                                  accentBlue: accentBlue,
                                ),
                              ],
                            ],
                          ),
                        ),
                ),
              ),
            ],
          );
        },
      ),
    );
  }
}