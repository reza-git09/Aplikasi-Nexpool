import 'dart:async';
import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:http/http.dart' as http;
import 'package:image_picker/image_picker.dart';
import 'package:shared_preferences/shared_preferences.dart';

class ApiService {
  static const String authTokenPreferenceKey = 'auth_token';

  // =========================================================
  // ALAMAT API LARAVEL LOCAL (PORT 8000)
  // Web/Chrome : http://127.0.0.1:8000/api
  // HP Android : http://192.168.1.113:8000/api
  // Android Emulator: gunakan http://10.0.2.2:8000/api

  static const String _webBaseUrl = 'http://127.0.0.1:8000/api';
  static const String _deviceBaseUrl = 'http://192.168.1.8:8000/api';
  static String get defaultBaseUrl => kIsWeb ? _webBaseUrl : _deviceBaseUrl;
  static String _baseUrl = kIsWeb ? _webBaseUrl : _deviceBaseUrl;

  static String get baseUrl => _baseUrl;

  /// Use the configured backend and remove an address saved by older versions.
  static Future<void> init() async {
    _baseUrl = defaultBaseUrl;
    final prefs = await SharedPreferences.getInstance();
    await prefs.remove('custom_api_base_url');
  }

  /// Menguji koneksi ke endpoint /test
  static Future<bool> testConnection([String? testUrl]) async {
    try {
      final target = (testUrl != null && testUrl.trim().isNotEmpty)
          ? testUrl.trim()
          : _baseUrl;
      final uri = Uri.parse(
        target.endsWith('/') ? '${target}test' : '$target/test',
      );
      final response = await http
          .get(uri, headers: {'Accept': 'application/json'})
          .timeout(const Duration(seconds: 4));
      return response.statusCode == 200;
    } catch (_) {
      return false;
    }
  }

  static const Duration _timeout = Duration(seconds: 15);

  // =========================================================
  // HARGA DEFAULT / FALLBACK
  // =========================================================

  static const List<Map<String, dynamic>> _defaultHarga = [
    {'pool_id': 'pool_id_01', 'jenis_hari': 'weekday', 'harga': '15000'},
    {'pool_id': 'pool_id_01', 'jenis_hari': 'weekend', 'harga': '20000'},
    {'pool_id': 'pool_id_02', 'jenis_hari': 'weekday', 'harga': '10000'},
    {'pool_id': 'pool_id_02', 'jenis_hari': 'weekend', 'harga': '15000'},
    {'pool_id': 'pool_id_03', 'jenis_hari': 'weekday', 'harga': '12000'},
    {'pool_id': 'pool_id_03', 'jenis_hari': 'weekend', 'harga': '18000'},
    {'pool_id': 'pool_id_04', 'jenis_hari': 'weekday', 'harga': '15000'},
    {'pool_id': 'pool_id_04', 'jenis_hari': 'weekend', 'harga': '22000'},
    {'pool_id': 'pool_id_05', 'jenis_hari': 'weekday', 'harga': '12000'},
    {'pool_id': 'pool_id_05', 'jenis_hari': 'weekend', 'harga': '18000'},
  ];

  // =========================================================
  // HELPER RESPONSE JSON
  // =========================================================

  static Map<String, dynamic> _decodeResponse(http.Response response) {
    final dynamic decoded = jsonDecode(response.body);

    if (decoded is! Map<String, dynamic>) {
      throw Exception('Respons API tidak valid.');
    }

    return decoded;
  }

  // =========================================================
  // GET KOLAM RENANG
  // =========================================================

  static Future<List<dynamic>> getKolamRenang() async {
    try {
      final response = await http
          .get(
            Uri.parse('$baseUrl/kolam-renang'),
            headers: {'Accept': 'application/json'},
          )
          .timeout(_timeout);

      if (response.statusCode == 200) {
        final data = _decodeResponse(response);

        if (data['success'] == false) {
          throw Exception(data['message'] ?? 'Gagal mengambil data kolam.');
        }

        return List<dynamic>.from(data['data'] ?? []);
      }

      throw Exception(
        'Gagal mengambil data kolam. Status: ${response.statusCode}',
      );
    } catch (e) {
      debugPrint('ERROR GET KOLAM: $e');
      rethrow;
    }
  }

