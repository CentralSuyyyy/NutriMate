import 'package:flutter/material.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import '../models/user_profile.dart';
import '../models/nutrition_target.dart';
import '../services/storage_service.dart';
import '../services/nutrition_service.dart';

class UserProvider extends ChangeNotifier {
  UserProfile? _profile;
  NutritionTarget? _target;
  bool _isLoading = true;

  UserProfile? get profile => _profile;
  NutritionTarget? get target => _target;
  bool get isLoading => _isLoading;

  // ID user tạm thời (sau này dùng Firebase Auth UID)
  static const String _userId = 'current_user';

  /// Load profile - Ưu tiên Firebase, fallback về local
  Future<void> loadProfile() async {
    _isLoading = true;
    notifyListeners();

    try {
      // 1. Thử tải từ Firebase trước
      final doc = await FirebaseFirestore.instance
          .collection('users')
          .doc(_userId)
          .get();

      if (doc.exists) {
        final data = doc.data()!;
        _profile = UserProfile(
          name: data['name'] ?? '',
          age: data['age'] ?? 0,
          gender: data['gender'] ?? 'male',
          weightKg: (data['weightKg'] ?? 0).toDouble(),
          heightCm: (data['heightCm'] ?? 0).toDouble(),
          activityLevel: data['activityLevel'] ?? 'moderate',
          goal: data['goal'] ?? 'maintain',
        );
        print('☁️ Đã tải profile từ Firebase');
      } else {
        // 2. Firebase chưa có → tải từ local
        _profile = await StorageService.getProfile();
        print('📱 Đã tải profile từ local');
      }

      // 3. Tính target
      if (_profile != null) {
        _target = NutritionService.calculateTarget(_profile!);
      }
    } catch (e) {
      print('⚠️ Lỗi Firebase, dùng local: $e');
      // Fallback về local nếu Firebase lỗi
      _profile = await StorageService.getProfile();
      if (_profile != null) {
        _target = NutritionService.calculateTarget(_profile!);
      }
    }

    _isLoading = false;
    notifyListeners();
  }

  /// Update profile - Lưu cả Firebase và local
  Future<void> updateProfile(UserProfile profile) async {
    _profile = profile;
    _target = NutritionService.calculateTarget(profile);

    // 1. Lưu local (backup)
    await StorageService.saveProfile(profile);

    // 2. Lưu lên Firebase
    try {
      await FirebaseFirestore.instance
          .collection('users')
          .doc(_userId)
          .set({
        'name': profile.name,
        'age': profile.age,
        'gender': profile.gender,
        'weightKg': profile.weightKg,
        'heightCm': profile.heightCm,
        'activityLevel': profile.activityLevel,
        'goal': profile.goal,
        'updatedAt': FieldValue.serverTimestamp(),
      });
      print('✅ Đã đồng bộ profile lên Firebase');
    } catch (e) {
      print('❌ Lỗi lưu Firebase: $e');
      // Không throw, app vẫn hoạt động với local
    }

    notifyListeners();
  }

  /// Reset profile - Xóa cả Firebase và local
  Future<void> reset() async {
    _profile = null;
    _target = null;

    final emptyProfile = UserProfile(
      name: '',
      age: 0,
      gender: 'male',
      weightKg: 0,
      heightCm: 0,
      activityLevel: 'moderate',
      goal: 'maintain',
    );

    // Xóa local
    await StorageService.saveProfile(emptyProfile);

    // Xóa Firebase
    try {
      await FirebaseFirestore.instance
          .collection('users')
          .doc(_userId)
          .delete();
      print('🗑️ Đã xóa profile trên Firebase');
    } catch (e) {
      print('⚠️ Lỗi xóa Firebase: $e');
    }

    notifyListeners();
  }
}