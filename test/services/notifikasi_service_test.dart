import 'package:flutter_test/flutter_test.dart';
import 'package:nexpool/services/notifikasi_service.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  test('counts unread notifications and stores read IDs by phone', () async {
    SharedPreferences.setMockInitialValues({
      'is_logged_in': true,
      'user_no_hp': '628123456789',
      'notif_read_628123456789': ['1'],
    });
    final service = NotifikasiService();
    final notifications = [
      {'id': 1},
      {'id': 2},
    ];

    expect(await service.hitungJumlahBelumDibaca(notifications), 1);

    await service.tandaiDibaca(notifications[1]);

    final preferences = await SharedPreferences.getInstance();
    expect(
      preferences.getStringList('notif_read_628123456789'),
      containsAll(['1', '2']),
    );
    expect(await service.hitungJumlahBelumDibaca(notifications), 0);
  });
}
