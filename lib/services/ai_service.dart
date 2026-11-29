import 'dart:convert';
import 'package:http/http.dart' as http;
import 'package:flutter_dotenv/flutter_dotenv.dart';
import 'package:shared_preferences/shared_preferences.dart';
import '../models/food_item.dart';
import '../models/user_profile.dart';

class AIService {
  static const String _geminiPrefKey = 'nutrimate_gemini_api_key';
  static String? _cachedKey;

  // Danh sách các model Gemini Flash ưu tiên
  static const List<String> _models = [
    'gemini-flash-latest',
    'gemini-flash-lite-latest',
    'gemini-3.8-flash',
  ];

  /// Lấy Gemini API key từ SharedPreferences hoặc file .env
  static Future<String> getApiKey() async {
    if (_cachedKey != null && _cachedKey!.isNotEmpty) {
      return _cachedKey!;
    }
    final prefs = await SharedPreferences.getInstance();
    final localKey = prefs.getString(_geminiPrefKey);
    if (localKey != null && localKey.trim().isNotEmpty) {
      _cachedKey = localKey.trim();
      return _cachedKey!;
    }

    final envKey = dotenv.env['GEMINI_API_KEY'] ?? dotenv.env['OPENAI_API_KEY'] ?? '';
    _cachedKey = envKey.trim();
    return _cachedKey!;
  }

