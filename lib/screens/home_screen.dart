import 'dart:async';
import 'dart:convert';
import 'dart:math' as math;
import 'dart:typed_data';
import 'dart:ui' show lerpDouble;

import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';

import '../services/asset_service.dart';
import '../utils/skeleton_shimmer.dart';
import '../utils/sliding_category_pills.dart';
import 'detail_barang_screen.dart';
import 'notifikasi_screen.dart';
import 'tambah_barang_screen.dart';

class HomeScreen extends StatefulWidget {
  final VoidCallback? onNavigateToJadwal;

  const HomeScreen({super.key, this.onNavigateToJadwal});

  @override
  State<HomeScreen> createState() => _HomeScreenState();
}

class _HomeScreenState extends State<HomeScreen>
    with SingleTickerProviderStateMixin {
  final AssetService _assetService = AssetService();
  final TextEditingController _searchController = TextEditingController();
  final FocusNode _searchFocusNode = FocusNode();
  final LayerLink _searchLayerLink = LayerLink();

  late Stream<QuerySnapshot> _assetsStream;
  late Stream<QuerySnapshot> _upcomingSchedulesStream;
  StreamSubscription<User?>? _userSub;
  String? _lastUserEmail;

  late AnimationController _bellController;
  Timer? _bellPeriodicTimer;
  int _lastUrgentCount = 0;

  final Map<String, Uint8List> _base64Cache = {};

  String _searchQuery = '';
  String _selectedCategory = 'Semua';
  bool _hasShownOverdueDialog = false;
  bool _minSkeletonElapsed = false;
  bool _isSearchFocused = false;
  bool _hideSuggestions = false;
  Timer? _skeletonTimer;

  final List<String> _categories = const [
    'Semua',
    'Elektronik',
    'Kendaraan',
    'Furnitur',
    'Peralatan Rumah',
    'Olahraga & Hobi',
    'Umum',
    'Lainnya',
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

  @override
  void initState() {
    super.initState();
    _lastUserEmail = FirebaseAuth.instance.currentUser?.email;
    _assetsStream = _assetService.getAssetsStream();
    _upcomingSchedulesStream = _createUpcomingSchedulesStream();

    _bellController = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 680),
    );

    _bellPeriodicTimer = Timer.periodic(
      const Duration(milliseconds: 2400),
      (_) {
        if (mounted && _lastUrgentCount > 0 && !_bellController.isAnimating) {
          _triggerBellShake();
        }
      },
    );

    _searchFocusNode.addListener(_handleSearchFocusChange);

    _userSub = FirebaseAuth.instance.userChanges().listen((user) {
      if (!mounted || user == null) return;
      if (user.email != _lastUserEmail) {
        _lastUserEmail = user.email;
        setState(() {
          _assetsStream = _assetService.getAssetsStream();
          _upcomingSchedulesStream = _createUpcomingSchedulesStream();
        });
      }
    });

    _skeletonTimer = Timer(const Duration(milliseconds: 1200), () {
      if (mounted) {
        setState(() => _minSkeletonElapsed = true);
      }
    });
  }

  void _triggerBellShake() {
    if (!mounted) return;
    _bellController.forward(from: 0.0);
  }

  void _handleSearchFocusChange() {
    if (!mounted) return;
    setState(() {
      _isSearchFocused = _searchFocusNode.hasFocus;
      if (_searchFocusNode.hasFocus) {
        _hideSuggestions = false;
      }
    });
  }

  @override
  void dispose() {
    _userSub?.cancel();
    _skeletonTimer?.cancel();
    _bellPeriodicTimer?.cancel();
    _bellController.dispose();
    _searchFocusNode.removeListener(_handleSearchFocusChange);
    _searchFocusNode.dispose();
    _searchController.dispose();
    _base64Cache.clear();
    super.dispose();
  }

  Stream<QuerySnapshot> _createUpcomingSchedulesStream() {
    final uid = FirebaseAuth.instance.currentUser?.uid;
    if (uid == null) return const Stream.empty();
    return FirebaseFirestore.instance
        .collection('users')
        .doc(uid)
        .collection('schedules')
        .snapshots();
  }

  String _normalizeCategory(String rawCategory) {
    final trimmed = rawCategory.trim();
    if (trimmed.isEmpty) return 'Lainnya';
    if (trimmed.toLowerCase() == 'gadget') return 'Elektronik';
    return trimmed;
  }

  Uint8List? _getCachedBytes(String rawPhoto) {
    if (_base64Cache.containsKey(rawPhoto)) {
      return _base64Cache[rawPhoto];
    }
    try {
      final base64Part = rawPhoto.split(',').last;
      final bytes = base64Decode(base64Part);
      _base64Cache[rawPhoto] = bytes;
      return bytes;
    } catch (_) {
      return null;
    }
  }

  void _openDetailBarang(String docId, Map<String, dynamic> data) {
    final String rawPhoto =
        (data['photoUrl'] ?? data['imageUrl'] ?? '').toString().trim();
    final Uint8List? predecodedBytes =
        rawPhoto.startsWith('data:image') ? _getCachedBytes(rawPhoto) : null;

    Navigator.of(context).push(
      PageRouteBuilder(
        transitionDuration: const Duration(milliseconds: 420),
        reverseTransitionDuration: const Duration(milliseconds: 360),
        pageBuilder: (context, animation, secondaryAnimation) =>
            DetailBarangScreen(
          assetId: docId,
          initialData: data,
          initialPhotoBytes: predecodedBytes,
        ),
        transitionsBuilder: (context, animation, secondaryAnimation, child) {
          final curved = CurvedAnimation(
            parent: animation,
            curve: Curves.easeOutQuart,
            reverseCurve: Curves.easeInQuart,
          );
          return FadeTransition(
            opacity: curved,
            child: child,
          );
        },
      ),
    );
  }

  DateTime? _parseScheduleDate(Map<String, dynamic> data) {
    final ts = data['scheduledAt'] as Timestamp?;
    if (ts != null) return ts.toDate();
    final tsAlt = data['scheduledTimestamp'] as Timestamp?;
    if (tsAlt != null) return tsAlt.toDate();
    return null;
  }

  String _formatTanggalLengkap(DateTime dt) {
    return '${dt.day} ${_bulanLengkap[dt.month]} ${dt.year}';
  }

  String _formatCountdownLabel(DateTime scheduledAt) {
    final now = DateTime.now();
    final today = DateTime(now.year, now.month, now.day);
    final target =
        DateTime(scheduledAt.year, scheduledAt.month, scheduledAt.day);
    final diffDays = target.difference(today).inDays;

    if (diffDays < 0) return 'Terlambat ${diffDays.abs()} Hari';
    if (diffDays == 0) return 'Hari Ini';
    if (diffDays == 1) return 'Besok';
    return '$diffDays Hari Lagi';
  }

  void _showOverdueMaintenanceDialog(
    List<QueryDocumentSnapshot> overdueDocs,
  ) {
    if (!mounted || overdueDocs.isEmpty) return;

    final isDark = Theme.of(context).brightness == Brightness.dark;
    const primaryBlue = Color(0xFF004AAD);
    final dialogBg = isDark ? const Color(0xFF1E1E1E) : Colors.white;
    final textPrimary = isDark ? Colors.white : const Color(0xFF1E1E1E);
    final textSecondary =
        isDark ? Colors.grey.shade300 : const Color(0xFF4B5563);
    const alertRed = Color.fromARGB(255, 255, 0, 0);

    final int totalOverdue = overdueDocs.length;

    showGeneralDialog(
      context: context,
      barrierDismissible: true,
      barrierLabel: 'Peringatan Jadwal Terlewat',
      barrierColor: Colors.black.withValues(alpha: 0.55),
      transitionDuration: const Duration(milliseconds: 220),
      pageBuilder: (dialogContext, _, _) {
        return Center(
          child: Dialog(
            insetPadding: const EdgeInsets.symmetric(horizontal: 24),
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(24),
            ),
            backgroundColor: dialogBg,
            child: Padding(
              padding: const EdgeInsets.fromLTRB(22, 24, 22, 22),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  const _LoopingWarningIcon(color: alertRed),
                  const SizedBox(height: 12),
                  RichText(
                    textAlign: TextAlign.center,
                    text: TextSpan(
                      style: GoogleFonts.montserrat(
                        fontSize: 20,
                        fontWeight: FontWeight.bold,
                        color: textPrimary,
                      ),
                      children: [
                        TextSpan(text: '$totalOverdue Jadwal '),
                        const TextSpan(
                          text: 'Terlewatkan',
                          style: TextStyle(color: alertRed),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(height: 8),
                  Text(
                    'Segera kerjakan perawatan yang belum dilakukan dan tandai selesai di Jadwal.',
                    textAlign: TextAlign.center,
                    maxLines: 2,
                    style: TextStyle(
                      fontSize: 12.5,
                      color: textSecondary,
                      height: 1.4,
                    ),
                  ),
                  const SizedBox(height: 22),
                  Row(
                    children: [
                      Expanded(
                        child: SizedBox(
                          height: 44,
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
                                borderRadius: BorderRadius.circular(12),
                              ),
                            ),
                            child: const Text(
                              'Nanti',
                              style: TextStyle(
                                fontSize: 13.5,
                                fontWeight: FontWeight.w600,
                              ),
                            ),
                          ),
                        ),
                      ),
                      const SizedBox(width: 12),
                      Expanded(
                        child: SizedBox(
                          height: 44,
                          child: ElevatedButton(
                            onPressed: () {
                              Navigator.pop(dialogContext);
                              widget.onNavigateToJadwal?.call();
                            },
                            style: ElevatedButton.styleFrom(
                              backgroundColor: primaryBlue,
                              foregroundColor: Colors.white,
                              elevation: 0,
                              shape: RoundedRectangleBorder(
                                borderRadius: BorderRadius.circular(12),
                              ),
                            ),
                            child: const Text(
                              'Lihat Jadwal',
                              style: TextStyle(
                                fontSize: 13.5,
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
      },
      transitionBuilder: (_, animation, _, child) {
        final curved = CurvedAnimation(
          parent: animation,
          curve: Curves.easeOutCubic,
        );
        return FadeTransition(
          opacity: curved,
          child: ScaleTransition(
            scale: Tween<double>(begin: 0.92, end: 1.0).animate(curved),
            child: child,
          ),
        );
      },
    );
  }

  IconData _getMaintenanceIcon(String type) {
    switch (type.toLowerCase()) {
      case 'perbaikan':
        return Icons.build_outlined;
      case 'pembersihan':
        return Icons.cleaning_services_outlined;
      case 'penggantian komponen':
        return Icons.settings_suggest_outlined;
      case 'pengecekan rutin':
        return Icons.fact_check_outlined;
      default:
        return Icons.water_drop_outlined;
    }
  }

  Color _getConditionTextColor(String condition, bool isDark) {
    final lower = condition.toLowerCase();
    if (lower.contains('rusak') || lower.contains('buruk')) {
      return isDark ? const Color(0xFFFCA5A5) : const Color(0xFFDC2626);
    }
    if (lower.contains('baret') ||
        lower.contains('jelek') ||
        lower.contains('perlu') ||
        lower.contains('kurang') ||
        lower.contains('sedang')) {
      return isDark ? const Color(0xFFFCD34D) : const Color(0xFFD97706);
    }
    return isDark ? const Color(0xFF6EE7B7) : const Color(0xFF15803D);
  }

  Color _getConditionBgColor(String condition, bool isDark) {
    final lower = condition.toLowerCase();
    if (lower.contains('rusak') || lower.contains('buruk')) {
      return isDark
          ? const Color(0xFF7F1D1D).withValues(alpha: 0.35)
          : const Color(0xFFFEE2E2);
    }
    if (lower.contains('baret') ||
        lower.contains('jelek') ||
        lower.contains('perlu') ||
        lower.contains('kurang') ||
        lower.contains('sedang')) {
      return isDark
          ? const Color(0xFF78350F).withValues(alpha: 0.35)
          : const Color(0xFFFEF3C7);
    }
    return isDark
        ? const Color(0xFF064E3B).withValues(alpha: 0.35)
        : const Color(0xFFDCFCE7);
  }

  Color _getConditionBorderColor(String condition, bool isDark) {
    final lower = condition.toLowerCase();
    if (lower.contains('rusak') || lower.contains('buruk')) {
      return isDark
          ? const Color(0xFFDC2626).withValues(alpha: 0.5)
          : const Color(0xFFFECACA);
    }
    if (lower.contains('baret') ||
        lower.contains('jelek') ||
        lower.contains('perlu') ||
        lower.contains('kurang') ||
        lower.contains('sedang')) {
      return isDark
          ? const Color(0xFFD97706).withValues(alpha: 0.5)
          : const Color(0xFFFDE68A);
    }
    return isDark
        ? const Color(0xFF15803D).withValues(alpha: 0.5)
        : const Color(0xFFBBF7D0);
  }

  Widget _buildAnimatedNotificationBell({
    required int urgentCount,
    required bool isDark,
  }) {
    final iconColor = isDark ? Colors.white : const Color(0xFF3F3D3C);

    return InkWell(
      onTap: () {
        Navigator.push(
          context,
          MaterialPageRoute(
            builder: (_) => const NotifikasiScreen(),
          ),
        );
      },
      borderRadius: BorderRadius.circular(20),
      child: Padding(
        padding: const EdgeInsets.all(4),
        child: AnimatedBuilder(
          animation: _bellController,
          builder: (context, child) {
            final double t = _bellController.value;
            final double damping = math.pow(1.0 - t, 1.8).toDouble();
            final double angle = math.sin(t * math.pi * 6) * 0.36 * damping;

            return Transform.rotate(
              angle: angle,
              alignment: Alignment.topCenter,
              child: child,
            );
          },
          child: Stack(
            clipBehavior: Clip.none,
            children: [
              Icon(
                urgentCount > 0
                    ? Icons.notifications_active_outlined
                    : Icons.notifications_none_rounded,
                size: 26,
                color: iconColor,
              ),
              if (urgentCount > 0)
                Positioned(
                  top: -3,
                  right: -4,
                  child: Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 4,
                      vertical: 1,
                    ),
                    decoration: BoxDecoration(
                      color: const Color(0xFFEF4444),
                      borderRadius: BorderRadius.circular(10),
                    ),
                    constraints: const BoxConstraints(
                      minWidth: 15,
                      minHeight: 15,
                    ),
                    child: Text(
                      urgentCount > 9 ? '9+' : '$urgentCount',
                      textAlign: TextAlign.center,
                      style: const TextStyle(
                        fontSize: 9,
                        fontWeight: FontWeight.bold,
                        color: Colors.white,
                      ),
                    ),
                  ),
                ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildAssetThumbnail(
    String docId,
    Map<String, dynamic> data,
    bool isDark,
    Color accentBlue, {
    double size = 86,
    double radius = 14,
    double iconSize = 32,
    bool enableHero = false,
  }) {
    final String rawPhoto =
        (data['photoUrl'] ?? data['imageUrl'] ?? '').toString().trim();

    Widget fallbackBox() {
      return Container(
        width: size,
        height: size,
        decoration: BoxDecoration(
          color: isDark ? const Color(0xFF1E3A5F) : const Color(0xFFEFF6FF),
          borderRadius: BorderRadius.circular(radius),
        ),
        child: Icon(
          Icons.inventory_2_outlined,
          color: accentBlue,
          size: iconSize,
        ),
      );
    }

    Widget thumbnailWidget;
    if (rawPhoto.isEmpty) {
      thumbnailWidget = fallbackBox();
    } else if (rawPhoto.startsWith('data:image')) {
      final bytes = _getCachedBytes(rawPhoto);
      if (bytes == null) {
        thumbnailWidget = fallbackBox();
      } else {
        thumbnailWidget = ClipRRect(
          key: ValueKey('img_${docId}_$size'),
          borderRadius: BorderRadius.circular(radius),
          child: Image.memory(
            bytes,
            width: size,
            height: size,
            fit: BoxFit.cover,
            gaplessPlayback: true,
            errorBuilder: (_, _, _) => fallbackBox(),
          ),
        );
      }
    } else {
      thumbnailWidget = ClipRRect(
        key: ValueKey('img_${docId}_$size'),
        borderRadius: BorderRadius.circular(radius),
        child: Image.network(
          rawPhoto,
          width: size,
          height: size,
          fit: BoxFit.cover,
          gaplessPlayback: true,
          errorBuilder: (_, _, _) => fallbackBox(),
        ),
      );
    }

    if (!enableHero) return thumbnailWidget;

    return Hero(
      tag: 'asset_hero_$docId',
      createRectTween: (begin, end) =>
          MaterialRectArcTween(begin: begin, end: end),
      flightShuttleBuilder: (
        flightContext,
        animation,
        flightDirection,
        fromHeroContext,
        toHeroContext,
      ) {
        final Hero toHero = toHeroContext.widget as Hero;
        final curved = CurvedAnimation(
          parent: animation,
          curve: Curves.easeOutQuart,
          reverseCurve: Curves.easeInQuart,
        );
        return AnimatedBuilder(
          animation: curved,
          builder: (context, child) {
            final double radiusVal = lerpDouble(radius, 0.0, curved.value)!;
            return ClipRRect(
              borderRadius: BorderRadius.circular(radiusVal),
              child: child,
            );
          },
          child: toHero.child,
        );
      },
      child: thumbnailWidget,
    );
  }

  Widget _buildHighlightedName(
    String text,
    String query,
    Color textPrimary,
    Color accentBlue,
  ) {
    if (query.isEmpty) {
      return Text(
        text,
        maxLines: 1,
        overflow: TextOverflow.ellipsis,
        style: GoogleFonts.montserrat(
          fontSize: 13.5,
          fontWeight: FontWeight.w600,
          color: textPrimary,
        ),
      );
    }

    final lowerText = text.toLowerCase();
    final matchIndex = lowerText.indexOf(query);

    if (matchIndex == -1) {
      return Text(
        text,
        maxLines: 1,
        overflow: TextOverflow.ellipsis,
        style: GoogleFonts.montserrat(
          fontSize: 13.5,
          fontWeight: FontWeight.w600,
          color: textPrimary,
        ),
      );
    }

    final beforeMatch = text.substring(0, matchIndex);
    final matchedPart = text.substring(matchIndex, matchIndex + query.length);
    final afterMatch = text.substring(matchIndex + query.length);

    return RichText(
      maxLines: 1,
      overflow: TextOverflow.ellipsis,
      text: TextSpan(
        style: GoogleFonts.montserrat(
          fontSize: 13.5,
          fontWeight: FontWeight.w600,
          color: textPrimary,
        ),
        children: [
          TextSpan(text: beforeMatch),
          TextSpan(
            text: matchedPart,
            style: TextStyle(
              color: accentBlue,
              fontWeight: FontWeight.w800,
            ),
          ),
          TextSpan(text: afterMatch),
        ],
      ),
    );
  }

  Widget _buildAutocompleteDropdown({
    required List<QueryDocumentSnapshot> suggestions,
    required bool isVisible,
    required bool isDark,
    required Color surfaceColor,
    required Color borderColor,
    required Color textPrimary,
    required Color textSecondary,
    required Color textMuted,
    required Color accentBlue,
  }) {
    final visibleList = suggestions.take(5).toList();

    return IgnorePointer(
      ignoring: !isVisible,
      child: AnimatedSlide(
        offset: isVisible ? Offset.zero : const Offset(0, -0.06),
        duration: const Duration(milliseconds: 220),
        curve: Curves.easeOutCubic,
        child: AnimatedOpacity(
          opacity: isVisible ? 1.0 : 0.0,
          duration: const Duration(milliseconds: 190),
          curve: Curves.easeOut,
          child: Material(
            color: Colors.transparent,
            child: Container(
              width: MediaQuery.of(context).size.width - 36,
              decoration: BoxDecoration(
                color: surfaceColor,
                borderRadius: BorderRadius.circular(16),
                border: Border.all(
                  color: isDark
                      ? Colors.grey.shade800
                      : const Color(0xFFC7D2FE),
                  width: 1.2,
                ),
                boxShadow: [
                  BoxShadow(
                    color: Colors.black.withValues(alpha: isDark ? 0.42 : 0.10),
                    blurRadius: 18,
                    offset: const Offset(0, 8),
                  ),
                ],
              ),
              child: visibleList.isEmpty
                  ? Padding(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 16,
                        vertical: 14,
                      ),
                      child: Row(
                        children: [
                          Icon(
                            Icons.search_off_rounded,
                            size: 19,
                            color: textMuted,
                          ),
                          const SizedBox(width: 10),
                          Expanded(
                            child: Text(
                              'Tidak ada barang yang cocok dengan "$_searchQuery"',
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: TextStyle(
                                fontSize: 12.5,
                                color: textSecondary,
                              ),
                            ),
                          ),
                        ],
                      ),
                    )
                  : ClipRRect(
                      borderRadius: BorderRadius.circular(15),
                      child: Column(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          ...List.generate(visibleList.length, (index) {
                            final doc = visibleList[index];
                            final data =
                                doc.data() as Map<String, dynamic>? ?? {};
                            final name =
                                (data['name'] ?? 'Tanpa Nama').toString();
                            final category = _normalizeCategory(
                                (data['category'] ?? '').toString());
                            final condition =
                                (data['condition'] ?? 'Bagus').toString();
                            final condColor =
                                _getConditionTextColor(condition, isDark);

                            return Column(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                InkWell(
                                  onTap: () {
                                    _searchFocusNode.unfocus();
                                    setState(() => _hideSuggestions = true);
                                    _openDetailBarang(doc.id, data);
                                  },
                                  child: Padding(
                                    padding: const EdgeInsets.symmetric(
                                      horizontal: 12,
                                      vertical: 10,
                                    ),
                                    child: Row(
                                      children: [
                                        _buildAssetThumbnail(
                                          doc.id,
                                          data,
                                          isDark,
                                          accentBlue,
                                          size: 40,
                                          radius: 10,
                                          iconSize: 20,
                                        ),
                                        const SizedBox(width: 11),
                                        Expanded(
                                          child: Column(
                                            crossAxisAlignment:
                                                CrossAxisAlignment.start,
                                            children: [
                                              _buildHighlightedName(
                                                name,
                                                _searchQuery,
                                                textPrimary,
                                                accentBlue,
                                              ),
                                              const SizedBox(height: 2),
                                              Row(
                                                children: [
                                                  Text(
                                                    category,
                                                    style: TextStyle(
                                                      fontSize: 11.5,
                                                      color: textMuted,
                                                    ),
                                                  ),
                                                  Padding(
                                                    padding: const EdgeInsets
                                                        .symmetric(
                                                      horizontal: 6,
                                                    ),
                                                    child: Text(
                                                      '•',
                                                      style: TextStyle(
                                                        fontSize: 11,
                                                        color: textMuted,
                                                      ),
                                                    ),
                                                  ),
                                                  Text(
                                                    condition,
                                                    style: TextStyle(
                                                      fontSize: 11.5,
                                                      fontWeight:
                                                          FontWeight.w600,
                                                      color: condColor,
                                                    ),
                                                  ),
                                                ],
                                              ),
                                            ],
                                          ),
                                        ),
                                        const SizedBox(width: 6),
                                        Icon(
                                          Icons.north_west_rounded,
                                          size: 16,
                                          color: textMuted,
                                        ),
                                      ],
                                    ),
                                  ),
                                ),
                                if (index < visibleList.length - 1)
                                  Divider(
                                    height: 1,
                                    thickness: 0.7,
                                    indent: 63,
                                    endIndent: 12,
                                    color: borderColor.withValues(alpha: 0.65),
                                  ),
                              ],
                            );
                          }),
                          if (suggestions.length > 5)
                            InkWell(
                              onTap: () {
                                _searchFocusNode.unfocus();
                                setState(() => _hideSuggestions = true);
                              },
                              child: Container(
                                width: double.infinity,
                                padding:
                                    const EdgeInsets.symmetric(vertical: 9),
                                decoration: BoxDecoration(
                                  color: isDark
                                      ? const Color(0xFF172554)
                                          .withValues(alpha: 0.45)
                                      : const Color(0xFFEFF6FF),
                                  border: Border(
                                    top: BorderSide(
                                      color:
                                          borderColor.withValues(alpha: 0.65),
                                      width: 0.7,
                                    ),
                                  ),
                                ),
                                child: Text(
                                  'Lihat semua ${suggestions.length} hasil di daftar',
                                  textAlign: TextAlign.center,
                                  style: GoogleFonts.montserrat(
                                    fontSize: 11.5,
                                    fontWeight: FontWeight.w600,
                                    color: accentBlue,
                                  ),
                                ),
                              ),
                            ),
                        ],
                      ),
                    ),
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildAssetSkeletonCard(
    Color surfaceColor,
    Color cardBorderColor,
    bool isDark,
  ) {
    return Container(
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: surfaceColor,
        borderRadius: BorderRadius.circular(18),
        border: Border.all(color: cardBorderColor),
        boxShadow: [
          if (!isDark)
            BoxShadow(
              color: Colors.black.withValues(alpha: 0.03),
              blurRadius: 8,
              offset: const Offset(0, 2),
            ),
        ],
      ),
      child: SkeletonShimmer(
        child: Row(
          children: [
            const SkeletonBox(
              width: 86,
              height: 86,
              borderRadius: 14,
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: const [
                      SkeletonBox(width: 78, height: 20, borderRadius: 20),
                      SkeletonBox(width: 64, height: 20, borderRadius: 20),
                    ],
                  ),
                  const SizedBox(height: 10),
                  const SkeletonBox(width: 150, height: 15, borderRadius: 6),
                  const SizedBox(height: 7),
                  const SkeletonBox(width: 185, height: 12, borderRadius: 6),
                  const SizedBox(height: 5),
                  const SkeletonBox(width: 130, height: 11, borderRadius: 6),
                ],
              ),
            ),
          ],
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
        isDark ? Colors.grey.shade800 : const Color(0xFFD1D5DB);
    final cardBorderColor =
        isDark ? Colors.grey.shade800 : const Color(0xFFE2E8F0);
    final textPrimary = isDark ? Colors.white : const Color(0xFF1E1E1E);
    final textSecondary =
        isDark ? Colors.grey.shade300 : const Color(0xFF374151);
    final textMuted = isDark ? Colors.grey.shade500 : const Color(0xFF6B7280);
    final accentBlue = isDark ? const Color(0xFF60A5FA) : primaryBlue;

    return Scaffold(
      backgroundColor: bgColor,
      resizeToAvoidBottomInset: false,
      body: SafeArea(
        bottom: false,
        child: GestureDetector(
          behavior: HitTestBehavior.translucent,
          onTap: () {
            if (_searchFocusNode.hasFocus) {
              _searchFocusNode.unfocus();
            }
          },
          child: Stack(
            children: [
              StreamBuilder<QuerySnapshot>(
                stream: _upcomingSchedulesStream,
                builder: (context, schedSnapshot) {
                  final isScheduleLoading = !_minSkeletonElapsed ||
                      (schedSnapshot.connectionState ==
                              ConnectionState.waiting &&
                          !schedSnapshot.hasData);

                  final now = DateTime.now();
                  final today = DateTime(now.year, now.month, now.day);
                  final schedDocs = schedSnapshot.data?.docs ?? [];

                  final activeSchedules = schedDocs.where((doc) {
                    final data = doc.data() as Map<String, dynamic>? ?? {};
                    final status =
                        (data['status'] ?? '').toString().toLowerCase();
                    final isCompleted = data['isCompleted'] == true ||
                        status == 'selesai' ||
                        status == 'completed';
                    return !isCompleted && _parseScheduleDate(data) != null;
                  }).toList()
                    ..sort((a, b) {
                      final dtA = _parseScheduleDate(
                          a.data() as Map<String, dynamic>)!;
                      final dtB = _parseScheduleDate(
                          b.data() as Map<String, dynamic>)!;
                      return dtA.compareTo(dtB);
                    });

                  if (schedSnapshot.hasData && !_hasShownOverdueDialog) {
                    _hasShownOverdueDialog = true;
                    final overdueDocs = activeSchedules.where((doc) {
                      final dt = _parseScheduleDate(
                          doc.data() as Map<String, dynamic>)!;
                      return dt.isBefore(now);
                    }).toList();

                    if (overdueDocs.isNotEmpty) {
                      WidgetsBinding.instance.addPostFrameCallback((_) {
                        _showOverdueMaintenanceDialog(overdueDocs);
                      });
                    }
                  }

                  final urgentCount = activeSchedules.where((doc) {
                    final dt = _parseScheduleDate(
                        doc.data() as Map<String, dynamic>)!;
                    final target = DateTime(dt.year, dt.month, dt.day);
                    return target.difference(today).inDays <= 3;
                  }).length;

                  if (schedSnapshot.hasData && urgentCount != _lastUrgentCount) {
                    _lastUrgentCount = urgentCount;
                    if (urgentCount > 0) {
                      WidgetsBinding.instance.addPostFrameCallback((_) {
                        _triggerBellShake();
                      });
                    } else {
                      _bellController.stop();
                      _bellController.reset();
                    }
                  }

                  final hasUpcoming = activeSchedules.isNotEmpty;
                  final Map<String, dynamic> nextData = hasUpcoming
                      ? (activeSchedules.first.data()
                              as Map<String, dynamic>? ??
                          {})
                      : {};
                  final DateTime? nextDate =
                      hasUpcoming ? _parseScheduleDate(nextData) : null;
                  final String schedTitle = hasUpcoming
                      ? (nextData['title'] ?? 'Perawatan Terjadwal').toString()
                      : 'Tidak Ada Jadwal Perawatan';
                  final String schedAsset = hasUpcoming
                      ? (nextData['assetName'] ?? '-').toString()
                      : 'Tambah Jadwal Perawatan';
                  final String schedType = hasUpcoming
                      ? (nextData['maintenanceType'] ?? 'Perawatan').toString()
                      : 'Perawatan';
                  final String countdownText = hasUpcoming && nextDate != null
                      ? _formatCountdownLabel(nextDate)
                      : 'Jadwal Kosong';
                  final String fullDateText = hasUpcoming && nextDate != null
                      ? _formatTanggalLengkap(nextDate)
                      : '';

                  return StreamBuilder<QuerySnapshot>(
                    stream: _assetsStream,
                    builder: (context, assetSnapshot) {
                      final isAssetsLoading = !_minSkeletonElapsed ||
                          (assetSnapshot.connectionState ==
                                  ConnectionState.waiting &&
                              !assetSnapshot.hasData);

                      final allDocs = assetSnapshot.data?.docs ?? [];

                      final suggestionDocs = _searchQuery.isEmpty
                          ? <QueryDocumentSnapshot>[]
                          : allDocs.where((doc) {
                              final data =
                                  doc.data() as Map<String, dynamic>? ?? {};
                              final name = (data['name'] ?? '')
                                  .toString()
                                  .toLowerCase();
                              final category = _normalizeCategory(
                                      (data['category'] ?? '').toString())
                                  .toLowerCase();
                              return name.contains(_searchQuery) ||
                                  category.contains(_searchQuery);
                            }).toList();

                      final bool showDropdown = _isSearchFocused &&
                          _searchQuery.isNotEmpty &&
                          !_hideSuggestions &&
                          !isAssetsLoading;

                      final filteredDocs = allDocs.where((doc) {
                        final data = doc.data() as Map<String, dynamic>? ?? {};
                        final name =
                            (data['name'] ?? '').toString().toLowerCase();
                        final category = _normalizeCategory(
                            (data['category'] ?? '').toString());

                        final matchesSearch =
                            _searchQuery.isEmpty || name.contains(_searchQuery);
                        final matchesCategory = _selectedCategory == 'Semua' ||
                            category == _selectedCategory;

                        return matchesSearch && matchesCategory;
                      }).toList();

                      return Stack(
                        children: [
                          CustomScrollView(
                            physics: const BouncingScrollPhysics(
                              parent: AlwaysScrollableScrollPhysics(),
                            ),
                            slivers: [
                              // Header Judul + Lonceng Bell Shake & Tagline Muat Satu Baris
                              SliverToBoxAdapter(
                                child: Padding(
                                  padding:
                                      const EdgeInsets.fromLTRB(18, 14, 18, 14),
                                  child: Column(
                                    crossAxisAlignment:
                                        CrossAxisAlignment.start,
                                    children: [
                                      Row(
                                        mainAxisAlignment:
                                            MainAxisAlignment.spaceBetween,
                                        crossAxisAlignment:
                                            CrossAxisAlignment.center,
                                        children: [
                                          Text(
                                            'KEEPORA',
                                            style: GoogleFonts.montserrat(
                                              fontSize: 24,
                                              fontWeight: FontWeight.w800,
                                              letterSpacing: 0.4,
                                              color: isDark
                                                  ? Colors.white
                                                  : const Color(0xFF3F3D3C),
                                            ),
                                          ),
                                          _buildAnimatedNotificationBell(
                                            urgentCount: urgentCount,
                                            isDark: isDark,
                                          ),
                                        ],
                                      ),
                                      const SizedBox(height: 4),
                                      SizedBox(
                                        width: double.infinity,
                                        child: FittedBox(
                                          fit: BoxFit.scaleDown,
                                          alignment: Alignment.centerLeft,
                                          child: Text(
                                            'Kelola barang pribadi Anda dalam satu aplikasi',
                                            maxLines: 1,
                                            style: GoogleFonts.montserrat(
                                              fontSize: 13.5,
                                              fontWeight: FontWeight.w600,
                                              color: isDark
                                                  ? Colors.grey.shade300
                                                  : const Color(0xFF3F3D3C),
                                            ),
                                          ),
                                        ),
                                      ),
                                    ],
                                  ),
                                ),
                              ),

                              // Search Bar dengan Anchor untuk Autocomplete Dropdown
                              SliverToBoxAdapter(
                                child: Padding(
                                  padding:
                                      const EdgeInsets.fromLTRB(18, 0, 18, 14),
                                  child: CompositedTransformTarget(
                                    link: _searchLayerLink,
                                    child: TextField(
                                      controller: _searchController,
                                      focusNode: _searchFocusNode,
                                      textInputAction: TextInputAction.search,
                                      onSubmitted: (_) {
                                        setState(() => _hideSuggestions = true);
                                      },
                                      onChanged: (val) => setState(() {
                                        _searchQuery = val.toLowerCase().trim();
                                        _hideSuggestions = false;
                                      }),
                                      style: TextStyle(
                                        fontSize: 13.5,
                                        color: textPrimary,
                                      ),
                                      decoration: InputDecoration(
                                        hintText: 'Cari Barang Pribadi',
                                        hintStyle: TextStyle(
                                          fontSize: 13.5,
                                          color: textMuted,
                                        ),
                                        prefixIcon: Icon(
                                          Icons.search_rounded,
                                          color: _isSearchFocused
                                              ? accentBlue
                                              : textMuted,
                                          size: 23,
                                        ),
                                        suffixIcon: _searchQuery.isNotEmpty
                                            ? IconButton(
                                                icon: Icon(
                                                  Icons.close_rounded,
                                                  size: 18,
                                                  color: textSecondary,
                                                ),
                                                onPressed: () {
                                                  _searchController.clear();
                                                  setState(() {
                                                    _searchQuery = '';
                                                    _hideSuggestions = false;
                                                  });
                                                },
                                              )
                                            : null,
                                        filled: true,
                                        fillColor: isDark
                                            ? const Color(0xFF1E1E1E)
                                            : const Color(0xFFF8FAFC),
                                        contentPadding:
                                            const EdgeInsets.symmetric(
                                                vertical: 13),
                                        border: OutlineInputBorder(
                                          borderRadius:
                                              BorderRadius.circular(14),
                                          borderSide:
                                              BorderSide(color: borderColor),
                                        ),
                                        enabledBorder: OutlineInputBorder(
                                          borderRadius:
                                              BorderRadius.circular(14),
                                          borderSide:
                                              BorderSide(color: borderColor),
                                        ),
                                        focusedBorder: OutlineInputBorder(
                                          borderRadius:
                                              BorderRadius.circular(14),
                                          borderSide: const BorderSide(
                                            color: primaryBlue,
                                            width: 1.4,
                                          ),
                                        ),
                                      ),
                                    ),
                                  ),
                                ),
                              ),

                              // Shrink Header Scroll Animation: Card Perawatan Mendatang
                              SliverPersistentHeader(
                                pinned: true,
                                delegate: _HomeScheduleShrinkDelegate(
                                  bgColor: bgColor,
                                  primaryBlue: primaryBlue,
                                  accentBlue: accentBlue,
                                  textPrimary: textPrimary,
                                  isDark: isDark,
                                  isLoading: isScheduleLoading,
                                  hasUpcoming: hasUpcoming,
                                  countdownText: countdownText,
                                  fullDateText: fullDateText,
                                  schedTitle: schedTitle,
                                  schedAsset: schedAsset,
                                  maintenanceIcon: hasUpcoming
                                      ? _getMaintenanceIcon(schedType)
                                      : Icons.event_available_outlined,
                                  onTap: widget.onNavigateToJadwal,
                                ),
                              ),

                              // Section Header Daftar Barang + Counter
                              SliverToBoxAdapter(
                                child: Padding(
                                  padding:
                                      const EdgeInsets.fromLTRB(18, 6, 18, 10),
                                  child: Row(
                                    crossAxisAlignment:
                                        CrossAxisAlignment.baseline,
                                    textBaseline: TextBaseline.alphabetic,
                                    children: [
                                      Text(
                                        'Daftar Barang',
                                        style: GoogleFonts.montserrat(
                                          fontSize: 15.5,
                                          fontWeight: FontWeight.bold,
                                          color: textPrimary,
                                        ),
                                      ),
                                      const SizedBox(width: 8),
                                      if (isAssetsLoading)
                                        const SkeletonShimmer(
                                          child: SkeletonBox(
                                            width: 58,
                                            height: 13,
                                            borderRadius: 6,
                                          ),
                                        )
                                      else
                                        Text(
                                          '${filteredDocs.length} barang',
                                          style: TextStyle(
                                            fontSize: 12.5,
                                            fontWeight: FontWeight.w500,
                                            color: textMuted,
                                          ),
                                        ),
                                    ],
                                  ),
                                ),
                              ),

                              // Sliding Pill Indicator Kategori
                              SliverToBoxAdapter(
                                child: SlidingCategoryPills(
                                  items: _categories,
                                  selectedItem: _selectedCategory,
                                  onSelected: (category) {
                                    setState(() => _selectedCategory = category);
                                  },
                                  padding: const EdgeInsets.symmetric(
                                      horizontal: 18),
                                  height: 36,
                                  spacing: 8,
                                  horizontalItemPadding: 16,
                                  activeColor: primaryBlue,
                                  inactiveColor: surfaceColor,
                                  activeTextColor: Colors.white,
                                  inactiveTextColor: textSecondary,
                                  borderColor: borderColor,
                                ),
                              ),

                              const SliverToBoxAdapter(
                                  child: SizedBox(height: 14)),

                              // Daftar Card Barang
                              if (isAssetsLoading)
                                SliverPadding(
                                  padding:
                                      const EdgeInsets.fromLTRB(18, 0, 18, 165),
                                  sliver: SliverList.separated(
                                    itemCount: 3,
                                    separatorBuilder: (_, _) =>
                                        const SizedBox(height: 12),
                                    itemBuilder: (context, index) =>
                                        _buildAssetSkeletonCard(
                                      surfaceColor,
                                      cardBorderColor,
                                      isDark,
                                    ),
                                  ),
                                )
                              else if (assetSnapshot.hasError)
                                SliverFillRemaining(
                                  hasScrollBody: false,
                                  child: Center(
                                    child: Padding(
                                      padding: const EdgeInsets.all(20),
                                      child: Text(
                                        'Terjadi kesalahan saat memuat data: ${assetSnapshot.error}',
                                        textAlign: TextAlign.center,
                                        style: const TextStyle(
                                            color: Colors.redAccent),
                                      ),
                                    ),
                                  ),
                                )
                              else if (filteredDocs.isEmpty)
                                SliverFillRemaining(
                                  hasScrollBody: false,
                                  child: Center(
                                    child: Padding(
                                      padding: const EdgeInsets.fromLTRB(
                                          32, 24, 32, 130),
                                      child: Column(
                                        mainAxisAlignment:
                                            MainAxisAlignment.center,
                                        children: [
                                          Icon(
                                            Icons.inventory_2_outlined,
                                            size: 52,
                                            color: textMuted,
                                          ),
                                          const SizedBox(height: 12),
                                          Text(
                                            allDocs.isEmpty
                                                ? 'Belum ada barang tersimpan'
                                                : 'Barang tidak ditemukan',
                                            style: GoogleFonts.montserrat(
                                              fontSize: 15,
                                              fontWeight: FontWeight.bold,
                                              color: textPrimary,
                                            ),
                                          ),
                                          const SizedBox(height: 6),
                                          Text(
                                            allDocs.isEmpty
                                                ? 'Tambahkan barang pertama Anda lewat tombol + Barang di pojok kanan bawah.'
                                                : 'Coba ubah kata kunci pencarian atau filter kategori.',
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
                                  ),
                                )
                              else
                                SliverPadding(
                                  padding:
                                      const EdgeInsets.fromLTRB(18, 0, 18, 165),
                                  sliver: SliverList.separated(
                                    itemCount: filteredDocs.length,
                                    separatorBuilder: (_, _) =>
                                        const SizedBox(height: 12),
                                    itemBuilder: (context, index) {
                                      final doc = filteredDocs[index];
                                      final data = doc.data()
                                              as Map<String, dynamic>? ??
                                          {};

                                      final name = (data['name'] ?? 'Tanpa Nama')
                                          .toString();
                                      final category = _normalizeCategory(
                                          (data['category'] ?? '').toString());
                                      final condition =
                                          (data['condition'] ?? 'Bagus')
                                              .toString();
                                      final conditionDetail =
                                          (data['conditionDetail'] ?? '')
                                              .toString()
                                              .trim();
                                      final lastMaint =
                                          (data['lastMaintenance'] ?? '-')
                                              .toString();

                                      final showConditionDetail =
                                          conditionDetail.isNotEmpty;

                                      final condTextColor =
                                          _getConditionTextColor(
                                              condition, isDark);
                                      final condBgColor = _getConditionBgColor(
                                          condition, isDark);
                                      final condBorderColor =
                                          _getConditionBorderColor(
                                              condition, isDark);

                                      return InkWell(
                                        key: ValueKey('asset_card_${doc.id}'),
                                        onTap: () =>
                                            _openDetailBarang(doc.id, data),
                                        borderRadius: BorderRadius.circular(18),
                                        child: Container(
                                          padding: const EdgeInsets.all(12),
                                          decoration: BoxDecoration(
                                            color: surfaceColor,
                                            borderRadius:
                                                BorderRadius.circular(18),
                                            border: Border.all(
                                                color: cardBorderColor),
                                            boxShadow: [
                                              if (!isDark)
                                                BoxShadow(
                                                  color: Colors.black
                                                      .withValues(alpha: 0.03),
                                                  blurRadius: 8,
                                                  offset: const Offset(0, 2),
                                                ),
                                            ],
                                          ),
                                          child: Row(
                                            children: [
                                              _buildAssetThumbnail(
                                                doc.id,
                                                data,
                                                isDark,
                                                accentBlue,
                                                enableHero: true,
                                              ),
                                              const SizedBox(width: 12),
                                              Expanded(
                                                child: Column(
                                                  crossAxisAlignment:
                                                      CrossAxisAlignment.start,
                                                  children: [
                                                    Row(
                                                      mainAxisAlignment:
                                                          MainAxisAlignment
                                                              .spaceBetween,
                                                      children: [
                                                        Flexible(
                                                          child: Container(
                                                            padding:
                                                                const EdgeInsets
                                                                    .symmetric(
                                                              horizontal: 10,
                                                              vertical: 3,
                                                            ),
                                                            decoration:
                                                                BoxDecoration(
                                                              color: isDark
                                                                  ? const Color(
                                                                      0xFF172554,
                                                                    )
                                                                  : const Color(
                                                                      0xFFDBEAFE,
                                                                    ),
                                                              borderRadius:
                                                                  BorderRadius
                                                                      .circular(
                                                                20,
                                                              ),
                                                              border:
                                                                  Border.all(
                                                                color: isDark
                                                                    ? const Color(
                                                                        0xFF1D4ED8,
                                                                      )
                                                                    : const Color(
                                                                        0xFF93C5FD,
                                                                      ),
                                                              ),
                                                            ),
                                                            child: Text(
                                                              category,
                                                              maxLines: 1,
                                                              overflow:
                                                                  TextOverflow
                                                                      .ellipsis,
                                                              style: TextStyle(
                                                                fontSize: 10.5,
                                                                fontWeight:
                                                                    FontWeight
                                                                        .w600,
                                                                color:
                                                                    accentBlue,
                                                              ),
                                                            ),
                                                          ),
                                                        ),
                                                        const SizedBox(
                                                            width: 8),
                                                        Container(
                                                          padding:
                                                              const EdgeInsets
                                                                  .symmetric(
                                                            horizontal: 9,
                                                            vertical: 3,
                                                          ),
                                                          decoration:
                                                              BoxDecoration(
                                                            color: condBgColor,
                                                            borderRadius:
                                                                BorderRadius
                                                                    .circular(
                                                                        20),
                                                            border: Border.all(
                                                              color:
                                                                  condBorderColor,
                                                            ),
                                                          ),
                                                          child: Row(
                                                            mainAxisSize:
                                                                MainAxisSize
                                                                    .min,
                                                            children: [
                                                              Container(
                                                                width: 5,
                                                                height: 5,
                                                                decoration:
                                                                    BoxDecoration(
                                                                  color:
                                                                      condTextColor,
                                                                  shape: BoxShape
                                                                      .circle,
                                                                ),
                                                              ),
                                                              const SizedBox(
                                                                  width: 4),
                                                              Text(
                                                                condition,
                                                                style:
                                                                    TextStyle(
                                                                  fontSize:
                                                                      10.5,
                                                                  fontWeight:
                                                                      FontWeight
                                                                          .w600,
                                                                  color:
                                                                      condTextColor,
                                                                ),
                                                              ),
                                                            ],
                                                          ),
                                                        ),
                                                      ],
                                                    ),
                                                    const SizedBox(height: 8),
                                                    Row(
                                                      children: [
                                                        Expanded(
                                                          child: Text(
                                                            name,
                                                            maxLines: 1,
                                                            overflow:
                                                                TextOverflow
                                                                    .ellipsis,
                                                            style: GoogleFonts
                                                                .montserrat(
                                                              fontSize: 15,
                                                              fontWeight:
                                                                  FontWeight
                                                                      .bold,
                                                              color:
                                                                  textPrimary,
                                                            ),
                                                          ),
                                                        ),
                                                        const SizedBox(
                                                            width: 4),
                                                        Icon(
                                                          Icons
                                                              .chevron_right_rounded,
                                                          size: 20,
                                                          color: textSecondary,
                                                        ),
                                                      ],
                                                    ),
                                                    const SizedBox(height: 5),
                                                    Text(
                                                      'Perawatan Terakhir : $lastMaint',
                                                      maxLines: 1,
                                                      overflow:
                                                          TextOverflow.ellipsis,
                                                      style: TextStyle(
                                                        fontSize: 12,
                                                        color: textSecondary,
                                                      ),
                                                    ),
                                                    if (showConditionDetail) ...[
                                                      const SizedBox(height: 3),
                                                      Text(
                                                        conditionDetail,
                                                        maxLines: 1,
                                                        overflow: TextOverflow
                                                            .ellipsis,
                                                        style: TextStyle(
                                                          fontSize: 12,
                                                          color: textSecondary,
                                                        ),
                                                      ),
                                                    ],
                                                  ],
                                                ),
                                              ),
                                            ],
                                          ),
                                        ),
                                      );
                                    },
                                  ),
                                ),
                            ],
                          ),

                          // Floating Autocomplete Dropdown (Slide Down + Fade)
                          CompositedTransformFollower(
                            link: _searchLayerLink,
                            showWhenUnlinked: false,
                            targetAnchor: Alignment.bottomLeft,
                            followerAnchor: Alignment.topLeft,
                            offset: const Offset(0, 6),
                            child: _buildAutocompleteDropdown(
                              suggestions: suggestionDocs,
                              isVisible: showDropdown,
                              isDark: isDark,
                              surfaceColor: surfaceColor,
                              borderColor: borderColor,
                              textPrimary: textPrimary,
                              textSecondary: textSecondary,
                              textMuted: textMuted,
                              accentBlue: accentBlue,
                            ),
                          ),
                        ],
                      );
                    },
                  );
                },
              ),

              // Tombol mengambang + Barang tetap di atas navbar
              Positioned(
                right: 20,
                bottom: 98,
                child: ElevatedButton.icon(
                  onPressed: () {
                    Navigator.push(
                      context,
                      MaterialPageRoute(
                        builder: (_) => const TambahBarangScreen(),
                      ),
                    );
                  },
                  icon: const Icon(Icons.add, size: 20),
                  label: Text(
                    'Barang',
                    style: GoogleFonts.montserrat(
                      fontSize: 14,
                      fontWeight: FontWeight.bold,
                    ),
                  ),
                  style: ElevatedButton.styleFrom(
                    backgroundColor: primaryBlue,
                    foregroundColor: Colors.white,
                    padding: const EdgeInsets.symmetric(
                      horizontal: 18,
                      vertical: 13,
                    ),
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(30),
                    ),
                    elevation: 4,
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _HomeScheduleShrinkDelegate extends SliverPersistentHeaderDelegate {
  final Color bgColor;
  final Color primaryBlue;
  final Color accentBlue;
  final Color textPrimary;
  final bool isDark;
  final bool isLoading;
  final bool hasUpcoming;
  final String countdownText;
  final String fullDateText;
  final String schedTitle;
  final String schedAsset;
  final IconData maintenanceIcon;
  final VoidCallback? onTap;

  const _HomeScheduleShrinkDelegate({
    required this.bgColor,
    required this.primaryBlue,
    required this.accentBlue,
    required this.textPrimary,
    required this.isDark,
    required this.isLoading,
    required this.hasUpcoming,
    required this.countdownText,
    required this.fullDateText,
    required this.schedTitle,
    required this.schedAsset,
    required this.maintenanceIcon,
    this.onTap,
  });

  @override
  double get maxExtent => 152.0;

  @override
  double get minExtent => 66.0;

  @override
  Widget build(
    BuildContext context,
    double shrinkOffset,
    bool overlapsContent,
  ) {
    final double t = (shrinkOffset / (maxExtent - minExtent)).clamp(0.0, 1.0);
    final double expandedOpacity = (1.0 - (t * 2.1)).clamp(0.0, 1.0);
    final double compactOpacity = ((t - 0.45) * 1.82).clamp(0.0, 1.0);
    final double bottomPad = lerpDouble(12.0, 8.0, t)!;

    return Container(
      color: bgColor,
      padding: EdgeInsets.fromLTRB(18, 2, 18, bottomPad),
      child: Stack(
        fit: StackFit.expand,
        children: [
          // Tampilan Penuh (Section Title + Card Biru Lengkap)
          if (expandedOpacity > 0.01)
            IgnorePointer(
              ignoring: t > 0.5,
              child: Opacity(
                opacity: expandedOpacity,
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  mainAxisAlignment: MainAxisAlignment.end,
                  children: [
                    InkWell(
                      onTap: onTap,
                      borderRadius: BorderRadius.circular(8),
                      child: Row(
                        mainAxisAlignment: MainAxisAlignment.spaceBetween,
                        children: [
                          Text(
                            'Perawatan Mendatang',
                            style: GoogleFonts.montserrat(
                              fontSize: 15,
                              fontWeight: FontWeight.bold,
                              color: textPrimary,
                            ),
                          ),
                          Icon(
                            Icons.north_east_rounded,
                            size: 20,
                            color: accentBlue,
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(height: 8),
                    Expanded(
                      child: isLoading
                          ? _buildFullSkeleton()
                          : InkWell(
                              onTap: onTap,
                              borderRadius: BorderRadius.circular(18),
                              child: Container(
                                width: double.infinity,
                                padding:
                                    const EdgeInsets.fromLTRB(16, 12, 16, 12),
                                decoration: BoxDecoration(
                                  color: primaryBlue,
                                  borderRadius: BorderRadius.circular(18),
                                  boxShadow: [
                                    BoxShadow(
                                      color: primaryBlue.withValues(
                                        alpha: isDark ? 0.35 : 0.22,
                                      ),
                                      blurRadius: 12,
                                      offset: const Offset(0, 4),
                                    ),
                                  ],
                                ),
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  mainAxisAlignment:
                                      MainAxisAlignment.spaceBetween,
                                  children: [
                                    Row(
                                      mainAxisAlignment:
                                          MainAxisAlignment.spaceBetween,
                                      children: [
                                        Container(
                                          padding: const EdgeInsets.symmetric(
                                            horizontal: 10,
                                            vertical: 3.5,
                                          ),
                                          decoration: BoxDecoration(
                                            color: Colors.white,
                                            borderRadius:
                                                BorderRadius.circular(20),
                                          ),
                                          child: Row(
                                            mainAxisSize: MainAxisSize.min,
                                            children: [
                                              const Icon(
                                                Icons.access_time_rounded,
                                                size: 13.5,
                                                color: Color(0xFF004AAD),
                                              ),
                                              const SizedBox(width: 5),
                                              Text(
                                                countdownText,
                                                style: GoogleFonts.montserrat(
                                                  fontSize: 11,
                                                  fontWeight: FontWeight.bold,
                                                  color:
                                                      const Color(0xFF004AAD),
                                                ),
                                              ),
                                            ],
                                          ),
                                        ),
                                        if (hasUpcoming &&
                                            fullDateText.isNotEmpty)
                                          Text(
                                            fullDateText,
                                            style: const TextStyle(
                                              fontSize: 12,
                                              fontWeight: FontWeight.w500,
                                              color: Colors.white,
                                            ),
                                          ),
                                      ],
                                    ),
                                    Row(
                                      children: [
                                        Container(
                                          width: 40,
                                          height: 40,
                                          decoration: BoxDecoration(
                                            color: Colors.white
                                                .withValues(alpha: 0.16),
                                            borderRadius:
                                                BorderRadius.circular(11),
                                          ),
                                          child: Icon(
                                            maintenanceIcon,
                                            color: Colors.white,
                                            size: 22,
                                          ),
                                        ),
                                        const SizedBox(width: 12),
                                        Expanded(
                                          child: Column(
                                            crossAxisAlignment:
                                                CrossAxisAlignment.start,
                                            mainAxisSize: MainAxisSize.min,
                                            children: [
                                              Text(
                                                schedTitle,
                                                maxLines: 1,
                                                overflow: TextOverflow.ellipsis,
                                                style: GoogleFonts.montserrat(
                                                  fontSize: 14.5,
                                                  fontWeight: FontWeight.bold,
                                                  color: Colors.white,
                                                ),
                                              ),
                                              const SizedBox(height: 1),
                                              Text(
                                                schedAsset,
                                                maxLines: 1,
                                                overflow: TextOverflow.ellipsis,
                                                style: TextStyle(
                                                  fontSize: 12.5,
                                                  color: Colors.white
                                                      .withValues(alpha: 0.88),
                                                ),
                                              ),
                                            ],
                                          ),
                                        ),
                                      ],
                                    ),
                                  ],
                                ),
                              ),
                            ),
                    ),
                  ],
                ),
              ),
            ),

          // Tampilan Ringkas (Pinned Bar saat scroll ke bawah)
          if (compactOpacity > 0.01)
            IgnorePointer(
              ignoring: t <= 0.5,
              child: Opacity(
                opacity: compactOpacity,
                child: InkWell(
                  onTap: onTap,
                  borderRadius: BorderRadius.circular(14),
                  child: Container(
                    padding: const EdgeInsets.symmetric(horizontal: 14),
                    decoration: BoxDecoration(
                      color: primaryBlue,
                      borderRadius: BorderRadius.circular(14),
                      boxShadow: [
                        BoxShadow(
                          color: primaryBlue.withValues(
                            alpha: isDark ? 0.35 : 0.2,
                          ),
                          blurRadius: 8,
                          offset: const Offset(0, 3),
                        ),
                      ],
                    ),
                    child: Row(
                      children: [
                        Container(
                          width: 32,
                          height: 32,
                          decoration: BoxDecoration(
                            color: Colors.white.withValues(alpha: 0.16),
                            borderRadius: BorderRadius.circular(9),
                          ),
                          child: Icon(
                            maintenanceIcon,
                            color: Colors.white,
                            size: 18,
                          ),
                        ),
                        const SizedBox(width: 10),
                        Expanded(
                          child: Text(
                            schedTitle,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: GoogleFonts.montserrat(
                              fontSize: 13.5,
                              fontWeight: FontWeight.bold,
                              color: Colors.white,
                            ),
                          ),
                        ),
                        const SizedBox(width: 8),
                        Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 9,
                            vertical: 4,
                          ),
                          decoration: BoxDecoration(
                            color: Colors.white,
                            borderRadius: BorderRadius.circular(20),
                          ),
                          child: Text(
                            countdownText,
                            style: GoogleFonts.montserrat(
                              fontSize: 10.5,
                              fontWeight: FontWeight.bold,
                              color: primaryBlue,
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              ),
            ),
        ],
      ),
    );
  }

  Widget _buildFullSkeleton() {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.fromLTRB(16, 12, 16, 12),
      decoration: BoxDecoration(
        color: primaryBlue,
        borderRadius: BorderRadius.circular(18),
      ),
      child: SkeletonShimmer(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: [
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                SkeletonBox(
                  width: 92,
                  height: 20,
                  borderRadius: 20,
                  color: Colors.white.withValues(alpha: 0.28),
                ),
                SkeletonBox(
                  width: 105,
                  height: 13,
                  borderRadius: 6,
                  color: Colors.white.withValues(alpha: 0.24),
                ),
              ],
            ),
            Row(
              children: [
                SkeletonBox(
                  width: 40,
                  height: 40,
                  borderRadius: 11,
                  color: Colors.white.withValues(alpha: 0.22),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      SkeletonBox(
                        width: 155,
                        height: 14,
                        borderRadius: 6,
                        color: Colors.white.withValues(alpha: 0.28),
                      ),
                      const SizedBox(height: 5),
                      SkeletonBox(
                        width: 115,
                        height: 11,
                        borderRadius: 6,
                        color: Colors.white.withValues(alpha: 0.20),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }

  @override
  bool shouldRebuild(covariant _HomeScheduleShrinkDelegate oldDelegate) {
    return oldDelegate.isLoading != isLoading ||
        oldDelegate.hasUpcoming != hasUpcoming ||
        oldDelegate.countdownText != countdownText ||
        oldDelegate.fullDateText != fullDateText ||
        oldDelegate.schedTitle != schedTitle ||
        oldDelegate.schedAsset != schedAsset ||
        oldDelegate.isDark != isDark;
  }
}

class _LoopingWarningIcon extends StatefulWidget {
  final Color color;

  const _LoopingWarningIcon({required this.color});

  @override
  State<_LoopingWarningIcon> createState() => _LoopingWarningIconState();
}

class _LoopingWarningIconState extends State<_LoopingWarningIcon>
    with SingleTickerProviderStateMixin {
  late final AnimationController _controller;
  late final Animation<double> _pulseAnimation;

  @override
  void initState() {
    super.initState();
    _controller = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 650),
    )..repeat(reverse: true);

    _pulseAnimation = CurvedAnimation(
      parent: _controller,
      curve: Curves.easeInOutCubic,
    );
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return AnimatedBuilder(
      animation: _pulseAnimation,
      builder: (context, child) {
        final t = _pulseAnimation.value;
        final double scale = 0.96 + (0.20 * t);

        return SizedBox(
          width: 76,
          height: 76,
          child: Center(
            child: Transform.scale(
              scale: scale,
              child: child,
            ),
          ),
        );
      },
      child: Icon(
        Icons.report_problem_outlined,
        size: 64,
        color: widget.color,
      ),
    );
  }
}