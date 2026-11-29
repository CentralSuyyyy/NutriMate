import 'package:cloud_firestore/cloud_firestore.dart';
import '../models/weight_entry.dart';

class FirebaseWeightService {
  static final FirebaseFirestore _db = FirebaseFirestore.instance;
  static const String _userId = 'current_user';

  /// Thêm cân nặng
  static Future<void> addWeightEntry(WeightEntry entry) async {
    try {
      await _db
          .collection('weight_logs')
          .doc(_userId)
          .collection('entries')
          .doc(entry.id)
          .set({
        'weight': entry.weight,
        'timestamp': entry.timestamp,
      });

      print('✅ Đã lưu cân nặng: ${entry.weight}kg');
    } catch (e) {
      print('❌ Lỗi lưu cân nặng: $e');
      throw e;
    }
  }

  /// Đọc tất cả cân nặng
  static Future<List<WeightEntry>> getAllWeightEntries() async {
    try {
      final snapshot = await _db
          .collection('weight_logs')
          .doc(_userId)
          .collection('entries')
          .orderBy('timestamp', descending: true)
          .get();

      return snapshot.docs.map((doc) {
        final data = doc.data();
        return WeightEntry(
          id: doc.id,
          weight: data['weight'].toDouble(),
          timestamp: (data['timestamp'] as Timestamp).toDate(),
        );
      }).toList();
    } catch (e) {
      print('❌ Lỗi đọc cân nặng: $e');
      return [];
    }
  }
}