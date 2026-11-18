import 'package:flutter/material.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import '../models/diet_plan.dart';
import '../models/user_profile.dart';
import '../services/plan_generator_service.dart';

class PlanProvider extends ChangeNotifier {
  DietPlan? _currentPlan;
  bool _isGenerating = false;
  String? _errorMessage;

  DietPlan? get currentPlan => _currentPlan;
  bool get isGenerating => _isGenerating;
  String? get errorMessage => _errorMessage;

  // ID user tạm thời (sau này dùng Firebase Auth UID)
  static const String _userId = 'current_user';

  /// Tạo lịch trình mới và lưu lên Firebase
  Future<void> generateNewPlan(UserProfile profile, int days, String goal) async {
    _isGenerating = true;
    _errorMessage = null;
    notifyListeners();

    try {
      // 1. Tạo lịch trình ngay lập tức (đồng bộ)
      _currentPlan = PlanGeneratorService.generatePlan(profile, days, goal);
      
      // 2. Cập nhật UI ngay để người dùng không phải chờ lâu
      notifyListeners();
      print('✅ Tạo lịch trình thành công: ${_currentPlan!.schedule.length} ngày');

      // 3. Lưu lên Firebase ở nền (background)
      await _savePlanToFirebase(_currentPlan!);

      _isGenerating = false;
      notifyListeners();
    } catch (e) {
      _isGenerating = false;
      _errorMessage = 'Lỗi: $e';
      notifyListeners();
      print('❌ Lỗi tạo lịch trình: $e');
    }
  }

  /// Hàm phụ trợ: Lưu DietPlan lên Firestore
  Future<void> _savePlanToFirebase(DietPlan plan) async {
    try {
      final planId = DateTime.now().millisecondsSinceEpoch.toString();

      // Chuyển đổi danh sách ngày thành List<Map> để lưu gọn trong 1 document
      final scheduleData = plan.schedule.map((dayPlan) {
        return {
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
        };
      }).toList();

      await FirebaseFirestore.instance
          .collection('diet_plans')
          .doc(_userId)
          .collection('plans')
          .doc(planId)
          .set({
        'goal': plan.goal,
        'durationDays': plan.durationDays,
        'dailyCalorieTarget': plan.dailyCalorieTarget,
        'createdAt': FieldValue.serverTimestamp(),
        'schedule': scheduleData, // Lưu toàn bộ lịch trình trong 1 document
      });

      print('☁️ Đã lưu lịch trình lên Firebase (ID: $planId)');
    } catch (e) {
      print('⚠️ Lỗi lưu Firebase (app vẫn hoạt động bình thường): $e');
      // Không throw lỗi để không làm crash app, vì UI đã hiển thị dữ liệu local
    }
  }

  /// (Tùy chọn) Tải lịch trình gần nhất từ Firebase
  Future<void> loadLatestPlan() async {
    try {
      final snapshot = await FirebaseFirestore.instance
          .collection('diet_plans')
          .doc(_userId)
          .collection('plans')
          .orderBy('createdAt', descending: true)
          .limit(1)
          .get();

      if (snapshot.docs.isNotEmpty) {
        final data = snapshot.docs.first.data();
        print('☁️ Đã tải lịch trình từ Firebase');
        // Ở đây bạn có thể parse data ngược lại thành DietPlan nếu cần
        // Hiện tại app đang tạo mới mỗi lần nên chưa cần parse phức tạp
      }
    } catch (e) {
      print('⚠️ Lỗi tải lịch trình từ Firebase: $e');
    }
  }

  void clearPlan() {
    _currentPlan = null;
    _errorMessage = null;
    notifyListeners();
  }
}