  // =========================================================
  // GET HARGA TIKET
  // =========================================================

  static Future<List<dynamic>> getHargaTiket() async {
    try {
      final response = await http
          .get(
            Uri.parse('$baseUrl/harga-tiket'),
            headers: {'Accept': 'application/json'},
          )
          .timeout(_timeout);

      if (response.statusCode == 200) {
        final data = _decodeResponse(response);
        final List<dynamic> result = List<dynamic>.from(data['data'] ?? []);

        if (data['success'] == false || result.isEmpty) {
          return _defaultHarga;
        }

        return result;
      }

      return _defaultHarga;
    } catch (e) {
      debugPrint('ERROR GET HARGA TIKET: $e');
      return _defaultHarga;
    }
  }

  static Future<List<Map<String, dynamic>>> getPromos({
    String? poolId,
    DateTime? visitDate,
    bool includeUpcoming = false,
  }) async {
    try {
      final queryParameters = <String, String>{};
      if (poolId != null && poolId.trim().isNotEmpty) {
        queryParameters['pool_id'] = poolId.trim();
      }
      if (visitDate != null) {
        queryParameters['tanggal_kunjungan'] =
            '${visitDate.year.toString().padLeft(4, '0')}-'
            '${visitDate.month.toString().padLeft(2, '0')}-'
            '${visitDate.day.toString().padLeft(2, '0')}';
      }
      if (includeUpcoming) {
        queryParameters['include_upcoming'] = '1';
      }

      final uri = Uri.parse('$baseUrl/promo').replace(
        queryParameters: queryParameters.isEmpty ? null : queryParameters,
      );
      final response = await http
          .get(uri, headers: {'Accept': 'application/json'})
          .timeout(_timeout);
      final data = _decodeResponse(response);

      if (response.statusCode != 200 || data['success'] != true) {
        throw Exception(data['message'] ?? 'Gagal mengambil data promo.');
      }

      final rawPromos = data['data'];
      if (rawPromos is! List) {
        throw Exception('Format data promo dari server tidak valid.');
      }

      return rawPromos
          .whereType<Map>()
          .map((promo) => Map<String, dynamic>.from(promo))
          .toList();
    } catch (e) {
      debugPrint('ERROR GET PROMO: $e');
      rethrow;
    }
  }

  static Future<List<Map<String, dynamic>>> getNotifikasi({
    String? noHp,
  }) async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final token = prefs.getString(authTokenPreferenceKey);
      final headers = <String, String>{'Accept': 'application/json'};

      if (token != null && token.isNotEmpty) {
        headers['Authorization'] = 'Bearer $token';
      }

      final phone = noHp?.trim();
      final uri = Uri.parse('$baseUrl/notifikasi').replace(
        queryParameters: phone != null && phone.isNotEmpty
            ? {'no_hp': phone}
            : null,
      );
      final response = await http.get(uri, headers: headers).timeout(_timeout);
      final data = _decodeResponse(response);

      if (response.statusCode != 200 || data['success'] != true) {
        throw Exception(data['message'] ?? 'Gagal mengambil notifikasi.');
      }

      final rawNotifications = data['data'];
      if (rawNotifications is! List) {
        throw Exception('Format notifikasi dari server tidak valid.');
      }

