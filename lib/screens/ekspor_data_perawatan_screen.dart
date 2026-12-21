import 'dart:typed_data';

import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:pdf/pdf.dart';
import 'package:pdf/widgets.dart' as pw;
import 'package:printing/printing.dart';

import '../services/asset_service.dart';
import '../utils/maintenance_types.dart';
import '../utils/top_notif.dart';

class EksporDataPerawatanScreen extends StatefulWidget {
  final String ownerName;
  final String ownerEmail;

  const EksporDataPerawatanScreen({
    super.key,
    required this.ownerName,
    required this.ownerEmail,
  });

  @override
  State<EksporDataPerawatanScreen> createState() =>
      _EksporDataPerawatanScreenState();
}

class _EksporDataPerawatanScreenState extends State<EksporDataPerawatanScreen> {
  final AssetService _assetService = AssetService();

  static const String _allAssetsValue = '__ALL__';

  // Batas aman bilangan bulat (2^53 - 1) agar nominal tidak kehilangan
  // presisi/terbalik saat dikonversi lewat double.
  static const int _maxSafeCost = 9007199254740991;

  String _selectedAssetId = _allAssetsValue;
  late DateTime _selectedMonthYear;
  bool _isExporting = false;

  // Stream disimpan di state agar tidak membuat langganan baru setiap rebuild,
  // sehingga filter aset/bulan dan ringkasan tidak ter-reset saat frame ulang.
  late final Stream<QuerySnapshot> _assetsStream;
  late final Stream<List<QueryDocumentSnapshot>> _historyStream;

