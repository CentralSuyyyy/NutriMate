import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'package:flutter_dotenv/flutter_dotenv.dart';
import 'package:http/http.dart' as http;
import 'package:shared_preferences/shared_preferences.dart';
import '../models/food_item.dart';
import '../models/user_profile.dart';
import 'nutrition_service.dart';

/// Lỗi AI với thông điệp thân thiện để hiển thị trực tiếp cho người dùng.
class AIException implements Exception {
  final String message;
  final int? statusCode;
  const AIException(this.message, {this.statusCode});

  @override
  String toString() => message;
}

class AIService {
  static const String _geminiPrefKey = 'nutrimate_gemini_api_key';
  static const String _baseUrl =
      'https://generativelanguage.googleapis.com/v1beta/models';
  static const Duration _timeout = Duration(seconds: 30);
  static const int _maxHistoryMessages = 10;

  /// Dùng alias "-latest" để không phải đổi code mỗi khi Google ra bản mới.
  /// Model đầu tiên là ưu tiên, các model sau là dự phòng.
  static const List<String> _models = [
    'gemini-flash-latest',
    'gemini-flash-lite-latest',
  ];

  static String? _cachedKey;

  // ───────────────────────── API key ─────────────────────────

  /// Lấy key theo thứ tự: SharedPreferences -> file .env -> --dart-define.
  static Future<String> getApiKey() async {
    if (_cachedKey != null && _cachedKey!.isNotEmpty) return _cachedKey!;

    final prefs = await SharedPreferences.getInstance();
    final localKey = prefs.getString(_geminiPrefKey)?.trim() ?? '';
    if (localKey.isNotEmpty) {
      _cachedKey = localKey;
      return localKey;
    }

    final envKey =
        dotenv.isInitialized ? (dotenv.env['GEMINI_API_KEY'] ?? '').trim() : '';
    if (envKey.isNotEmpty) {
      _cachedKey = envKey;
      return envKey;
    }

    // Cách thay thế: flutter run --dart-define=GEMINI_API_KEY=xxxx
    const defineKey = String.fromEnvironment('GEMINI_API_KEY');
    _cachedKey = defineKey.trim();
    return _cachedKey!;
  }