  /// Cập nhật API key mới vào bộ nhớ thiết bị
  static Future<void> saveApiKey(String key) async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(_geminiPrefKey, key.trim());
    _cachedKey = key.trim();
  }

  static bool _isPlaceholder(String key) {
    return key.isEmpty ||
        key == 'YOUR_GEMINI_API_KEY_HERE' ||
        key == 'YOUR_OPENAI_API_KEY_HERE';
  }

  /// 🍽 Nhận diện món ăn từ ảnh (Google Gemini Vision)
  static Future<FoodItem> recognizeFoodFromImage(String base64Image) async {
    final apiKey = await getApiKey();

    if (_isPlaceholder(apiKey)) {
      return FoodItem(
        id: 'ai-${DateTime.now().millisecondsSinceEpoch}',
        name: 'Món ăn nhận diện (Demo)',
        calories: 350,
        protein: 20,
        carbs: 40,
        fat: 12,
        servingSize: '1 phần',
        emoji: '🍽️',
      );
    }

    Exception? lastError;

    // Thử lần lượt các model Flash để đảm bảo luôn phản hồi mượt mà
    for (final model in _models) {
      try {
        final url = Uri.parse(
          'https://generativelanguage.googleapis.com/v1beta/models/$model:generateContent?key=$apiKey',
        );

        final response = await http.post(
          url,
          headers: {
            'Content-Type': 'application/json',
            'X-goog-api-key': apiKey,
          },
          body: jsonEncode({
            'system_instruction': {
              'parts': [
                {
                  'text':
                      'Bạn là chuyên gia dinh dưỡng giàu kinh nghiệm. Hãy phân tích hình ảnh món ăn và trả về định dạng JSON duy nhất như sau: '
                      '{"name":"tên món tiếng Việt","calories":số_calo,"protein":số_gam_protein,"carbs":số_gam_carbs,"fat":số_gam_fat,"servingSize":"khẩu phần ước tính (ví dụ: 1 tô, 1 đĩa 150g)","emoji":"emoji món ăn phù hợp"}. '
                      'Chỉ trả về chuỗi JSON thuần túy, tuyệt đối không thêm markdown hay giải thích gì thêm.',
                }
              ]
            },
            'contents': [
              {
                'role': 'user',
                'parts': [
                  {'text': 'Phân tích món ăn trong ảnh và ước tính dinh dưỡng.'},
                  {
                    'inline_data': {
                      'mime_type': 'image/jpeg',
                      'data': base64Image,
                    }
                  }
                ]
              }
            ],
            'generationConfig': {
              'response_mime_type': 'application/json',
              'temperature': 0.2,
            }
          }),
        );

        if (response.statusCode == 200) {
          final data = jsonDecode(response.body);
          final rawContent = data['candidates']?[0]?['content']?['parts']?[0]?['text'] ?? '{}';

          String cleanedJson = rawContent.trim();
          if (cleanedJson.startsWith('```json')) {
            cleanedJson = cleanedJson.substring(7);
          }
          if (cleanedJson.startsWith('```')) {
            cleanedJson = cleanedJson.substring(3);
          }
          if (cleanedJson.endsWith('```')) {
            cleanedJson = cleanedJson.substring(0, cleanedJson.length - 3);
          }
          cleanedJson = cleanedJson.trim();

          final parsed = jsonDecode(cleanedJson);
          return FoodItem(
            id: 'ai-${DateTime.now().millisecondsSinceEpoch}',
            name: parsed['name'] ?? 'Món ăn nhận diện',
            calories: (parsed['calories'] ?? 0).toDouble(),
            protein: (parsed['protein'] ?? 0).toDouble(),
            carbs: (parsed['carbs'] ?? 0).toDouble(),
            fat: (parsed['fat'] ?? 0).toDouble(),
            servingSize: parsed['servingSize'] ?? '1 phần',
            emoji: parsed['emoji'] ?? '🍽️',
          );
        } else if (response.statusCode == 503) {
          // Model quá tải tạm thời, thử model tiếp theo trong danh sách
          continue;
        } else {
          final err = jsonDecode(response.body);
          final errMsg = err['error']?['message'] ?? 'Status ${response.statusCode}';
          lastError = Exception('Gemini API Error: $errMsg');
        }
      } catch (e) {
        lastError = Exception(e.toString());
      }
    }

    throw lastError ?? Exception('Không thể phân tích ảnh món ăn lúc này.');
  }

  /// 💬 Chat với AI dinh dưỡng (NutriBot qua Gemini Flash)
  static Future<String> chat(String message, UserProfile? profile) async {
    final apiKey = await getApiKey();

    if (_isPlaceholder(apiKey)) {
      return '''🤖 (Chế độ Demo)

Bạn hỏi: "$message"

💡 Mẹo dinh dưỡng chung:
• Ăn đủ protein (1.6-2g/kg cân nặng)
• Uống 2-3 lít nước/ngày
• Ngủ đủ 7-8 tiếng
• Bổ sung nhiều rau xanh và chất xơ''';
    }

    final profileInfo = profile != null
        ? 'Tên: ${profile.name}, Tuổi: ${profile.age}, Giới tính: ${profile.gender}, Cân nặng: ${profile.weightKg}kg, Chiều cao: ${profile.heightCm}cm, Hoạt động: ${profile.activityLevel}, Mục tiêu: ${profile.goal}'
        : 'Chưa có thông tin cụ thể';

    String? lastErrorMsg;

    // Thử lần lượt các model Flash
    for (final model in _models) {
      try {
        final url = Uri.parse(
          'https://generativelanguage.googleapis.com/v1beta/models/$model:generateContent?key=$apiKey',
        );

        final response = await http.post(
          url,
          headers: {
            'Content-Type': 'application/json',
            'X-goog-api-key': apiKey,
          },
          body: jsonEncode({
            'system_instruction': {
              'parts': [
                {
                  'text':
                      'Bạn là NutriBot - chuyên gia và trợ lý dinh dưỡng cá nhân thông minh bằng tiếng Việt. '
                      'Hồ sơ người dùng: $profileInfo. '
                      'Hãy trả lời người dùng một cách chu đáo, ngắn gọn, dễ hiểu, tích cực và có căn cứ khoa học dinh dưỡng.'
                }
              ]
            },
            'contents': [
              {
                'role': 'user',
                'parts': [
                  {'text': message}
                ]
              }
            ],
            'generationConfig': {
              'temperature': 0.7,
              'maxOutputTokens': 1000,
            }
          }),
        );

        if (response.statusCode == 200) {
          final data = jsonDecode(response.body);
          final reply = data['candidates']?[0]?['content']?['parts']?[0]?['text'];
          return reply ?? 'NutriBot không phản hồi được nội dung này.';
        } else if (response.statusCode == 503) {
          // Model quá tải tạm thời, tự động chuyển model dự phòng
          continue;
        } else {
          final err = jsonDecode(response.body);
          lastErrorMsg = err['error']?['message'] ?? 'Lỗi kết nối (${response.statusCode})';
        }
      } catch (e) {
        lastErrorMsg = e.toString();
      }
    }

    return '❌ Lỗi kết nối Gemini: ${lastErrorMsg ?? "Không thể kết nối đến máy chủ AI."}';
  }

  /// 📅 Gợi ý thực đơn cá nhân hóa
  static Future<String> suggestMealPlan(UserProfile? profile) async {
    return await chat(
      'Hãy gợi ý cho tôi thực đơn chi tiết 1 ngày (Sáng, Trưa, Tối, Phụ) phù hợp với mục tiêu thể trạng của tôi, kèm ước tính calo cho từng bữa.',
      profile,
    );
  }
}
