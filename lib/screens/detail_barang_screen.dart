import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'dart:math' as math;

import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:image_picker/image_picker.dart';

import '../services/asset_service.dart';
import '../utils/custom_app_dropdown.dart';
import '../utils/skeleton_shimmer.dart';
import '../utils/top_notif.dart';

class DetailBarangScreen extends StatefulWidget {
  final String assetId;
  final Map<String, dynamic>? initialData;
  final Uint8List? initialPhotoBytes;

  const DetailBarangScreen({
    super.key,
    required this.assetId,
    this.initialData,
    this.initialPhotoBytes,
  });

  @override
  State<DetailBarangScreen> createState() => _DetailBarangScreenState();
}

class _DetailBarangScreenState extends State<DetailBarangScreen>
    with TickerProviderStateMixin {
  final AssetService _assetService = AssetService();
  final ImagePicker _picker = ImagePicker();
  late final Stream<QuerySnapshot> _assetsStream;

  final TextEditingController _nameController = TextEditingController();
  final FocusNode _nameFocusNode = FocusNode();
  final TextEditingController _purchasePriceController =
      TextEditingController();
  final TextEditingController _conditionDetailController =
      TextEditingController();
  final TextEditingController _maintenanceDetailController =
      TextEditingController();

  final LayerLink _categoryLayerLink = LayerLink();
  final GlobalKey _categoryChipKey = GlobalKey();
  OverlayEntry? _categoryOverlayEntry;
  bool _isCategoryMenuOpen = false;
  late final AnimationController _catAnimController;
  late final Animation<double> _catFadeAnim;
  late final Animation<double> _catScaleAnim;

  late final AnimationController _trashLidController;
  late final Animation<double> _trashLidAngleAnim;
  late final Animation<double> _trashLidLiftAnim;

  bool _isInitialized = false;
  bool _isSaving = false;
  bool _submitted = false;
  bool _minSkeletonElapsed = false;
  Timer? _skeletonTimer;
  Map<String, dynamic>? _cachedAssetData;
  File? _newSelectedImage;
  Uint8List? _cachedPhotoBytes;
  String? _cachedPhotoRaw;

  String? _nameError;
  String? _purchaseDateError;
  String? _priceError;
  String? _conditionDetailError;

  String _selectedCategory = 'Umum';
  String _selectedCondition = 'Bagus';
  String _purchaseDate = '';
  DateTime? _selectedPurchaseDate;

  String _initialName = '';
  String _initialCategory = 'Umum';
  String _initialPurchaseDate = '';
  String _initialPurchasePriceDigits = '';
  String _initialCondition = 'Bagus';
  String _initialConditionDetail = '';
  String _initialMaintenanceDetail = '';

  static const List<String> _defaultCategories = [
    'Elektronik',
    'Kendaraan',
    'Furnitur',
    'Peralatan Rumah',
    'Olahraga & Hobi',
    'Umum',
    'Lainnya',
  ];

  static const List<String> _conditionOptions = [
    'Bagus',
    'Baret',
    'Jelek',
    'Rusak',
  ];

  static const List<String> _bulanSingkat = [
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

  static const Map<String, int> _mapBulanKeAngka = {
    'jan': 1,
    'januari': 1,
    'feb': 2,
    'februari': 2,
    'mar': 3,
    'maret': 3,
    'apr': 4,
    'april': 4,
    'mei': 5,
    'jun': 6,
    'juni': 6,
    'jul': 7,
    'juli': 7,
    'agu': 8,
    'agustus': 8,
    'sep': 9,
    'september': 9,
    'okt': 10,
    'oktober': 10,
    'nov': 11,
    'november': 11,
    'des': 12,
    'desember': 12,
  };

  @override
  void initState() {
    super.initState();
    _assetsStream = _assetService.getAssetsStream();
    if (widget.initialData != null) {
      _cachedAssetData = Map<String, dynamic>.from(widget.initialData!);
      _minSkeletonElapsed = true;
      final rawPhoto = (_cachedAssetData!['photoUrl'] ?? '').toString();
      if (widget.initialPhotoBytes != null && rawPhoto.isNotEmpty) {
        _cachedPhotoRaw = rawPhoto;
        _cachedPhotoBytes = widget.initialPhotoBytes;
      }
    }

    _catAnimController = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 160),
    );
    _catFadeAnim = CurvedAnimation(
      parent: _catAnimController,
      curve: Curves.easeOut,
    );
    _catScaleAnim = Tween<double>(begin: 0.95, end: 1.0).animate(
      CurvedAnimation(parent: _catAnimController, curve: Curves.easeOutCubic),
    );

    _trashLidController = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 320),
      reverseDuration: const Duration(milliseconds: 240),
    );
    _trashLidAngleAnim = Tween<double>(
      begin: 0.0,
      end: 34 * (math.pi / 180),
    ).animate(
      CurvedAnimation(
        parent: _trashLidController,
        curve: Curves.easeOutBack,
        reverseCurve: Curves.easeInOutCubic,
      ),
    );
    _trashLidLiftAnim = Tween<double>(begin: 0.0, end: -2.2).animate(
      CurvedAnimation(
        parent: _trashLidController,
        curve: Curves.easeOutBack,
        reverseCurve: Curves.easeInOutCubic,
      ),
    );

    if (!_minSkeletonElapsed) {
      _skeletonTimer = Timer(const Duration(milliseconds: 550), () {
        if (mounted) {
          setState(() => _minSkeletonElapsed = true);
        }
      });
    }
  }

  @override
  void dispose() {
    _skeletonTimer?.cancel();
    _removeCategoryOverlayImmediate();
    _catAnimController.dispose();
    _trashLidController.dispose();
    _nameController.dispose();
    _nameFocusNode.dispose();
    _purchasePriceController.dispose();
    _conditionDetailController.dispose();
    _maintenanceDetailController.dispose();
    super.dispose();
  }

  bool _validateForm() {
    final name = _nameController.text.trim();
    final dateStr = _purchaseDate.trim();
    final rawPriceDigits = _extractDigits(_purchasePriceController.text);
    final int parsedPrice = int.tryParse(rawPriceDigits) ?? 0;
    final cond = _selectedCondition.trim();
    final condDetail = _conditionDetailController.text.trim();

    String? nameErr;
    if (name.isEmpty) {
      nameErr = 'Nama barang wajib diisi';
    }

    String? dateErr;
    if (dateStr.isEmpty || dateStr == '-') {
      dateErr = 'Tanggal pembelian wajib diisi';
    }

    String? priceErr;
    if (rawPriceDigits.isEmpty) {
      priceErr = 'Wajib diisi';
    } else if (parsedPrice > 0 && parsedPrice < 1000) {
      priceErr = 'Min. Rp 1.000 / 0';
    }

    String? condDetailErr;
    if (cond != 'Bagus' && condDetail.isEmpty) {
      condDetailErr = 'Rincian kondisi wajib diisi untuk status $cond';
    }

    setState(() {
      _nameError = nameErr;
      _purchaseDateError = dateErr;
      _priceError = priceErr;
      _conditionDetailError = condDetailErr;
    });

    return nameErr == null &&
        dateErr == null &&
        priceErr == null &&
        condDetailErr == null;
  }

  Widget _buildErrorText(String? errorText) {
    if (errorText == null) return const SizedBox.shrink();
    return Padding(
      padding: const EdgeInsets.only(top: 6, left: 4),
      child: Text(
        errorText,
        style: const TextStyle(
          color: Colors.redAccent,
          fontSize: 12,
          fontWeight: FontWeight.w500,
        ),
      ),
    );
  }

  void _removeCategoryOverlayImmediate() {
    _categoryOverlayEntry?.remove();
    _categoryOverlayEntry = null;
    _isCategoryMenuOpen = false;
  }

  Future<void> _closeCategoryMenu() async {
    if (!_isCategoryMenuOpen) return;
    await _catAnimController.reverse();
    _removeCategoryOverlayImmediate();
    if (mounted) setState(() {});
  }

  void _toggleCategoryMenu(List<String> categoryOptions) {
    if (_isSaving) return;
    if (_isCategoryMenuOpen) {
      _closeCategoryMenu();
      return;
    }

    FocusScope.of(context).unfocus();
    final renderBox =
        _categoryChipKey.currentContext?.findRenderObject() as RenderBox?;
    if (renderBox == null) return;
    final chipSize = renderBox.size;

    final isDark = Theme.of(context).brightness == Brightness.dark;
    const primaryBlue = Color(0xFF004AAD);
    final accentBlue = isDark ? const Color(0xFF60A5FA) : primaryBlue;
    final menuBg = isDark ? const Color(0xFF1E1E1E) : Colors.white;
    final menuBorder =
        isDark ? Colors.grey.shade800 : const Color(0xFFE2E8F0);
    final textPrimary = isDark ? Colors.white : Colors.black87;
    const double menuWidth = 190;

    _categoryOverlayEntry = OverlayEntry(
      builder: (overlayContext) {
        return Stack(
          children: [
            Positioned.fill(
              child: GestureDetector(
                behavior: HitTestBehavior.translucent,
                onTap: _closeCategoryMenu,
              ),
            ),
            CompositedTransformFollower(
              link: _categoryLayerLink,
              showWhenUnlinked: false,
              offset: Offset(chipSize.width - menuWidth, chipSize.height + 6),
              child: Material(
                color: Colors.transparent,
                child: FadeTransition(
                  opacity: _catFadeAnim,
                  child: ScaleTransition(
                    scale: _catScaleAnim,
                    alignment: Alignment.topRight,
                    child: Container(
                      width: menuWidth,
                      constraints: const BoxConstraints(maxHeight: 205),
                      decoration: BoxDecoration(
                        color: menuBg,
                        borderRadius: BorderRadius.circular(14),
                        border: Border.all(color: menuBorder),
                        boxShadow: [
                          BoxShadow(
                            color: Colors.black.withValues(
                              alpha: isDark ? 0.45 : 0.12,
                            ),
                            blurRadius: 14,
                            offset: const Offset(0, 6),
                          ),
                        ],
                      ),
                      child: ClipRRect(
                        borderRadius: BorderRadius.circular(14),
                        child: ListView.separated(
                          padding: const EdgeInsets.symmetric(vertical: 4),
                          shrinkWrap: true,
                          itemCount: categoryOptions.length,
                          separatorBuilder: (_, _) => Divider(
                            height: 1,
                            thickness: 0.5,
                            color: isDark
                                ? Colors.grey.shade800
                                : Colors.grey.shade200,
                          ),
                          itemBuilder: (context, index) {
                            final cat = categoryOptions[index];
                            final isSelected = cat == _selectedCategory;

                            return InkWell(
                              onTap: () async {
                                setState(() => _selectedCategory = cat);
                                await _closeCategoryMenu();
                              },
                              child: Container(
                                padding: const EdgeInsets.symmetric(
                                  horizontal: 14,
                                  vertical: 11,
                                ),
                                color: isSelected
                                    ? primaryBlue.withValues(
                                        alpha: isDark ? 0.22 : 0.08,
                                      )
                                    : Colors.transparent,
                                child: Row(
                                  children: [
                                    Expanded(
                                      child: Text(
                                        cat,
                                        style: TextStyle(
                                          fontSize: 13,
                                          fontWeight: isSelected
                                              ? FontWeight.bold
                                              : FontWeight.w500,
                                          color: isSelected
                                              ? accentBlue
                                              : textPrimary,
                                        ),
                                      ),
                                    ),
                                    if (isSelected)
                                      Icon(
                                        Icons.check_rounded,
                                        size: 16,
                                        color: accentBlue,
                                      ),
                                  ],
                                ),
                              ),
                            );
                          },
                        ),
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

    Overlay.of(context).insert(_categoryOverlayEntry!);
    setState(() => _isCategoryMenuOpen = true);
    _catAnimController.forward();
  }

  Future<void> _pickNewImage(ImageSource source) async {
    try {
      final XFile? pickedFile = await _picker.pickImage(
        source: source,
        maxWidth: 1280,
        maxHeight: 1280,
        imageQuality: 80,
      );

      if (pickedFile != null && mounted) {
        setState(() {
          _newSelectedImage = File(pickedFile.path);
        });
      }
    } catch (e) {
      if (mounted) {
        showTopNotif(context, 'Gagal mengambil foto: $e', isError: true);
      }
    }
  }

  Uint8List? _getPhotoBytes(String photoUrl) {
    if (_cachedPhotoRaw == photoUrl && _cachedPhotoBytes != null) {
      return _cachedPhotoBytes;
    }
    try {
      final base64Part = photoUrl.split(',').last;
      final bytes = base64Decode(base64Part);
      _cachedPhotoRaw = photoUrl;
      _cachedPhotoBytes = bytes;
      return bytes;
    } catch (_) {
      return null;
    }
  }

  void _showPhotoPreviewDialog(String currentPhotoUrl) {
    final bool hasAnyPhoto =
        _newSelectedImage != null || currentPhotoUrl.trim().isNotEmpty;
    if (!hasAnyPhoto) return;

    Widget buildFullWidthPreview() {
      if (_newSelectedImage != null) {
        return Image.file(
          _newSelectedImage!,
          width: double.infinity,
          fit: BoxFit.contain,
        );
      }

      if (currentPhotoUrl.startsWith('data:image')) {
        final bytes = _getPhotoBytes(currentPhotoUrl);
        if (bytes == null) return const SizedBox.shrink();
        return Image.memory(
          bytes,
          width: double.infinity,
          fit: BoxFit.contain,
          gaplessPlayback: true,
        );
      }

      return Image.network(
        currentPhotoUrl,
        width: double.infinity,
        fit: BoxFit.contain,
        gaplessPlayback: true,
      );
    }

    showGeneralDialog(
      context: context,
      barrierDismissible: true,
      barrierLabel: 'Tutup Preview Foto',
      barrierColor: Colors.black.withValues(alpha: 0.92),
      transitionDuration: const Duration(milliseconds: 220),
      pageBuilder: (dialogContext, _, _) {
        return SafeArea(
          child: Material(
            color: Colors.transparent,
            child: Stack(
              children: [
                GestureDetector(
                  behavior: HitTestBehavior.opaque,
                  onTap: () => Navigator.pop(dialogContext),
                  child: Center(
                    child: InteractiveViewer(
                      minScale: 1.0,
                      maxScale: 4.0,
                      child: SizedBox(
                        width: double.infinity,
                        child: buildFullWidthPreview(),
                      ),
                    ),
                  ),
                ),
                Positioned(
                  top: 12,
                  right: 14,
                  child: IconButton(
                    onPressed: () => Navigator.pop(dialogContext),
                    style: IconButton.styleFrom(
                      backgroundColor: Colors.white.withValues(alpha: 0.16),
                    ),
                    icon: const Icon(
                      Icons.close_rounded,
                      color: Colors.white,
                      size: 24,
                    ),
                  ),
                ),
              ],
            ),
          ),
        );
      },
      transitionBuilder: (_, animation, _, child) {
        final curved = CurvedAnimation(
          parent: animation,
          curve: Curves.easeOutCubic,
        );
        return FadeTransition(
          opacity: curved,
          child: ScaleTransition(
            scale: Tween<double>(begin: 0.94, end: 1.0).animate(curved),
            child: child,
          ),
        );
      },
    );
  }

  void _showPhotoActionSheet(String currentPhotoUrl) {
    if (_isSaving) return;
    _removeCategoryOverlayImmediate();
    FocusScope.of(context).unfocus();

    final theme = Theme.of(context);
    final isDark = theme.brightness == Brightness.dark;
    final sheetBg = isDark ? theme.colorScheme.surface : Colors.white;
    final textPrimary = theme.colorScheme.onSurface;
    final textSecondary =
        isDark ? Colors.grey.shade400 : Colors.grey.shade600;
    final iconBg = isDark
        ? const Color(0xFF004AAD).withValues(alpha: 0.25)
        : const Color(0xFFDBEAFE);
    final iconColor =
        isDark ? const Color(0xFF93C5FD) : const Color(0xFF004AAD);

    final bool hasPhoto =
        _newSelectedImage != null || currentPhotoUrl.trim().isNotEmpty;

    showModalBottomSheet(
      context: context,
      backgroundColor: sheetBg,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
      ),
      builder: (sheetContext) {
        return SafeArea(
          child: Padding(
            padding: const EdgeInsets.symmetric(vertical: 16, horizontal: 20),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                Container(
                  width: 40,
                  height: 4,
                  margin: const EdgeInsets.only(bottom: 16),
                  decoration: BoxDecoration(
                    color: isDark ? Colors.grey.shade700 : Colors.grey.shade300,
                    borderRadius: BorderRadius.circular(10),
                  ),
                ),
                Text(
                  'Foto Barang',
                  style: GoogleFonts.montserrat(
                    fontSize: 16,
                    fontWeight: FontWeight.bold,
                    color: textPrimary,
                  ),
                ),
                const SizedBox(height: 16),
                if (hasPhoto) ...[
                  ListTile(
                    leading: Container(
                      padding: const EdgeInsets.all(10),
                      decoration: BoxDecoration(
                        color: iconBg,
                        borderRadius: BorderRadius.circular(12),
                      ),
                      child: Icon(
                        Icons.visibility_outlined,
                        color: iconColor,
                      ),
                    ),
                    title: Text(
                      'Lihat Foto',
                      style: TextStyle(
                        fontWeight: FontWeight.w600,
                        fontSize: 14,
                        color: textPrimary,
                      ),
                    ),
                    subtitle: Text(
                      'Tampilkan preview foto barang ukuran penuh',
                      style: TextStyle(
                        fontSize: 12,
                        color: textSecondary,
                      ),
                    ),
                    onTap: () {
                      Navigator.pop(sheetContext);
                      _showPhotoPreviewDialog(currentPhotoUrl);
                    },
                  ),
                  const SizedBox(height: 6),
                ],
                ListTile(
                  leading: Container(
                    padding: const EdgeInsets.all(10),
                    decoration: BoxDecoration(
                      color: iconBg,
                      borderRadius: BorderRadius.circular(12),
                    ),
                    child: Icon(
                      Icons.camera_alt_outlined,
                      color: iconColor,
                    ),
                  ),
                  title: Text(
                    'Ganti Foto dari Kamera',
                    style: TextStyle(
                      fontWeight: FontWeight.w600,
                      fontSize: 14,
                      color: textPrimary,
                    ),
                  ),
                  subtitle: Text(
                    'Ambil foto baru menggunakan kamera perangkat',
                    style: TextStyle(
                      fontSize: 12,
                      color: textSecondary,
                    ),
                  ),
                  onTap: () {
                    Navigator.pop(sheetContext);
                    _pickNewImage(ImageSource.camera);
                  },
                ),
                const SizedBox(height: 6),
                ListTile(
                  leading: Container(
                    padding: const EdgeInsets.all(10),
                    decoration: BoxDecoration(
                      color: iconBg,
                      borderRadius: BorderRadius.circular(12),
                    ),
                    child: Icon(
                      Icons.photo_library_outlined,
                      color: iconColor,
                    ),
                  ),
                  title: Text(
                    'Ganti Foto dari Galeri',
                    style: TextStyle(
                      fontWeight: FontWeight.w600,
                      fontSize: 14,
                      color: textPrimary,
                    ),
                  ),
                  subtitle: Text(
                    'Pilih foto barang lain yang tersimpan di HP',
                    style: TextStyle(
                      fontSize: 12,
                      color: textSecondary,
                    ),
                  ),
                  onTap: () {
                    Navigator.pop(sheetContext);
                    _pickNewImage(ImageSource.gallery);
                  },
                ),
                if (_newSelectedImage != null) ...[
                  const SizedBox(height: 6),
                  ListTile(
                    leading: Container(
                      padding: const EdgeInsets.all(10),
                      decoration: BoxDecoration(
                        color: isDark
                            ? Colors.red.withValues(alpha: 0.2)
                            : Colors.red.shade50,
                        borderRadius: BorderRadius.circular(12),
                      ),
                      child: Icon(
                        Icons.undo_rounded,
                        color: Colors.red.shade400,
                      ),
                    ),
                    title: Text(
                      'Batalkan Foto Baru',
                      style: TextStyle(
                        fontWeight: FontWeight.w600,
                        fontSize: 14,
                        color: Colors.red.shade400,
                      ),
                    ),
                    onTap: () {
                      Navigator.pop(sheetContext);
                      setState(() => _newSelectedImage = null);
                    },
                  ),
                ],
              ],
            ),
          ),
        );
      },
    );
  }

  String _formatTanggalSingkat(DateTime date) {
    return '${date.day} ${_bulanSingkat[date.month - 1]} ${date.year}';
  }

  DateTime? _parseTanggalIndo(String dateStr) {
    final parts = dateStr.trim().split(' ');
    if (parts.length != 3) return null;
    final day = int.tryParse(parts[0]);
    final month = _mapBulanKeAngka[parts[1].toLowerCase()];
    final year = int.tryParse(parts[2]);
    if (day == null || month == null || year == null) return null;
    return DateTime(year, month, day);
  }

  String _singkatkanTanggalString(String rawDate) {
    final trimmed = rawDate.trim();
    if (trimmed.isEmpty || trimmed == '-') return trimmed;
    final parsed = _parseTanggalIndo(trimmed);
    if (parsed != null) return _formatTanggalSingkat(parsed);
    return trimmed;
  }

  String _formatRibuan(String digits) {
    if (digits.isEmpty) return '';
    final buffer = StringBuffer();
    for (int i = 0; i < digits.length; i++) {
      final posFromEnd = digits.length - i;
      if (i > 0 && posFromEnd % 3 == 0) buffer.write('.');
      buffer.write(digits[i]);
    }
    return buffer.toString();
  }

  String _extractDigits(String raw) {
    return raw.replaceAll(RegExp(r'[^0-9]'), '');
  }

  List<String> _getCategoryOptions() {
    final options = List<String>.from(_defaultCategories);
    if (_selectedCategory.isNotEmpty && !options.contains(_selectedCategory)) {
      options.insert(0, _selectedCategory);
    }
    return options;
  }

  List<String> _getConditionDropdownOptions() {
    final options = List<String>.from(_conditionOptions);
    if (_selectedCondition.isNotEmpty && !options.contains(_selectedCondition)) {
      options.insert(0, _selectedCondition);
    }
    return options;
  }

  String _getConditionDetailHint() {
    switch (_selectedCondition) {
      case 'Rusak':
        return 'Jelaskan kerusakan barang dan penyebabnya...';
      case 'Baret':
        return 'Jelaskan bagian barang yang baret...';
      case 'Jelek':
        return 'Jelaskan bagian kondisi barang yang kurang baik...';
      default:
        return 'Jelaskan rincian kondisi barang...';
    }
  }

  bool get _hasUnsavedChanges {
    final currentPriceDigits = _extractDigits(_purchasePriceController.text);
    return _newSelectedImage != null ||
        _nameController.text.trim() != _initialName.trim() ||
        _selectedCategory.trim() != _initialCategory.trim() ||
        _purchaseDate.trim() != _initialPurchaseDate.trim() ||
        currentPriceDigits != _initialPurchasePriceDigits ||
        _selectedCondition.trim() != _initialCondition.trim() ||
        _conditionDetailController.text.trim() !=
            _initialConditionDetail.trim() ||
        _maintenanceDetailController.text.trim() !=
            _initialMaintenanceDetail.trim();
  }

  Future<void> _pickPurchaseDate() async {
    _removeCategoryOverlayImmediate();
    final now = DateTime.now();
    final initial = _selectedPurchaseDate ?? now;
    final isDark = Theme.of(context).brightness == Brightness.dark;

    final picked = await showDatePicker(
      context: context,
      initialDate: initial,
      firstDate: DateTime(2000),
      lastDate: DateTime(now.year + 5),
      builder: (context, child) {
        return Theme(
          data: Theme.of(context).copyWith(
            colorScheme: isDark
                ? const ColorScheme.dark(
                    primary: Color(0xFF004AAD),
                    onPrimary: Colors.white,
                  )
                : const ColorScheme.light(
                    primary: Color(0xFF004AAD),
                    onPrimary: Colors.white,
                    onSurface: Colors.black87,
                  ),
          ),
          child: child!,
        );
      },
    );

    if (picked != null && mounted) {
      setState(() {
        _selectedPurchaseDate = picked;
        _purchaseDate = _formatTanggalSingkat(picked);
        if (_submitted) _purchaseDateError = null;
      });
    }
  }

  Future<void> _handleBackPress() async {
    _removeCategoryOverlayImmediate();
    if (!_hasUnsavedChanges) {
      Navigator.pop(context);
      return;
    }

    final isDark = Theme.of(context).brightness == Brightness.dark;

    final bool? shouldLeave = await showDialog<bool>(
      context: context,
      barrierDismissible: false,
      builder: (dialogContext) => Dialog(
        insetPadding: const EdgeInsets.symmetric(horizontal: 24),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
        backgroundColor: isDark ? const Color(0xFF1E1E1E) : Colors.white,
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 24),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Text(
                'Perubahan Belum Disimpan',
                textAlign: TextAlign.center,
                style: GoogleFonts.montserrat(
                  fontSize: 18,
                  fontWeight: FontWeight.bold,
                  color: isDark ? Colors.white : Colors.black,
                ),
              ),
              const SizedBox(height: 12),
              Text(
                'Anda memiliki perubahan yang belum disimpan. Apakah Anda yakin ingin keluar tanpa menyimpan?',
                textAlign: TextAlign.center,
                style: TextStyle(
                  fontSize: 13,
                  color: isDark ? Colors.white70 : Colors.black87,
                  height: 1.4,
                ),
              ),
              const SizedBox(height: 24),
              Row(
                children: [
                  Expanded(
                    child: SizedBox(
                      height: 44,
                      child: ElevatedButton(
                        onPressed: () => Navigator.pop(dialogContext, false),
                        style: ElevatedButton.styleFrom(
                          backgroundColor: const Color(0xFF004AAD),
                          foregroundColor: Colors.white,
                          elevation: 0,
                          padding: const EdgeInsets.symmetric(horizontal: 8),
                          shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(10),
                          ),
                        ),
                        child: const FittedBox(
                          fit: BoxFit.scaleDown,
                          child: Text(
                            'Lanjutkan Edit',
                            maxLines: 1,
                            textAlign: TextAlign.center,
                            style: TextStyle(
                              fontSize: 13,
                              fontWeight: FontWeight.w600,
                            ),
                          ),
                        ),
                      ),
                    ),
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: SizedBox(
                      height: 44,
                      child: OutlinedButton(
                        onPressed: () => Navigator.pop(dialogContext, true),
                        style: OutlinedButton.styleFrom(
                          foregroundColor: isDark
                              ? const Color(0xFF60A5FA)
                              : const Color(0xFF004AAD),
                          side: const BorderSide(
                            color: Color(0xFF64A1F4),
                            width: 1.2,
                          ),
                          padding: const EdgeInsets.symmetric(horizontal: 8),
                          shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(10),
                          ),
                        ),
                        child: const Text(
                          'Keluar',
                          maxLines: 1,
                          textAlign: TextAlign.center,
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
      ),
    );

    if (shouldLeave == true && mounted) {
      Navigator.pop(context);
    }
  }

  Widget _buildAnimatedTrashIcon() {
    return AnimatedBuilder(
      animation: _trashLidController,
      builder: (context, _) {
        return CustomPaint(
          size: const Size(24, 24),
          painter: _AnimatedTrashPainter(
            color: Colors.red,
            lidAngle: _trashLidAngleAnim.value,
            lidLift: _trashLidLiftAnim.value,
          ),
        );
      },
    );
  }

  Future<void> _confirmDeleteAsset() async {
    _removeCategoryOverlayImmediate();
    await _trashLidController.forward();
    if (!mounted) return;

    final isDark = Theme.of(context).brightness == Brightness.dark;
    final bool? confirmed = await showDialog<bool>(
      context: context,
      barrierDismissible: false,
      builder: (dialogContext) => Dialog(
        insetPadding: const EdgeInsets.symmetric(horizontal: 24),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
        backgroundColor: isDark ? const Color(0xFF1E1E1E) : Colors.white,
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 24),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Text(
                'Hapus Barang',
                textAlign: TextAlign.center,
                style: GoogleFonts.montserrat(
                  fontSize: 18,
                  fontWeight: FontWeight.bold,
                  color: isDark ? Colors.white : Colors.black,
                ),
              ),
              const SizedBox(height: 12),
              Text(
                'Apakah Anda ingin menghapus barang ini dari daftar? Semua riwayat perawatan juga akan terhapus.',
                textAlign: TextAlign.center,
                style: TextStyle(
                  fontSize: 13,
                  color: isDark ? Colors.white70 : Colors.black87,
                  height: 1.4,
                ),
              ),
              const SizedBox(height: 24),
              Row(
                children: [
                  Expanded(
                    child: SizedBox(
                      height: 44,
                      child: ElevatedButton(
                        onPressed: () => Navigator.pop(dialogContext, true),
                        style: ElevatedButton.styleFrom(
                          backgroundColor: const Color(0xFF004AAD),
                          foregroundColor: Colors.white,
                          elevation: 0,
                          padding: const EdgeInsets.symmetric(horizontal: 8),
                          shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(10),
                          ),
                        ),
                        child: const Text(
                          'Ya, Hapus',
                          maxLines: 1,
                          textAlign: TextAlign.center,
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
                      height: 44,
                      child: OutlinedButton(
                        onPressed: () => Navigator.pop(dialogContext, false),
                        style: OutlinedButton.styleFrom(
                          foregroundColor: isDark
                              ? const Color(0xFF60A5FA)
                              : const Color(0xFF004AAD),
                          side: const BorderSide(
                            color: Color(0xFF64A1F4),
                            width: 1.2,
                          ),
                          padding: const EdgeInsets.symmetric(horizontal: 8),
                          shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(10),
                          ),
                        ),
                        child: const Text(
                          'Batal',
                          maxLines: 1,
                          textAlign: TextAlign.center,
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
      ),
    );

    if (confirmed != true) {
      if (mounted) {
        _trashLidController.reverse();
      }
      return;
    }

    if (mounted) {
      await _assetService.deleteAsset(widget.assetId);
      if (mounted) {
        showTopNotif(context, 'Barang berhasil dihapus.');
        Navigator.pop(context);
      }
    }
  }

  Future<void> _saveChanges(String purchaseType) async {
    _removeCategoryOverlayImmediate();
    if (_isSaving) return;

    setState(() => _submitted = true);
    if (!_validateForm()) return;

    final updatedName = _nameController.text.trim();
    final updatedCondition = _selectedCondition.trim();
    final updatedConditionDetail = _conditionDetailController.text.trim();
    final rawPriceDigits = _extractDigits(_purchasePriceController.text);
    final int parsedPrice = int.tryParse(rawPriceDigits) ?? 0;

    _nameFocusNode.unfocus();
    setState(() => _isSaving = true);

    try {
      String? updatedPhotoUrl;
      if (_newSelectedImage != null) {
        updatedPhotoUrl =
            await _assetService.uploadAssetImage(_newSelectedImage!);
      }

      final cleanDigits = parsedPrice == 0 ? '' : parsedPrice.toString();
      final formattedPrice =
          parsedPrice == 0 ? 'Rp 0' : 'Rp ${_formatRibuan(cleanDigits)}';
      final updatedCategory = _selectedCategory.trim();
      final updatedDate = _singkatkanTanggalString(_purchaseDate.trim());
      final updatedDetail = _maintenanceDetailController.text.trim();

      final Map<String, dynamic> updatePayload = {
        'name': updatedName,
        'category': updatedCategory,
        'purchaseDate': updatedDate,
        'purchasePrice': formattedPrice,
        'condition': updatedCondition,
        'conditionDetail': updatedConditionDetail,
        'maintenanceDetail': updatedDetail,
      };

      if (updatedPhotoUrl != null) {
        updatePayload['photoUrl'] = updatedPhotoUrl;
      }

      if (purchaseType == 'Second') {
        updatePayload['secondHandPurchaseDate'] = updatedDate;
      }

      await _assetService.updateAsset(widget.assetId, updatePayload);

      _newSelectedImage = null;
      _initialName = updatedName;
      _initialCategory = updatedCategory;
      _initialPurchaseDate = updatedDate;
      _initialPurchasePriceDigits = cleanDigits;
      _initialCondition = updatedCondition;
      _initialConditionDetail = updatedConditionDetail;
      _initialMaintenanceDetail = updatedDetail;

      if (mounted) {
        showTopNotif(context, 'Perubahan berhasil disimpan.');
        Navigator.pop(context, true);
      }
    } catch (e) {
      if (mounted) {
        setState(() => _isSaving = false);
        showTopNotif(
          context,
          'Gagal menyimpan perubahan: $e',
          isError: true,
        );
      }
    }
  }

  Widget _infoCard({
    required String label,
    required String value,
    required bool isDark,
  }) {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
      decoration: BoxDecoration(
        color: isDark ? const Color(0xFF1E1E1E) : Colors.white,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(
          color: isDark ? Colors.grey.shade800 : const Color(0xFFE2E8F0),
          width: 1,
        ),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            label,
            style: TextStyle(
              fontSize: 11.5,
              color: isDark ? Colors.grey.shade400 : Colors.grey.shade600,
            ),
          ),
          const SizedBox(height: 4),
          Text(
            value,
            style: TextStyle(
              fontSize: 13.5,
              fontWeight: FontWeight.bold,
              color: isDark ? Colors.white : Colors.black87,
            ),
          ),
        ],
      ),
    );
  }

  InputDecoration _editableBoxDecoration(
    String hint,
    bool isDark, {
    String? prefixText,
    bool hasError = false,
  }) {
    final defaultBorderColor =
        isDark ? Colors.grey.shade800 : const Color(0xFFE2E8F0);
    final activeBorderColor = hasError ? Colors.redAccent : defaultBorderColor;
    final activeWidth = hasError ? 1.3 : 1.0;

    return InputDecoration(
      hintText: hint,
      hintStyle: TextStyle(fontSize: 13, color: Colors.grey.shade500),
      prefixText: prefixText,
      prefixStyle: TextStyle(
        fontSize: 13.5,
        fontWeight: FontWeight.bold,
        color: isDark ? Colors.white : Colors.black87,
      ),
      filled: true,
      fillColor: isDark ? const Color(0xFF1E1E1E) : Colors.white,
      contentPadding: const EdgeInsets.symmetric(horizontal: 14, vertical: 13),
      border: OutlineInputBorder(
        borderRadius: BorderRadius.circular(12),
        borderSide: BorderSide(color: activeBorderColor, width: activeWidth),
      ),
      enabledBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(12),
        borderSide: BorderSide(color: activeBorderColor, width: activeWidth),
      ),
      focusedBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(12),
        borderSide: BorderSide(
          color: hasError ? Colors.redAccent : const Color(0xFF004AAD),
          width: 1.5,
        ),
      ),
    );
  }

  Widget _buildAssetPhoto(String photoUrl, bool isDark) {
    if (_newSelectedImage != null) {
      return Image.file(
        _newSelectedImage!,
        fit: BoxFit.cover,
        gaplessPlayback: true,
      );
    }

    if (photoUrl.isEmpty) return _photoPlaceholder(isDark);

    if (photoUrl.startsWith('data:image')) {
      final bytes = _getPhotoBytes(photoUrl);
      if (bytes == null) return _photoPlaceholder(isDark);
      return Image.memory(
        bytes,
        fit: BoxFit.cover,
        gaplessPlayback: true,
        errorBuilder: (_, _, _) => _photoPlaceholder(isDark),
      );
    }

    return Image.network(
      photoUrl,
      fit: BoxFit.cover,
      gaplessPlayback: true,
      errorBuilder: (_, _, _) => _photoPlaceholder(isDark),
    );
  }

  Widget _buildDetailSkeletonScaffold(
    Color bgColor,
    Color textPrimary,
    bool isDark,
  ) {
    return Scaffold(
      backgroundColor: bgColor,
      appBar: AppBar(
        backgroundColor: bgColor,
        elevation: 0,
        scrolledUnderElevation: 0,
        centerTitle: true,
        leading: IconButton(
          icon: Icon(Icons.arrow_back, color: textPrimary),
          onPressed: () => Navigator.pop(context),
        ),
        title: Text(
          'Detail Barang',
          style: GoogleFonts.montserrat(
            fontSize: 18,
            fontWeight: FontWeight.bold,
            color: textPrimary,
          ),
        ),
      ),
      body: SingleChildScrollView(
        physics: const NeverScrollableScrollPhysics(),
        padding: const EdgeInsets.only(bottom: 32),
        child: SkeletonShimmer(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              // Banner Foto Placeholder
              const SkeletonBox(
                width: double.infinity,
                height: 205,
                borderRadius: 0,
              ),
              Padding(
                padding: const EdgeInsets.fromLTRB(20, 18, 20, 0),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    // Nama Barang & Chip Kategori
                    const Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        SkeletonBox(width: 190, height: 22, borderRadius: 8),
                        SkeletonBox(width: 84, height: 26, borderRadius: 20),
                      ],
                    ),
                    const SizedBox(height: 22),

                    // Informasi Pembelian
                    const SkeletonBox(width: 150, height: 15, borderRadius: 6),
                    const SizedBox(height: 10),
                    const Row(
                      children: [
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              SkeletonBox(
                                width: 105,
                                height: 11,
                                borderRadius: 4,
                              ),
                              SizedBox(height: 6),
                              SkeletonBox(
                                width: double.infinity,
                                height: 48,
                                borderRadius: 12,
                              ),
                            ],
                          ),
                        ),
                        SizedBox(width: 12),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              SkeletonBox(
                                width: 95,
                                height: 11,
                                borderRadius: 4,
                              ),
                              SizedBox(height: 6),
                              SkeletonBox(
                                width: double.infinity,
                                height: 48,
                                borderRadius: 12,
                              ),
                            ],
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 20),

                    // Kondisi Barang
                    const SkeletonBox(width: 115, height: 15, borderRadius: 6),
                    const SizedBox(height: 8),
                    const SkeletonBox(
                      width: double.infinity,
                      height: 48,
                      borderRadius: 12,
                    ),
                    const SizedBox(height: 20),

                    // Rincian Kondisi Barang
                    const SkeletonBox(width: 160, height: 15, borderRadius: 6),
                    const SizedBox(height: 8),
                    const SkeletonBox(
                      width: double.infinity,
                      height: 72,
                      borderRadius: 12,
                    ),
                    const SizedBox(height: 20),

                    // Catatan Perawatan Terakhir
                    const SkeletonBox(width: 185, height: 15, borderRadius: 6),
                    const SizedBox(height: 8),
                    const Row(
                      children: [
                        Expanded(
                          child: SkeletonBox(
                            width: double.infinity,
                            height: 62,
                            borderRadius: 12,
                          ),
                        ),
                        SizedBox(width: 12),
                        Expanded(
                          child: SkeletonBox(
                            width: double.infinity,
                            height: 62,
                            borderRadius: 12,
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 20),

                    // Rincian Perawatan
                    const SkeletonBox(width: 130, height: 15, borderRadius: 6),
                    const SizedBox(height: 8),
                    const SkeletonBox(
                      width: double.infinity,
                      height: 72,
                      borderRadius: 12,
                    ),
                    const SizedBox(height: 24),

                    // Tombol Simpan Perubahan
                    const SkeletonBox(
                      width: double.infinity,
                      height: 50,
                      borderRadius: 14,
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    const primaryBlue = Color(0xFF004AAD);
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final bgColor =
        isDark ? const Color(0xFF121212) : const Color(0xFFF3F4F6);
    final surfaceColor = isDark ? const Color(0xFF1E1E1E) : Colors.white;
    final borderColor =
        isDark ? Colors.grey.shade800 : const Color(0xFFE2E8F0);
    final textPrimary = isDark ? Colors.white : Colors.black;

    return StreamBuilder<QuerySnapshot>(
      stream: _assetsStream,
      builder: (context, snapshot) {
        final docs = snapshot.data?.docs ?? [];
        final matched = docs.where((d) => d.id == widget.assetId).toList();

        if (matched.isNotEmpty) {
          _cachedAssetData = matched.first.data() as Map<String, dynamic>? ?? {};
        }

        if (!_minSkeletonElapsed || _cachedAssetData == null) {
          if (!_minSkeletonElapsed ||
              snapshot.connectionState == ConnectionState.waiting) {
            return _buildDetailSkeletonScaffold(bgColor, textPrimary, isDark);
          }
          return Scaffold(
            backgroundColor: bgColor,
            appBar: AppBar(backgroundColor: bgColor),
            body: const Center(child: Text('Data barang tidak ditemukan.')),
          );
        }

        final data = _cachedAssetData!;
        final rawName = (data['name'] ?? '-').toString();
        final rawCategory = (data['category'] ?? 'Umum').toString();
        final photoUrl = (data['photoUrl'] ?? '').toString();
        final purchaseType = (data['purchaseType'] ?? 'Baru').toString();
        final rawPurchaseDate = (data['purchaseDate'] ?? '-').toString();
        final rawPurchasePrice = (data['purchasePrice'] ?? 'Rp 0').toString();
        final lastMaintenance = _singkatkanTanggalString(
          (data['lastMaintenance'] ?? '-').toString(),
        );
        final lastMaintenanceCost =
            (data['lastMaintenanceCost'] ?? 'Rp 0').toString();

        if (!_isInitialized) {
          _initialName = rawName;
          _nameController.text = rawName;

          _initialCategory = rawCategory.isEmpty ? 'Umum' : rawCategory;
          _selectedCategory = _initialCategory;

          _selectedPurchaseDate = _parseTanggalIndo(rawPurchaseDate);
          _initialPurchaseDate = _singkatkanTanggalString(rawPurchaseDate);
          _purchaseDate = _initialPurchaseDate;

          _initialPurchasePriceDigits = _extractDigits(rawPurchasePrice);
          _purchasePriceController.text =
              _formatRibuan(_initialPurchasePriceDigits);

          final rawCond = (data['condition'] ?? '').toString().trim();
          _initialCondition = rawCond.isEmpty ? 'Bagus' : rawCond;
          _selectedCondition = _initialCondition;

          _initialConditionDetail =
              (data['conditionDetail'] ?? '').toString();
          _conditionDetailController.text = _initialConditionDetail;

          _initialMaintenanceDetail =
              (data['maintenanceDetail'] ?? '').toString();
          _maintenanceDetailController.text = _initialMaintenanceDetail;
          _isInitialized = true;
        }

        final categoryOptions = _getCategoryOptions();
        final conditionDropdownOptions = _getConditionDropdownOptions();

        return PopScope(
          canPop: false,
          onPopInvokedWithResult: (didPop, _) async {
            if (didPop) return;
            await _handleBackPress();
          },
          child: Scaffold(
            backgroundColor: bgColor,
            appBar: AppBar(
              backgroundColor: bgColor,
              elevation: 0,
              scrolledUnderElevation: 0,
              centerTitle: true,
              leading: IconButton(
                icon: Icon(Icons.arrow_back, color: textPrimary),
                onPressed: _isSaving ? null : _handleBackPress,
              ),
              title: Text(
                'Detail Barang',
                style: GoogleFonts.montserrat(
                  fontSize: 18,
                  fontWeight: FontWeight.bold,
                  color: textPrimary,
                ),
              ),
              actions: [
                IconButton(
                  tooltip: 'Hapus Barang',
                  icon: _buildAnimatedTrashIcon(),
                  onPressed: _isSaving ? null : _confirmDeleteAsset,
                ),
              ],
            ),
            body: SingleChildScrollView(
              padding: const EdgeInsets.only(bottom: 32),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  GestureDetector(
                    onTap: () => _showPhotoActionSheet(photoUrl),
                    child: Hero(
                      tag: 'asset_hero_${widget.assetId}',
                      createRectTween: (begin, end) =>
                          MaterialRectArcTween(begin: begin, end: end),
                      child: Container(
                        width: double.infinity,
                        height: 205,
                        color: isDark
                            ? const Color(0xFF1E1E1E)
                            : const Color(0xFFE5E7EB),
                        child: Stack(
                          fit: StackFit.expand,
                          children: [
                            _buildAssetPhoto(photoUrl, isDark),
                            if (_newSelectedImage != null ||
                                photoUrl.trim().isNotEmpty)
                              Positioned(
                                right: 12,
                                bottom: 12,
                                child: Container(
                                  padding: const EdgeInsets.symmetric(
                                    horizontal: 11,
                                    vertical: 6,
                                  ),
                                  decoration: BoxDecoration(
                                    color: Colors.black.withValues(alpha: 0.62),
                                    borderRadius: BorderRadius.circular(20),
                                  ),
                                  child: const Row(
                                    mainAxisSize: MainAxisSize.min,
                                    children: [
                                      Icon(
                                        Icons.photo_camera_outlined,
                                        size: 14,
                                        color: Colors.white,
                                      ),
                                      SizedBox(width: 5),
                                      Text(
                                        'Lihat / Ganti Foto',
                                        style: TextStyle(
                                          color: Colors.white,
                                          fontSize: 11.5,
                                          fontWeight: FontWeight.w600,
                                        ),
                                      ),
                                    ],
                                  ),
                                ),
                              ),
                          ],
                        ),
                      ),
                    ),
                  ),
                  Padding(
                    padding: const EdgeInsets.fromLTRB(20, 18, 20, 0),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Row(
                          crossAxisAlignment: CrossAxisAlignment.center,
                          children: [
                            Expanded(
                              child: TextField(
                                controller: _nameController,
                                focusNode: _nameFocusNode,
                                enabled: !_isSaving,
                                maxLines: null,
                                textInputAction: TextInputAction.done,
                                onSubmitted: (_) => _nameFocusNode.unfocus(),
                                onChanged: (_) {
                                  if (_submitted) _validateForm();
                                },
                                style: GoogleFonts.montserrat(
                                  fontSize: 18.5,
                                  fontWeight: FontWeight.bold,
                                  color: textPrimary,
                                ),
                                decoration: InputDecoration(
                                  hintText: 'Masukkan nama barang...',
                                  hintStyle: TextStyle(
                                    fontSize: 15,
                                    fontWeight: FontWeight.w500,
                                    color: Colors.grey.shade500,
                                  ),
                                  isDense: true,
                                  contentPadding: _nameError != null
                                      ? const EdgeInsets.symmetric(
                                          horizontal: 12,
                                          vertical: 10,
                                        )
                                      : EdgeInsets.zero,
                                  border: _nameError != null
                                      ? OutlineInputBorder(
                                          borderRadius:
                                              BorderRadius.circular(12),
                                          borderSide: const BorderSide(
                                            color: Colors.redAccent,
                                            width: 1.3,
                                          ),
                                        )
                                      : InputBorder.none,
                                  enabledBorder: _nameError != null
                                      ? OutlineInputBorder(
                                          borderRadius:
                                              BorderRadius.circular(12),
                                          borderSide: const BorderSide(
                                            color: Colors.redAccent,
                                            width: 1.3,
                                          ),
                                        )
                                      : InputBorder.none,
                                  focusedBorder: _nameError != null
                                      ? OutlineInputBorder(
                                          borderRadius:
                                              BorderRadius.circular(12),
                                          borderSide: const BorderSide(
                                            color: Colors.redAccent,
                                            width: 1.5,
                                          ),
                                        )
                                      : InputBorder.none,
                                  disabledBorder: InputBorder.none,
                                ),
                              ),
                            ),
                            const SizedBox(width: 10),
                            CompositedTransformTarget(
                              link: _categoryLayerLink,
                              child: GestureDetector(
                                key: _categoryChipKey,
                                behavior: HitTestBehavior.opaque,
                                onTap: () =>
                                    _toggleCategoryMenu(categoryOptions),
                                child: Container(
                                  padding: const EdgeInsets.symmetric(
                                    horizontal: 14,
                                    vertical: 5,
                                  ),
                                  decoration: BoxDecoration(
                                    color: isDark
                                        ? const Color(0xFF172554)
                                        : const Color(0xFFDBEAFE),
                                    borderRadius: BorderRadius.circular(20),
                                    border: Border.all(
                                      color: _isCategoryMenuOpen
                                          ? primaryBlue
                                          : (isDark
                                              ? const Color(0xFF1D4ED8)
                                              : const Color(0xFF93C5FD)),
                                      width: _isCategoryMenuOpen ? 1.4 : 1.0,
                                    ),
                                  ),
                                  child: Text(
                                    _selectedCategory,
                                    style: TextStyle(
                                      fontSize: 12,
                                      fontWeight: FontWeight.w600,
                                      color: isDark
                                          ? const Color(0xFF60A5FA)
                                          : primaryBlue,
                                    ),
                                  ),
                                ),
                              ),
                            ),
                          ],
                        ),
                        _buildErrorText(_nameError),
                        const SizedBox(height: 18),
                        Text(
                          'Informasi Pembelian',
                          style: GoogleFonts.montserrat(
                            fontSize: 14,
                            fontWeight: FontWeight.bold,
                            color: textPrimary,
                          ),
                        ),
                        const SizedBox(height: 8),
                        Row(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Expanded(
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Text(
                                    purchaseType == 'Second'
                                        ? 'Tanggal Pembelian (Second)'
                                        : 'Tanggal Pembelian',
                                    style: TextStyle(
                                      fontSize: 11.5,
                                      color: isDark
                                          ? Colors.grey.shade400
                                          : Colors.grey.shade600,
                                    ),
                                  ),
                                  const SizedBox(height: 6),
                                  InkWell(
                                    onTap:
                                        _isSaving ? null : _pickPurchaseDate,
                                    borderRadius: BorderRadius.circular(12),
                                    child: Container(
                                      height: 48,
                                      padding: const EdgeInsets.symmetric(
                                        horizontal: 12,
                                      ),
                                      decoration: BoxDecoration(
                                        color: surfaceColor,
                                        borderRadius: BorderRadius.circular(12),
                                        border: Border.all(
                                          color: _purchaseDateError != null
                                              ? Colors.redAccent
                                              : borderColor,
                                          width: _purchaseDateError != null
                                              ? 1.3
                                              : 1.0,
                                        ),
                                      ),
                                      child: Row(
                                        children: [
                                          Expanded(
                                            child: Text(
                                              _purchaseDate.isEmpty ||
                                                      _purchaseDate == '-'
                                                  ? 'Pilih tanggal...'
                                                  : _purchaseDate,
                                              overflow: TextOverflow.ellipsis,
                                              style: TextStyle(
                                                fontSize: 13,
                                                fontWeight: FontWeight.bold,
                                                color: (_purchaseDate.isEmpty ||
                                                        _purchaseDate == '-')
                                                    ? Colors.grey.shade500
                                                    : (isDark
                                                        ? Colors.white
                                                        : Colors.black87),
                                              ),
                                            ),
                                          ),
                                          const SizedBox(width: 6),
                                          Icon(
                                            Icons.calendar_today_outlined,
                                            size: 16,
                                            color: isDark
                                                ? Colors.grey.shade400
                                                : Colors.grey.shade600,
                                          ),
                                        ],
                                      ),
                                    ),
                                  ),
                                  _buildErrorText(_purchaseDateError),
                                ],
                              ),
                            ),
                            const SizedBox(width: 12),
                            Expanded(
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Text(
                                    'Harga Pembelian',
                                    style: TextStyle(
                                      fontSize: 11.5,
                                      color: isDark
                                          ? Colors.grey.shade400
                                          : Colors.grey.shade600,
                                    ),
                                  ),
                                  const SizedBox(height: 6),
                                  SizedBox(
                                    height: 48,
                                    child: TextField(
                                      controller: _purchasePriceController,
                                      keyboardType: TextInputType.number,
                                      inputFormatters: [
                                        FilteringTextInputFormatter.digitsOnly,
                                        _RibuanFormatter(),
                                      ],
                                      onChanged: (_) {
                                        if (_submitted) _validateForm();
                                      },
                                      style: TextStyle(
                                        fontSize: 13.5,
                                        fontWeight: FontWeight.bold,
                                        color: isDark
                                            ? Colors.white
                                            : Colors.black87,
                                      ),
                                      decoration: _editableBoxDecoration(
                                        '0',
                                        isDark,
                                        prefixText: 'Rp ',
                                        hasError: _priceError != null,
                                      ),
                                    ),
                                  ),
                                  _buildErrorText(_priceError),
                                ],
                              ),
                            ),
                          ],
                        ),
                        const SizedBox(height: 18),
                        Text(
                          'Kondisi Barang',
                          style: GoogleFonts.montserrat(
                            fontSize: 14,
                            fontWeight: FontWeight.bold,
                            color: textPrimary,
                          ),
                        ),
                        const SizedBox(height: 8),
                        CustomAppDropdown(
                          value: _selectedCondition,
                          items: conditionDropdownOptions,
                          hint: 'Pilih kondisi barang...',
                          enabled: !_isSaving,
                          fillColor: surfaceColor,
                          borderColor: borderColor,
                          textStyle: TextStyle(
                            fontSize: 13.5,
                            fontWeight: FontWeight.bold,
                            color: isDark ? Colors.white : Colors.black87,
                          ),
                          onChanged: (val) {
                            setState(() {
                              _selectedCondition = val;
                              if (_submitted) _validateForm();
                            });
                          },
                        ),
                        const SizedBox(height: 18),
                        Text(
                          'Rincian Kondisi Barang',
                          style: GoogleFonts.montserrat(
                            fontSize: 14,
                            fontWeight: FontWeight.bold,
                            color: textPrimary,
                          ),
                        ),
                        const SizedBox(height: 8),
                        TextField(
                          controller: _conditionDetailController,
                          maxLines: 3,
                          minLines: 2,
                          onChanged: (_) {
                            if (_submitted) _validateForm();
                          },
                          style: TextStyle(
                            fontSize: 13.5,
                            color: isDark ? Colors.white : Colors.black87,
                            height: 1.35,
                          ),
                          decoration: _editableBoxDecoration(
                            _getConditionDetailHint(),
                            isDark,
                            hasError: _conditionDetailError != null,
                          ),
                        ),
                        _buildErrorText(_conditionDetailError),
                        const SizedBox(height: 18),
                        Text(
                          'Catatan Perawatan Terakhir',
                          style: GoogleFonts.montserrat(
                            fontSize: 14,
                            fontWeight: FontWeight.bold,
                            color: textPrimary,
                          ),
                        ),
                        const SizedBox(height: 8),
                        Row(
                          children: [
                            Expanded(
                              child: _infoCard(
                                label: 'Tanggal Perawatan Terakhir',
                                value: lastMaintenance,
                                isDark: isDark,
                              ),
                            ),
                            const SizedBox(width: 12),
                            Expanded(
                              child: _infoCard(
                                label: 'Biaya Perawatan Terakhir',
                                value: lastMaintenanceCost,
                                isDark: isDark,
                              ),
                            ),
                          ],
                        ),
                        const SizedBox(height: 18),
                        Text(
                          'Rincian Perawatan',
                          style: GoogleFonts.montserrat(
                            fontSize: 14,
                            fontWeight: FontWeight.bold,
                            color: textPrimary,
                          ),
                        ),
                        const SizedBox(height: 8),
                        TextField(
                          controller: _maintenanceDetailController,
                          maxLines: 3,
                          minLines: 2,
                          style: TextStyle(
                            fontSize: 13.5,
                            color: isDark ? Colors.white : Colors.black87,
                            height: 1.35,
                          ),
                          decoration: _editableBoxDecoration(
                            'Belum ada catatan perawatan.',
                            isDark,
                          ),
                        ),
                        const SizedBox(height: 24),
                        SizedBox(
                          width: double.infinity,
                          child: ElevatedButton(
                            onPressed: _isSaving
                                ? null
                                : () => _saveChanges(purchaseType),
                            style: ElevatedButton.styleFrom(
                              backgroundColor: primaryBlue,
                              foregroundColor: Colors.white,
                              elevation: 0,
                              padding: const EdgeInsets.symmetric(vertical: 15),
                              shape: RoundedRectangleBorder(
                                borderRadius: BorderRadius.circular(14),
                              ),
                            ),
                            child: _isSaving
                                ? const SizedBox(
                                    height: 20,
                                    width: 20,
                                    child: CircularProgressIndicator(
                                      color: Colors.white,
                                      strokeWidth: 2.5,
                                    ),
                                  )
                                : Text(
                                    'Simpan Perubahan',
                                    style: GoogleFonts.montserrat(
                                      fontSize: 15,
                                      fontWeight: FontWeight.bold,
                                    ),
                                  ),
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            ),
          ),
        );
      },
    );
  }

  Widget _photoPlaceholder(bool isDark) {
    return Column(
      mainAxisAlignment: MainAxisAlignment.center,
      children: [
        Icon(
          Icons.add_a_photo_outlined,
          size: 42,
          color: Colors.grey.shade500,
        ),
        const SizedBox(height: 6),
        Text(
          'Ketuk untuk Unggah Foto Barang',
          style: TextStyle(
            fontSize: 12.5,
            color: isDark ? Colors.grey.shade400 : Colors.grey.shade600,
          ),
        ),
      ],
    );
  }
}

class _AnimatedTrashPainter extends CustomPainter {
  final Color color;
  final double lidAngle;
  final double lidLift;

  const _AnimatedTrashPainter({
    required this.color,
    required this.lidAngle,
    required this.lidLift,
  });

  @override
  void paint(Canvas canvas, Size size) {
    final paint = Paint()
      ..color = color
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.9
      ..strokeCap = StrokeCap.round
      ..strokeJoin = StrokeJoin.round;

    final w = size.width;
    final h = size.height;

    // 1. Badan tong sampah (statis)
    final bodyPath = Path()
      ..moveTo(w * 0.27, h * 0.36)
      ..lineTo(w * 0.31, h * 0.80)
      ..quadraticBezierTo(w * 0.32, h * 0.86, w * 0.38, h * 0.86)
      ..lineTo(w * 0.62, h * 0.86)
      ..quadraticBezierTo(w * 0.68, h * 0.86, w * 0.69, h * 0.80)
      ..lineTo(w * 0.73, h * 0.36);
    canvas.drawPath(bodyPath, paint);

    // Garis vertikal dalam tong sampah
    canvas.drawLine(
      Offset(w * 0.43, h * 0.47),
      Offset(w * 0.44, h * 0.74),
      paint,
    );
    canvas.drawLine(
      Offset(w * 0.57, h * 0.47),
      Offset(w * 0.56, h * 0.74),
      paint,
    );

    // 2. Tutup & gagang tong sampah (berengsel di sisi kanan agar mangap ke atas)
    canvas.save();
    final pivot = Offset(w * 0.79, h * 0.31 + lidLift);
    canvas.translate(pivot.dx, pivot.dy);
    canvas.rotate(lidAngle);
    canvas.translate(-pivot.dx, -pivot.dy);

    // Garis tutup utama
    canvas.drawLine(
      Offset(w * 0.21, h * 0.31 + lidLift),
      Offset(w * 0.79, h * 0.31 + lidLift),
      paint,
    );

    // Gagang atas tutup
    final handlePath = Path()
      ..moveTo(w * 0.41, h * 0.31 + lidLift)
      ..lineTo(w * 0.41, h * 0.22 + lidLift)
      ..quadraticBezierTo(
        w * 0.41,
        h * 0.18 + lidLift,
        w * 0.45,
        h * 0.18 + lidLift,
      )
      ..lineTo(w * 0.55, h * 0.18 + lidLift)
      ..quadraticBezierTo(
        w * 0.59,
        h * 0.18 + lidLift,
        w * 0.59,
        h * 0.22 + lidLift,
      )
      ..lineTo(w * 0.59, h * 0.31 + lidLift);
    canvas.drawPath(handlePath, paint);

    canvas.restore();
  }

  @override
  bool shouldRepaint(covariant _AnimatedTrashPainter oldDelegate) {
    return oldDelegate.lidAngle != lidAngle ||
        oldDelegate.lidLift != lidLift ||
        oldDelegate.color != color;
  }
}

class _RibuanFormatter extends TextInputFormatter {
  @override
  TextEditingValue formatEditUpdate(
    TextEditingValue oldValue,
    TextEditingValue newValue,
  ) {
    final digits = newValue.text.replaceAll('.', '');
    if (digits.isEmpty) {
      return const TextEditingValue(text: '');
    }
    final buffer = StringBuffer();
    for (int i = 0; i < digits.length; i++) {
      final posFromEnd = digits.length - i;
      if (i > 0 && posFromEnd % 3 == 0) buffer.write('.');
      buffer.write(digits[i]);
    }
    final formatted = buffer.toString();
    return TextEditingValue(
      text: formatted,
      selection: TextSelection.collapsed(offset: formatted.length),
    );
  }
}