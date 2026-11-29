# NutriMate

Ứng dụng Flutter theo dõi dinh dưỡng: nhật ký ăn uống, quét món ăn bằng ảnh, chat với NutriBot (AI), thực đơn AI và lịch trình tăng/giảm cân.

## Cài đặt API key cho AI (Google Gemini)

Chat AI, thực đơn AI và nhận diện món ăn qua ảnh đều dùng Gemini. Mỗi thành viên dùng key riêng:

1. Lấy key tại https://aistudio.google.com/apikey
2. Tạo file `.env` ở thư mục gốc dự án (file này đã bị gitignore):

   ```
   cp .env.example .env
   ```

   rồi sửa dòng `GEMINI_API_KEY=` thành key của bạn.
3. Chạy `flutter pub get` và `flutter run`.

Cách khác không cần `.env`: `flutter run --dart-define=GEMINI_API_KEY=your_key`.

Nếu chưa có key, app chạy ở chế độ demo (trả lời mẫu).

> ⚠️ **Không bao giờ commit `.env` hoặc key thật.** Mọi thứ trong assets đều bị đóng gói vào file APK, vì vậy bản phát hành chính thức nên gọi AI qua backend thay vì để key trong app.

## Cấu trúc chính

- `lib/services/ai_service.dart`: gọi Gemini (chat, thực đơn, nhận diện ảnh)
- `lib/services/nutrition_service.dart`: tính BMR/TDEE và mục tiêu dinh dưỡng
- `lib/screens/`: các màn hình của app
