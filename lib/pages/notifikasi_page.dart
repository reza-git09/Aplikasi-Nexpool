import 'dart:async';

import 'package:flutter/material.dart';

import '../services/auth_service.dart';
import '../services/notifikasi_service.dart';
import '../theme/app_theme.dart';
import 'login_page.dart';
import 'promo_page.dart';
import 'review_page.dart';
import 'tiket_page.dart';

class NotifikasiPage extends StatefulWidget {
  const NotifikasiPage({super.key});

  @override
  State<NotifikasiPage> createState() => _NotifikasiPageState();
}

class _NotifikasiPageState extends State<NotifikasiPage> {
  static const List<String> _groupOrder = [
    'Hari Ini',
    'Kemarin',
    'Minggu Ini',
    'Lebih Lama',
  ];
  static const List<String> _months = [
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
  static const List<String> _weekdays = [
    'Senin',
    'Selasa',
    'Rabu',
    'Kamis',
    'Jumat',
    'Sabtu',
    'Minggu',
  ];

  final NotifikasiService _notifikasiService = NotifikasiService();
  final List<Map<String, dynamic>> _notifikasi = [];
  final Set<String> _readIds = {};

  Timer? _refreshTimer;
  bool _isLoading = true;
  bool _requestInProgress = false;
  bool _isLoggedIn = false;
  bool _needsLoginAgain = false;
  int _unreadCount = 0;
  String? _errorMessage;

  @override
  void initState() {
    super.initState();
    unawaited(_loadNotifikasi());
    _refreshTimer = Timer.periodic(
      const Duration(seconds: 20),
      (_) => unawaited(_loadNotifikasi(silent: true)),
    );
  }

  @override
  void dispose() {
    _refreshTimer?.cancel();
    super.dispose();
  }

  Future<void> _loadNotifikasi({bool silent = false}) async {
    if (_requestInProgress) {
      return;
    }

    _requestInProgress = true;
    if (mounted && !silent && _notifikasi.isEmpty) {
      setState(() {
        _isLoading = true;
      });
    }

    try {
      final notifications = await _notifikasiService.getNotifikasi();
      final readIds = await _notifikasiService.getIdDibaca();
      final unreadCount = await _notifikasiService.hitungJumlahBelumDibaca(
        notifications,
      );
      final isLoggedIn = await AuthService.isLoggedIn();
      final needsLoginAgain = await _notifikasiService.perluLoginUlang();

      notifications.sort(
        (first, second) => _createdAt(second).compareTo(_createdAt(first)),
      );

      if (!mounted) {
        return;
      }

      setState(() {
        _notifikasi
          ..clear()
          ..addAll(notifications);
        _readIds
          ..clear()
          ..addAll(readIds);
        _unreadCount = unreadCount;
        _isLoggedIn = isLoggedIn;
        _needsLoginAgain = needsLoginAgain;
        _errorMessage = null;
        _isLoading = false;
      });
    } catch (error) {
      if (!mounted) {
        return;
      }

      setState(() {
        _errorMessage = _pesanError(error);
        _isLoading = false;
      });
    } finally {
      _requestInProgress = false;
    }
  }

  String _pesanError(Object error) {
    final message = error.toString().replaceFirst('Exception: ', '').trim();
    return message.isEmpty
        ? 'Notifikasi belum dapat dimuat. Silakan coba lagi.'
        : message;
  }

  DateTime _createdAt(Map<String, dynamic> notification) {
    return DateTime.tryParse(notification['created_at']?.toString() ?? '')
            ?.toLocal() ??
        DateTime.fromMillisecondsSinceEpoch(0);
  }

  String _dateGroup(DateTime date) {
    final now = DateTime.now();
    final localDate = DateTime(date.year, date.month, date.day);
    final today = DateTime(now.year, now.month, now.day);
    final yesterday = today.subtract(const Duration(days: 1));
    final weekStart = today.subtract(Duration(days: today.weekday - 1));
    final nextWeekStart = weekStart.add(const Duration(days: 7));

    if (localDate == today) {
      return 'Hari Ini';
    }
    if (localDate == yesterday) {
      return 'Kemarin';
    }
    if (!localDate.isBefore(weekStart) && localDate.isBefore(nextWeekStart)) {
      return 'Minggu Ini';
    }
    return 'Lebih Lama';
  }

  String _relativeTime(DateTime date) {
    final now = DateTime.now();
    final difference = now.difference(date);
    final group = _dateGroup(date);
    final time =
        '${date.hour.toString().padLeft(2, '0')}.'
        '${date.minute.toString().padLeft(2, '0')}';

    if (difference.isNegative || difference.inMinutes == 0) {
      return 'Baru saja';
    }
    if (difference.inMinutes < 60) {
      return '${difference.inMinutes} menit lalu';
    }
    if (group == 'Hari Ini' && difference.inHours < 24) {
      return '${difference.inHours} jam lalu';
    }
    if (group == 'Kemarin') {
      return 'Kemarin $time';
    }
    if (group == 'Minggu Ini') {
      return '${_weekdays[date.weekday - 1]} $time';
    }
    return '${date.day} ${_months[date.month - 1]} ${date.year} $time';
  }

  _NotificationStyle _styleFor(String kind) {
    return switch (kind) {
      'reservasi_dibuat' => const _NotificationStyle(
        Icons.check_circle_rounded,
        Color(0xff06D6A0),
        Color(0xffE8FFF8),
      ),
      'pembayaran_berhasil' => const _NotificationStyle(
        Icons.payments_rounded,
        Color(0xff00B4D8),
        Color(0xffE5FAFE),
      ),
      'pembayaran_gagal' => const _NotificationStyle(
        Icons.error_outline_rounded,
        Color(0xffEF476F),
        Color(0xffffedf2),
      ),
      'promo_baru' => const _NotificationStyle(
        Icons.redeem_rounded,
        Color(0xffE65100),
        Color(0xfffff1e8),
      ),
      'ulasan_dibalas' => const _NotificationStyle(
        Icons.star_rounded,
        Color(0xffD4960A),
        Color(0xfffff8df),
      ),
      'reschedule_disetujui' => const _NotificationStyle(
        Icons.event_available_rounded,
        Color(0xff7B61FF),
        Color(0xffF0EDFF),
      ),
      'reschedule_ditolak' => const _NotificationStyle(
        Icons.event_busy_rounded,
        Color(0xffEF476F),
        Color(0xffffedf2),
      ),
      _ => const _NotificationStyle(
        Icons.notifications_rounded,
        Color(0xff00B4D8),
        Color(0xffE5FAFE),
      ),
    };
  }

  String? _actionLabel(String kind) {
    if (kind == 'promo_baru') {
      return 'Lihat Promo';
    }
    if (kind == 'ulasan_dibalas') {
      return 'Lihat Ulasan';
    }
    if (kind == 'reservasi_dibuat' ||
        kind.startsWith('pembayaran_') ||
        kind.startsWith('reschedule_')) {
      return 'Lihat Tiket';
    }
    return null;
  }

  String _notificationId(Map<String, dynamic> notification) {
    return notification['id']?.toString() ?? '';
  }

  bool _isUnread(Map<String, dynamic> notification) {
    final id = _notificationId(notification);
    return id.isNotEmpty && !_readIds.contains(id);
  }

  Future<void> _markRead(Map<String, dynamic> notification) async {
    final id = _notificationId(notification);
    if (id.isEmpty || !_isUnread(notification)) {
      return;
    }

    try {
      await _notifikasiService.tandaiDibaca(notification);
      if (!mounted) {
        return;
      }

      setState(() {
        _readIds.add(id);
        if (_unreadCount > 0) {
          _unreadCount--;
        }
      });
    } catch (error) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Status baca gagal disimpan: $error')),
        );
      }
    }
  }

  Future<void> _markAllRead() async {
    try {
      await _notifikasiService.tandaiSemuaDibaca(_notifikasi);
      if (!mounted) {
        return;
      }

      setState(() {
        _readIds.addAll(_notifikasi.map(_notificationId));
        _unreadCount = 0;
      });
    } catch (error) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Status baca gagal disimpan: $error')),
        );
      }
    }
  }

  Future<void> _openLogin() async {
    await Navigator.push<void>(
      context,
      MaterialPageRoute<void>(builder: (_) => const LoginPage()),
    );
    if (mounted) {
      await _loadNotifikasi();
    }
  }

  Future<void> _handleAction(Map<String, dynamic> notification) async {
    final kind = notification['jenis']?.toString() ?? '';
    final rawPoolId = notification['pool_id']?.toString() ?? '';
    final poolId = rawPoolId.isEmpty ? null : rawPoolId;

    if (kind == 'promo_baru') {
      await Navigator.push<void>(
        context,
        MaterialPageRoute<void>(builder: (_) => PromoPage(poolId: poolId)),
      );
      return;
    }

    if (!_isLoggedIn || _needsLoginAgain) {
      await _openLogin();
      if (!mounted || !_isLoggedIn || _needsLoginAgain) {
        return;
      }
    }

    if (kind == 'ulasan_dibalas') {
      await Navigator.push<void>(
        context,
        MaterialPageRoute<void>(
          builder: (_) => ReviewPage(
            poolId: poolId,
            namaKolam: poolDisplayName(poolId ?? '', 'Kolam Renang'),
          ),
        ),
      );
      return;
    }

    await Navigator.push<void>(
      context,
      MaterialPageRoute<void>(
        builder: (_) => TiketPage(poolId: poolId, initialTab: 1),
      ),
    );
  }

  Future<void> _showDetail(Map<String, dynamic> notification) async {
    await _markRead(notification);
    if (!mounted) {
      return;
    }

    final kind = notification['jenis']?.toString() ?? '';
    final style = _styleFor(kind);
    final action = _actionLabel(kind);
    final date = _createdAt(notification);

    await showModalBottomSheet<void>(
      context: context,
      backgroundColor: Colors.transparent,
      isScrollControlled: true,
      builder: (bottomSheetContext) => SafeArea(
        top: false,
        child: Container(
          padding: const EdgeInsets.fromLTRB(20, 12, 20, 20),
          decoration: BoxDecoration(
            color: bottomSheetContext.cardBg,
            borderRadius: const BorderRadius.vertical(top: Radius.circular(24)),
          ),
          child: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Center(
                  child: Container(
                    width: 38,
                    height: 4,
                    decoration: BoxDecoration(
                      color: bottomSheetContext.mutedText.withOpacity(.35),
                      borderRadius: BorderRadius.circular(10),
                    ),
                  ),
                ),
                const SizedBox(height: 22),
                Row(
                  children: [
                    _buildIcon(style, bottomSheetContext.isDark),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Text(
                        notification['judul']?.toString() ?? 'Notifikasi',
                        style: TextStyle(
                          color: bottomSheetContext.textMain,
                          fontSize: 17,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 18),
                Text(
                  notification['isi']?.toString() ?? '',
                  style: TextStyle(
                    color: bottomSheetContext.mutedText,
                    fontSize: 14,
                    height: 1.55,
                  ),
                ),
                const SizedBox(height: 14),
                Row(
                  children: [
                    Icon(
                      Icons.access_time_rounded,
                      size: 16,
                      color: bottomSheetContext.mutedText,
                    ),
                    const SizedBox(width: 7),
                    Text(
                      _relativeTime(date),
                      style: TextStyle(
                        color: bottomSheetContext.mutedText,
                        fontSize: 12,
                      ),
                    ),
                  ],
                ),
                if (action != null) ...[
                  const SizedBox(height: 20),
                  SizedBox(
                    width: double.infinity,
                    child: ElevatedButton(
                      onPressed: () {
                        Navigator.pop(bottomSheetContext);
                        unawaited(_handleAction(notification));
                      },
                      style: ElevatedButton.styleFrom(
                        backgroundColor: Theme.of(bottomSheetContext)
                            .colorScheme
                            .primary,
                        foregroundColor: Colors.white,
                        padding: const EdgeInsets.symmetric(vertical: 14),
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(12),
                        ),
                      ),
                      child: Text(
                        action,
                        style: const TextStyle(fontWeight: FontWeight.w600),
                      ),
                    ),
                  ),
                ],
                const SizedBox(height: 8),
                SizedBox(
                  width: double.infinity,
                  child: TextButton(
                    onPressed: () => Navigator.pop(bottomSheetContext),
                    style: TextButton.styleFrom(
                      foregroundColor: bottomSheetContext.mutedText,
                      padding: const EdgeInsets.symmetric(vertical: 13),
                    ),
                    child: const Text('Tutup'),
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildIcon(_NotificationStyle style, bool isDark) {
    return Container(
      width: 48,
      height: 48,
      decoration: BoxDecoration(
        color: isDark ? context.softBg : style.background,
        borderRadius: BorderRadius.circular(14),
      ),
      child: Icon(style.icon, color: style.color, size: 24),
    );
  }

  Widget _buildDateGroup(String title) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(20, 20, 20, 10),
      child: Row(
        children: [
          Icon(
            Icons.calendar_today_outlined,
            size: 15,
            color: Theme.of(context).colorScheme.primary,
          ),
          const SizedBox(width: 8),
          Text(
            title,
            style: TextStyle(
              fontSize: 13,
              fontWeight: FontWeight.w700,
              color: context.textMain,
            ),
          ),
          const SizedBox(width: 12),
          Expanded(child: Divider(height: 1, color: context.softBg)),
        ],
      ),
    );
  }

  Widget _buildNotificationItem(Map<String, dynamic> notification) {
    final kind = notification['jenis']?.toString() ?? '';
    final style = _styleFor(kind);
    final action = _actionLabel(kind);
    final unread = _isUnread(notification);
    final primary = Theme.of(context).colorScheme.primary;

    return Container(
      margin: const EdgeInsets.fromLTRB(16, 0, 16, 9),
      decoration: BoxDecoration(
        color: unread && !context.isDark
            ? const Color(0xffF8FCFD)
            : context.cardBg,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(
          color: unread ? primary.withOpacity(.25) : context.softBg,
        ),
        boxShadow: [
          if (!context.isDark)
            BoxShadow(
              color: Colors.black.withOpacity(.025),
              blurRadius: 12,
              offset: const Offset(0, 4),
            ),
        ],
      ),
      child: Material(
        color: Colors.transparent,
        borderRadius: BorderRadius.circular(16),
        child: InkWell(
          borderRadius: BorderRadius.circular(16),
          onTap: () => unawaited(_showDetail(notification)),
          child: Padding(
            padding: const EdgeInsets.all(14),
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                _buildIcon(style, context.isDark),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        children: [
                          Expanded(
                            child: Text(
                              notification['judul']?.toString() ?? 'Notifikasi',
                              style: TextStyle(
                                fontSize: 14,
                                fontWeight: FontWeight.w700,
                                color: context.textMain,
                              ),
                            ),
                          ),
                          if (unread) ...[
                            const SizedBox(width: 8),
                            Container(
                              width: 7,
                              height: 7,
                              decoration: BoxDecoration(
                                color: primary,
                                shape: BoxShape.circle,
                              ),
                            ),
                          ],
                        ],
                      ),
                      const SizedBox(height: 5),
                      Text(
                        notification['isi']?.toString() ?? '',
                        style: TextStyle(
                          fontSize: 12.5,
                          color: context.mutedText,
                          height: 1.45,
                        ),
                      ),
                      const SizedBox(height: 10),
                      Wrap(
                        crossAxisAlignment: WrapCrossAlignment.center,
                        spacing: 12,
                        runSpacing: 6,
                        children: [
                          Row(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              Icon(
                                Icons.access_time_rounded,
                                size: 13,
                                color: context.mutedText,
                              ),
                              const SizedBox(width: 5),
                              Text(
                                _relativeTime(_createdAt(notification)),
                                style: TextStyle(
                                  fontSize: 11,
                                  color: context.mutedText,
                                ),
                              ),
                            ],
                          ),
                          if (action != null)
                            InkWell(
                              onTap: () {
                                unawaited(_markRead(notification));
                                unawaited(_handleAction(notification));
                              },
                              borderRadius: BorderRadius.circular(6),
                              child: Padding(
                                padding: const EdgeInsets.symmetric(
                                  vertical: 2,
                                ),
                                child: Row(
                                  mainAxisSize: MainAxisSize.min,
                                  children: [
                                    Text(
                                      action,
                                      style: TextStyle(
                                        fontSize: 11,
                                        color: primary,
                                        fontWeight: FontWeight.w700,
                                      ),
                                    ),
                                    const SizedBox(width: 3),
                                    Icon(
                                      Icons.arrow_forward_rounded,
                                      size: 13,
                                      color: primary,
                                    ),
                                  ],
                                ),
                              ),
                            ),
                        ],
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildLoginPrompt() {
    final message = _needsLoginAgain
        ? 'Sesi login lama perlu diperbarui untuk melihat notifikasi pribadi.'
        : 'Masuk untuk melihat notifikasi reservasi dan pembayaran.';

    return Container(
      margin: const EdgeInsets.fromLTRB(16, 12, 16, 0),
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
      decoration: BoxDecoration(
        color: context.cardBg,
        border: Border.all(color: context.softBg),
        borderRadius: BorderRadius.circular(14),
      ),
      child: Row(
        children: [
          Icon(Icons.lock_outline_rounded, color: context.mutedText, size: 19),
          const SizedBox(width: 10),
          Expanded(
            child: Text(
              message,
              style: TextStyle(color: context.textMain, fontSize: 12),
            ),
          ),
          TextButton(
            onPressed: () => unawaited(_openLogin()),
            child: Text(_needsLoginAgain ? 'Masuk Ulang' : 'Masuk'),
          ),
        ],
      ),
    );
  }

  Widget _buildError() {
    return Padding(
      padding: const EdgeInsets.fromLTRB(24, 48, 24, 24),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(Icons.cloud_off_rounded, size: 42, color: context.mutedText),
          const SizedBox(height: 12),
          Text(
            _errorMessage ?? 'Notifikasi belum dapat dimuat.',
            textAlign: TextAlign.center,
            style: TextStyle(color: context.textMain),
          ),
          const SizedBox(height: 12),
          ElevatedButton.icon(
            onPressed: () => unawaited(_loadNotifikasi()),
            icon: const Icon(Icons.refresh_rounded),
            label: const Text('Coba Lagi'),
          ),
        ],
      ),
    );
  }

  Widget _buildEmpty() {
    return Padding(
      padding: const EdgeInsets.fromLTRB(24, 54, 24, 24),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(
            Icons.notifications_none_rounded,
            size: 44,
            color: context.mutedText,
          ),
          const SizedBox(height: 12),
          Text(
            'Belum ada notifikasi',
            style: TextStyle(
              color: context.textMain,
              fontWeight: FontWeight.w700,
            ),
          ),
        ],
      ),
    );
  }

  List<Widget> _buildNotificationList() {
    final grouped = <String, List<Map<String, dynamic>>>{
      for (final group in _groupOrder) group: <Map<String, dynamic>>[],
    };

    for (final notification in _notifikasi) {
      grouped[_dateGroup(_createdAt(notification))]!.add(notification);
    }

    final widgets = <Widget>[];
    for (final group in _groupOrder) {
      final notifications = grouped[group]!;
      if (notifications.isEmpty) {
        continue;
      }

      widgets.add(_buildDateGroup(group));
      widgets.addAll(notifications.map(_buildNotificationItem));
    }
    return widgets;
  }

  void _goBack() {
    Navigator.of(context).maybePop();
  }

  @override
  Widget build(BuildContext context) {
    final showLoginPrompt = !_isLoggedIn || _needsLoginAgain;
    final listChildren = <Widget>[];

    if (_errorMessage != null && _notifikasi.isEmpty) {
      listChildren.add(_buildError());
    } else if (_isLoading && _notifikasi.isEmpty) {
      listChildren.add(
        const Padding(
          padding: EdgeInsets.only(top: 72),
          child: Center(child: CircularProgressIndicator()),
        ),
      );
    } else if (_notifikasi.isEmpty) {
      listChildren.add(_buildEmpty());
    } else {
      if (_errorMessage != null) {
        listChildren.add(
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 12, 16, 0),
            child: TextButton.icon(
              onPressed: () => unawaited(_loadNotifikasi()),
              icon: const Icon(Icons.refresh_rounded),
              label: Text('Pembaruan gagal: $_errorMessage. Coba lagi'),
            ),
          ),
        );
      }
      if (_unreadCount == 0) {
        listChildren.add(
          Container(
            margin: const EdgeInsets.fromLTRB(16, 14, 16, 0),
            padding: const EdgeInsets.symmetric(horizontal: 15, vertical: 13),
            decoration: BoxDecoration(
              color: context.cardBg,
              border: Border.all(color: context.softBg),
              borderRadius: BorderRadius.circular(14),
            ),
            child: Row(
              children: [
                const Icon(
                  Icons.check_circle_rounded,
                  size: 18,
                  color: Color(0xff16865B),
                ),
                const SizedBox(width: 9),
                Text(
                  'Semua notifikasi sudah dibaca',
                  style: TextStyle(
                    fontSize: 12,
                    color: context.textMain,
                    fontWeight: FontWeight.w600,
                  ),
                ),
              ],
            ),
          ),
        );
      }
      listChildren.addAll(_buildNotificationList());
    }

    return Scaffold(
      backgroundColor: context.pageBg,
      body: SafeArea(
        bottom: false,
        child: Column(
          children: [
            Container(
              width: double.infinity,
              padding: const EdgeInsets.fromLTRB(12, 8, 12, 14),
              decoration: BoxDecoration(
                color: context.cardBg,
                border: Border(bottom: BorderSide(color: context.softBg)),
              ),
              child: Row(
                children: [
                  Container(
                    width: 40,
                    height: 40,
                    decoration: BoxDecoration(
                      color: context.softBg,
                      borderRadius: BorderRadius.circular(12),
                    ),
                    child: IconButton(
                      padding: EdgeInsets.zero,
                      tooltip: 'Kembali',
                      icon: Icon(
                        Icons.arrow_back_rounded,
                        color: context.textMain,
                        size: 20,
                      ),
                      onPressed: _goBack,
                    ),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          'Notifikasi',
                          style: TextStyle(
                            fontSize: 20,
                            fontWeight: FontWeight.w800,
                            color: context.textMain,
                          ),
                        ),
                        const SizedBox(height: 2),
                        Text(
                          _unreadCount == 0
                              ? 'Semua sudah dibaca'
                              : '$_unreadCount notifikasi belum dibaca',
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: TextStyle(
                            fontSize: 12,
                            color: context.mutedText,
                          ),
                        ),
                      ],
                    ),
                  ),
                  if (_unreadCount > 0)
                    IconButton(
                      tooltip: 'Tandai semua dibaca',
                      onPressed: () => unawaited(_markAllRead()),
                      icon: Icon(
                        Icons.done_all_rounded,
                        color: Theme.of(context).colorScheme.primary,
                        size: 21,
                      ),
                    ),
                ],
              ),
            ),
            if (showLoginPrompt) _buildLoginPrompt(),
            Expanded(
              child: RefreshIndicator(
                onRefresh: _loadNotifikasi,
                color: Theme.of(context).colorScheme.primary,
                child: ListView(
                  physics: const AlwaysScrollableScrollPhysics(),
                  padding: const EdgeInsets.only(top: 6, bottom: 20),
                  children: listChildren,
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _NotificationStyle {
  const _NotificationStyle(this.icon, this.color, this.background);

  final IconData icon;
  final Color color;
  final Color background;
}