  // list bulan
  static const List<String> _bulanIndo = [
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

  @override
  void initState() {
    super.initState();
    final now = DateTime.now();
    _selectedMonthYear = DateTime(now.year, now.month);
    _assetsStream = _assetService.getAssetsStream();
    _historyStream = _assetService.getAllMaintenanceHistoryStream();
  }

  // format bulan/tahun
  String _formatBulanTahun(DateTime date) {
    return '${_bulanIndo[date.month]} ${date.year}';
  }

  // format tanggal
  String _formatTanggalIndo(DateTime date) {
    return '${date.day} ${_bulanIndo[date.month]} ${date.year}';
  }

  String _formatRibuan(int number) {
    final isNegative = number < 0;
    final digits = number.abs().toString();
    final buffer = StringBuffer();
    for (int i = 0; i < digits.length; i++) {
      final posFromEnd = digits.length - i;
      if (i > 0 && posFromEnd % 3 == 0) buffer.write('.');
      buffer.write(digits[i]);
    }
    final formatted = buffer.toString();
    return isNegative ? '-$formatted' : formatted;
  }

  // Menjaga nominal tetap dalam rentang aman tanpa crash/berubah jadi 0.
  int _clampCost(num value) {
    if (value is int) {
      if (value > _maxSafeCost) return _maxSafeCost;
      if (value < -_maxSafeCost) return -_maxSafeCost;
      return value;
    }

    final asDouble = value.toDouble();
    if (asDouble.isNaN) return 0;
    if (!asDouble.isFinite) {
      // Nilai sangat besar yang meluap ke infinity tetap dihitung sebagai
      // nominal maksimum, bukan 0.
      return asDouble.isNegative ? -_maxSafeCost : _maxSafeCost;
    }

    final rounded = asDouble.roundToDouble();
    if (rounded > _maxSafeCost) return _maxSafeCost;
    if (rounded < -_maxSafeCost) return -_maxSafeCost;
    return rounded.toInt();
  }

  int _addCost(int current, int addition) {
    final sum = current + addition;
    if (sum > _maxSafeCost) return _maxSafeCost;
    if (sum < -_maxSafeCost) return -_maxSafeCost;
    return sum;
  }

  int _parseCostToInt(dynamic rawCost) {
    if (rawCost == null) return 0;
    if (rawCost is num) return _clampCost(rawCost);

    final text = rawCost.toString().trim();
    if (text.isEmpty) return 0;

    final normalized = _normalizeCostText(text);
    if (normalized == null) return 0;

    final parsed = num.tryParse(normalized);
    if (parsed == null) return 0;

    final value = _clampCost(parsed.abs());
    return text.contains('-') ? -value : value;
  }

  // Mengubah teks biaya menjadi angka tanpa membuang digit.
  // Mendukung format Indonesia ("Rp 1.500,50"), desimal titik ("1500.50"),
  // maupun pemisah ribuan saja ("1.500.000").
  String? _normalizeCostText(String text) {
    final digitsAndSeparators = text.replaceAll(RegExp(r'[^0-9.,]'), '');
    if (!RegExp(r'[0-9]').hasMatch(digitsAndSeparators)) return null;

    final lastDot = digitsAndSeparators.lastIndexOf('.');
    final lastComma = digitsAndSeparators.lastIndexOf(',');

    String? decimalSeparator;
    if (lastDot != -1 && lastComma != -1) {
      // Pemisah yang muncul terakhir adalah desimal, sisanya pemisah ribuan.
      decimalSeparator = lastDot > lastComma ? '.' : ',';
    } else if (lastDot != -1) {
      decimalSeparator =
          _looksLikeDecimalSeparator(digitsAndSeparators, '.') ? '.' : null;
    } else if (lastComma != -1) {
      decimalSeparator =
          _looksLikeDecimalSeparator(digitsAndSeparators, ',') ? ',' : null;
    }

    if (decimalSeparator == null) {
      final onlyDigits = digitsAndSeparators.replaceAll(RegExp(r'[^0-9]'), '');
      return onlyDigits.isEmpty ? null : onlyDigits;
    }

    final lastIndex = digitsAndSeparators.lastIndexOf(decimalSeparator);
    final integerPart = digitsAndSeparators
        .substring(0, lastIndex)
        .replaceAll(RegExp(r'[^0-9]'), '');
    final fractionPart = digitsAndSeparators
        .substring(lastIndex + 1)
        .replaceAll(RegExp(r'[^0-9]'), '');

    if (fractionPart.isEmpty) return integerPart.isEmpty ? '0' : integerPart;
    return '${integerPart.isEmpty ? '0' : integerPart}.$fractionPart';
  }

  bool _looksLikeDecimalSeparator(String text, String separator) {
    final groups = text.split(separator);
    if (groups.length <= 1) return false;
    // Semua kelompok di belakang pemisah pertama 3 digit -> pemisah ribuan.
    return groups.skip(1).any((group) => group.length != 3);
  }

  DateTime? _extractDate(Map<String, dynamic> data) {
    final completed = _toDateTime(data['completedAt']);
    if (completed != null) return completed;

    final created = _toDateTime(data['createdAt']);
    if (created != null) return created;

    return _toDateTime(data['maintenanceDate']);
  }

  // Menerima data legacy: Timestamp, DateTime, num epoch, atau String.
  DateTime? _toDateTime(dynamic raw) {
    if (raw == null) return null;
    if (raw is Timestamp) return raw.toDate();
    if (raw is DateTime) return raw;

    if (raw is num) {
      if (raw is double && !raw.isFinite) return null;
      return _dateTimeFromEpoch(raw.toInt());
    }

    final text = raw.toString().trim();
    if (text.isEmpty) return null;

    if (RegExp(r'^\d{10,}$').hasMatch(text)) {
      final epoch = int.tryParse(text);
      if (epoch != null) return _dateTimeFromEpoch(epoch);
    }

    final parsedIso = DateTime.tryParse(text);
    if (parsedIso != null) {
      final isoDate = RegExp(r'^(\d{4})-(\d{2})-(\d{2})').firstMatch(text);
      if (isoDate != null) {
        // DateTime.tryParse menormalkan tanggal tidak valid (mis. 31 Feb),
        // jadi validasi ulang komponennya agar tidak bergeser bulan.
        final validated = _validatedDate(
          int.tryParse(isoDate.group(1)!),
          int.tryParse(isoDate.group(2)!),
          int.tryParse(isoDate.group(3)!),
        );
        return validated == null ? null : parsedIso;
      }
      return parsedIso;
    }

    return _parseTanggalIndo(text);
  }

  DateTime? _dateTimeFromEpoch(int value) {
    if (value == 0) return null;
    // Nilai di bawah 1e11 dianggap detik, sisanya milidetik.
    final bool isSeconds =
        value > -100000000000 && value < 100000000000;
    final int millis = isSeconds ? value * 1000 : value;
    if (millis < -8640000000000000 || millis > 8640000000000000) {
      return null;
    }
    return DateTime.fromMillisecondsSinceEpoch(millis);
  }

  DateTime? _parseTanggalIndo(String text) {
    // Format aplikasi: "15 Januari 2026" atau singkatan "15 Jan 2026".
    final parts = text.split(RegExp(r'\s+'));
    if (parts.length == 3) {
      final date = _validatedDate(
        int.tryParse(parts[2]),
        _monthFromName(parts[1]),
        int.tryParse(parts[0]),
      );
      if (date != null) return date;
    }

    // Format angka: "15-01-2026" / "15/01/2026".
    final dayFirst =
        RegExp(r'^(\d{1,2})[/\-.](\d{1,2})[/\-.](\d{4})$').firstMatch(text);
    if (dayFirst != null) {
      return _validatedDate(
        int.tryParse(dayFirst.group(3)!),
        int.tryParse(dayFirst.group(2)!),
        int.tryParse(dayFirst.group(1)!),
      );
    }

    // Format angka: "2026/01/15".
    final yearFirst =
        RegExp(r'^(\d{4})[/\-.](\d{1,2})[/\-.](\d{1,2})$').firstMatch(text);
    if (yearFirst != null) {
      return _validatedDate(
        int.tryParse(yearFirst.group(1)!),
        int.tryParse(yearFirst.group(2)!),
        int.tryParse(yearFirst.group(3)!),
      );
    }

    return null;
  }

  int? _monthFromName(String token) {
    final normalized = token.toLowerCase().replaceAll(RegExp(r'[^a-z]'), '');
    if (normalized.isEmpty) return null;

    for (int i = 1; i < _bulanIndo.length; i++) {
      final fullName = _bulanIndo[i].toLowerCase();
      if (normalized == fullName) return i;
      // Dukung singkatan 3 huruf, mis. "Jan", "Agu", "Okt", "Des".
      if (normalized.length >= 3 &&
          fullName.startsWith(normalized.substring(0, 3))) {
        return i;
      }
    }
    return null;
  }

  DateTime? _validatedDate(int? year, int? month, int? day) {
    if (year == null || month == null || day == null) return null;
    if (year < 1900 || year > 2200) return null;
    if (month < 1 || month > 12) return null;
    if (day < 1 || day > 31) return null;

    final date = DateTime(year, month, day);
    if (date.year != year || date.month != month || date.day != day) {
      return null;
    }
    return date;
  }

  Future<void> _showMonthYearPicker() async {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    const primaryBlue = Color(0xFF004AAD);
    int tempYear = _selectedMonthYear.year;
    int tempMonth = _selectedMonthYear.month;

    final picked = await showDialog<DateTime>(
      context: context,
      builder: (dialogContext) {
        return StatefulBuilder(
          builder: (context, setDialogState) {
            return Dialog(
              insetPadding: const EdgeInsets.symmetric(horizontal: 24),
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(20),
              ),
              backgroundColor:
                  isDark ? const Color(0xFF1E1E1E) : Colors.white,
              child: Padding(
                padding: const EdgeInsets.fromLTRB(20, 20, 20, 18),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Text(
                      'Pilih Rentang Bulan',
                      style: GoogleFonts.montserrat(
                        fontSize: 16,
                        fontWeight: FontWeight.bold,
                        color: isDark ? Colors.white : Colors.black87,
                      ),
                    ),
                    const SizedBox(height: 14),
                    Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        IconButton(
                          onPressed: () => setDialogState(() => tempYear--),
                          icon: Icon(
                            Icons.chevron_left_rounded,
                            color: isDark ? Colors.white : Colors.black87,
                          ),
                        ),
                        Text(
                          '$tempYear',
                          style: GoogleFonts.montserrat(
                            fontSize: 16,
                            fontWeight: FontWeight.bold,
                            color: primaryBlue,
                          ),
                        ),
                        IconButton(
                          onPressed: () => setDialogState(() => tempYear++),
                          icon: Icon(
                            Icons.chevron_right_rounded,
                            color: isDark ? Colors.white : Colors.black87,
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 8),
                    GridView.builder(
                      shrinkWrap: true,
                      physics: const NeverScrollableScrollPhysics(),
                      itemCount: 12,
                      gridDelegate:
                          const SliverGridDelegateWithFixedCrossAxisCount(
                        crossAxisCount: 3,
                        mainAxisSpacing: 8,
                        crossAxisSpacing: 8,
                        childAspectRatio: 2.3,
                      ),
                      itemBuilder: (context, index) {
                        final monthNum = index + 1;
                        final isSelected = tempMonth == monthNum;
                        return InkWell(
                          onTap: () =>
                              setDialogState(() => tempMonth = monthNum),
                          borderRadius: BorderRadius.circular(10),
                          child: Container(
                            alignment: Alignment.center,
                            decoration: BoxDecoration(
                              color: isSelected
                                  ? primaryBlue
                                  : (isDark
                                      ? const Color(0xFF2A2A2A)
                                      : const Color(0xFFF3F4F6)),
                              borderRadius: BorderRadius.circular(10),
                              border: Border.all(
                                color: isSelected
                                    ? primaryBlue
                                    : (isDark
                                        ? Colors.grey.shade700
                                        : Colors.grey.shade300),
                              ),
                            ),
                            child: Text(
                              _bulanIndo[monthNum].substring(0, 3),
                              style: TextStyle(
                                fontSize: 13,
                                fontWeight: isSelected
                                    ? FontWeight.bold
                                    : FontWeight.w500,
                                color: isSelected
                                    ? Colors.white
                                    : (isDark
                                        ? Colors.white70
                                        : Colors.black87),
                              ),
                            ),
                          ),
                        );
                      },
                    ),
                    const SizedBox(height: 18),

                    // button batal dan pilih
                    Row(
                      children: [
                        Expanded(
                          child: SizedBox(
                            height: 42,
                            child: OutlinedButton(
                              onPressed: () => Navigator.pop(dialogContext),
                              style: OutlinedButton.styleFrom(
                                foregroundColor: isDark
                                    ? const Color(0xFF60A5FA)
                                    : primaryBlue,
                                side: const BorderSide(
                                  color: Color(0xFF64A1F4),
                                  width: 1.2,
                                ),
                                shape: RoundedRectangleBorder(
                                  borderRadius: BorderRadius.circular(10),
                                ),
                              ),
                              child: const Text(
                                'Batal',
                                style: TextStyle(
                                  fontSize: 13,
                                  fontWeight: FontWeight.w600,
                                ),
                              ),
                            ),
                          ),
                        ),
                        const SizedBox(width: 10),
                        Expanded(
                          child: SizedBox(
                            height: 42,
                            child: ElevatedButton(
                              onPressed: () => Navigator.pop(
                                dialogContext,
                                DateTime(tempYear, tempMonth),
                              ),
                              style: ElevatedButton.styleFrom(
                                backgroundColor: primaryBlue,
                                foregroundColor: Colors.white,
                                elevation: 0,
                                shape: RoundedRectangleBorder(
                                  borderRadius: BorderRadius.circular(10),
                                ),
                              ),
                              child: const Text(
                                'Pilih',
                                style: TextStyle(
                                  fontSize: 13,
                                  fontWeight: FontWeight.w600,
                                ),
                              ),
                            ),
                          ),
                        ),
                      ],
                    ),
                  ],
                ),
              ),
            );
          },
        );
      },
    );

