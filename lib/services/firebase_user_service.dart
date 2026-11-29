import 'package:cloud_firestore/cloud_firestore.dart';
import '../models/user_profile.dart';

class FirebaseUserService {
  static final FirebaseFirestore _db = FirebaseFirestore.instance;
  static const String _userId = 'current_user'; // Tạm thời, sau này dùng Firebase Auth

  /// Lưu profile người dùng
  static Future<void> saveProfile(UserProfile profile) async {
    try {
      await _db.collection('users').doc(_userId).set({
        'name': profile.name,
        'age': profile.age,
        'gender': profile.gender,
        'weightKg': profile.weightKg,
        'heightCm': profile.heightCm,
        'activityLevel': profile.activityLevel,
        'goal': profile.goal,
        'createdAt': FieldValue.serverTimestamp(),
      });
      print('✅ Đã lưu profile lên Firebase');
    } catch (e) {
      print('❌ Lỗi lưu profile: $e');
      throw e;
    }
  }

  /// Đọc profile từ Firebase
  static Future<UserProfile?> getProfile() async {
    try {
      final doc = await _db.collection('users').doc(_userId).get();
      
      if (doc.exists) {
        final data = doc.data()!;
        return UserProfile(
          name: data['name'],
          age: data['age'],
          gender: data['gender'],
          weightKg: data['weightKg'].toDouble(),
          heightCm: data['heightCm'].toDouble(),
          activityLevel: data['activityLevel'],
          goal: data['goal'],
        );
      }
      return null;
    } catch (e) {
      print('❌ Lỗi đọc profile: $e');
      return null;
    }
  }
}