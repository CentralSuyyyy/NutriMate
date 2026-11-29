import 'package:cloud_firestore/cloud_firestore.dart';
import '../models/diet_plan.dart';

class FirebasePlanService {
  static final FirebaseFirestore _db = FirebaseFirestore.instance;
  static const String _userId = 'current_user';

  /// Lưu lịch trình
  static Future<void> saveDietPlan(DietPlan plan) async {
    try {
      final planId = DateTime.now().millisecondsSinceEpoch.toString();
      
      // Lưu thông tin chính của plan
      await _db
          .collection('diet_plans')
          .doc(_userId)
          .collection('plans')
          .doc(planId)
          .set({
        'goal': plan.goal,
        'durationDays': plan.durationDays,
        'dailyCalorieTarget': plan.dailyCalorieTarget,
        'createdAt': FieldValue.serverTimestamp(),
      });

      // Lưu từng ngày trong schedule
      for (var dayPlan in plan.schedule) {
        await _db
            .collection('diet_plans')
            .doc(_userId)
            .collection('plans')
            .doc(planId)
            .collection('schedule')
            .doc('day_${dayPlan.day}')
            .set({
          'day': dayPlan.day,
          'breakfast': {
            'name': dayPlan.breakfast.name,
            'calories': dayPlan.breakfast.calories,
            'servingSize': dayPlan.breakfast.servingSize,
          },
          'lunch': {
            'name': dayPlan.lunch.name,
            'calories': dayPlan.lunch.calories,
            'servingSize': dayPlan.lunch.servingSize,
          },
          'dinner': {
            'name': dayPlan.dinner.name,
            'calories': dayPlan.dinner.calories,
            'servingSize': dayPlan.dinner.servingSize,
          },
          'snack': {
            'name': dayPlan.snack.name,
            'calories': dayPlan.snack.calories,
            'servingSize': dayPlan.snack.servingSize,
          },
        });
      }

      print('✅ Đã lưu lịch trình ${plan.durationDays} ngày lên Firebase');
    } catch (e) {
      print('❌ Lỗi lưu lịch trình: $e');
      throw e;
    }
  }

  /// Đọc tất cả lịch trình của user
  static Future<List<DietPlan>> getAllPlans() async {
    try {
      final snapshot = await _db
          .collection('diet_plans')
          .doc(_userId)
          .collection('plans')
          .orderBy('createdAt', descending: true)
          .get();

      List<DietPlan> plans = [];

      for (var doc in snapshot.docs) {
        final data = doc.data();
        final planId = doc.id;

        // Đọc schedule của plan này
        final scheduleSnapshot = await _db
            .collection('diet_plans')
            .doc(_userId)
            .collection('plans')
            .doc(planId)
            .collection('schedule')
            .orderBy('day')
            .get();

        List<DailyMealPlan> schedule = [];
        for (var dayDoc in scheduleSnapshot.docs) {
          final dayData = dayDoc.data();
          schedule.add(DailyMealPlan(
            day: dayData['day'],
            breakfast: _foodFromMap(dayData['breakfast']),
            lunch: _foodFromMap(dayData['lunch']),
            dinner: _foodFromMap(dayData['dinner']),
            snack: _foodFromMap(dayData['snack']),
          ));
        }

        plans.add(DietPlan(
          goal: data['goal'],
          durationDays: data['durationDays'],
          dailyCalorieTarget: data['dailyCalorieTarget'],
          schedule: schedule,
        ));
      }

      return plans;
    } catch (e) {
      print('❌ Lỗi đọc lịch trình: $e');
      return [];
    }
  }

  /// Helper: chuyển Map thành FoodItem
  static dynamic _foodFromMap(Map<String, dynamic> map) {
    // Trả về object tạm thời (vì FoodItem cần constructor)
    return {
      'name': map['name'],
      'calories': map['calories'],
      'servingSize': map['servingSize'],
    };
  }
}