  static Future<void> saveApiKey(String key) async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(_geminiPrefKey, key.trim());
    _cachedKey = key.trim();
  }

  static bool _isPlaceholder(String key) =>
      key.isEmpty || key.toUpperCase().startsWith('YOUR_');

  // ───────────────────────── Lõi gọi API ─────────────────────────

  /// Gọi generateContent với cơ chế: header-only key, timeout, thử lại 1 lần
  /// khi quá tải/giới hạn tốc độ, rồi chuyển sang model dự phòng.
  static Future<Map<String, dynamic>> _generate(
      Map<String, dynamic> body) async {
    final apiKey = await getApiKey();
    if (_isPlaceholder(apiKey)) {
      throw const AIException('Chưa cấu hình Gemini API key.');
    }

    AIException? lastError;

    for (final model in _models) {
      for (var attempt = 0; attempt < 2; attempt++) {
        try {
          final response = await http
              .post(
                Uri.parse('$_baseUrl/$model:generateContent'),
                headers: {
                  'Content-Type': 'application/json',
                  'x-goog-api-key': apiKey, // chỉ gửi qua header, không đưa vào URL
                },
                body: jsonEncode(body),
              )
              .timeout(_timeout);

          if (response.statusCode == 200) {
            return jsonDecode(utf8.decode(response.bodyBytes))
                as Map<String, dynamic>;
          }

          final status = response.statusCode;
          final detail = _extractErrorMessage(response.body);

          // Lỗi do key/yêu cầu: đổi model cũng không giúp được gì.
          if (status == 400 || status == 401 || status == 403) {
            throw AIException(
              status == 400
                  ? 'Yêu cầu không hợp lệ: $detail'
                  : 'API key không hợp lệ hoặc không có quyền: $detail',
              statusCode: status,
            );
          }

          lastError = AIException(
            status == 429
                ? 'Đã vượt giới hạn sử dụng AI, vui lòng thử lại sau ít phút.'
                : 'Máy chủ AI đang bận ($status).',
            statusCode: status,
          );

          // 429/5xx: đợi rồi thử lại 1 lần với cùng model; còn lại sang model khác.
          if ((status == 429 || status >= 500) && attempt == 0) {
            await Future.delayed(const Duration(seconds: 1));
            continue;
          }
          break;
        } on TimeoutException {
          lastError = const AIException('AI phản hồi quá chậm, vui lòng thử lại.');
          break;
        } on SocketException {
          throw const AIException('Không có kết nối mạng.');
        } on http.ClientException {
          throw const AIException('Không có kết nối mạng.');
        }
      }
    }

    throw lastError ?? const AIException('Không thể kết nối tới AI lúc này.');
  }

  static String _extractErrorMessage(String body) {
    try {
      final err = jsonDecode(body);
      return (err['error']?['message'] ?? 'Lỗi không xác định').toString();
    } catch (_) {
      return 'Lỗi không xác định';
    }
  }

  /// Lấy văn bản từ phản hồi, xử lý trường hợp bị chặn/rỗng.
  static String _extractText(Map<String, dynamic> data) {
    final candidates = data['candidates'];
    if (candidates is! List || candidates.isEmpty) {
      final block = data['promptFeedback']?['blockReason'];
      throw AIException(block != null
          ? 'Nội dung bị AI từ chối xử lý ($block).'
          : 'AI không trả về nội dung.');
    }

    final parts = candidates.first['content']?['parts'];
    if (parts is! List || parts.isEmpty) {
      throw const AIException('AI không trả về nội dung.');
    }

    final text = parts
        .where((p) => p is Map && p['thought'] != true)
        .map((p) => (p['text'] ?? '').toString())
        .join()
        .trim();

    if (text.isEmpty) throw const AIException('AI không trả về nội dung.');
    return text;
  }

  static double _num(dynamic v, {double min = 0, double max = 100000}) {
    final n = (v is num) ? v.toDouble() : double.tryParse('$v') ?? 0;
    return n.clamp(min, max).toDouble();
  }

  // ───────────────────────── Nhận diện món ăn ─────────────────────────

  static const Map<String, dynamic> _foodSchema = {
    'type': 'OBJECT',
    'properties': {
      'isFood': {'type': 'BOOLEAN'},
      'name': {'type': 'STRING'},
      'calories': {'type': 'NUMBER'},
      'protein': {'type': 'NUMBER'},
      'carbs': {'type': 'NUMBER'},
      'fat': {'type': 'NUMBER'},
      'servingSize': {'type': 'STRING'},
      'emoji': {'type': 'STRING'},
    },
    'required': [
      'isFood',
      'name',
      'calories',
      'protein',
      'carbs',
      'fat',
      'servingSize',
      'emoji'
    ],
  };

  /// 🍽 Nhận diện món ăn từ ảnh. Ném [AIException] nếu thất bại.
  static Future<FoodItem> recognizeFoodFromImage(
    String base64Image, {
    String mimeType = 'image/jpeg',
  }) async {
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

    final data = await _generate({
      'systemInstruction': {
        'parts': [
          {
            'text': 'Bạn là chuyên gia dinh dưỡng. Phân tích ảnh và ước tính '
                'dinh dưỡng cho TOÀN BỘ phần ăn nhìn thấy trong ảnh. '
                'Tên món bằng tiếng Việt. calories tính bằng kcal; '
                'protein, carbs, fat tính bằng gram. '
                'Nếu ảnh không có đồ ăn/thức uống, đặt isFood=false và các số bằng 0.'
          }
        ]
      },
      'contents': [
        {
          'role': 'user',
          'parts': [
            {'text': 'Phân tích món ăn trong ảnh và ước tính dinh dưỡng.'},
            {
              'inlineData': {'mimeType': mimeType, 'data': base64Image}
            }
          ]
        }
      ],
      'generationConfig': {
        'responseMimeType': 'application/json',
        'responseSchema': _foodSchema,
        'temperature': 0.2,
      },
    });

    final raw = _extractText(data);
    final Map<String, dynamic> parsed;
    try {
      parsed = jsonDecode(raw) as Map<String, dynamic>;
    } catch (_) {
      throw const AIException('Không đọc được kết quả nhận diện, hãy thử ảnh khác.');
    }

    if (parsed['isFood'] == false) {
      throw const AIException('Không thấy món ăn trong ảnh, hãy chụp rõ hơn.');
    }

    final name = (parsed['name'] ?? '').toString().trim();
    return FoodItem(
      id: 'ai-${DateTime.now().millisecondsSinceEpoch}',
      name: name.isEmpty ? 'Món ăn nhận diện' : name,
      calories: _num(parsed['calories'], max: 5000),
      protein: _num(parsed['protein'], max: 500),
      carbs: _num(parsed['carbs'], max: 1000),
      fat: _num(parsed['fat'], max: 500),
      servingSize: (parsed['servingSize'] ?? '1 phần').toString(),
      emoji: (parsed['emoji'] ?? '🍽️').toString(),
    );
  }

  // ───────────────────────── Chat NutriBot ─────────────────────────

  static String _profileSummary(UserProfile? p) {
    if (p == null) return 'Chưa có thông tin hồ sơ.';
    // Cố ý KHÔNG gửi tên người dùng lên AI: không cần thiết cho tư vấn.
    final buf = StringBuffer(
        'Tuổi ${p.age}, giới tính ${p.gender == 'male' ? 'nam' : 'nữ'}, '
        '${p.weightKg}kg, ${p.heightCm}cm, mức vận động ${p.activityLevel}, '
        'mục tiêu ${p.goal}.');
    try {
      final t = NutritionService.calculateTarget(p);
      buf.write(' Mục tiêu hằng ngày hiện tại của app: ${t.calories} kcal '
          '(protein ${t.protein}g, carbs ${t.carbs}g, fat ${t.fat}g).');
    } catch (_) {}
    return buf.toString();
  }

  static String _systemPrompt(UserProfile? profile) =>
      'Bạn là NutriBot, trợ lý dinh dưỡng cá nhân bằng tiếng Việt trong app NutriMate. '
      'Hồ sơ người dùng: ${_profileSummary(profile)} '
      'Quy tắc: trả lời ngắn gọn, dễ hiểu, thân thiện, dựa trên kiến thức dinh dưỡng '
      'phổ biến; ưu tiên món ăn Việt Nam; nói rõ số liệu calo chỉ là ước tính. '
      'Không chẩn đoán bệnh hay thay thế bác sĩ; nếu người dùng có bệnh lý, mang thai, '
      'dưới 18 tuổi hoặc có dấu hiệu rối loạn ăn uống, khuyên họ gặp chuyên gia y tế. '
      'Không khuyến khích ăn kiêng cực đoan hoặc mức năng lượng thấp hơn khoảng '
      '1200 kcal/ngày với nữ, 1500 kcal/ngày với nam. '
      'Chỉ trả lời các chủ đề liên quan đến dinh dưỡng, ăn uống, tập luyện và sức khỏe.';

  /// 💬 Chat với NutriBot. [history] là danh sách {'role': 'user'|'ai', 'content': ...}
  /// của các tin nhắn TRƯỚC [message]. Luôn trả về chuỗi (kể cả khi lỗi) để UI cũ không vỡ.
  static Future<String> chat(
    String message,
    UserProfile? profile, {
    List<Map<String, String>> history = const [],
  }) async {
    final apiKey = await getApiKey();
    if (_isPlaceholder(apiKey)) {
      return '''🤖 (Chế độ Demo)

Bạn hỏi: "$message"

💡 Mẹo dinh dưỡng chung:
• Ăn đủ protein (1.6-2g/kg cân nặng)
• Uống 2-3 lít nước/ngày
• Ngủ đủ 7-8 tiếng
• Bổ sung nhiều rau xanh và chất xơ

(Thêm GEMINI_API_KEY để dùng AI thật.)''';
    }

    // Giữ ngữ cảnh hội thoại, giới hạn số tin để tiết kiệm token.
    final recent = history.length > _maxHistoryMessages
        ? history.sublist(history.length - _maxHistoryMessages)
        : history;

    final contents = <Map<String, dynamic>>[
      for (final m in recent)
        if ((m['content'] ?? '').trim().isNotEmpty)
          {
            'role': m['role'] == 'user' ? 'user' : 'model',
            'parts': [
              {'text': m['content']}
            ],
          },
      {
        'role': 'user',
        'parts': [
          {'text': message}
        ],
      },
    ];

    try {
      final data = await _generate({
        'systemInstruction': {
          'parts': [
            {'text': _systemPrompt(profile)}
          ]
        },
        'contents': contents,
        'generationConfig': {
          'temperature': 0.6,
          'maxOutputTokens': 1500,
        },
      });
      return _extractText(data);
    } on AIException catch (e) {
      return '❌ ${e.message}';
    } catch (_) {
      return '❌ Đã xảy ra lỗi không mong muốn, vui lòng thử lại.';
    }
  }

  // ───────────────────────── Gợi ý thực đơn ─────────────────────────

  /// 📅 Gợi ý thực đơn 1 ngày bám sát mục tiêu calo/macro đã tính trong app.
  static Future<String> suggestMealPlan(UserProfile? profile) async {
    var goalLine = '';
    if (profile != null) {
      final t = NutritionService.calculateTarget(profile);
      goalLine = ' Mục tiêu: khoảng ${t.calories} kcal, protein ${t.protein}g, '
          'carbs ${t.carbs}g, fat ${t.fat}g mỗi ngày.';
    }
    return chat(
      'Hãy gợi ý thực đơn chi tiết 1 ngày (Sáng, Trưa, Tối, Phụ) bằng món ăn Việt Nam '
      'dễ nấu, phù hợp thể trạng và mục tiêu của tôi.$goalLine '
      'Với mỗi bữa ghi rõ khẩu phần và ước tính calo, cuối cùng cộng tổng ngày.',
      profile,
    );
  }
}