      return rawNotifications
          .whereType<Map>()
          .map((notification) => Map<String, dynamic>.from(notification))
          .toList();
    } catch (e) {
      debugPrint('ERROR GET NOTIFIKASI: $e');
      rethrow;
    }
  }

  // =========================================================
  // GET SEMUA FASILITAS
  // =========================================================

  static Future<List<dynamic>> getFasilitas({String? poolId}) async {
    try {
      final uri = Uri.parse('$baseUrl/fasilitas').replace(
        queryParameters: poolId != null && poolId.trim().isNotEmpty
            ? {'pool_id': poolId}
            : null,
      );

      final response = await http
          .get(uri, headers: {'Accept': 'application/json'})
          .timeout(_timeout);

      debugPrint('GET FASILITAS: $uri');
      debugPrint('STATUS API FASILITAS: ${response.statusCode}');

      final data = _decodeResponse(response);

      if (response.statusCode == 200 && data['success'] == true) {
        final facilities = data['data'];
        if (facilities is! List) {
          throw Exception('Format data fasilitas dari server tidak valid.');
        }
        return List<dynamic>.from(facilities);
      }

      throw Exception(data['message'] ?? 'Gagal mengambil data fasilitas.');
    } catch (e) {
      debugPrint('ERROR GET FASILITAS: $e');
      rethrow;
    }
  }

  // =========================================================
  // GET DETAIL FASILITAS BERDASARKAN ID
  // =========================================================

  static Future<Map<String, dynamic>> getFasilitasById(int id) async {
    try {
      final uri = Uri.parse('$baseUrl/fasilitas/$id');

      final response = await http
          .get(uri, headers: {'Accept': 'application/json'})
          .timeout(_timeout);

      final data = _decodeResponse(response);

      if (response.statusCode == 200 && data['success'] == true) {
        return Map<String, dynamic>.from(data['data'] ?? {});
      }

      throw Exception(data['message'] ?? 'Fasilitas tidak ditemukan.');
    } catch (e) {
      debugPrint('ERROR DETAIL FASILITAS: $e');
      rethrow;
    }
  }

  // =========================================================
  // GET SEMUA REVIEW
  // =========================================================

  static Future<List<dynamic>> getReviews() async {
    try {
      final response = await http
          .get(
            Uri.parse('$baseUrl/reviews'),
            headers: {'Accept': 'application/json'},
          )
          .timeout(_timeout);

      if (response.statusCode == 200) {
        final data = _decodeResponse(response);

        if (data['success'] == true) {
          return List<dynamic>.from(data['data'] ?? []);
        }

        throw Exception(data['message'] ?? 'Gagal mengambil data review.');
      }

      throw Exception('Gagal mengambil review. Status: ${response.statusCode}');
    } catch (e) {
      debugPrint('ERROR GET REVIEW: $e');
      rethrow;
    }
  }

  // =========================================================
  // GET REVIEW BERDASARKAN POOL
  // =========================================================

  static Future<List<dynamic>> getReviewsByPool(String poolId) async {
    try {
      final uri = Uri.parse('$baseUrl/reviews')
          .replace(queryParameters: {'pool_id': poolId});

      final response = await http
          .get(uri, headers: {'Accept': 'application/json'})
          .timeout(_timeout);

      if (response.statusCode == 200) {
        final data = _decodeResponse(response);

        if (data['success'] == true) {
          return List<dynamic>.from(data['data'] ?? []);
        }

        throw Exception(data['message'] ?? 'Gagal mengambil review.');
      }

      throw Exception('Gagal mengambil review. Status: ${response.statusCode}');
    } catch (e) {
      debugPrint('ERROR GET REVIEW BY POOL: $e');
      rethrow;
    }
  }

  // =========================================================
  // SUBMIT REVIEW + FOTO (WEB + MOBILE)
  // Foto dikirim sebagai bytes dari XFile, sehingga jalan
  // di Flutter Web maupun Android/iOS.
  // =========================================================

  static Future<Map<String, dynamic>> submitReview({
    required String poolId,
    required String namaPengunjung,
    required int rating,
    required String komentar,
    required String reservationOrderId,
    required String customerPhone,
    XFile? foto,
  }) async {
    try {
      final url = Uri.parse('$baseUrl/reviews');
      final request = http.MultipartRequest('POST', url);

      request.headers['Accept'] = 'application/json';
      request.fields['pool_id'] = poolId;
      request.fields['nama_pengunjung'] = namaPengunjung;
      request.fields['rating'] = rating.toString();
      request.fields['komentar'] = komentar;
      request.fields['reservation_order_id'] = reservationOrderId;
      request.fields['customer_phone'] = customerPhone;

      if (foto != null) {
        final Uint8List bytes = await foto.readAsBytes();

        request.files.add(
          http.MultipartFile.fromBytes(
            'foto',
            bytes,
            filename: foto.name.isNotEmpty ? foto.name : 'foto.jpg',
          ),
        );
      }

      debugPrint('KIRIM REVIEW KE: $url');

      final streamedResponse = await request.send().timeout(_timeout);
      final response = await http.Response.fromStream(streamedResponse);

      debugPrint('STATUS API REVIEW: ${response.statusCode}');
      debugPrint('RESPONSE API REVIEW: ${response.body}');

      final data = _decodeResponse(response);

      if (response.statusCode == 201 && data['success'] == true) {
        return data;
      }

      if (response.statusCode == 422) {
        throw Exception(data['message'] ?? 'Data review tidak valid.');
      }

      throw Exception(data['message'] ?? 'Gagal mengirim review.');
    } catch (e) {
      debugPrint('ERROR SUBMIT REVIEW: $e');
      rethrow;
    }
  }

  // =========================================================
  // CREATE RESERVASI
  // =========================================================

  static Future<Map<String, dynamic>> createReservasi({
    required String poolId,
    required String namaPengunjung,
    required String noHp,
    required String tanggalKunjungan,
    required int jumlahDewasa,
    required int jumlahAnak,
    required double totalHarga,
    String? promoId,
  }) async {
    try {
      final url = Uri.parse('$baseUrl/reservasi');

      debugPrint('MENGIRIM RESERVASI: $url');

      final response = await http
          .post(
            url,
            headers: {
              'Accept': 'application/json',
              'Content-Type': 'application/json',
            },
            body: jsonEncode({
              'pool_id': poolId,
              'nama_pengunjung': namaPengunjung,
              'no_hp': noHp,
              'tanggal_kunjungan': tanggalKunjungan,
              'jumlah_dewasa': jumlahDewasa,
              'jumlah_anak': jumlahAnak,
              'total_harga': totalHarga,
              if (promoId != null && promoId.trim().isNotEmpty)
                'promo_id': promoId,
            }),
          )
          .timeout(_timeout);

      debugPrint('STATUS API RESERVASI: ${response.statusCode}');
      debugPrint('RESPONSE RESERVASI: ${response.body}');

      final data = _decodeResponse(response);

      if (response.statusCode == 201 && data['success'] == true) {
        return data;
      }

      if (response.statusCode == 422) {
        throw Exception(data['message'] ?? 'Data reservasi tidak valid.');
      }

      throw Exception(data['message'] ?? 'Gagal membuat reservasi.');
    } catch (e) {
      debugPrint('ERROR CREATE RESERVASI: $e');
      rethrow;
    }
  }

  // =========================================================
  // GET SEMUA RESERVASI
  // =========================================================

  static Future<List<dynamic>> getReservasi({String? poolId}) async {
    try {
      final uri = Uri.parse('$baseUrl/reservasi').replace(
        queryParameters: poolId != null && poolId.trim().isNotEmpty
            ? {'pool_id': poolId}
            : null,
      );

      debugPrint('GET RESERVASI: $uri');

      final response = await http
          .get(uri, headers: {'Accept': 'application/json'})
          .timeout(_timeout);

      debugPrint('STATUS GET RESERVASI: ${response.statusCode}');

      final data = _decodeResponse(response);

      if (response.statusCode == 200 && data['success'] == true) {
        return List<dynamic>.from(data['data'] ?? []);
      }

      throw Exception(data['message'] ?? 'Gagal mengambil data reservasi.');
    } catch (e) {
      debugPrint('ERROR GET RESERVASI: $e');
      rethrow;
    }
  }

  // =========================================================
  // GET DETAIL RESERVASI BERDASARKAN ID
  // =========================================================

  static Future<Map<String, dynamic>> getReservasiById(int id) async {
    try {
      final uri = Uri.parse('$baseUrl/reservasi/$id');

      debugPrint('GET DETAIL RESERVASI: $uri');

      final response = await http
          .get(uri, headers: {'Accept': 'application/json'})
          .timeout(_timeout);

      final data = _decodeResponse(response);

      if (response.statusCode == 200 && data['success'] == true) {
        return Map<String, dynamic>.from(data['data'] ?? {});
      }

      throw Exception(data['message'] ?? 'Reservasi tidak ditemukan.');
    } catch (e) {
      debugPrint('ERROR DETAIL RESERVASI: $e');
      rethrow;
    }
  }

  // =========================================================
  // GET RESERVASI BERDASARKAN KODE
  // =========================================================

  static Future<Map<String, dynamic>> getReservasiByKode(
    String kodeReservasi,
  ) async {
    try {
      final uri = Uri.parse('$baseUrl/reservasi/kode/$kodeReservasi');

      debugPrint('GET RESERVASI BY KODE: $uri');

      final response = await http
          .get(uri, headers: {'Accept': 'application/json'})
          .timeout(_timeout);

      final data = _decodeResponse(response);

      if (response.statusCode == 200 && data['success'] == true) {
        return Map<String, dynamic>.from(data['data'] ?? {});
      }

      throw Exception(data['message'] ?? 'Kode reservasi tidak ditemukan.');
    } catch (e) {
      debugPrint('ERROR RESERVASI BY KODE: $e');
      rethrow;
    }
  }

  // =========================================================
  // RESCHEDULE RESERVASI
  // =========================================================

  static Future<Map<String, dynamic>> getRescheduleQuote({
    required String kodeReservasi,
    required String noHp,
    required String tanggalKunjungan,
  }) async {
    try {
      final encodedCode = Uri.encodeComponent(kodeReservasi);
      final uri =
          Uri.parse('$baseUrl/reservasi/kode/$encodedCode/reschedule/quote')
              .replace(
                queryParameters: {
                  'no_hp': noHp,
                  'tanggal_kunjungan': tanggalKunjungan,
                },
              );
      final response = await http
          .get(uri, headers: {'Accept': 'application/json'})
          .timeout(_timeout);

      final data = _decodeResponse(response);
      if (response.statusCode == 200 && data['success'] == true) {
        return Map<String, dynamic>.from(data['data'] ?? {});
      }

      throw Exception(
        data['message']?.toString() ?? 'Gagal menghitung selisih reschedule.',
      );
    } catch (e) {
      debugPrint('ERROR QUOTE RESCHEDULE: $e');
      rethrow;
    }
  }

  static Future<Map<String, dynamic>> requestReschedule({
    required String kodeReservasi,
    required String noHp,
    required String tanggalKunjungan,
  }) async {
    try {
      final encodedCode = Uri.encodeComponent(kodeReservasi);
      final uri = Uri.parse('$baseUrl/reservasi/kode/$encodedCode/reschedule');
      final response = await http
          .post(
            uri,
            headers: {
              'Accept': 'application/json',
              'Content-Type': 'application/json',
            },
            body: jsonEncode({
              'no_hp': noHp,
              'tanggal_kunjungan': tanggalKunjungan,
            }),
          )
          .timeout(_timeout);

      final data = _decodeResponse(response);
      if (response.statusCode == 201 && data['success'] == true) {
        return Map<String, dynamic>.from(data['data'] ?? {});
      }

      throw Exception(
        data['message']?.toString() ?? 'Gagal mengajukan reschedule.',
      );
    } catch (e) {
      debugPrint('ERROR REQUEST RESCHEDULE: $e');
      rethrow;
    }
  }

  static Future<Map<String, dynamic>> getRescheduleStatus({
    required String kodeReservasi,
    required String noHp,
  }) async {
    try {
      final encodedCode = Uri.encodeComponent(kodeReservasi);
      final uri = Uri.parse('$baseUrl/reservasi/kode/$encodedCode/reschedule')
          .replace(queryParameters: {'no_hp': noHp});
      final response = await http
          .get(uri, headers: {'Accept': 'application/json'})
          .timeout(_timeout);

      final data = _decodeResponse(response);
      if (response.statusCode == 200 && data['success'] == true) {
        return Map<String, dynamic>.from(data['data'] ?? {});
      }

      throw Exception(
        data['message']?.toString() ?? 'Gagal memuat status reschedule.',
      );
    } catch (e) {
      debugPrint('ERROR GET RESCHEDULE STATUS: $e');
      rethrow;
    }
  }

  static Future<Map<String, dynamic>> createRescheduleQrisPayment({
    required String kodeReservasi,
    required String noHp,
    required int requestId,
    required String customerName,
    required String customerEmail,
  }) async {
    try {
      final encodedCode = Uri.encodeComponent(kodeReservasi);
      final uri = Uri.parse(
        '$baseUrl/reservasi/kode/$encodedCode/reschedule/$requestId/payment',
      );
      final response = await http
          .post(
            uri,
            headers: {
              'Accept': 'application/json',
              'Content-Type': 'application/json',
            },
            body: jsonEncode({
              'reservation_code': kodeReservasi,
              'no_hp': noHp,
              'customer_name': customerName,
              'customer_email': customerEmail,
            }),
          )
          .timeout(_timeout);

      final data = _decodeResponse(response);
      if ((response.statusCode == 200 || response.statusCode == 201) &&
          data['status'] == 'success') {
        return data;
      }

      throw Exception(
        data['message']?.toString() ?? 'Gagal membuat pembayaran selisih.',
      );
    } catch (e) {
      debugPrint('ERROR CREATE RESCHEDULE PAYMENT: $e');
      rethrow;
    }
  }

  // =========================================================
  // CREATE PAYMENT (MIDTRANS)
  // =========================================================

  static Future<Map<String, dynamic>> createQrisPayment({
    required String reservationCode,
    required String customerName,
    required String customerEmail,
  }) async {
    try {
      final url = Uri.parse('$baseUrl/midtrans/create-qris');
      debugPrint('MENGIRIM REQUEST QRIS MIDTRANS: $url');

      final response = await http
          .post(
            url,
            headers: {
              'Accept': 'application/json',
              'Content-Type': 'application/json',
            },
            body: jsonEncode({
              'reservation_code': reservationCode,
              'customer_name': customerName,
              'customer_email': customerEmail,
            }),
          )
          .timeout(_timeout);

      debugPrint('STATUS API QRIS: ${response.statusCode}');
      debugPrint('RESPONSE QRIS: ${response.body}');

      final data = _decodeResponse(response);

      if ((response.statusCode == 200 || response.statusCode == 201) &&
          data['status'] == 'success') {
        return data;
      }

      throw Exception(data['message'] ?? 'Gagal membuat transaksi QRIS.');
    } catch (e) {
      debugPrint('ERROR CREATE QRIS: $e');
      rethrow;
    }
  }

  static Future<Map<String, dynamic>> getMidtransPaymentStatus(
    String orderId,
  ) async {
    try {
      final uri = Uri.parse(
        '$baseUrl/midtrans/status/${Uri.encodeComponent(orderId)}',
      );
      final response = await http
          .get(uri, headers: {'Accept': 'application/json'})
          .timeout(_timeout);

      final data = _decodeResponse(response);
      if (response.statusCode == 200 && data['success'] == true) {
        return Map<String, dynamic>.from(data['data'] ?? {});
      }

      throw Exception(data['message'] ?? 'Gagal memeriksa status pembayaran.');
    } catch (e) {
      debugPrint('ERROR GET STATUS PEMBAYARAN: $e');
      rethrow;
    }
  }

  static Future<Uint8List> getMidtransQrImage(String orderId) async {
    try {
      final uri = Uri.parse(
        '$baseUrl/midtrans/qr/${Uri.encodeComponent(orderId)}',
      );
      final response = await http
          .get(uri, headers: {'Accept': 'application/json'})
          .timeout(_timeout);
      final data = _decodeResponse(response);

      if (response.statusCode == 200 && data['success'] == true) {
        final encodedImage = data['image']?.toString();
        if (encodedImage == null || encodedImage.isEmpty) {
          throw Exception('Gambar QRIS tidak diterima dari server.');
        }
        return base64Decode(encodedImage);
      }

      throw Exception(data['message'] ?? 'Gagal memuat gambar QRIS.');
    } catch (e) {
      debugPrint('ERROR GET QR IMAGE: $e');
      rethrow;
    }
  }
}