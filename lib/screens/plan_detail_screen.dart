import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import '../providers/plan_provider.dart';
import '../widgets/food_card.dart';

class PlanDetailScreen extends StatelessWidget {
  const PlanDetailScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final plan = context.watch<PlanProvider>().currentPlan;

    if (plan == null) {
      return const Scaffold(body: Center(child: Text('Không có dữ liệu lịch trình')));
    }

    final goalText = plan.goal == 'lose' ? 'Giảm cân' : 'Tăng cân';
    final goalColor = plan.goal == 'lose' ? const Color(0xFF4CAF50) : const Color(0xFFFF9800);

    return Scaffold(
      appBar: AppBar(
        title: const Text('Lịch trình chi tiết'),
        backgroundColor: goalColor,
        foregroundColor: Colors.white,
      ),
      body: Column(
        children: [
          // Header Summary
          Container(
            width: double.infinity,
            padding: const EdgeInsets.all(20),
            color: goalColor.withOpacity(0.1),
            child: Column(
              children: [
                Text('Mục tiêu: $goalText trong ${plan.durationDays} ngày', 
                    style: const TextStyle(fontSize: 18, fontWeight: FontWeight.bold)),
                const SizedBox(height: 8),
                Text('Mức calo mục tiêu mỗi ngày:', style: TextStyle(color: Colors.grey[700])),
                Text('${plan.dailyCalorieTarget} kcal', 
                    style: TextStyle(fontSize: 32, fontWeight: FontWeight.bold, color: goalColor)),
              ],
            ),
          ),
          
          // List of Days
          Expanded(
            child: ListView.builder(
              padding: const EdgeInsets.all(16),
              itemCount: plan.schedule.length,
              itemBuilder: (context, index) {
                final dayPlan = plan.schedule[index];
                return Card(
                  margin: const EdgeInsets.only(bottom: 16),
                  shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
                  child: ExpansionTile(
                    leading: CircleAvatar(
                      backgroundColor: goalColor,
                      child: Text('${dayPlan.day}', style: const TextStyle(color: Colors.white, fontWeight: FontWeight.bold)),
                    ),
                    title: Text('Ngày ${dayPlan.day}', style: const TextStyle(fontWeight: FontWeight.bold)),
                    subtitle: Text('Tổng: ${dayPlan.totalCalories} kcal'),
                    children: [
                      _MealRow(icon: '🌅', label: 'Sáng', food: dayPlan.breakfast),
                      _MealRow(icon: '☀️', label: 'Trưa', food: dayPlan.lunch),
                      _MealRow(icon: '🌙', label: 'Tối', food: dayPlan.dinner),
                      _MealRow(icon: '🍎', label: 'Phụ', food: dayPlan.snack),
                      const SizedBox(height: 12),
                    ],
                  ),
                );
              },
            ),
          ),
        ],
      ),
    );
  }
}

class _MealRow extends StatelessWidget {
  final String icon;
  final String label;
  final dynamic food; // Có thể là FoodItem

  const _MealRow({required this.icon, required this.label, required this.food});

  @override
  Widget build(BuildContext context) {
    return ListTile(
      leading: Text(icon, style: const TextStyle(fontSize: 24)),
      title: Text(food.name, style: const TextStyle(fontWeight: FontWeight.w600)),
      subtitle: Text('${food.servingSize} • ${food.calories.round()} kcal'),
      trailing: Text('${food.calories.round()} kcal', style: TextStyle(fontWeight: FontWeight.bold, color: Colors.green[700])),
    );
  }
}