import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:url_launcher/url_launcher.dart';

import '../services/api_service.dart';
import '../services/fasilitas_image_cache.dart';
import '../services/fasilitas_local_cache.dart';
import '../services/notifikasi_service.dart';
import '../services/operating_hours.dart';
import '../services/profile_photo_service.dart';
import '../theme/theme_service.dart';
import 'login_page.dart';
import 'profile_page.dart';
import 'tiket_page.dart';
import 'promo_page.dart';
import 'review_page.dart';
import 'notifikasi_page.dart';
import '../theme/app_theme.dart';
import '../widgets/pool_map_preview.dart';
import '../widgets/fasilitas_cached_image.dart';

class HomePage extends StatefulWidget {
  const HomePage({
    super.key,
    this.onPoolChanged,
    this.userData,
    this.sessionTick = 0,
    this.onSessionChanged,
    this.onOpenProfile,
  });

  // Naik setiap kali status login berubah di MainShell
  final int sessionTick;
  final VoidCallback? onSessionChanged;
  final VoidCallback? onOpenProfile;

  final void Function(
    int poolIndex,
    String poolId,
    String poolName,
    String poolGambar,
  )?
  onPoolChanged;

  // Tidak dipakai lagi untuk status login (sekarang dibaca dari SharedPreferences),
  // tetap dibiarkan supaya kode lain yang memanggil HomePage(userData: ...) tidak error.
  final Map<String, dynamic>? userData;

  @override
  State<HomePage> createState() => _HomePageState();
}

Widget _buildGlassHeaderButton({
  required String tooltip,
  required VoidCallback onTap,
  required Widget child,
  Widget? badge,
  double size = 42,
}) {
  return _GlassHeaderButton(
    tooltip: tooltip,
    onTap: onTap,
    badge: badge,
    size: size,
    child: child,
  );
}

class _GlassHeaderButton extends StatefulWidget {
  const _GlassHeaderButton({
    required this.tooltip,
    required this.onTap,
    required this.child,
    required this.size,
    this.badge,
  });

  final String tooltip;
  final VoidCallback onTap;
  final Widget child;
  final Widget? badge;
  final double size;

  @override
  State<_GlassHeaderButton> createState() => _GlassHeaderButtonState();
}

class _GlassHeaderButtonState extends State<_GlassHeaderButton>
    with SingleTickerProviderStateMixin {
  bool _isPressed = false;
  late final AnimationController _rippleController;

  @override
  void initState() {
    super.initState();
    _rippleController = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 720),
    );
  }

  @override
  void dispose() {
    _rippleController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Tooltip(
      message: widget.tooltip,
      child: SizedBox(
        width: widget.size,
        height: widget.size,
        child: Stack(
          clipBehavior: Clip.none,
          children: [
            Positioned(
              left: -widget.size * .35,
              top: -widget.size * .35,
              width: widget.size * 1.7,
              height: widget.size * 1.7,
              child: IgnorePointer(
                child: AnimatedBuilder(
                  animation: _rippleController,
                  builder: (context, child) => CustomPaint(
                    painter: _WaterRipplePainter(
                      progress: _rippleController.value,
                      buttonSize: widget.size,
                    ),
                  ),
                ),
              ),
            ),
            Positioned.fill(
              child: AnimatedScale(
                scale: _isPressed ? .96 : 1,
                duration: const Duration(milliseconds: 150),
                curve: Curves.easeOutCubic,
                child: AnimatedContainer(
                  duration: const Duration(milliseconds: 180),
                  padding: const EdgeInsets.all(3),
                  decoration: BoxDecoration(
                    shape: BoxShape.circle,
                    color: Colors.white.withOpacity(_isPressed ? .2 : .12),
                    boxShadow: [
                      BoxShadow(
                        color: Colors.black.withOpacity(.16),
                        blurRadius: _isPressed ? 7 : 10,
                        offset: Offset(0, _isPressed ? 2 : 4),
                      ),
                      BoxShadow(
                        color: const Color(0xff70E9FF)
                            .withOpacity(_isPressed ? .38 : .08),
                        blurRadius: _isPressed ? 12 : 6,
                      ),
                    ],
                  ),
                  child: Material(
                    color: Colors.transparent,
                    shape: const CircleBorder(),
                    clipBehavior: Clip.antiAlias,
                    child: InkWell(
                      customBorder: const CircleBorder(),
                      splashColor: Colors.transparent,
                      highlightColor: Colors.white.withOpacity(.08),
                      onTapDown: (_) => _rippleController.forward(from: 0),
                      onHighlightChanged: (pressed) {
                        if (_isPressed != pressed) {
                          setState(() => _isPressed = pressed);
                        }
                      },
                      onTap: widget.onTap,
                      child: Ink(
                        decoration: BoxDecoration(
                          shape: BoxShape.circle,
                          gradient: LinearGradient(
                            begin: Alignment.topLeft,
                            end: Alignment.bottomRight,
                            colors: [
                              Colors.white.withOpacity(_isPressed ? .32 : .24),
                              Colors.white.withOpacity(.06),
                            ],
                          ),
                        ),
                        child: Stack(
                          alignment: Alignment.center,
                          children: [
                            Positioned(
                              top: 3,
                              left: 7,
                              right: 7,
                              child: Container(
                                height: 6,
                                decoration: BoxDecoration(
                                  borderRadius: BorderRadius.circular(20),
                                  gradient: LinearGradient(
                                    colors: [
                                      Colors.white.withOpacity(.4),
                                      Colors.white.withOpacity(.02),
                                    ],
                                  ),
                                ),
                              ),
                            ),
                            widget.child,
                          ],
                        ),
                      ),
                    ),
                  ),
                ),
              ),
            ),
            if (widget.badge != null)
              Positioned(right: -2, top: -2, child: widget.badge!),
          ],
        ),
      ),
    );
  }
}

class _WaterRipplePainter extends CustomPainter {
  const _WaterRipplePainter({required this.progress, required this.buttonSize});

  final double progress;
  final double buttonSize;

  @override
  void paint(Canvas canvas, Size size) {
    if (progress <= 0) return;

    for (var ripple = 0; ripple < 2; ripple++) {
      final delay = ripple * .24;
      if (progress < delay) continue;

      final normalizedProgress = ((progress - delay) / (1 - delay)).clamp(
        0.0,
        1.0,
      );
      final opacity = (1 - normalizedProgress) * .42;
      final radius = buttonSize * .48 + normalizedProgress * buttonSize * .38;
      final paint = Paint()
        ..color = const Color(0xffA9F5FF).withOpacity(opacity)
        ..style = PaintingStyle.stroke
        ..strokeWidth = 1.15
        ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 1.2);

      canvas.drawCircle(Offset(size.width / 2, size.height / 2), radius, paint);
    }
  }

  @override
  bool shouldRepaint(covariant _WaterRipplePainter oldDelegate) {
    return oldDelegate.progress != progress ||
        oldDelegate.buttonSize != buttonSize;
  }
}

Widget _buildThemeToggleButton() {
  return ValueListenableBuilder<ThemeMode>(
    valueListenable: ThemeService.mode,
    builder: (context, mode, _) {
      final isDark = mode == ThemeMode.dark;
      return _buildGlassHeaderButton(
        tooltip: isDark ? 'Ganti ke mode terang' : 'Ganti ke mode gelap',
        onTap: () {
          HapticFeedback.selectionClick();
          ThemeService.setDark(!isDark);
        },
        child: Icon(
          isDark ? Icons.wb_sunny_rounded : Icons.nightlight_round,
          color: isDark ? const Color(0xFFFFD166) : Colors.white,
          size: 21,
        ),
      );
    },
  );
}