    if (picked != null && mounted) {
      setState(() => _selectedMonthYear = picked);
    }
  }

  // format/ field pdf
  Future<void> _downloadPdf({
    required List<QueryDocumentSnapshot> filteredDocs,
    required String selectedAssetLabel,
    required int totalCost,
    required DateTime periodDate,
  }) async {
    if (_isExporting) return;

    if (filteredDocs.isEmpty) {
      showTopNotif(
        context,
        'Tidak ada data perawatan untuk filter yang dipilih.',
        isError: true,
      );
      return;
    }

    setState(() => _isExporting = true);
    try {
      final List<List<String>> tableRows = [];
      for (int i = 0; i < filteredDocs.length; i++) {
        final data = filteredDocs[i].data() as Map<String, dynamic>? ?? {};
        final title =
            (data['title'] ?? data['detail'] ?? 'Perawatan').toString();
        final assetName = (data['assetName'] ?? '-').toString();
        final type = MaintenanceTypes.format(MaintenanceTypes.parse(data));
        final dt = _extractDate(data);
        final dateStr = dt != null
            ? _formatTanggalIndo(dt)
            : (data['maintenanceDate'] ?? '-').toString();
        final costInt = _parseCostToInt(data['cost']);

        tableRows.add([
          '${i + 1}',
          dateStr,
          assetName,
          title,
          type,
          'Rp ${_formatRibuan(costInt)}',
        ]);
      }

      final pdf = pw.Document();
      final primaryPdfColor = PdfColor.fromHex('#004AAD');
      final lightBlueBg = PdfColor.fromHex('#DBEAFE');
      final zebraRowBg = PdfColor.fromHex('#F8FAFC');
      final borderPdfColor = PdfColor.fromHex('#CBD5E1');
      final printedDate = _formatTanggalIndo(DateTime.now());
      final periodeLabel = _formatBulanTahun(periodDate);

      const consistentAlignments = {
        0: pw.Alignment.centerLeft,
        1: pw.Alignment.centerLeft,
        2: pw.Alignment.centerLeft,
        3: pw.Alignment.centerLeft,
        4: pw.Alignment.centerLeft,
        5: pw.Alignment.centerLeft,
      };

      pdf.addPage(
        pw.MultiPage(
          pageFormat: PdfPageFormat.a4,
          margin: const pw.EdgeInsets.all(32),
          header: (context) => pw.Column(
            crossAxisAlignment: pw.CrossAxisAlignment.start,
            children: [
              pw.Container(
                padding: const pw.EdgeInsets.all(16),
                decoration: pw.BoxDecoration(
                  color: primaryPdfColor,
                  borderRadius: pw.BorderRadius.circular(10),
                ),
                child: pw.Row(
                  mainAxisAlignment: pw.MainAxisAlignment.spaceBetween,
                  crossAxisAlignment: pw.CrossAxisAlignment.center,
                  children: [
                    pw.Expanded(
                      child: pw.Column(
                        crossAxisAlignment: pw.CrossAxisAlignment.start,
                        children: [
                          pw.Text(
                            'LAPORAN RIWAYAT PERAWATAN',
                            style: pw.TextStyle(
                              color: PdfColors.white,
                              fontSize: 15,
                              fontWeight: pw.FontWeight.bold,
                            ),
                          ),
                          pw.SizedBox(height: 4),
                          pw.Text(
                            'Barang: $selectedAssetLabel | Bulan: $periodeLabel',
                            style: const pw.TextStyle(
                              color: PdfColors.white,
                              fontSize: 9.5,
                            ),
                          ),
                        ],
                      ),
                    ),
                    pw.SizedBox(width: 12),
                    pw.Column(
                      crossAxisAlignment: pw.CrossAxisAlignment.end,
                      children: [
                        pw.Text(
                          widget.ownerName,
                          style: pw.TextStyle(
                            color: PdfColors.white,
                            fontSize: 10.5,
                            fontWeight: pw.FontWeight.bold,
                          ),
                        ),
                        pw.SizedBox(height: 2),
                        pw.Text(
                          widget.ownerEmail,
                          style: const pw.TextStyle(
                            color: PdfColors.white,
                            fontSize: 9,
                          ),
                        ),
                        pw.SizedBox(height: 2),
                        pw.Text(
                          'Dicetak: $printedDate',
                          style: const pw.TextStyle(
                            color: PdfColors.white,
                            fontSize: 8.5,
                          ),
                        ),
                      ],
                    ),
                  ],
                ),
              ),
              pw.SizedBox(height: 14),
            ],
          ),
          footer: (context) => pw.Container(
            padding: const pw.EdgeInsets.only(top: 8),
            decoration: pw.BoxDecoration(
              border: pw.Border(
                top: pw.BorderSide(color: borderPdfColor, width: 0.6),
              ),
            ),
            child: pw.Row(
              mainAxisAlignment: pw.MainAxisAlignment.spaceBetween,
              children: [
                pw.Text(
                  'Laporan Riwayat Perawatan - Keepora',
                  style: const pw.TextStyle(
                    fontSize: 8.5,
                    color: PdfColors.grey600,
                  ),
                ),
                pw.Text(
                  'Halaman ${context.pageNumber} dari ${context.pagesCount}',
                  style: const pw.TextStyle(
                    fontSize: 8.5,
                    color: PdfColors.grey600,
                  ),
                ),
              ],
            ),
          ),
          build: (context) => [
            pw.Container(
              padding: const pw.EdgeInsets.symmetric(
                horizontal: 14,
                vertical: 10,
              ),
              decoration: pw.BoxDecoration(
                color: lightBlueBg,
                borderRadius: pw.BorderRadius.circular(8),
              ),
              child: pw.Row(
                mainAxisAlignment: pw.MainAxisAlignment.spaceBetween,
                children: [
                  pw.Text(
                    'Total Perawatan: ${filteredDocs.length} Perawatan ($selectedAssetLabel)',
                    style: pw.TextStyle(
                      fontSize: 10,
                      fontWeight: pw.FontWeight.bold,
                      color: primaryPdfColor,
                    ),
                  ),
                  pw.Text(
                    'Total Biaya: Rp ${_formatRibuan(totalCost)}',
                    style: pw.TextStyle(
                      fontSize: 10,
                      fontWeight: pw.FontWeight.bold,
                      color: primaryPdfColor,
                    ),
                  ),
                ],
              ),
            ),
            pw.SizedBox(height: 14),
            pw.TableHelper.fromTextArray(
              headers: const [
                'No',
                'Tanggal',
                'Nama Barang',
                'Rincian Perawatan',
                'Jenis',
                'Biaya',
              ],
              data: tableRows,
              headerStyle: pw.TextStyle(
                color: PdfColors.white,
                fontWeight: pw.FontWeight.bold,
                fontSize: 9,
              ),
              headerDecoration: pw.BoxDecoration(color: primaryPdfColor),
              headerPadding: const pw.EdgeInsets.symmetric(
                horizontal: 8,
                vertical: 7,
              ),
              cellStyle: const pw.TextStyle(fontSize: 8.5),
              cellPadding: const pw.EdgeInsets.symmetric(
                horizontal: 8,
                vertical: 6,
              ),
              oddRowDecoration: pw.BoxDecoration(color: zebraRowBg),
              border: pw.TableBorder.all(color: borderPdfColor, width: 0.5),
              columnWidths: const {
                0: pw.FixedColumnWidth(28),
                1: pw.FixedColumnWidth(88),
                2: pw.FlexColumnWidth(2.0),
                3: pw.FlexColumnWidth(2.5),
                4: pw.FixedColumnWidth(86),
                5: pw.FixedColumnWidth(80),
              },
              headerAlignments: consistentAlignments,
              cellAlignments: consistentAlignments,
            ),
          ],
        ),
      );

      final Uint8List pdfBytes = await pdf.save();
      final monthStr = periodDate.month.toString().padLeft(2, '0');
      final fileName =
          'Laporan_Perawatan_Keepora_${periodDate.year}$monthStr.pdf';

      if (!mounted) return;
      await Navigator.push(
        context,
        MaterialPageRoute(
          builder: (_) => _PdfPreviewZoomScreen(
            pdfBytes: pdfBytes,
            fileName: fileName,
          ),
        ),
      );
    } catch (e) {
      // Jangan gagal senyap: beri pesan yang bisa dibaca pengguna.
      if (mounted) {
        showTopNotif(
          context,
          'Gagal membuat laporan PDF: ${_ringkasPesanError(e)}',
          isError: true,
        );
      }
    } finally {
      if (mounted) {
        setState(() => _isExporting = false);
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    const primaryBlue = Color(0xFF004AAD);
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final bgColor =
        isDark ? const Color(0xFF121212) : const Color(0xFFF3F4F6);
    final fieldBgColor =
        isDark ? const Color(0xFF1E1E1E) : const Color(0xFFF3F4F6);
    final borderColor =
        isDark ? Colors.grey.shade800 : Colors.grey.shade400;
    final textPrimary = isDark ? Colors.white : Colors.black87;
    final textSecondary =
        isDark ? Colors.grey.shade300 : Colors.grey.shade700;

    return Scaffold(
      backgroundColor: bgColor,
      // AppBar Ekspor Data
      appBar: AppBar(
        backgroundColor: bgColor,
        elevation: 0,
        scrolledUnderElevation: 0,
        centerTitle: true,
        leading: IconButton(
          onPressed: _isExporting ? null : () => Navigator.pop(context),
          icon: Icon(Icons.arrow_back, color: textPrimary),
        ),
        title: Text(
          'Ekspor Data Perawatan',
          style: GoogleFonts.montserrat(
            fontSize: 18,
            fontWeight: FontWeight.bold,
            color: textPrimary,
          ),
        ),
      ),
      body: StreamBuilder<QuerySnapshot>(
        stream: _assetsStream,
        builder: (context, assetsSnapshot) {
          final assetDocs = assetsSnapshot.data?.docs ?? [];
          final Map<String, String> assetNameMap = {
            _allAssetsValue: 'Semua Barang',
          };
          for (final doc in assetDocs) {
            final data = doc.data() as Map<String, dynamic>? ?? {};
            assetNameMap[doc.id] = (data['name'] ?? 'Barang').toString();
          }

          // Jangan ubah state saat build. Pilihan aset tetap dipakai selama
          // masih ada; jika barang benar-benar terhapus, sinkronkan setelah
          // frame selesai agar dropdown tidak memakai value yang tidak valid.
          final bool assetSelectionExists =
              assetNameMap.containsKey(_selectedAssetId);
          final String effectiveAssetId =
              assetSelectionExists ? _selectedAssetId : _allAssetsValue;

          if (!assetSelectionExists && assetsSnapshot.hasData) {
            final staleAssetId = _selectedAssetId;
            WidgetsBinding.instance.addPostFrameCallback((_) {
              if (!mounted || _selectedAssetId != staleAssetId) return;
              setState(() => _selectedAssetId = _allAssetsValue);
            });
          }

          final selectedAssetLabel =
              assetNameMap[effectiveAssetId] ?? 'Semua Barang';
          final selectedPeriod = _selectedMonthYear;

          return StreamBuilder<List<QueryDocumentSnapshot>>(
            stream: _historyStream,
            builder: (context, historySnapshot) {
              final allHistoryDocs = historySnapshot.data ?? [];

              final filteredDocs = allHistoryDocs.where((doc) {
                final data = doc.data() as Map<String, dynamic>? ?? {};
                final docAssetId = (data['assetId'] ??
                        doc.reference.parent.parent?.id ??
                        '')
                    .toString();

                if (effectiveAssetId != _allAssetsValue &&
                    docAssetId != effectiveAssetId) {
                  return false;
                }

                final dt = _extractDate(data);
                if (dt == null) return false;
                return dt.year == selectedPeriod.year &&
                    dt.month == selectedPeriod.month;
              }).toList()
                ..sort((a, b) {
                  final dataA = a.data() as Map<String, dynamic>? ?? {};
                  final dataB = b.data() as Map<String, dynamic>? ?? {};
                  final dateA =
                      _extractDate(dataA) ?? DateTime.fromMillisecondsSinceEpoch(0);
                  final dateB =
                      _extractDate(dataB) ?? DateTime.fromMillisecondsSinceEpoch(0);
                  return dateB.compareTo(dateA);
                });

              int totalCost = 0;
              for (final doc in filteredDocs) {
                final data = doc.data() as Map<String, dynamic>? ?? {};
                totalCost = _addCost(totalCost, _parseCostToInt(data['cost']));
              }

              return Column(
                children: [
                  Expanded(
                    child: SingleChildScrollView(
                      padding: const EdgeInsets.fromLTRB(20, 14, 20, 24),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          // Format Laporan
                          Text(
                            'Format Laporan',
                            style: GoogleFonts.montserrat(
                              fontSize: 13.5,
                              fontWeight: FontWeight.bold,
                              color: textPrimary,
                            ),
                          ),
                          const SizedBox(height: 8),
                          Container(
                            width: double.infinity,
                            height: 50,
                            padding: const EdgeInsets.symmetric(horizontal: 14),
                            decoration: BoxDecoration(
                              color: fieldBgColor,
                              borderRadius: BorderRadius.circular(12),
                              border: Border.all(color: borderColor),
                            ),
                            child: Row(
                              children: [
                                Icon(
                                  Icons.description_outlined,
                                  size: 21,
                                  color: textSecondary,
                                ),
                                const SizedBox(width: 10),
                                Text(
                                  'Dokumen PDF',
                                  style: TextStyle(
                                    fontSize: 14,
                                    color: textSecondary,
                                  ),
                                ),
                              ],
                            ),
                          ),
                          const SizedBox(height: 18),

                          // Pilih Barang
                          Text(
                            'Pilih Barang',
                            style: GoogleFonts.montserrat(
                              fontSize: 13.5,
                              fontWeight: FontWeight.bold,
                              color: textPrimary,
                            ),
                          ),
                          const SizedBox(height: 8),
                          Container(
                            width: double.infinity,
                            height: 50,
                            padding: const EdgeInsets.symmetric(horizontal: 14),
                            decoration: BoxDecoration(
                              color: fieldBgColor,
                              borderRadius: BorderRadius.circular(12),
                              border: Border.all(color: borderColor),
                            ),
                            // Dropdown Pilih Barang
                            child:
                            DropdownButtonHideUnderline(
                              child: DropdownButton<String>(
                                value: effectiveAssetId,
                                isExpanded: true,
                                dropdownColor: isDark
                                    ? const Color(0xFF1E1E1E)
                                    : Colors.white,
                                icon: Icon(
                                  Icons.keyboard_arrow_down_rounded,
                                  color: textSecondary,
                                  size: 24,
                                ),
                                style: TextStyle(
                                  fontSize: 14,
                                  color: textSecondary,
                                ),
                                items: assetNameMap.entries.map((entry) {
                                  return DropdownMenuItem<String>(
                                    value: entry.key,
                                    child: Text(
                                      entry.value,
                                      maxLines: 1,
                                      overflow: TextOverflow.ellipsis,
                                    ),
                                  );
                                }).toList(),
                                onChanged: _isExporting
                                    ? null
                                    : (val) {
                                        if (val != null) {
                                          setState(() => _selectedAssetId = val);
                                        }
                                      },
                              ),
                            ),
                          ),
                          const SizedBox(height: 18),

                          // Rentang Waktu
                          Text(
                            'Rentang Waktu',
                            style: GoogleFonts.montserrat(
                              fontSize: 13.5,
                              fontWeight: FontWeight.bold,
                              color: textPrimary,
                            ),
                          ),
                          const SizedBox(height: 8),
                          InkWell(
                            onTap: _isExporting ? null : _showMonthYearPicker,
                            borderRadius: BorderRadius.circular(12),
                            child: Container(
                              width: double.infinity,
                              height: 50,
                              padding:
                                  const EdgeInsets.symmetric(horizontal: 14),
                              decoration: BoxDecoration(
                                color: fieldBgColor,
                                borderRadius: BorderRadius.circular(12),
                                border: Border.all(color: borderColor),
                              ),
                              child: Row(
                                children: [
                                  Expanded(
                                    child: Text(
                                      'Bulan ${_formatBulanTahun(selectedPeriod)}',
                                      style: TextStyle(
                                        fontSize: 14,
                                        color: textSecondary,
                                      ),
                                    ),
                                  ),
                                  Icon(
                                    Icons.calendar_today_outlined,
                                    size: 20,
                                    color: textSecondary,
                                  ),
                                ],
                              ),
                            ),
                          ),
                          const SizedBox(height: 18),

                          // Estimasi Laporan
                          Text(
                            'Ringkasan Laporan',
                            style: GoogleFonts.montserrat(
                              fontSize: 13.5,
                              fontWeight: FontWeight.bold,
                              color: textPrimary,
                            ),
                          ),
                          const SizedBox(height: 8),
                          Container(
                            width: double.infinity,
                            padding: const EdgeInsets.all(16),
                            decoration: BoxDecoration(
                              color: fieldBgColor,
                              borderRadius: BorderRadius.circular(12),
                              border: Border.all(color: borderColor),
                            ),
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                  'Ringkasan Laporan',
                                  style: TextStyle(
                                    fontSize: 13.5,
                                    fontWeight: FontWeight.w500,
                                    color: textSecondary,
                                  ),
                                ),
                                const SizedBox(height: 14),
                                _buildSummaryRow(
                                  label: 'Total Perawatan',
                                  value: '${filteredDocs.length} Perawatan',
                                  textColor: textSecondary,
                                ),
                                const SizedBox(height: 4),
                                _buildSummaryRow(
                                  label: 'Total Biaya',
                                  value: 'Rp ${_formatRibuan(totalCost)}',
                                  textColor: textSecondary,
                                ),
                                const SizedBox(height: 4),
                                _buildSummaryRow(
                                  label: 'Barang',
                                  value: selectedAssetLabel,
                                  textColor: textSecondary,
                                ),
                                const SizedBox(height: 4),
                                _buildSummaryRow(
                                  label: 'Bulan',
                                  value: _formatBulanTahun(selectedPeriod),
                                  textColor: textSecondary,
                                ),
                              ],
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                  SafeArea(
                    child: Padding(
                      padding: const EdgeInsets.fromLTRB(20, 8, 20, 20),
                      child: SizedBox(
                        width: double.infinity,
                        height: 52,
                        child: ElevatedButton(
                          onPressed: _isExporting
                              ? null
                              : () => _downloadPdf(
                                    filteredDocs: filteredDocs,
                                    selectedAssetLabel: selectedAssetLabel,
                                    totalCost: totalCost,
                                    periodDate: selectedPeriod,
                                  ),
                          style: ElevatedButton.styleFrom(
                            backgroundColor: primaryBlue,
                            foregroundColor: Colors.white,
                            elevation: 0,
                            shape: RoundedRectangleBorder(
                              borderRadius: BorderRadius.circular(16),
                            ),
                          ),
                          child: _isExporting
                              ? const SizedBox(
                                  width: 22,
                                  height: 22,
                                  child: CircularProgressIndicator(
                                    color: Colors.white,
                                    strokeWidth: 2.5,
                                  ),
                                )
                              : Text(
                                  'Unduh Laporan',
                                  style: GoogleFonts.montserrat(
                                    fontSize: 16,
                                    fontWeight: FontWeight.bold,
                                  ),
                                ),
                        ),
                      ),
                    ),
                  ),
                ],
              );
            },
          );
        },
      ),
    );
  }

  Widget _buildSummaryRow({
    required String label,
    required String value,
    required Color textColor,
  }) {
    return Padding(
      padding: const EdgeInsets.only(left: 10),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            '•  ',
            style: TextStyle(fontSize: 13.5, color: textColor),
          ),
          SizedBox(
            width: 112,
            child: Text(
              label,
              style: TextStyle(fontSize: 13.5, color: textColor),
            ),
          ),
          Text(
            ': ',
            style: TextStyle(fontSize: 13.5, color: textColor),
          ),
          Expanded(
            child: Text(
              value,
              style: TextStyle(fontSize: 13.5, color: textColor),
            ),
          ),
        ],
      ),
    );
  }
}

