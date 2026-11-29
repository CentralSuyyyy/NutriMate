import 'dart:math';
import '../models/diet_plan.dart';
import '../models/food_item.dart';
import '../models/user_profile.dart';
import 'nutrition_service.dart';
import 'food_database.dart';

class PlanGeneratorService {
  static DietPlan generatePlan(UserProfile profile, int days, String goal) {
    print('🔧 Generating plan for $days days, goal: $goal');
    
    // 1. Tính toán mục tiêu calo
    final tdee = NutritionService.calculateTDEE(profile);
    int dailyTarget = tdee;

    if (goal == 'lose') {
      dailyTarget = tdee - 500;
    } else if (goal == 'gain') {
      dailyTarget = tdee + 300;
    }

    if (dailyTarget < 1200) dailyTarget = 1200;
    
    print('📊 TDEE: $tdee, Daily Target: $dailyTarget');

    // 2. Lấy tất cả món ăn và SHUFFLE (xáo trộn ngẫu nhiên)
    final allFoods = List<FoodItem>.from(FoodDatabase.foods);
    
    if (allFoods.isEmpty) {
      throw Exception('Database món ăn trống!');
    }

    print('📦 Tổng số món ăn: ${allFoods.length}');

    // 3. Phân loại món ăn thông minh theo bữa
    final breakfastFoods = allFoods.where((f) {
      final name = f.name.toLowerCase();
      // Bữa sáng: tinh bột nhẹ, dễ ăn
      return name.contains('bánh mì') || 
             name.contains('xôi') || 
             name.contains('phở') ||
             name.contains('bún') ||
             name.contains('cơm') ||
             name.contains('trứng') ||
             name.contains('sữa') ||
             name.contains('chuối');
    }).toList();

    final lunchFoods = allFoods.where((f) {
      final name = f.name.toLowerCase();
      // Bữa trưa: nhiều đạm, no lâu
      return f.protein >= 15 || 
             name.contains('gà') ||
             name.contains('thịt') ||
             name.contains('cá') ||
             name.contains('tôm') ||
             name.contains('đậu') ||
             name.contains('cơm');
    }).toList();

    final dinnerFoods = allFoods.where((f) {
      final name = f.name.toLowerCase();
      // Bữa tối: ít calo, nhẹ bụng
      return f.calories < 300 ||
             name.contains('rau') ||
             name.contains('cà') ||
             name.contains('dưa') ||
             name.contains('cá') ||
             name.contains('canh');
    }).toList();

    final snackFoods = allFoods.where((f) {
      final name = f.name.toLowerCase();
      // Ăn vặt: trái cây, sữa, nhẹ
      return f.calories < 200 && (
        name.contains('chuối') ||
        name.contains('táo') ||
        name.contains('cam') ||
        name.contains('sữa') ||
        name.contains('trứng') ||
        name.contains('dưa hấu')
      );
    }).toList();

    // Fallback: nếu danh sách rỗng, dùng allFoods
    final safeBreakfast = breakfastFoods.isNotEmpty ? breakfastFoods : allFoods;
    final safeLunch = lunchFoods.isNotEmpty ? lunchFoods : allFoods;
    final safeDinner = dinnerFoods.isNotEmpty ? dinnerFoods : allFoods;
    final safeSnack = snackFoods.isNotEmpty ? snackFoods : allFoods;

    print('🌅 Breakfast: ${safeBreakfast.length}');
    print('☀️ Lunch: ${safeLunch.length}');
    print('🌙 Dinner: ${safeDinner.length}');
    print('🍎 Snack: ${safeSnack.length}');

    // 4. Tạo lịch trình với RANDOM thực sự (khác nhau mỗi ngày)
    final random = Random();
    final List<DailyMealPlan> schedule = [];

    // Track món đã dùng để tránh lặp quá nhiều
    final Set<String> usedBreakfast = {};
    final Set<String> usedLunch = {};
    final Set<String> usedDinner = {};
    final Set<String> usedSnack = {};

    for (int i = 1; i <= days; i++) {
      // Chọn món ngẫu nhiên, ưu tiên món chưa dùng
      FoodItem pickUnique(List<FoodItem> pool, Set<String> used) {
        // Lọc món chưa dùng
        final available = pool.where((f) => !used.contains(f.name)).toList();
        final source = available.isNotEmpty ? available : pool;
        final food = source[random.nextInt(source.length)];
        used.add(food.name);
        return food;
      }

      final b = pickUnique(safeBreakfast, usedBreakfast);
      final p = pickUnique(safeLunch, usedLunch);
      final v = pickUnique(safeDinner, usedDinner);
      final s = pickUnique(safeSnack, usedSnack);

      schedule.add(DailyMealPlan(
        day: i,
        breakfast: b,
        lunch: p,
        dinner: v,
        snack: s,
      ));
    }

    print('✅ Created $days days schedule - ĐA DẠNG!');

    return DietPlan(
      goal: goal,
      durationDays: days,
      dailyCalorieTarget: dailyTarget,
      schedule: schedule,
    );
  }
}