class _HomePageState extends State<HomePage>
    with SingleTickerProviderStateMixin, WidgetsBindingObserver {
  // ============================================================
  // KOLAM YANG DIPILIH
  // 0 = Semua, 1 = Tiara, 2 = Kebon Agung, 3 = Annasya, 4 = Dira Park, 5 = Jati Park
  // ============================================================
  int selectedPool = 0;

  // ============================================================
  // SESI LOGIN (dibaca dari SharedPreferences)
  // ============================================================
  bool _isLoggedIn = false;
  int _unreadNotificationCount = 0;
  Map<String, dynamic>? _user;
  static const OperatingHours _operatingHours = OperatingHours();
  late DateTime _operationalNowUtc;
  Timer? _operationalHoursTimer;

  Future<void> _loadSession() async {
    final prefs = await SharedPreferences.getInstance();
    final bool logged = prefs.getBool('is_logged_in') ?? false;

    if (!mounted) return;

    setState(() {
      _isLoggedIn = logged;
      _user = logged
          ? {
              'name': prefs.getString('user_name') ?? '',
              'username': prefs.getString('user_username') ?? '',
              'email': prefs.getString('user_email') ?? '',
              'no_hp': prefs.getString('user_no_hp') ?? '',
              'alamat': prefs.getString('user_alamat') ?? '',
            }
          : null;
    });

    // Foto profil per akun: dimuat saat login, dikosongkan (di memori) saat logout
    if (logged) {
      await ProfilePhotoService.load();
    } else {
      ProfilePhotoService.clearMemory();
    }
  }

  @override
  void didUpdateWidget(covariant HomePage oldWidget) {
    super.didUpdateWidget(oldWidget);
    // Status login berubah di tempat lain (tab Profil / guard Tiket)
    if (oldWidget.sessionTick != widget.sessionTick) {
      _loadSession();
      _loadUnreadNotificationCount();
    }
  }

  Future<void> _openLogin() async {
    await Navigator.push(
      context,
      MaterialPageRoute(builder: (_) => const LoginPage()),
    );
    await _loadSession(); // baca ulang setelah balik dari login
    await _loadUnreadNotificationCount();
    widget.onSessionChanged?.call();
  }

  Future<bool> _ensureLoggedIn() async {
    if (_isLoggedIn) return true;

    await _openLogin();
    return mounted && _isLoggedIn;
  }

  Future<void> _openNotifications() async {
    await Navigator.push(
      context,
      MaterialPageRoute(builder: (_) => const NotifikasiPage()),
    );
    if (mounted) {
      await _loadUnreadNotificationCount();
    }
  }

  Future<void> _loadUnreadNotificationCount() async {
    try {
      final count = await NotifikasiService().hitungJumlahBelumDibaca();
      if (!mounted) {
        return;
      }

      setState(() {
        _unreadNotificationCount = count;
      });
    } catch (error) {
      debugPrint('Gagal memuat jumlah notifikasi belum dibaca: $error');
    }
  }

  Future<void> _openProfile() async {
    // Di dalam MainShell: pindah ke tab Profil
    if (widget.onOpenProfile != null) {
      widget.onOpenProfile!();
      return;
    }
    // Fallback kalau HomePage dipakai berdiri sendiri
    await Navigator.push(
      context,
      MaterialPageRoute(builder: (_) => ProfilePage(userData: _user)),
    );
    await _loadSession();
  }

  // ============================================================
  // DATA KOLAM CADANGAN
  // Digunakan untuk gambar, rating, harga, jam, dll yang belum tersedia dari API.

  List<Map<String, dynamic>> pools = [
    {
      'name': 'Tiara Jember Park',
      'fullName': 'Tiara Jember Park Waterboom',
      'pool_id': 'pool_id_01',
      'image': 'assets/images/tiara_park.jpeg',
      'rating': '4.9',
      'dummyTicketsSold': 1250,
      'reviews': '1.2k',
      'icon': '🏊',
      'sub': 'Kolam terbesar & wahana terlengkap di Jember',
      'weekday': 'Rp15.000',
      'weekend': 'Rp20.000',
      'ratingCount': '1.2k ulasan',
      'bar5': 0.85,
      'location': 'Jl. Kaliurang, Sumbersari, Kabupaten Jember',
      'lat': -8.1662879,
      'lng': 113.7281353,
      'mapsUrl': 'https://maps.app.goo.gl/vPjhgv3KZdqJsq1Q8',
    },
    {
      'name': 'Kebon Agung',
      'fullName': 'Pemandian Kebon Agung',
      'pool_id': 'pool_id_02',
      'image': 'assets/images/kebon agung_park.jpeg',
      'rating': '4.7',
      'dummyTicketsSold': 820,
      'reviews': '980',
      'icon': '🏊',
      'sub': 'Pemandian alam asri & menyegarkan',
      'weekday': 'Rp.10.000',
      'weekend': 'Rp10.000',
      'ratingCount': '980 ulasan',
      'bar5': 0.75,
      'location': 'Jl. Kebon Agung, Patrang, Kabupaten Jember',
      'lat': -8.1624937,
      'lng': 113.6758968,
      'mapsUrl': 'https://maps.app.goo.gl/gMSdLEMkycGgpBmk7',
    },
    {
      'name': 'Annasya Waterpark',
      'fullName': 'Annasya Waterpark',
      'pool_id': 'pool_id_03',
      'image': 'assets/images/annasya_park.jpeg',
      'rating': '4.8',
      'dummyTicketsSold': 960,
      'reviews': '756',
      'icon': '🏊',
      'sub': 'Waterpark keluarga & anak yang nyaman',
      'weekday': 'Rp10.000',
      'weekend': 'Rp10.000',
      'ratingCount': '756 ulasan',
      'bar5': 0.82,
      'location': 'Jl. Kalisat-Mayang, Glagahwero, Kalisat, Kabupaten Jember',
      'lat': -8.1500932,
      'lng': 113.7796128,
      'mapsUrl': 'https://maps.app.goo.gl/k4inAgdpurtPiwuLA',
    },
    {
      'name': 'Dira Park',
      'fullName': 'Dira Park',
      'pool_id': 'pool_id_04',
      'image': 'assets/images/dira_park.jpeg',
      'rating': '4.6',
      'dummyTicketsSold': 540,
      'reviews': '612',
      'icon': '🏊',
      'sub': 'Taman wisata air & alam yang indah',
      'weekday': 'Rp10.000',
      'weekend': 'Rp10.000',
      'ratingCount': '612 ulasan',
      'bar5': 0.70,
      'location': 'Jl. Kota Blater KM. 4, Ambulu, Kabupaten Jember',
      'lat': -8.3642237,
      'lng': 113.6325732,
      'mapsUrl': 'https://maps.app.goo.gl/oCJMZNMysCqrhhTe9',
    },
    {
      'name': 'Jati Park',
      'fullName': 'Jati Park',
      'pool_id': 'pool_id_05',
      'image': 'assets/images/jati_park.jpeg',
      'rating': '4.8',
      'dummyTicketsSold': 740,
      'reviews': '890',
      'icon': '🏊',
      'sub': 'Wisata air di tengah suasana hutan jati',
      'weekday': 'Rp10.000',
      'weekend': 'Rp10.000',
      'ratingCount': '890 ulasan',
      'bar5': 0.83,
      'location': 'Wedan Gunung, Wonojati, Jenggawah, Kabupaten Jember',
      'lat': -8.2726348,
      'lng': 113.650029,
      'mapsUrl': 'https://maps.app.goo.gl/W1duyx6wUDUMsxbF8',
    },
  ];

  @override
  void initState() {
    super.initState();
    // TODO: Prefer a trusted server time source when the API supports one.
    _operationalNowUtc = DateTime.now().toUtc();
    debugPrint('🔥 HOME PAGE INIT JALAN');
    _loadSession();
    _loadUnreadNotificationCount();
    _loadPromos();
    _loadPools();
    _loadFasilitas();

    // Harga tiket diambil dari Laravel dan diperbarui otomatis.
    WidgetsBinding.instance.addObserver(this);
    _loadHargaTiket();
    _hargaTimer = Timer.periodic(
      const Duration(seconds: 30),
      (_) => _loadHargaTiket(),
    );
    _operationalHoursTimer = Timer.periodic(const Duration(minutes: 1), (_) {
      if (!mounted) return;
      setState(() => _operationalNowUtc = DateTime.now().toUtc());
    });
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    // Aplikasi dibuka lagi dari background -> ambil harga terbaru.
    if (state == AppLifecycleState.resumed) {
      _loadHargaTiket();
      _loadUnreadNotificationCount();
      setState(() => _operationalNowUtc = DateTime.now().toUtc());
    }
  }

  @override
  void dispose() {
    _hargaTimer?.cancel();
    _operationalHoursTimer?.cancel();
    WidgetsBinding.instance.removeObserver(this);
    super.dispose();
  }

  // ============================================================
  // HARGA TIKET DARI API LARAVEL (diisi lewat admin web)
  // Diperbarui otomatis: saat Home dibuka, tiap 30 detik, dan setiap
  // aplikasi dibuka kembali dari background.
  // ============================================================
  final Map<String, Map<String, Map<String, int>>> _hargaTiket = {};
  bool _hargaLoaded = false;
  Timer? _hargaTimer;

  Future<void> _loadHargaTiket() async {
    try {
      final data = await ApiService.getHargaTiket();
      final Map<String, Map<String, Map<String, int>>> hasil = {};

      for (final item in data) {
        final String poolId = item['pool_id']?.toString() ?? '';
        final String jenisHari =
            item['jenis_hari']?.toString().toLowerCase() ?? '';
        final String kategori =
            item['kategori']?.toString().toLowerCase() ?? 'dewasa';
        final int harga =
            double.tryParse(item['harga']?.toString() ?? '')?.round() ?? 0;

        if (poolId.isEmpty) continue;
        if (jenisHari != 'weekday' && jenisHari != 'weekend') continue;
        if (kategori != 'dewasa' && kategori != 'anak') continue;

        hasil
                .putIfAbsent(normalizePoolId(poolId), () => {})
                .putIfAbsent(jenisHari, () => {})[kategori] =
            harga;
      }

      if (!mounted) return;
      setState(() {
        _hargaTiket
          ..clear()
          ..addAll(hasil);
        _hargaLoaded = true;
      });
    } catch (e) {
      // API gagal: pertahankan harga terakhir (atau harga cadangan di atas).
      debugPrint('Gagal memuat harga tiket: $e');
    }
  }

  String _rupiahText(int value) {
    return 'Rp${value.toString().replaceAllMapped(RegExp(r'(\d)(?=(\d{3})+(?!\d))'), (m) => '${m.group(1)}.')}';
  }

  int? _hargaAngka(
    Map<String, dynamic> pool,
    String jenis, {
    String kategori = 'dewasa',
  }) {
    final String id = pool['pool_id']?.toString() ?? '';
    if (id.isEmpty) return null;
    final int? v = _hargaTiket[normalizePoolId(id)]?[jenis]?[kategori];
    return (v == null || v <= 0) ? null : v;
  }

  bool _hasChildPricing(Map<String, dynamic> pool) {
    final String id = normalizePoolId(pool['pool_id']?.toString() ?? '');

    final bool hasLoadedChildPrice =
        _hargaTiket[id]?.values.any(
          (dayPrices) => dayPrices.containsKey('anak'),
        ) ??
        false;

    return hasLoadedChildPrice || id == 'POOL-02';
  }

  String _hargaPool(
    Map<String, dynamic> pool,
    String jenis, {
    String kategori = 'dewasa',
  }) {
    final String cadangan = pool[jenis]?.toString() ?? 'Rp0';

    if (!_hargaLoaded) {
      if (kategori == 'anak') {
        return _hasChildPricing(pool) ? 'Memuat...' : 'Gratis';
      }

      return cadangan;
    }

    final int? harga = _hargaAngka(pool, jenis, kategori: kategori);
    if (harga != null) return _rupiahText(harga);
    if (kategori == 'anak' && !_hasChildPricing(pool)) return 'Gratis';

    return 'Belum tersedia';
  }

  String _labelKategoriAnak(Map<String, dynamic> pool) {
    final String id = normalizePoolId(pool['pool_id']?.toString() ?? '');

    if (id == 'POOL-01' && !_hasChildPricing(pool)) {
      return 'Anak (≤90cm)';
    }
    if (_hasChildPricing(pool)) return 'Anak-anak';

    return 'Anak (≤100cm)';
  }

  // Harga terendah untuk teks "Mulai dari ...". null = belum ada harga di server.
  String? _hargaMulaiDari(Map<String, dynamic> pool) {
    if (!_hargaLoaded) return pool['weekday']?.toString() ?? 'Rp0';
    final List<int> harga = [
      _hargaAngka(pool, 'weekday'),
      _hargaAngka(pool, 'weekend'),
    ].whereType<int>().toList();
    if (harga.isEmpty) return null;
    harga.sort();
    return _rupiahText(harga.first);
  }

  // ============================================================
  // FASILITAS DARI API LARAVEL (diisi lewat admin)
  // ============================================================
  List<Map<String, dynamic>> _fasilitas = [];
  bool _isLoadingFasilitas = false;
  String? _fasilitasError;
  String? _fasilitasStatusMessage;
  bool _fasilitasFromCache = false;
  bool _fasilitasCacheComplete = false;
  DateTime? _fasilitasLastSync;
  String? _fasilitasDisplayedPoolId;
  int _fasilitasRequestVersion = 0;

  // ============================================================
  // PROMO DARI API LARAVEL (diisi lewat admin)
  // ============================================================
  List<Map<String, dynamic>> _promos = [];
  int _promoRequestVersion = 0;

  static const List<List<Color>> _promoColors = [
    [Color(0xff0077A8), Color(0xff00B4D8)],
    [Color(0xff06D6A0), Color(0xff0077A8)],
    [Color(0xffEF476F), Color(0xff7B61FF)],
    [Color(0xff7B61FF), Color(0xff4A36C8)],
    [Color(0xffF7B731), Color(0xffEF476F)],
  ];

  String _shortDate(String raw) {
    final d = DateTime.tryParse(raw);
    if (d == null) return raw;
    const m = [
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
    return '${d.day} ${m[d.month - 1]} ${d.year}';
  }

  Future<void> _loadPromos({String? poolId}) async {
    final requestVersion = ++_promoRequestVersion;
    if (mounted && _promos.isNotEmpty) {
      setState(() => _promos = []);
    }

    try {
      final raw = await ApiService.getPromos(
        poolId: poolId,
        includeUpcoming: true,
      );

      final list = <Map<String, dynamic>>[];
      for (int i = 0; i < raw.length; i++) {
        final item = raw[i];

        final colors = _promoColors[i % _promoColors.length];
        final String poolId = item['pool_id']?.toString() ?? '';

        String poolName = 'Semua Kolam';
        if (poolId.isNotEmpty) {
          for (final p in pools) {
            if (p['pool_id']?.toString() == poolId) {
              poolName = p['name']?.toString() ?? poolName;
              break;
            }
          }
        }

        final String end = item['tanggal_selesai']?.toString() ?? '';

        list.add({
          'id': item['id'],
          'pool_id': poolId,
          'title': item['nama']?.toString() ?? 'Promo',
          'place': end.isEmpty
              ? poolName
              : '$poolName · s/d ${_shortDate(end)}',
          'discount': item['label_diskon']?.toString() ?? '',
          'color1': colors[0],
          'color2': colors[1],
        });
      }

      if (!mounted || requestVersion != _promoRequestVersion) return;
      setState(() => _promos = list);
    } catch (e) {
      debugPrint('Gagal ambil promo: $e');
      if (!mounted || requestVersion != _promoRequestVersion) return;
      setState(() => _promos = []);
    }
  }

  void _openPromoPage({String? requestedPoolId}) {
    final selectedPoolData = selectedPool > 0 && selectedPool <= pools.length
        ? pools[selectedPool - 1]
        : null;
    final selectedPoolId = selectedPoolData?['pool_id']?.toString();
    final poolId = requestedPoolId?.trim().isNotEmpty == true
        ? requestedPoolId!.trim()
        : selectedPoolId;
    String? poolName;
    if (selectedPoolId == poolId) {
      poolName = selectedPoolData?['name']?.toString();
    } else {
      for (final pool in pools) {
        if (pool['pool_id']?.toString() == poolId) {
          poolName = pool['name']?.toString();
          break;
        }
      }
    }

    Navigator.push(
      context,
      MaterialPageRoute(
        builder: (_) => PromoPage(
          poolId: poolId?.isEmpty == true ? null : poolId,
          poolName: poolName,
        ),
      ),
    );
  }

  Future<void> _loadFasilitas([String poolId = '']) async {
    final requestVersion = ++_fasilitasRequestVersion;
    final requestedPoolId = poolId.trim().isEmpty ? null : poolId.trim();
    final cache = FasilitasLocalCache.instance;
    final hadDisplayedDataForScope =
        _fasilitasDisplayedPoolId == requestedPoolId && _fasilitas.isNotEmpty;
    var hasCacheSnapshot = false;
    var cacheDatabaseFailed = false;
    int? cacheRequestVersion;

    if (mounted) {
      setState(() {
        _isLoadingFasilitas = true;
        _fasilitasError = null;
        _fasilitasStatusMessage = null;
        _fasilitasFromCache = false;
      });
    }

    try {
      try {
        cacheRequestVersion = await cache.beginSyncRequest();
      } catch (_) {
        cacheDatabaseFailed = cache.isSupported;
        if (kDebugMode) {
          debugPrint('[SQLite Fasilitas] Local database unavailable');
        }
      }

      try {
        final snapshot = await cache.getCacheSnapshot(poolId: requestedPoolId);
        hasCacheSnapshot =
            snapshot.hasSyncedData || snapshot.facilities.isNotEmpty;
        if (mounted && requestVersion == _fasilitasRequestVersion) {
          setState(() {
            if (hasCacheSnapshot) {
              _fasilitas = _mapFasilitasForUi(snapshot.facilities);
              _fasilitasDisplayedPoolId = requestedPoolId;
              _fasilitasFromCache = true;
              _fasilitasCacheComplete = snapshot.isComplete;
              _fasilitasLastSync = snapshot.lastSyncedAt;
              _fasilitasStatusMessage = _cachedFasilitasMessage(
                poolId: requestedPoolId,
                isComplete: snapshot.isComplete,
                lastSyncedAt: snapshot.lastSyncedAt,
              );
            } else if (_fasilitasDisplayedPoolId != requestedPoolId) {
              _fasilitas = [];
              _fasilitasDisplayedPoolId = requestedPoolId;
              _fasilitasFromCache = false;
              _fasilitasCacheComplete = false;
              _fasilitasLastSync = null;
              _fasilitasStatusMessage = null;
            }
            _isLoadingFasilitas =
                !hasCacheSnapshot && !hadDisplayedDataForScope;
          });
        }
      } catch (_) {
        cacheDatabaseFailed = cache.isSupported;
        if (kDebugMode) {
          debugPrint('[SQLite Fasilitas] Local database unavailable');
        }
      }

      if (!mounted || requestVersion != _fasilitasRequestVersion) return;

      final raw = await ApiService.getFasilitas(poolId: requestedPoolId);
      final facilities = FasilitasLocalCache.validateApiFacilities(
        raw,
        poolId: requestedPoolId,
      );
      if (kDebugMode) {
        debugPrint(
          '[SQLite Fasilitas] API SUCCESS: ${facilities.length} fasilitas',
        );
      }

      var cacheUpdated = false;
      if (cacheRequestVersion != null) {
        try {
          cacheUpdated = await cache.replaceCache(
            facilities: facilities,
            poolId: requestedPoolId,
            requestVersion: cacheRequestVersion,
          );
        } catch (_) {
          cacheDatabaseFailed = true;
          if (kDebugMode) {
            debugPrint('[SQLite Fasilitas] Local database write failed');
          }
        }
      }

      if (!mounted || requestVersion != _fasilitasRequestVersion) return;
      setState(() {
        _fasilitas = _mapFasilitasForUi(facilities);
        _fasilitasDisplayedPoolId = requestedPoolId;
        _fasilitasFromCache = false;
        _fasilitasCacheComplete = requestedPoolId == null && cacheUpdated;
        _fasilitasLastSync = cacheUpdated ? DateTime.now().toUtc() : null;
        _fasilitasStatusMessage = cacheDatabaseFailed && cache.isSupported
            ? 'Data terbaru dimuat, tetapi cache lokal gagal diperbarui.'
            : null;
        _fasilitasError = null;
      });
    } catch (_) {
      if (!mounted || requestVersion != _fasilitasRequestVersion) return;
      if (kDebugMode) {
        final fallbackSource = hasCacheSnapshot
            ? 'Using local cache'
            : hadDisplayedDataForScope
            ? 'Using previously loaded data'
            : 'No local cache available';
        debugPrint('[SQLite Fasilitas] API FAILED — $fallbackSource');
      }
      setState(() {
        if (hasCacheSnapshot) {
          _fasilitasFromCache = true;
          _fasilitasStatusMessage =
              'Gagal memperbarui · ${_cachedFasilitasMessage(poolId: requestedPoolId, isComplete: _fasilitasCacheComplete, lastSyncedAt: _fasilitasLastSync)}';
          _fasilitasError = null;
        } else if (hadDisplayedDataForScope) {
          _fasilitasFromCache = false;
          _fasilitasStatusMessage =
              'Gagal memperbarui · menampilkan data yang sudah dimuat.';
          _fasilitasError = null;
        } else {
          _fasilitasFromCache = false;
          _fasilitasError = 'Gagal memuat wahana dan fasilitas.';
        }
      });
    } finally {
      if (mounted && requestVersion == _fasilitasRequestVersion) {
        if (_isLoadingFasilitas) {
          setState(() => _isLoadingFasilitas = false);
        }
      }
    }
  }

  List<Map<String, dynamic>> _mapFasilitasForUi(
    List<Map<String, dynamic>> facilities,
  ) {
    final String origin = ApiService.baseUrl.replaceFirst(
      RegExp(r'/api/?$'),
      '',
    );
    final list = <Map<String, dynamic>>[];
    for (final item in facilities) {
      if (item['status'] == false || item['status'] == 0) continue;
      final String image = _facilityImageUrl(item, origin);
      list.add({
        'id': item['id']?.toString() ?? '',
        'poolId': item['pool_id']?.toString() ?? '',
        'name': item['nama_fasilitas']?.toString() ?? 'Fasilitas',
        'desc': item['deskripsi']?.toString() ?? '',
        'image': image,
        'imageCacheKey': image.isEmpty
            ? null
            : FasilitasImageCacheManager.cacheKeyFor(
                imageUrl: image,
                facilityId: item['id']?.toString(),
                updatedAt: item['updated_at']?.toString(),
              ),
        'updatedAt': item['updated_at']?.toString() ?? '',
        'jenis': (item['jenis'] ?? item['tipe'] ?? item['kategori'] ?? '')
            .toString(),
        'kedalaman': (item['kedalaman'] ?? '').toString(),
        'usia': (item['usia'] ?? '').toString(),
      });
    }
    return list;
  }

  String _facilityImageUrl(Map<String, dynamic> item, String origin) {
    final apiImageUrl = item['gambar_url']?.toString().trim() ?? '';
    final path = item['gambar']?.toString().trim() ?? '';
    final candidates = <String>[
      apiImageUrl,
      if (path.isNotEmpty)
        path.startsWith('http://') || path.startsWith('https://')
            ? path
            : '$origin/storage/$path',
    ];

    for (final candidate in candidates) {
      final uri = Uri.tryParse(candidate);
      if (uri != null &&
          (uri.scheme == 'http' || uri.scheme == 'https') &&
          uri.hasAuthority &&
          uri.host.isNotEmpty) {
        return uri.toString();
      }
    }
    return '';
  }

  String _cachedFasilitasMessage({
    required String? poolId,
    required bool isComplete,
    required DateTime? lastSyncedAt,
  }) {
    String? formattedTime;
    if (lastSyncedAt != null) {
      final local = lastSyncedAt.toLocal();
      String twoDigits(int value) => value.toString().padLeft(2, '0');
      formattedTime =
          '${twoDigits(local.day)}/${twoDigits(local.month)}/${local.year} '
          '${twoDigits(local.hour)}:${twoDigits(local.minute)}';
    }

    if (poolId == null && !isComplete) {
      return 'Data tersimpan hanya mencakup kolam yang pernah dimuat'
          '${formattedTime == null ? "" : " · terakhir disinkronkan: $formattedTime"}.';
    }
    if (formattedTime == null) return 'Menampilkan data tersimpan.';
    return 'Menampilkan data tersimpan · terakhir diperbarui: $formattedTime.';
  }

  String _selectedFasilitasPoolId() {
    if (selectedPool <= 0 || selectedPool > pools.length) return '';
    return pools[selectedPool - 1]['pool_id']?.toString() ?? '';
  }

  // ============================================================
  // AMBIL DATA KOLAM DARI API LARAVEL
  // ============================================================
  Future<void> _loadPools() async {
    try {
      debugPrint('====================================');
      debugPrint('Mengambil data dari API lewat ApiService...');
      debugPrint('API: ${ApiService.baseUrl}/kolam-renang');
      debugPrint('⏳ Mengirim request ke API...');
      debugPrint('====================================');

      // Ambil data melalui ApiService
      final List<dynamic> data = await ApiService.getKolamRenang();

      debugPrint('====================================');
      debugPrint('=== DATA API NEXPOOL ===');
      debugPrint(data.toString());
      debugPrint('Jumlah data API: ${data.length}');
      debugPrint('====================================');

      // Jika API berhasil tetapi data kosong, gunakan data lokal.
      if (data.isEmpty) {
        debugPrint('⚠️ API berhasil tetapi data kosong.');
        debugPrint('Data lokal tetap digunakan.');
        return;
      }

      // Menampung data hasil API + data lokal
      final List<Map<String, dynamic>> apiPools = [];

      for (int i = 0; i < data.length; i++) {
        final Map<String, dynamic> item = Map<String, dynamic>.from(data[i]);

        // Ambil data lokal berdasarkan urutan. Data lokal dipakai untuk data yang belum tersedia di API.
        final Map<String, dynamic> local = pools[i < pools.length ? i : 0];

        // NAMA KOLAM DARI API
        final String namaKolam =
            item['nama_kolam'] != null &&
                item['nama_kolam'].toString().trim().isNotEmpty
            ? item['nama_kolam'].toString().trim()
            : local['name'].toString();

        // POOL ID
        final String poolId = item['pool_id']?.toString() ?? '';

        // LOKASI
        String location = local['location']?.toString() ?? 'Kabupaten Jember';
        final String alamat = item['alamat']?.toString() ?? '';
        final String kota = item['kota']?.toString() ?? '';

        if (alamat.isNotEmpty && alamat != '-') {
          if (kota.isNotEmpty && kota != '-') {
            location = '$alamat, $kota';
          } else {
            location = alamat;
          }
        }

        // DESKRIPSI
        String sub = local['sub']?.toString() ?? 'Wisata kolam renang';
        final String deskripsi = item['deskripsi']?.toString() ?? '';
        if (deskripsi.isNotEmpty && deskripsi != 'null') {
          sub = deskripsi;
        }

        // GAMBAR
        String image = local['image']?.toString() ?? '';
        final String gambar = item['gambar']?.toString() ?? '';

        // Jika API memiliki gambar, gunakan gambar dari API. Jika kosong/null, gunakan asset lokal.
        if (gambar.isNotEmpty && gambar != 'null') {
          image = gambar;
        }

        // MAPS URL — gunakan dari API jika tersedia, fallback ke data lokal
        String mapsUrl = local['mapsUrl']?.toString() ?? '';
        final String apiMapsUrl = item['maps_url']?.toString() ?? '';
        if (apiMapsUrl.isNotEmpty && apiMapsUrl != 'null') {
          mapsUrl = apiMapsUrl;
        }

        // GABUNG DATA API + DATA LOKAL
        double lat = local['lat'] is num
            ? (local['lat'] as num).toDouble()
            : (double.tryParse(local['lat']?.toString() ?? '') ?? -8.1662879);
        double lng = local['lng'] is num
            ? (local['lng'] as num).toDouble()
            : (double.tryParse(local['lng']?.toString() ?? '') ?? 113.7281353);
        final apiLat = item['latitude'] ?? item['lat'];
        final apiLng = item['longitude'] ?? item['lng'];
        if (apiLat != null && double.tryParse(apiLat.toString()) != null) {
          lat = double.parse(apiLat.toString());
        }
        if (apiLng != null && double.tryParse(apiLng.toString()) != null) {
          lng = double.parse(apiLng.toString());
        }

        apiPools.add({
          ...local,
          'lat': lat,
          'lng': lng,
          // Data dari API
          'id': item['id'],
          'pool_id': poolId,
          'name': namaKolam,
          'fullName': namaKolam,
          'image': image,
          'location': location,
          'sub': sub,
          'mapsUrl': mapsUrl,
          'status': item['status'],
        });

        debugPrint('Kolam: $namaKolam | Pool ID: $poolId');
      }

      // Pastikan widget masih aktif
      if (!mounted) return;

      final bool selectionInvalid = selectedPool > apiPools.length;

      // Masukkan data API ke Home Page
      setState(() {
        pools = apiPools;
        // Jika pilihan kolam tidak valid, kembali ke Semua Kolam.
        if (selectionInvalid) {
          selectedPool = 0;
        }
      });

      if (selectionInvalid) {
        TiketPage.globalSelectedPoolId = '';
        TiketPage.globalSelectedPoolName = '';
        widget.onPoolChanged?.call(0, '', '', '');
        _loadPromos();
      }

      debugPrint('====================================');
      debugPrint('✅ API BERHASIL: ${apiPools.length} kolam diterima.');
      debugPrint('====================================');
    } catch (e) {
      // Jika API gagal, data lokal tetap digunakan.
      debugPrint('====================================');
      debugPrint('❌ GAGAL MENGAMBIL API');
      debugPrint('Error: $e');
      debugPrint('Data lokal tetap digunakan.');
      debugPrint('====================================');
    }
  }

  // ============================================================
  // BUKA GOOGLE MAPS
  // ============================================================
  Future<void> _openMaps(String mapsUrl, String poolName) async {
    // Fallback jika URL kosong
    if (mapsUrl.isEmpty) {
      mapsUrl =
          'https://www.google.com/maps/search/?api=1&query=${Uri.encodeComponent(poolName)}+Jember';
    }
    final Uri uri = Uri.parse(mapsUrl);
    try {
      // Langsung coba launchUrl — lebih reliable di Android 11+
      await launchUrl(uri, mode: LaunchMode.externalApplication);
    } catch (_) {
      // Jika gagal, coba via browser dengan URL pencarian biasa
      try {
        final Uri fallbackUri = Uri.parse(
          'https://www.google.com/maps/search/?api=1&query=${Uri.encodeComponent(poolName)}+Jember',
        );
        await launchUrl(fallbackUri, mode: LaunchMode.externalApplication);
      } catch (e) {
        if (!mounted) return;
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('Tidak dapat membuka Maps: $e'),
            behavior: SnackBarBehavior.floating,
          ),
        );
      }
    }
  }

  // ============================================================
  // WAHANA BOTTOM SHEET
  // ============================================================
  void _showWahanaDetail(Map<String, String> item) {
    // Lock body scroll
    SystemChannels.textInput.invokeMethod('TextInput.hide');

    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      enableDrag: true,
      isDismissible: true,
      useSafeArea: true,
      builder: (sheetCtx) {
        return DraggableScrollableSheet(
          initialChildSize: 0.65,
          minChildSize: 0.35,
          maxChildSize: 0.85,
          expand: false,
          builder: (_, scrollController) {
            final String name = item['name'] ?? 'Wahana';
            final String desc = item['desc'] ?? '';
            final String image = item['image'] ?? '';
            final String emoji = item['emoji'] ?? '🏊';
            final String detail1 = item['detail1'] ?? '';
            final String detail2 = item['detail2'] ?? '';

            return Container(
              decoration: BoxDecoration(
                color: context.cardBg,
                borderRadius: BorderRadius.vertical(top: Radius.circular(28)),
              ),
              child: Column(
                children: [
                  // Handle bar
                  Padding(
                    padding: const EdgeInsets.only(top: 12, bottom: 4),
                    child: Center(
                      child: Container(
                        width: 42,
                        height: 4,
                        decoration: BoxDecoration(
                          color: Colors.grey.shade300,
                          borderRadius: BorderRadius.circular(10),
                        ),
                      ),
                    ),
                  ),

                  // Close button row
                  Padding(
                    padding: const EdgeInsets.fromLTRB(20, 8, 12, 4),
                    child: Row(
                      children: [
                        Expanded(
                          child: Text(
                            name,
                            style: TextStyle(
                              fontSize: 19,
                              fontWeight: FontWeight.w900,
                              color: context.textMain,
                            ),
                            maxLines: 2,
                          ),
                        ),
                        GestureDetector(
                          onTap: () => Navigator.pop(sheetCtx),
                          child: Container(
                            width: 36,
                            height: 36,
                            decoration: BoxDecoration(
                              color: context.softBg,
                              borderRadius: BorderRadius.circular(10),
                            ),
                            child: Icon(
                              Icons.close_rounded,
                              size: 20,
                              color: context.textMain,
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),

                  // Scrollable content
                  Expanded(
                    child: SingleChildScrollView(
                      controller: scrollController,
                      padding: const EdgeInsets.fromLTRB(20, 8, 20, 30),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          // Image or placeholder
                          ClipRRect(
                            borderRadius: BorderRadius.circular(18),
                            child: image.isEmpty
                                ? _wahanaSheetPlaceholder(emoji)
                                : image.startsWith('http')
                                ? FasilitasCachedImage(
                                    imageUrl: image,
                                    cacheKey: item['imageCacheKey'],
                                    width: double.infinity,
                                    height: 180,
                                    fit: BoxFit.cover,
                                    placeholderBuilder: (_) =>
                                        _wahanaSheetPlaceholder(emoji),
                                  )
                                : Image.asset(
                                    image,
                                    width: double.infinity,
                                    height: 180,
                                    fit: BoxFit.cover,
                                    errorBuilder: (_, __, ___) =>
                                        _wahanaSheetPlaceholder(emoji),
                                  ),
                          ),

                          const SizedBox(height: 18),

                          // Description
                          Text(
                            desc,
                            style: TextStyle(
                              fontSize: 13.5,
                              height: 1.65,
                              color: context.mutedText,
                            ),
                          ),

                          if (detail1.isNotEmpty || detail2.isNotEmpty) ...[
                            const SizedBox(height: 18),
                            Container(
                              decoration: BoxDecoration(
                                color: context.softBg,
                                borderRadius: BorderRadius.circular(16),
                                border: Border.all(
                                  color: Theme.of(sheetCtx).colorScheme.primary
                                      .withOpacity(0.35),
                                ),
                              ),
                              padding: const EdgeInsets.all(14),
                              child: Column(
                                children: [
                                  if (detail1.isNotEmpty)
                                    _sheetDetailRow('📐', 'Info', detail1),
                                  if (detail1.isNotEmpty && detail2.isNotEmpty)
                                    Divider(
                                      height: 16,
                                      color: Theme.of(sheetCtx).dividerColor,
                                    ),
                                  if (detail2.isNotEmpty)
                                    _sheetDetailRow(
                                      '👥',
                                      'Pengunjung',
                                      detail2,
                                    ),
                                ],
                              ),
                            ),
                          ],

                          const SizedBox(height: 22),

                          // Close button
                          SizedBox(
                            width: double.infinity,
                            child: ElevatedButton.icon(
                              onPressed: () => Navigator.pop(sheetCtx),
                              icon: const Icon(
                                Icons.check_circle_rounded,
                                size: 18,
                              ),
                              label: const Text(
                                'Tutup',
                                style: TextStyle(
                                  fontSize: 14,
                                  fontWeight: FontWeight.w700,
                                ),
                              ),
                              style: ElevatedButton.styleFrom(
                                backgroundColor: const Color(0xFF00B4D8),
                                foregroundColor: Colors.white,
                                elevation: 0,
                                padding: const EdgeInsets.symmetric(
                                  vertical: 14,
                                ),
                                shape: RoundedRectangleBorder(
                                  borderRadius: BorderRadius.circular(14),
                                ),
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                ],
              ),
            );
          },
        );
      },
    );
  }

  Widget _wahanaSheetPlaceholder(String emoji) {
    return Container(
      width: double.infinity,
      height: 180,
      decoration: const BoxDecoration(
        gradient: LinearGradient(
          colors: [Color(0xff90E0EF), Color(0xff00B4D8)],
        ),
      ),
      child: Center(child: Text(emoji, style: const TextStyle(fontSize: 54))),
    );
  }

  Widget _sheetDetailRow(String icon, String label, String value) {
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(icon, style: const TextStyle(fontSize: 17)),
        const SizedBox(width: 10),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                label,
                style: const TextStyle(fontSize: 10, color: Color(0xFF7EB5CA)),
              ),
              const SizedBox(height: 2),
              Text(
                value,
                style: TextStyle(
                  fontSize: 13,
                  fontWeight: FontWeight.w700,
                  color: context.textMain,
                ),
              ),
            ],
          ),
        ),
      ],
    );
  }

  @override
  Widget build(BuildContext context) {
    final bool allPool = selectedPool == 0;

    final Map<String, dynamic>? selected =
        allPool || selectedPool < 1 || selectedPool > pools.length
        ? null
        : pools[selectedPool - 1];

    final Map<String, dynamic> detailPool = selected ?? pools[0];

    return AnnotatedRegion<SystemUiOverlayStyle>(
      value: SystemUiOverlayStyle.light.copyWith(
        statusBarColor: Colors.transparent,
      ),
      child: Scaffold(
        backgroundColor: context.pageBg,
        body: SafeArea(
          top: false,
          child: SingleChildScrollView(
            physics: const BouncingScrollPhysics(),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                _buildHero(selected),
                const SizedBox(height: 20),
                _buildPoolSelector(),
                if (!allPool) _buildSelectedPool(selected!),
                const SizedBox(height: 22),
                _buildTitle(
                  'Menu Cepat',
                  Icons.apps_rounded,
                  const Color(0xff123C73),
                ),
                const SizedBox(height: 12),
                _buildQuickMenu(),
                const SizedBox(height: 28),
                _buildPromoSection(),
                const SizedBox(height: 28),
                if (allPool) _buildPopularPoolsSection(),
                if (!allPool) ...[
                  const SizedBox(height: 28),
                  _buildPriceSection(detailPool),
                  const SizedBox(height: 28),
                  _buildWahanaFasilitasSection(),
                  const SizedBox(height: 28),
                  _buildOperationalSection(detailPool),
                  const SizedBox(height: 28),
                  _buildLocationSection(detailPool),
                  const SizedBox(height: 28),
                  _buildRatingSection(detailPool),
                ],
                const SizedBox(height: 100), // clearance for floating navbar
              ],
            ),
          ),
        ),
      ),
    );
  }

  // ============================================================
  // TOMBOL SIGN IN (muncul kalau belum login)
  // ============================================================
  Widget _buildSignInButton() {
    return _buildGlassHeaderButton(
      tooltip: 'Masuk ke akun',
      onTap: () {
        HapticFeedback.selectionClick();
        _openLogin();
      },
      child: const Icon(Icons.person_rounded, color: Colors.white, size: 22),
    );
  }

  // ============================================================
  // AVATAR PROFIL (muncul di sebelah notifikasi kalau sudah login)
  // ============================================================
  Widget _buildProfileAvatar() {
    return _buildGlassHeaderButton(
      tooltip: 'Buka profil',
      onTap: () {
        HapticFeedback.selectionClick();
        _openProfile();
      },
      child: ValueListenableBuilder<Uint8List?>(
        valueListenable: ProfilePhotoService.photo,
        builder: (_, bytes, __) {
          if (bytes == null) {
            return const Icon(
              Icons.person_rounded,
              color: Colors.white,
              size: 22,
            );
          }

          return ClipOval(
            child: Image.memory(
              bytes,
              width: 38,
              height: 38,
              fit: BoxFit.cover,
              gaplessPlayback: true,
              errorBuilder: (_, __, ___) => const Icon(
                Icons.person_rounded,
                color: Colors.white,
                size: 22,
              ),
            ),
          );
        },
      ),
    );
  }

  // ============================================================
  // HERO
  // ============================================================
  Widget _buildHero(Map<String, dynamic>? pool) {
    final double topInset = MediaQuery.paddingOf(context).top;
    final bool allPool = pool == null;

    final String image = allPool
        ? 'assets/images/hero_banner.png'
        : (pool['image']?.toString() ?? 'assets/images/hero_banner.png');

    final String title = allPool
        ? 'Selamat Datang di\nNexPool! 🏊'
        : (pool['fullName']?.toString() ?? 'NEXPOOL');

    final String subtitle = allPool
        ? 'Pilih kolam renang favoritmu di bawah'
        : (pool['sub']?.toString() ?? 'Informasi kolam renang NEXPOOL');

    final String badge = allPool
        ? '🌊 ${pools.length} Wisata Kolam Renang Jember'
        : '⭐ Rating ${pool['rating']?.toString() ?? '-'} · ${pool['reviews']?.toString() ?? '0'} Ulasan';

    return SizedBox(
      width: double.infinity,
      height: 285 + topInset,
      child: Stack(
        children: [
          // 1. Gambar latar
          Positioned.fill(child: _buildImage(image, fit: BoxFit.cover)),

          // 2. Lapisan gradien
          Positioned.fill(
            child: Container(
              decoration: const BoxDecoration(
                gradient: LinearGradient(
                  begin: Alignment.topCenter,
                  end: Alignment.bottomCenter,
                  colors: [
                    Color.fromARGB(50, 0, 0, 0),
                    Color.fromARGB(220, 0, 45, 65),
                  ],
                ),
              ),
            ),
          ),

          // 3. Header Atas: Logo, Teks, Tombol Profil, Notifikasi
          Positioned(
            top: topInset + 16,
            left: 20,
            right: 20,
            child: Row(
              children: [
                // Logo NexPool
                Container(
                  width: 45,
                  height: 45,
                  padding: const EdgeInsets.all(5),
                  decoration: BoxDecoration(
                    color: Colors.white.withOpacity(0.18),
                    borderRadius: BorderRadius.circular(13),
                  ),
                  child: Image.asset(
                    'assets/images/LOGO_NEXPOOL.png',
                    fit: BoxFit.contain,
                    errorBuilder: (_, __, ___) =>
                        const Icon(Icons.pool, color: Colors.white),
                  ),
                ),
                const SizedBox(width: 10),

                // Teks NEXPOOL
                const Expanded(
                  child: FittedBox(
                    fit: BoxFit.scaleDown,
                    alignment: Alignment.centerLeft,
                    child: Text(
                      'NEXPOOL',
                      style: TextStyle(
                        color: Colors.white,
                        fontSize: 19,
                        fontWeight: FontWeight.w900,
                      ),
                    ),
                  ),
                ),

                // Kontrol tema diletakkan sejajar dengan Sign In / profil.
                _isLoggedIn ? _buildProfileAvatar() : _buildSignInButton(),
                const SizedBox(width: 5),
                _buildThemeToggleButton(),
                const SizedBox(width: 5),

                // Tombol Notifikasi
                _buildGlassHeaderButton(
                  tooltip: 'Notifikasi',
                  onTap: () {
                    _openNotifications();
                  },
                  child: const Icon(
                    Icons.notifications_rounded,
                    color: Colors.white,
                    size: 21,
                  ),
                  badge: _unreadNotificationCount > 0
                      ? Container(
                          width: _unreadNotificationCount > 99 ? 25 : 18,
                          height: 18,
                          decoration: BoxDecoration(
                            borderRadius: BorderRadius.circular(10),
                            gradient: const LinearGradient(
                              begin: Alignment.topLeft,
                              end: Alignment.bottomRight,
                              colors: [Color(0xffFF6B91), Color(0xffE93668)],
                            ),
                            border: Border.all(
                              color: Colors.white.withOpacity(.95),
                              width: 1.8,
                            ),
                            boxShadow: [
                              BoxShadow(
                                color: const Color(0xffE93668).withOpacity(.45),
                                blurRadius: 7,
                                offset: const Offset(0, 2),
                              ),
                            ],
                          ),
                          child: Center(
                            child: Text(
                              _unreadNotificationCount > 99
                                  ? '99+'
                                  : '$_unreadNotificationCount',
                              style: const TextStyle(
                                color: Colors.white,
                                fontSize: 8,
                                height: 1,
                                fontWeight: FontWeight.w800,
                              ),
                            ),
                          ),
                        )
                      : null,
                ),
              ],
            ),
          ),

          // 4. Informasi teks & badge di bawah hero banner
          Positioned(
            left: 20,
            right: 20,
            bottom: 22,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              mainAxisSize: MainAxisSize.min,
              children: [
                Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 11,
                    vertical: 6,
                  ),
                  decoration: BoxDecoration(
                    color: const Color(0xffFFD166).withOpacity(0.18),
                    borderRadius: BorderRadius.circular(20),
                  ),
                  child: Text(
                    badge,
                    style: const TextStyle(
                      color: Color(0xffFFD166),
                      fontSize: 10,
                      fontWeight: FontWeight.w800,
                    ),
                  ),
                ),
                const SizedBox(height: 9),
                Text(
                  title,
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(
                    color: Colors.white,
                    fontSize: 25,
                    height: 1.15,
                    fontWeight: FontWeight.w900,
                  ),
                ),
                const SizedBox(height: 5),
                Text(
                  subtitle,
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    color: Colors.white.withOpacity(0.82),
                    fontSize: 12,
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  // ============================================================
  // IMAGE HELPER
  // ============================================================
  Widget _buildImage(String image, {BoxFit fit = BoxFit.cover}) {
    if (image.startsWith('http://') || image.startsWith('https://')) {
      return Image.network(
        image,
        fit: fit,
        errorBuilder: (_, __, ___) => _imageFallback(),
      );
    }
    return Image.asset(
      image,
      fit: fit,
      errorBuilder: (_, __, ___) => _imageFallback(),
    );
  }

  Widget _imageFallback() {
    return Container(
      decoration: const BoxDecoration(
        gradient: LinearGradient(
          colors: [Color(0xff0077A8), Color(0xff00B4D8)],
        ),
      ),
      child: const Center(
        child: Icon(Icons.pool, size: 70, color: Colors.white),
      ),
    );
  }

  // ============================================================
  // PILIH KOLAM
  // ============================================================
  Widget _buildPoolSelector() {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        _buildTitle('Pilih Kolam Renang', Icons.pool, const Color(0xff00A4C6)),
        const SizedBox(height: 5),
        const Padding(
          padding: EdgeInsets.symmetric(horizontal: 20),
          child: Text(
            'Pilih destinasi untuk melihat informasi lengkap',
            style: TextStyle(color: Colors.grey, fontSize: 11),
          ),
        ),
        const SizedBox(height: 13),
        SizedBox(
          height: 125,
          child: ListView.builder(
            padding: const EdgeInsets.symmetric(horizontal: 20),
            scrollDirection: Axis.horizontal,
            itemCount: pools.length + 1,
            itemBuilder: (context, index) {
              if (index == 0) return _allPoolCard();
              return _poolCard(index, pools[index - 1]);
            },
          ),
        ),
      ],
    );
  }

  // ============================================================
  // SEMUA KOLAM CARD
  // ============================================================
  Widget _allPoolCard() {
    final bool selected = selectedPool == 0;

    return GestureDetector(
      onTap: () {
        HapticFeedback.selectionClick();
        setState(() {
          selectedPool = 0;
        });
        _loadPromos();
        TiketPage.globalSelectedPoolId = '';
        TiketPage.globalSelectedPoolName = '';
        widget.onPoolChanged?.call(0, '', '', '');
        _loadFasilitas();
      },
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 200),
        curve: Curves.easeOutCubic,
        width: 120,
        margin: const EdgeInsets.only(right: 12),
        decoration: BoxDecoration(
          color: selected ? const Color(0xff123C73) : context.cardBg,
          borderRadius: BorderRadius.circular(17),
          border: Border.all(
            color: selected ? const Color(0xFF378ADD) : Colors.transparent,
            width: 2,
          ),
          boxShadow: [
            BoxShadow(color: Colors.black.withOpacity(0.06), blurRadius: 9),
          ],
        ),
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Container(
              width: 55,
              height: 55,
              decoration: BoxDecoration(
                color: selected
                    ? Colors.white.withOpacity(0.15)
                    : const Color(0xffE8F7FB),
                shape: BoxShape.circle,
              ),
              child: Icon(
                Icons.waves,
                color: selected ? Colors.white : const Color(0xff00A4C6),
                size: 28,
              ),
            ),
            const SizedBox(height: 8),
            Text(
              'Semua Kolam',
              style: TextStyle(
                color: selected ? Colors.white : context.textMain,
                fontSize: 11,
                fontWeight: FontWeight.w800,
              ),
            ),
            const SizedBox(height: 2),
            Text(
              '${pools.length} Wisata',
              style: TextStyle(
                color: selected ? Colors.white70 : Colors.grey,
                fontSize: 9,
              ),
            ),
          ],
        ),
      ),
    );
  }

  // ============================================================
  // POOL CARD
  // ============================================================
  Widget _poolCard(int index, Map<String, dynamic> pool) {
    final bool selected = selectedPool == index;
    final String image = pool['image']?.toString() ?? '';
    final String name = pool['name']?.toString() ?? 'Kolam Renang';
    final String rating = pool['rating']?.toString() ?? '-';

    return GestureDetector(
      onTap: () {
        HapticFeedback.selectionClick();
        setState(() {
          selectedPool = index;
        });

        final pId = pool['pool_id']?.toString() ?? 'pool_id_0$index';
        final pName =
            pool['fullName']?.toString() ??
            pool['name']?.toString() ??
            'Kolam Renang';
        _loadPromos(poolId: pId);
        final pGambar = pool['image']?.toString() ?? '';
        TiketPage.globalSelectedPoolId = pId;
        TiketPage.globalSelectedPoolName = pName;
        widget.onPoolChanged?.call(index, pId, pName, pGambar);
        _loadFasilitas(pId);
      },
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 200),
        curve: Curves.easeOutCubic,
        width: 120,
        margin: const EdgeInsets.only(right: 12),
        decoration: BoxDecoration(
          color: selected ? const Color(0xff123C73) : context.cardBg,
          borderRadius: BorderRadius.circular(17),
          border: Border.all(
            color: selected ? const Color(0xFF378ADD) : Colors.transparent,
            width: 2,
          ),
          boxShadow: [
            BoxShadow(color: Colors.black.withOpacity(0.06), blurRadius: 9),
          ],
        ),
        child: Column(
          children: [
            const SizedBox(height: 8),
            ClipRRect(
              borderRadius: BorderRadius.circular(12),
              child: SizedBox(
                width: 104,
                height: 62,
                child: _buildImage(image, fit: BoxFit.cover),
              ),
            ),
            const SizedBox(height: 6),
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 7),
              child: Text(
                name,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                textAlign: TextAlign.center,
                style: TextStyle(
                  fontSize: 10,
                  fontWeight: FontWeight.w800,
                  color: selected ? Colors.white : context.textMain,
                ),
              ),
            ),
            const SizedBox(height: 2),
            Row(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                const Text(
                  '★',
                  style: TextStyle(color: Color(0xffFFD166), fontSize: 9),
                ),
                const SizedBox(width: 2),
                Text(
                  rating,
                  style: TextStyle(
                    color: selected ? Colors.white70 : Colors.grey,
                    fontSize: 8,
                  ),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }

  // ============================================================
  // SELECTED POOL
  // ============================================================
  Widget _buildSelectedPool(Map<String, dynamic> pool) {
    final String fullName = pool['fullName']?.toString() ?? 'Kolam Renang';
    final String sub = pool['sub']?.toString() ?? 'Wisata kolam renang';
    final String icon = pool['icon']?.toString() ?? '🏊';

    return Container(
      margin: const EdgeInsets.fromLTRB(20, 15, 20, 0),
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        gradient: const LinearGradient(
          colors: [Color(0xff0077A8), Color(0xff00B4D8)],
        ),
        borderRadius: BorderRadius.circular(18),
      ),
      child: Row(
        children: [
          Container(
            width: 45,
            height: 45,
            decoration: BoxDecoration(
              color: Colors.white.withOpacity(0.18),
              borderRadius: BorderRadius.circular(13),
            ),
            child: Center(
              child: Text(icon, style: const TextStyle(fontSize: 23)),
            ),
          ),
          const SizedBox(width: 11),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  fullName,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(
                    color: Colors.white,
                    fontSize: 13,
                    fontWeight: FontWeight.w800,
                  ),
                ),
                const SizedBox(height: 3),
                Text(
                  sub,
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    color: Colors.white.withOpacity(0.78),
                    fontSize: 9.5,
                  ),
                ),
              ],
            ),
          ),
          GestureDetector(
            onTap: () {
              setState(() {
                selectedPool = 0;
              });
              _loadPromos();
              TiketPage.globalSelectedPoolId = '';
              TiketPage.globalSelectedPoolName = '';
              widget.onPoolChanged?.call(0, '', '', '');
              _loadFasilitas();
            },
            child: const Text(
              '← Semua',
              style: TextStyle(
                color: Colors.white,
                fontSize: 10,
                fontWeight: FontWeight.w800,
              ),
            ),
          ),
        ],
      ),
    );
  }

  // ============================================================
  // MENU CEPAT
  // ============================================================
  Widget _buildQuickMenu() {
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 20),
      child: Row(
        children: [
          Expanded(
            child: _quickMenu(
              Icons.add_shopping_cart_rounded,
              'Beli Tiket',
              const Color(0xFF00B4D8),
              () async {
                if (!await _ensureLoggedIn()) return;

                if (selectedPool == 0 || selectedPool > pools.length) {
                  ScaffoldMessenger.of(context).showSnackBar(
                    const SnackBar(
                      content: Text(
                        'Silakan pilih wisata kolam renang terlebih dahulu.',
                      ),
                      behavior: SnackBarBehavior.floating,
                      duration: Duration(seconds: 2),
                    ),
                  );
                  return;
                }

                final p = pools[selectedPool - 1];
                final pId = p['pool_id']?.toString() ?? '';
                final pName =
                    p['fullName']?.toString() ?? p['name']?.toString() ?? '';
                if (pId.isEmpty || pName.isEmpty) {
                  ScaffoldMessenger.of(context).showSnackBar(
                    const SnackBar(
                      content: Text(
                        'Data wisata kolam renang belum tersedia. Silakan pilih kolam lain.',
                      ),
                      behavior: SnackBarBehavior.floating,
                      duration: Duration(seconds: 2),
                    ),
                  );
                  return;
                }

                Navigator.push(
                  context,
                  MaterialPageRoute(
                    builder: (_) =>
                        TiketPage(poolId: pId, poolName: pName, initialTab: 0),
                  ),
                );
              },
            ),
          ),
          const SizedBox(width: 8),
          Expanded(
            child: _quickMenu(
              Icons.confirmation_number_rounded,
              'Tiket Saya',
              const Color(0xFFFFB703),
              () async {
                if (!await _ensureLoggedIn()) return;

                Navigator.push(
                  context,
                  MaterialPageRoute(
                    builder: (_) => const TiketPage(initialTab: 1),
                  ),
                );
              },
            ),
          ),
          const SizedBox(width: 8),
          Expanded(
            child: _quickMenu(
              Icons.local_offer_rounded,
              'Promo',
              const Color(0xFFEF476F),
              _openPromoPage,
            ),
          ),
          const SizedBox(width: 8),
          Expanded(
            child: _quickMenu(
              Icons.star_rounded,
              'Ulasan',
              const Color(0xFF7B61FF),
              () {
                if (selectedPool == 0) {
                  ScaffoldMessenger.of(context).showSnackBar(
                    const SnackBar(
                      content: Text(
                        'Silakan pilih kolam renang terlebih dahulu.',
                      ),
                      behavior: SnackBarBehavior.floating,
                      duration: Duration(seconds: 2),
                    ),
                  );
                  return;
                }
                final Map<String, dynamic> pool = pools[selectedPool - 1];
                final String namaKolam =
                    pool['fullName']?.toString() ??
                    pool['name']?.toString() ??
                    'Kolam Renang';
                final String gambarKolam = pool['image']?.toString() ?? '';
                Navigator.push(
                  context,
                  MaterialPageRoute(
                    builder: (_) => ReviewPage(
                      poolId: pool['pool_id']?.toString() ?? '',
                      namaKolam: namaKolam,
                      gambarKolam: gambarKolam,
                    ),
                  ),
                );
              },
            ),
          ),
        ],
      ),
    );
  }

  Widget _quickMenu(
    IconData icon,
    String title,
    Color color,
    VoidCallback onTap,
  ) {
    return GestureDetector(
      onTap: onTap,
      child: Container(
        height: 82,
        decoration: BoxDecoration(
          color: context.cardBg,
          borderRadius: BorderRadius.circular(16),
          boxShadow: [
            BoxShadow(color: Colors.black.withOpacity(0.05), blurRadius: 9),
          ],
        ),
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Container(
              width: 40,
              height: 40,
              decoration: BoxDecoration(
                color: color.withOpacity(0.12),
                borderRadius: BorderRadius.circular(12),
              ),
              child: Icon(icon, color: color, size: 22),
            ),
            const SizedBox(height: 5),
            Text(
              title,
              style: const TextStyle(
                fontSize: 9.5,
                fontWeight: FontWeight.w700,
              ),
            ),
          ],
        ),
      ),
    );
  }

  // ============================================================
  // PROMO
  // ============================================================
  Widget _buildPromoSection() {
    // Promo dari API (diisi admin lewat website)
    final List<Map<String, dynamic>> promos = _promos;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        _buildTitle(
          'Promo Terbaru',
          Icons.local_offer_rounded,
          const Color(0xffD4960A),
          action: 'Lihat Semua',
          onAction: _openPromoPage,
        ),
        const SizedBox(height: 12),
        if (promos.isEmpty)
          Container(
            width: double.infinity,
            margin: const EdgeInsets.symmetric(horizontal: 20),
            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 22),
            decoration: BoxDecoration(
              color: context.cardBg,
              borderRadius: BorderRadius.circular(18),
              boxShadow: [
                BoxShadow(color: Colors.black.withOpacity(0.05), blurRadius: 9),
              ],
            ),
            child: const Row(
              children: [
                Icon(Icons.local_offer_outlined, color: Colors.grey, size: 22),
                SizedBox(width: 10),
                Expanded(
                  child: Text(
                    'Belum ada promo aktif saat ini.',
                    style: TextStyle(color: Colors.grey, fontSize: 12),
                  ),
                ),
              ],
            ),
          )
        else
          SizedBox(
            height: 125,
            child: ListView.separated(
              padding: const EdgeInsets.symmetric(horizontal: 20),
              scrollDirection: Axis.horizontal,
              itemCount: promos.length,
              separatorBuilder: (_, __) => const SizedBox(width: 10),
              itemBuilder: (context, index) {
                final promo = promos[index];
                final String title = promo['title']?.toString() ?? 'Promo';
                final String place = promo['place']?.toString() ?? '';
                final String discount = promo['discount']?.toString() ?? '';
                final Color color1 = promo['color1'] is Color
                    ? promo['color1'] as Color
                    : const Color(0xff0077A8);
                final Color color2 = promo['color2'] is Color
                    ? promo['color2'] as Color
                    : const Color(0xff00B4D8);

                return GestureDetector(
                  onTap: () => _openPromoPage(
                    requestedPoolId: promo['pool_id']?.toString(),
                  ),
                  child: Container(
                    width: 250,
                    padding: const EdgeInsets.all(15),
                    decoration: BoxDecoration(
                      gradient: LinearGradient(colors: [color1, color2]),
                      borderRadius: BorderRadius.circular(18),
                    ),
                    child: Stack(
                      children: [
                        Column(
                          mainAxisAlignment: MainAxisAlignment.end,
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              title,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: const TextStyle(
                                color: Colors.white,
                                fontSize: 14,
                                fontWeight: FontWeight.w900,
                              ),
                            ),
                            const SizedBox(height: 4),
                            Text(
                              place,
                              maxLines: 2,
                              overflow: TextOverflow.ellipsis,
                              style: TextStyle(
                                color: Colors.white.withOpacity(0.78),
                                fontSize: 9,
                              ),
                            ),
                          ],
                        ),
                        Positioned(
                          top: 0,
                          right: 0,
                          child: Container(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 9,
                              vertical: 5,
                            ),
                            decoration: BoxDecoration(
                              color: const Color(0xffFFD166),
                              borderRadius: BorderRadius.circular(20),
                            ),
                            child: Text(
                              discount,
                              style: const TextStyle(
                                color: Color(0xff5A3A00),
                                fontSize: 9,
                                fontWeight: FontWeight.w900,
                              ),
                            ),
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
    );
  }

  // ============================================================
  // KOLAM TERPOPULER — peringkat sementara dari dummy tiket terjual
  // ============================================================
  Widget _buildPopularPoolsSection() {
    final popularPools = pools.toList()
      ..sort(
        (a, b) => ((b['dummyTicketsSold'] as num?) ?? 0).compareTo(
          (a['dummyTicketsSold'] as num?) ?? 0,
        ),
      );

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        _buildTitle(
          'Kolam Terpopuler',
          Icons.local_fire_department_rounded,
          const Color(0xffEF476F),
        ),
        const SizedBox(height: 5),
        const Padding(
          padding: EdgeInsets.symmetric(horizontal: 20),
          child: Text(
            'Peringkat sementara berdasarkan data dummy tiket terjual',
            style: TextStyle(color: Colors.grey, fontSize: 11),
          ),
        ),
        const SizedBox(height: 12),
        SizedBox(
          height: 214,
          child: ListView.separated(
            padding: const EdgeInsets.symmetric(horizontal: 20),
            scrollDirection: Axis.horizontal,
            itemCount: popularPools.length,
            separatorBuilder: (_, __) => const SizedBox(width: 12),
            itemBuilder: (context, index) {
              final pool = popularPools[index];
              final poolIndex = pools.indexOf(pool) + 1;
              final name = pool['name']?.toString() ?? 'Kolam Renang';
              final image = pool['image']?.toString() ?? '';
              final rating = pool['rating']?.toString() ?? '-';
              final String? price = _hargaMulaiDari(pool);
              final ticketsSold = ((pool['dummyTicketsSold'] as num?) ?? 0)
                  .toInt();

              return GestureDetector(
                onTap: () {
                  HapticFeedback.selectionClick();
                  setState(() => selectedPool = poolIndex);

                  final poolId =
                      pool['pool_id']?.toString() ?? 'pool_id_0$poolIndex';
                  final fullName = pool['fullName']?.toString() ?? name;
                  final poolImage = pool['image']?.toString() ?? '';
                  _loadPromos(poolId: poolId);
                  TiketPage.globalSelectedPoolId = poolId;
                  TiketPage.globalSelectedPoolName = fullName;
                  widget.onPoolChanged?.call(
                    poolIndex,
                    poolId,
                    fullName,
                    poolImage,
                  );
                  _loadFasilitas(poolId);
                },
                child: Container(
                  width: 210,
                  decoration: BoxDecoration(
                    color: context.cardBg,
                    borderRadius: BorderRadius.circular(18),
                    boxShadow: [
                      BoxShadow(
                        color: Colors.black.withOpacity(0.06),
                        blurRadius: 9,
                        offset: const Offset(0, 3),
                      ),
                    ],
                  ),
                  clipBehavior: Clip.antiAlias,
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Stack(
                        children: [
                          SizedBox(
                            width: double.infinity,
                            height: 112,
                            child: _buildImage(image, fit: BoxFit.cover),
                          ),
                          Positioned(
                            top: 8,
                            left: 8,
                            child: Container(
                              padding: const EdgeInsets.symmetric(
                                horizontal: 8,
                                vertical: 4,
                              ),
                              decoration: BoxDecoration(
                                color: const Color(0xffEF476F),
                                borderRadius: BorderRadius.circular(20),
                              ),
                              child: Text(
                                index == 0 ? 'Terlaris' : 'No. ${index + 1}',
                                style: const TextStyle(
                                  color: Colors.white,
                                  fontSize: 9,
                                  fontWeight: FontWeight.w800,
                                ),
                              ),
                            ),
                          ),
                        ],
                      ),
                      Padding(
                        padding: const EdgeInsets.all(11),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              name,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: TextStyle(
                                color: context.textMain,
                                fontSize: 12,
                                fontWeight: FontWeight.w800,
                              ),
                            ),
                            const SizedBox(height: 5),
                            Row(
                              children: [
                                const Icon(
                                  Icons.star_rounded,
                                  size: 15,
                                  color: Color(0xffFFB703),
                                ),
                                const SizedBox(width: 3),
                                Text(
                                  rating,
                                  style: const TextStyle(
                                    fontSize: 10,
                                    fontWeight: FontWeight.w700,
                                  ),
                                ),
                                const Spacer(),
                                Text(
                                  '$ticketsSold tiket terjual',
                                  style: TextStyle(
                                    color: Colors.grey.shade600,
                                    fontSize: 8.5,
                                  ),
                                ),
                              ],
                            ),
                            const SizedBox(height: 5),
                            Text(
                              price == null
                                  ? 'Harga belum tersedia'
                                  : 'Mulai dari $price',
                              style: const TextStyle(
                                color: Color(0xff0077A8),
                                fontSize: 10,
                                fontWeight: FontWeight.w800,
                              ),
                            ),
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
    );
  }

  // ============================================================
  // HARGA TIKET
  // ============================================================
  Widget _buildPriceSection(Map<String, dynamic> pool) {
    final String weekdayAdult = _hargaPool(pool, 'weekday');
    final String weekdayChild = _hargaPool(pool, 'weekday', kategori: 'anak');
    final String weekendAdult = _hargaPool(pool, 'weekend');
    final String weekendChild = _hargaPool(pool, 'weekend', kategori: 'anak');
    final String childLabel = _labelKategoriAnak(pool);
    final String name = pool['fullName']?.toString() ?? 'Kolam Renang';
    final String poolId = pool['pool_id']?.toString() ?? '';

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        _buildTitle(
          'Harga Tiket',
          Icons.payments_rounded,
          const Color(0xffD4960A),
          action: 'Beli Tiket',
          onAction: () {
            if (poolId.isEmpty) {
              ScaffoldMessenger.of(context).showSnackBar(
                const SnackBar(
                  content: Text(
                    'Data wisata kolam renang belum tersedia untuk pemesanan tiket.',
                  ),
                  behavior: SnackBarBehavior.floating,
                ),
              );
              return;
            }
            Navigator.push(
              context,
              MaterialPageRoute(
                builder: (_) => TiketPage(poolId: poolId, poolName: name),
              ),
            );
          },
        ),
        const SizedBox(height: 12),
        Container(
          margin: const EdgeInsets.symmetric(horizontal: 20),
          padding: const EdgeInsets.all(15),
          decoration: BoxDecoration(
            gradient: const LinearGradient(
              colors: [Color(0xff086B91), Color(0xff073951)],
              begin: Alignment.topLeft,
              end: Alignment.bottomRight,
            ),
            borderRadius: BorderRadius.circular(22),
            boxShadow: [
              BoxShadow(
                color: const Color(0xff073951).withOpacity(.18),
                blurRadius: 18,
                offset: const Offset(0, 8),
              ),
            ],
          ),
          child: Column(
            children: [
              Row(
                children: [
                  Container(
                    width: 34,
                    height: 34,
                    decoration: BoxDecoration(
                      color: Colors.white.withOpacity(.14),
                      borderRadius: BorderRadius.circular(10),
                    ),
                    child: const Icon(
                      Icons.confirmation_number_outlined,
                      color: Colors.white,
                      size: 18,
                    ),
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          name,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: const TextStyle(
                            color: Colors.white,
                            fontSize: 12,
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                        const SizedBox(height: 2),
                        Text(
                          'Tarif berdasarkan hari kunjungan',
                          style: TextStyle(
                            color: Colors.white.withOpacity(.7),
                            fontSize: 9,
                          ),
                        ),
                      ],
                    ),
                  ),
                  Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 9,
                      vertical: 6,
                    ),
                    decoration: BoxDecoration(
                      color: Colors.white.withOpacity(.12),
                      borderRadius: BorderRadius.circular(20),
                      border: Border.all(color: Colors.white24),
                    ),
                    child: const Text(
                      'TIKET MASUK',
                      style: TextStyle(
                        color: Colors.white,
                        fontSize: 8,
                        fontWeight: FontWeight.w700,
                        letterSpacing: .5,
                      ),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 14),
              Row(
                children: [
                  Expanded(
                    child: _buildPriceTile(
                      title: 'Weekday',
                      adultPrice: weekdayAdult,
                      days: 'Senin – Jumat',
                      icon: Icons.wb_sunny_outlined,
                    ),
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: _buildPriceTile(
                      title: 'Weekend',
                      adultPrice: weekendAdult,
                      days: 'Sabtu – Minggu',
                      icon: Icons.weekend_outlined,
                      highlighted: true,
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 10),
              _buildChildPriceCard(
                label: childLabel,
                weekdayPrice: weekdayChild,
                weekendPrice: weekendChild,
              ),
            ],
          ),
        ),
      ],
    );
  }

  Widget _buildPriceTile({
    required String title,
    required String adultPrice,
    required String days,
    required IconData icon,
    bool highlighted = false,
  }) {
    final Color accent = highlighted ? const Color(0xffFFD166) : Colors.white;

    return Container(
      padding: const EdgeInsets.fromLTRB(12, 12, 10, 11),
      decoration: BoxDecoration(
        color: Colors.white.withOpacity(highlighted ? .16 : .08),
        borderRadius: BorderRadius.circular(16),
        border: Border.all(
          color: highlighted
              ? const Color(0xffFFD166).withOpacity(.45)
              : Colors.white.withOpacity(.12),
        ),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Icon(icon, size: 16, color: accent),
              const SizedBox(width: 6),
              Text(
                title,
                style: TextStyle(
                  color: Colors.white.withOpacity(.9),
                  fontSize: 11,
                  fontWeight: FontWeight.w700,
                ),
              ),
            ],
          ),
          const SizedBox(height: 10),
          const Text(
            'Dewasa',
            style: TextStyle(
              color: Colors.white70,
              fontSize: 9,
              fontWeight: FontWeight.w700,
            ),
          ),
          const SizedBox(height: 2),
          FittedBox(
            fit: BoxFit.scaleDown,
            alignment: Alignment.centerLeft,
            child: Text(
              adultPrice,
              style: TextStyle(
                color: accent,
                fontSize: 23,
                height: 1.05,
                fontWeight: FontWeight.w900,
                letterSpacing: -.5,
              ),
            ),
          ),
          const SizedBox(height: 5),
          Text(
            days,
            style: TextStyle(color: Colors.white.withOpacity(.72), fontSize: 9),
          ),
        ],
      ),
    );
  }

  Widget _buildChildPriceCard({
    required String label,
    required String weekdayPrice,
    required String weekendPrice,
  }) {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: Colors.white.withOpacity(.08),
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: const Color(0xffFFD166).withOpacity(.22)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Container(
                width: 30,
                height: 30,
                decoration: BoxDecoration(
                  color: const Color(0xffFFD166).withOpacity(.16),
                  borderRadius: BorderRadius.circular(9),
                ),
                child: const Icon(
                  Icons.child_care_rounded,
                  size: 17,
                  color: Color(0xffFFD166),
                ),
              ),
              const SizedBox(width: 9),
              Expanded(
                child: Text(
                  label,
                  style: const TextStyle(
                    color: Colors.white,
                    fontSize: 12,
                    fontWeight: FontWeight.w800,
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 11),
          Row(
            children: [
              Expanded(
                child: _buildChildPriceDay(
                  title: 'Weekday',
                  price: weekdayPrice,
                  days: 'Senin – Jumat',
                  icon: Icons.wb_sunny_outlined,
                ),
              ),
              const SizedBox(width: 9),
              Expanded(
                child: _buildChildPriceDay(
                  title: 'Weekend',
                  price: weekendPrice,
                  days: 'Sabtu – Minggu',
                  icon: Icons.weekend_outlined,
                  highlighted: true,
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }

  Widget _buildChildPriceDay({
    required String title,
    required String price,
    required String days,
    required IconData icon,
    bool highlighted = false,
  }) {
    final Color accent = highlighted ? const Color(0xffFFD166) : Colors.white;

    return Container(
      width: double.infinity,
      padding: const EdgeInsets.fromLTRB(9, 9, 9, 8),
      decoration: BoxDecoration(
        color: Colors.white.withOpacity(highlighted ? .12 : .06),
        borderRadius: BorderRadius.circular(12),
        border: Border.all(
          color: highlighted
              ? const Color(0xffFFD166).withOpacity(.32)
              : Colors.white.withOpacity(.1),
        ),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Icon(icon, size: 13, color: accent),
              const SizedBox(width: 5),
              Text(
                title,
                style: TextStyle(
                  color: Colors.white.withOpacity(.9),
                  fontSize: 10,
                  fontWeight: FontWeight.w700,
                ),
              ),
            ],
          ),
          const SizedBox(height: 7),
          FittedBox(
            fit: BoxFit.scaleDown,
            alignment: Alignment.centerLeft,
            child: Text(
              price,
              style: TextStyle(
                color: accent,
                fontSize: 19,
                fontWeight: FontWeight.w900,
                letterSpacing: -.3,
              ),
            ),
          ),
          const SizedBox(height: 2),
          Text(
            days,
            style: TextStyle(color: Colors.white.withOpacity(.68), fontSize: 9),
          ),
        ],
      ),
    );
  }

  // ============================================================
  // Wahana & fasilitas ditampilkan berdasarkan data dari API.
  // ============================================================
  Widget _buildWahanaFasilitasSection() {
    final List<Map<String, dynamic>> facilities = _fasilitas;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        _buildTitle(
          'Wahana & Fasilitas',
          Icons.pool_rounded,
          const Color(0xff00A4C6),
        ),
        const SizedBox(height: 6),
        Padding(
          padding: const EdgeInsets.only(left: 20, right: 12),
          child: Row(
            children: [
              const Expanded(
                child: Text(
                  'Geser untuk melihat semua · ketuk kolam atau fasilitas untuk detail',
                  style: TextStyle(color: Colors.grey, fontSize: 11),
                ),
              ),
              SizedBox(
                width: 34,
                height: 30,
                child: IconButton(
                  tooltip: 'Muat ulang fasilitas',
                  padding: EdgeInsets.zero,
                  visualDensity: VisualDensity.compact,
                  icon: const Icon(Icons.refresh_rounded, size: 18),
                  onPressed: _isLoadingFasilitas
                      ? null
                      : () {
                          _loadFasilitas(_selectedFasilitasPoolId());
                        },
                ),
              ),
            ],
          ),
        ),
        if (_fasilitasStatusMessage != null)
          Padding(
            padding: const EdgeInsets.fromLTRB(20, 2, 20, 0),
            child: Row(
              children: [
                Icon(
                  _fasilitasFromCache
                      ? Icons.storage_rounded
                      : Icons.info_outline_rounded,
                  size: 12,
                  color: Colors.grey,
                ),
                const SizedBox(width: 4),
                Expanded(
                  child: Text(
                    _fasilitasStatusMessage!,
                    style: const TextStyle(color: Colors.grey, fontSize: 10),
                  ),
                ),
              ],
            ),
          ),
        const SizedBox(height: 12),
        SizedBox(
          height: 175,
          child: _isLoadingFasilitas
              ? const Center(child: CircularProgressIndicator())
              : _fasilitasError != null
              ? Center(
                  child: Text(
                    _fasilitasError!,
                    style: const TextStyle(color: Colors.grey, fontSize: 12),
                    textAlign: TextAlign.center,
                  ),
                )
              : facilities.isEmpty
              ? const Center(
                  child: Text(
                    'Belum ada wahana atau fasilitas untuk kolam ini.',
                    style: TextStyle(color: Colors.grey, fontSize: 12),
                    textAlign: TextAlign.center,
                  ),
                )
              : ListView.separated(
                  padding: const EdgeInsets.symmetric(horizontal: 20),
                  scrollDirection: Axis.horizontal,
                  itemCount: facilities.length,
                  separatorBuilder: (_, __) => const SizedBox(width: 10),
                  itemBuilder: (context, index) =>
                      _facilityCard(facilities[index]),
                ),
        ),
      ],
    );
  }

  Widget _facilityCard(Map<String, dynamic> item) {
    final String name = item['name']?.toString() ?? 'Fasilitas';
    final String desc = item['desc']?.toString() ?? '';
    final String image = item['image']?.toString() ?? '';
    final String kedalaman = item['kedalaman']?.toString() ?? '';
    final String usia = item['usia']?.toString() ?? '';
    final String jenis = item['jenis']?.toString().trim().toLowerCase() ?? '';
    final bool isKolam = jenis.isNotEmpty
        ? jenis == 'kolam'
        : name.toLowerCase().contains('kolam');
    final String jenisLabel = jenis.isEmpty
        ? (isKolam ? 'Kolam' : 'Fasilitas')
        : '${jenis[0].toUpperCase()}${jenis.substring(1)}';
    final String detail1 = kedalaman.isNotEmpty
        ? 'Kedalaman: $kedalaman'
        : 'Jenis: $jenisLabel';
    final String detail2 = usia.isNotEmpty
        ? 'Usia: $usia'
        : (kedalaman.isNotEmpty ? 'Jenis: $jenisLabel' : '');
    final Color color = isKolam
        ? const Color(0xff00B4D8)
        : const Color(0xff06D6A0);

    Widget placeholder() => Container(
      width: double.infinity,
      height: 96,
      color: color.withOpacity(0.12),
      child: Center(
        child: Icon(
          isKolam ? Icons.pool_rounded : Icons.deck_rounded,
          color: color,
          size: 44,
        ),
      ),
    );

    final Widget card = Container(
      width: 155,
      decoration: BoxDecoration(
        color: context.cardBg,
        borderRadius: BorderRadius.circular(17),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withOpacity(0.07),
            blurRadius: 10,
            offset: const Offset(0, 3),
          ),
        ],
      ),
      clipBehavior: Clip.antiAlias,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Stack(
            children: [
              if (image.isNotEmpty)
                FasilitasCachedImage(
                  imageUrl: image,
                  cacheKey: item['imageCacheKey']?.toString(),
                  width: double.infinity,
                  height: 96,
                  fit: BoxFit.cover,
                  placeholderBuilder: (_) => placeholder(),
                )
              else
                placeholder(),
              Positioned(
                bottom: 6,
                right: 6,
                child: Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 7,
                    vertical: 3,
                  ),
                  decoration: BoxDecoration(
                    color: color.withOpacity(0.9),
                    borderRadius: BorderRadius.circular(20),
                  ),
                  child: Text(
                    'Detail',
                    style: const TextStyle(
                      color: Colors.white,
                      fontSize: 8,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                ),
              ),
            ],
          ),
          Padding(
            padding: const EdgeInsets.all(10),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  name,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    fontSize: 11,
                    fontWeight: FontWeight.w900,
                    color: context.textMain,
                  ),
                ),
                const SizedBox(height: 3),
                Text(
                  desc,
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(color: Colors.grey, fontSize: 8.5),
                ),
              ],
            ),
          ),
        ],
      ),
    );

    return GestureDetector(
      onTap: () => _showWahanaDetail({
        'name': name,
        'desc': desc,
        'image': image,
        'imageCacheKey': item['imageCacheKey']?.toString() ?? '',
        'emoji': '🏊',
        'detail1': detail1,
        'detail2': detail2,
      }),
      child: card,
    );
  }

  // ============================================================
  // JAM OPERASIONAL — Tanpa tombol Lokasi
  // ============================================================
  Widget _buildOperationalSection(Map<String, dynamic> pool) {
    final hours = OperatingHours.dailyHours;
    final openingTime = OperatingHours.formatWibTime(hours.openMinuteUtc);
    final closingTime = OperatingHours.formatWibTime(hours.closeMinuteUtc);
    final sedangBuka = _operatingHours.isOpen(_operationalNowUtc);
    final nextOpen = sedangBuka
        ? null
        : _operatingHours.nextOpenTime(_operationalNowUtc);
    final nextOpenTime = nextOpen == null
        ? openingTime
        : OperatingHours.formatWibTime(nextOpen.hour * 60 + nextOpen.minute);
    final todayUtc = DateTime.utc(
      _operationalNowUtc.year,
      _operationalNowUtc.month,
      _operationalNowUtc.day,
    );
    final opensTomorrow =
        nextOpen != null &&
        DateTime.utc(
          nextOpen.year,
          nextOpen.month,
          nextOpen.day,
        ).isAfter(todayUtc);

    final Color warna = sedangBuka
        ? const Color(0xff06A87E)
        : const Color(0xffEF476F);
    final statusTeks = sedangBuka ? 'Sedang Buka' : 'Tutup';
    final displayedHours = '$openingTime – $closingTime WIB';
    final catatan = sedangBuka
        ? 'Buka setiap hari · tutup pukul $closingTime WIB'
        : 'Buka kembali pukul $nextOpenTime WIB'
              '${opensTomorrow ? ' · besok' : ''}';

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        _buildTitle(
          'Jam Operasional',
          Icons.schedule_rounded,
          const Color(0xff0097A7),
        ),
        const SizedBox(height: 12),
        Container(
          margin: const EdgeInsets.symmetric(horizontal: 20),
          padding: const EdgeInsets.all(15),
          decoration: BoxDecoration(
            color: context.cardBg,
            borderRadius: BorderRadius.circular(18),
            boxShadow: [
              BoxShadow(color: Colors.black.withOpacity(0.05), blurRadius: 9),
            ],
          ),
          child: Row(
            children: [
              Container(
                width: 46,
                height: 46,
                decoration: BoxDecoration(
                  color: warna.withOpacity(0.12),
                  borderRadius: BorderRadius.circular(13),
                ),
                child: Icon(
                  sedangBuka
                      ? Icons.check_circle_rounded
                      : Icons.cancel_rounded,
                  color: warna,
                  size: 25,
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      statusTeks,
                      style: TextStyle(
                        color: warna,
                        fontSize: 10,
                        fontWeight: FontWeight.w800,
                      ),
                    ),
                    const SizedBox(height: 3),
                    Text(
                      displayedHours,
                      style: const TextStyle(
                        fontSize: 17,
                        fontWeight: FontWeight.w900,
                      ),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      catatan,
                      style: const TextStyle(color: Colors.grey, fontSize: 9),
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ],
    );
  }

  // ============================================================
  // LOKASI & PETA — Map Preview & Tombol "Buka Maps"
  // ============================================================
  Widget _buildLocationSection(Map<String, dynamic> pool) {
    final String poolName = pool['name']?.toString() ?? 'Kolam Renang';
    final String fullName = pool['fullName']?.toString() ?? poolName;
    final String location = pool['location']?.toString() ?? 'Kabupaten Jember';
    final String mapsUrl = pool['mapsUrl']?.toString() ?? '';
    final String rating = pool['rating']?.toString() ?? '4.8';

    final double lat = pool['lat'] is num
        ? (pool['lat'] as num).toDouble()
        : (double.tryParse(pool['lat']?.toString() ?? '') ?? -8.1662879);
    final double lng = pool['lng'] is num
        ? (pool['lng'] as num).toDouble()
        : (double.tryParse(pool['lng']?.toString() ?? '') ?? 113.7281353);

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        _buildTitle(
          'Lokasi & Peta',
          Icons.location_on_rounded,
          const Color(0xffEF476F),
        ),
        const SizedBox(height: 12),
        PoolMapPreview(
          latitude: lat,
          longitude: lng,
          poolName: poolName,
          fullName: fullName,
          address: location,
          mapsUrl: mapsUrl,
          rating: rating,
          onOpenMaps: () => _openMaps(mapsUrl, fullName),
        ),
      ],
    );
  }

  // ============================================================
  // RATING
  // ============================================================
  Widget _buildRatingSection(Map<String, dynamic> pool) {
    final String rating = pool['rating']?.toString() ?? '0.0';
    final String ratingCount = pool['ratingCount']?.toString() ?? '0 ulasan';
    final double numericRating = double.tryParse(rating) ?? 0;

    double bar5 = 0.8;
    if (pool['bar5'] is num) {
      bar5 = (pool['bar5'] as num).toDouble();
    }
    bar5 = bar5.clamp(0.0, 1.0);

    final String namaKolam =
        pool['fullName']?.toString() ??
        pool['name']?.toString() ??
        'Kolam Renang';
    final String gambarKolam = pool['image']?.toString() ?? '';

    void openReviewPage() {
      if (selectedPool == 0) return;

      Navigator.push(
        context,
        MaterialPageRoute(
          builder: (_) => ReviewPage(
            poolId: pool['pool_id']?.toString() ?? '',
            namaKolam: namaKolam,
            gambarKolam: gambarKolam,
          ),
        ),
      );
    }

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Container(
          margin: const EdgeInsets.symmetric(horizontal: 20),
          padding: const EdgeInsets.fromLTRB(16, 14, 16, 16),
          decoration: BoxDecoration(
            color: context.cardBg,
            borderRadius: BorderRadius.circular(18),
            boxShadow: [
              BoxShadow(color: Colors.black.withOpacity(0.05), blurRadius: 9),
            ],
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  const Expanded(
                    child: Text(
                      'Rating Pengunjung',
                      style: TextStyle(
                        fontSize: 14,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                  ),
                  TextButton.icon(
                    onPressed: openReviewPage,
                    icon: const Icon(Icons.edit_outlined, size: 14),
                    label: const Text(
                      'Beri Review',
                      style: TextStyle(fontSize: 11),
                    ),
                    style: TextButton.styleFrom(
                      foregroundColor: const Color(0xffD4960A),
                      padding: const EdgeInsets.symmetric(horizontal: 6),
                      minimumSize: const Size(0, 30),
                      tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                      visualDensity: VisualDensity.compact,
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 10),
              Row(
                children: [
                  SizedBox(
                    width: 100,
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          rating,
                          style: const TextStyle(
                            fontSize: 37,
                            height: 1,
                            fontWeight: FontWeight.w800,
                          ),
                        ),
                        const SizedBox(height: 5),
                        Row(
                          children: List.generate(5, (index) {
                            return Icon(
                              Icons.star_rounded,
                              size: 15,
                              color: index < numericRating.round()
                                  ? const Color(0xffF5AA24)
                                  : const Color(0xffD8DADD),
                            );
                          }),
                        ),
                        const SizedBox(height: 4),
                        Text(
                          ratingCount,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: const TextStyle(
                            color: Color(0xff82909B),
                            fontSize: 10,
                          ),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Column(
                      children: [
                        _ratingBar('5', bar5),
                        _ratingBar('4', 0.15),
                        _ratingBar('3', 0.04),
                        _ratingBar('2', 0.01),
                        _ratingBar('1', 0.00),
                      ],
                    ),
                  ),
                ],
              ),
            ],
          ),
        ),
      ],
    );
  }

  // ============================================================
  // RATING BAR
  // ============================================================
  Widget _ratingBar(String number, double value) {
    final double safeValue = value.clamp(0.0, 1.0);
    final Color ratingColor = switch (number) {
      '5' => const Color(0xff267443),
      '4' => const Color(0xff35B65C),
      '3' => const Color(0xffF4C542),
      '2' => const Color(0xffF4975B),
      _ => const Color(0xffEF476F),
    };

    return Padding(
      padding: const EdgeInsets.only(bottom: 7),
      child: Row(
        children: [
          SizedBox(
            width: 10,
            child: Text(
              number,
              style: const TextStyle(color: Color(0xff62717D), fontSize: 9),
            ),
          ),
          const SizedBox(width: 5),
          Expanded(
            child: ClipRRect(
              borderRadius: BorderRadius.circular(5),
              child: LinearProgressIndicator(
                value: safeValue,
                minHeight: 6,
                backgroundColor: const Color(0xffE6E9EB),
                valueColor: AlwaysStoppedAnimation<Color>(ratingColor),
              ),
            ),
          ),
          const SizedBox(width: 6),
          SizedBox(
            width: 28,
            child: Text(
              '${(safeValue * 100).round()}%',
              textAlign: TextAlign.right,
              style: const TextStyle(color: Color(0xff62717D), fontSize: 8),
            ),
          ),
        ],
      ),
    );
  }

  // ============================================================
  // TITLE
  // ============================================================
  Widget _buildTitle(
    String title,
    IconData icon,
    Color color, {
    String? action,
    VoidCallback? onAction,
  }) {
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 20),
      child: Row(
        children: [
          Icon(icon, size: 18, color: color),
          const SizedBox(width: 5),
          Expanded(
            child: Text(
              title,
              style: TextStyle(
                fontSize: 17,
                fontWeight: FontWeight.w900,
                color: context.textMain,
              ),
            ),
          ),
          if (action != null)
            GestureDetector(
              onTap: onAction,
              child: Text(
                action,
                style: const TextStyle(
                  color: Color(0xff00A4C6),
                  fontSize: 10,
                  fontWeight: FontWeight.w800,
                ),
              ),
            ),
        ],
      ),
    );
  }
}
