import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import '../providers/user_provider.dart';
import '../providers/plan_provider.dart';
import '../services/plan_generator_service.dart';
import 'plan_detail_screen.dart';

class CreatePlanScreen extends StatefulWidget {
  const CreatePlanScreen({super.key});

  @override
  State<CreatePlanScreen> createState() => _CreatePlanScreenState();
}

class _CreatePlanScreenState extends State<CreatePlanScreen> {
  String _selectedGoal = 'lose';
  int _selectedDays = 7;

  @override
  Widget build(BuildContext context) {
    final userProvider = context.watch<UserProvider>();
    final planProvider = context.watch<PlanProvider>();

    if (userProvider.profile == null) {
      return const Scaffold(body: Center(child: Text('Vui lòng thiết lập hồ sơ trước')));
    }

    return Scaffold(
      appBar: AppBar(
        title: const Text('Tạo lịch trình'),
        backgroundColor: const Color(0xFF4CAF50),
        foregroundColor: Colors.white,
      ),
      body: Padding(
        padding: const EdgeInsets.all(20),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            const Text('🎯 Mục tiêu của bạn là gì?', style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold)),
            const SizedBox(height: 12),
            Row(
              children: [
                Expanded(
                  child: ChoiceChip(
                    label: const Text('📉 Giảm cân'),
                    selected: _selectedGoal == 'lose',
                    onSelected: (v) => setState(() => _selectedGoal = 'lose'),
                    selectedColor: const Color(0xFF4CAF50),
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: ChoiceChip(
                    label: const Text('📈 Tăng cân'),
                    selected: _selectedGoal == 'gain',
                    onSelected: (v) => setState(() => _selectedGoal = 'gain'),
                    selectedColor: const Color(0xFFFF9800),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 30),
            const Text('⏱️ Thời gian thực hiện:', style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold)),
            const SizedBox(height: 12),
            Slider(
              value: _selectedDays.toDouble(),
              min: 3,
              max: 30,
              divisions: 9,
              label: '$_selectedDays ngày',
              activeColor: const Color(0xFF4CAF50),
              onChanged: (value) => setState(() => _selectedDays = value.round()),
            ),
            Text('Bạn muốn duy trì trong $_selectedDays ngày', textAlign: TextAlign.center, style: const TextStyle(color: Colors.grey)),
            
            const Spacer(),
            
            ElevatedButton(
              onPressed: planProvider.isGenerating ? null : () {
                print('🎯 Bắt đầu tạo lịch trình: $_selectedGoal, $_selectedDays ngày');
                
                planProvider.generateNewPlan(userProvider.profile!, _selectedDays, _selectedGoal);
                
                Future.delayed(const Duration(milliseconds: 100), () {
                  if (planProvider.currentPlan != null) {
                    print('✅ Plan đã tạo thành công!');
                    if (context.mounted) {
                      Navigator.push(
                        context,
                        MaterialPageRoute(builder: (context) => const PlanDetailScreen()),
                      );
                    }
                  } else {
                    print('❌ Plan vẫn null!');
                    if (context.mounted) {
                      ScaffoldMessenger.of(context).showSnackBar(
                        const SnackBar(
                          content: Text('Không tạo được lịch trình'),
                          backgroundColor: Colors.red,
                        ),
                      );
                    }
                  }
                });
              },
              style: ElevatedButton.styleFrom(
                backgroundColor: const Color(0xFF4CAF50),
                padding: const EdgeInsets.symmetric(vertical: 16),
                shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
              ),
              child: planProvider.isGenerating
                  ? const Row(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        SizedBox(width: 20, height: 20, child: CircularProgressIndicator(color: Colors.white, strokeWidth: 2)),
                        SizedBox(width: 10),
                        Text('Đang tính toán...', style: TextStyle(fontSize: 16)),
                      ],
                    )
                  : const Text('✨ Tạo lịch trình ngay', style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold)),
            ),
          ],
        ),
      ),
    );
  }
}