// Ringkas pesan exception agar notifikasi error tetap jelas dan tidak
// menampilkan teks teknis berlebihan.
String _ringkasPesanError(Object error) {
  var message = error
      .toString()
      .replaceFirst(RegExp(r'^(Exception|Error):\s*'), '')
      .replaceAll(RegExp(r'\s+'), ' ')
      .trim();
  if (message.isEmpty) message = 'Terjadi kesalahan yang tidak diketahui.';
  if (message.length > 160) {
    message = '${message.substring(0, 157)}...';
  }
  return message;
}

class _PdfPreviewZoomScreen extends StatelessWidget {
  final Uint8List pdfBytes;
  final String fileName;

  const _PdfPreviewZoomScreen({
    required this.pdfBytes,
    required this.fileName,
  });

  @override
  Widget build(BuildContext context) {
    const primaryBlue = Color(0xFF004AAD);
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final bgColor =
        isDark ? const Color(0xFF121212) : const Color(0xFFF3F4F6);
    final textPrimary = isDark ? Colors.white : Colors.black87;

    return Scaffold(
      backgroundColor: bgColor,
      appBar: AppBar(
        backgroundColor: bgColor,
        elevation: 0,
        scrolledUnderElevation: 0,
        centerTitle: true,
        leading: IconButton(
          onPressed: () => Navigator.pop(context),
          icon: Icon(Icons.arrow_back, color: textPrimary),
        ),
        title: Text(
          'Pratinjau Laporan',
          style: GoogleFonts.montserrat(
            fontSize: 17,
            fontWeight: FontWeight.bold,
            color: textPrimary,
          ),
        ),
        actions: [
          IconButton(
            tooltip: 'Simpan / Cetak PDF',
            onPressed: () async {
              try {
                await Printing.layoutPdf(
                  onLayout: (_) async => pdfBytes,
                  name: fileName,
                );
              } catch (e) {
                if (!context.mounted) return;
                showTopNotif(
                  context,
                  'Gagal menyimpan / mencetak PDF: ${_ringkasPesanError(e)}',
                  isError: true,
                );
              }
            },
            icon: const Icon(Icons.print_outlined, color: primaryBlue),
          ),
        ],
      ),
      body: PdfPreview(
        build: (_) async => pdfBytes,
        pdfFileName: fileName,
        canDebug: false,
        canChangePageFormat: false,
        canChangeOrientation: false,
        useActions: true,
        maxPageWidth: 700,
        onError: (context, error) => Center(
          child: Padding(
            padding: const EdgeInsets.all(24),
            child: Text(
              'Gagal menampilkan pratinjau PDF: ${_ringkasPesanError(error)}',
              textAlign: TextAlign.center,
              style: TextStyle(fontSize: 14, color: textPrimary),
            ),
          ),
        ),
        actionBarTheme: const PdfActionBarTheme(
          backgroundColor: primaryBlue,
          iconColor: Colors.white,
        ),
      ),
    );
  }
}