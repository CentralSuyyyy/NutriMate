import 'package:cloud_firestore/cloud_firestore.dart';
import '../models/food_log.dart';

class FirebaseFoodService {
  static final FirebaseFirestore _db = FirebaseFirestore.instance;
  static const String _userId = 'current_user';

  /// Thêm bữa ăn
  static Future<void> addFoodLog(FoodLog log) async {
    try {
      final date = _formatDate(log.timestamp);
      
      await _db
          .collection('food_logs')
          .doc(_userId)
          .collection('days')
          .doc(date)
          .collection('logs')
          .doc(log.id)
          .set({
        'foodName': log.foodName,
        'calories': log.calories,
        'protein': log.protein,
        'carbs': log.carbs,
        'fat': log.fat,
        'mealType': log.mealType,
        'timestamp': log.timestamp,
      });

      print('✅ Đã lưu bữa ăn: ${log.foodName}');
    } catch (e) {
      print('❌ Lỗi lưu bữa ăn: $e');
      throw e;
    }
  }

  /// Đọc bữa ăn theo ngày
  static Future<List<FoodLog>> getFoodLogsByDate(DateTime date) async {
    try {
      final dateStr = _formatDate(date);
      
      final snapshot = await _db
          .collection('food_logs')
          .doc(_userId)
          .collection('days')
          .doc(dateStr)
          .collection('logs')
          .orderBy('timestamp', descending: true)
          .get();

      return snapshot.docs.map((doc) {
        final data = doc.data();
        return FoodLog(
          id: doc.id,
          foodName: data['foodName'],
          calories: data['calories'].toDouble(),
          protein: data['protein'].toDouble(),
          carbs: data['carbs'].toDouble(),
          fat: data['fat'].toDouble(),
          mealType: data['mealType'],
          timestamp: (data['timestamp'] as Timestamp).toDate(),
        );
      }).toList();
    } catch (e) {
      print('❌ Lỗi đọc bữa ăn: $e');
      return [];
    }
  }

  /// Xóa bữa ăn
  static Future<void> deleteFoodLog(String date, String logId) async {
    try {
      await _db
          .collection('food_logs')
          .doc(_userId)
          .collection('days')
          .doc(date)
          .collection('logs')
          .doc(logId)
          .delete();
      print('✅ Đã xóa bữa ăn');
    } catch (e) {
      print('❌ Lỗi xóa: $e');
    }
  }

  /// Helper: format date thành yyyy-MM-dd
  static String _formatDate(DateTime date) {
    return '${date.year}-${date.month.toString().padLeft(2, '0')}-${date.day.toString().padLeft(2, '0')}';
  }
}