import 'food_item.dart';

class DailyMealPlan {
  final int day;
  final FoodItem breakfast;
  final FoodItem lunch;
  final FoodItem dinner;
  final FoodItem snack;

  DailyMealPlan({
    required this.day,
    required this.breakfast,
    required this.lunch,
    required this.dinner,
    required this.snack,
  });

  int get totalCalories => (breakfast.calories + lunch.calories + dinner.calories + snack.calories).round();
}

class DietPlan {
  final String goal; // 'lose' hoặc 'gain'
  final int durationDays;
  final int dailyCalorieTarget;
  final List<DailyMealPlan> schedule;

  DietPlan({
    required this.goal,
    required this.durationDays,
    required this.dailyCalorieTarget,
    required this.schedule,
  });
}