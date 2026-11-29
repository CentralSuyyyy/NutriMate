import 'package:cloud_firestore/cloud_firestore.dart';

class FirebaseTestService {
  /// Test kết nối Firestore
  static Future<String> testConnection() async {
    try {
      print('🔌 Đang kết nối tới Firestore...');
      
      // Thử ghi dữ liệu
      await FirebaseFirestore.instance
          .collection('test')
          .doc('hello')
          .set({
        'message': 'Ket noi Firebase thanh cong tu Flutter!',
        'timestamp': FieldValue.serverTimestamp(),
      });

      // Thử đọc dữ liệu
      final doc = await FirebaseFirestore.instance
          .collection('test')
          .doc('hello')
          .get();

      if (doc.exists) {
        final message = doc.data()?['message'] ?? 'Khong co message';
        print('✅ KẾT NỐI THÀNH CÔNG!');
        return 'SUCCESS: $message';
      } else {
        return 'WARNING: Document khong ton tai';
      }
    } catch (e) {
      print('❌ LỖI KẾT NỐI: $e');
      return 'ERROR: $e';
    }
  }
}