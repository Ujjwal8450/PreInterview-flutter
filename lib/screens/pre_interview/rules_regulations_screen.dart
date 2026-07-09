import 'package:flutter/material.dart';
import '../../theme/app_theme.dart';
import '../live_interview/live_interview_screen.dart';

class RulesRegulationsScreen extends StatefulWidget {
  const RulesRegulationsScreen({super.key});

  @override
  State<RulesRegulationsScreen> createState() => _RulesRegulationsScreenState();
}

class _RulesRegulationsScreenState extends State<RulesRegulationsScreen> {
  bool _isAgreed = false;

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: context.dipColors.bgPrimary,
      appBar: AppBar(
        backgroundColor: context.dipColors.bgPrimary,
        elevation: 0,
        leading: IconButton(
          icon: Icon(Icons.close, color: context.dipColors.textPrimary),
          onPressed: () => Navigator.pop(context),
        ),
      ),
      body: SafeArea(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const SizedBox(height: 16),

            // Step Indicators (All 4 are now active!)
            Row(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                _buildStepIndicator(isActive: true),
                const SizedBox(width: 8),
                _buildStepIndicator(isActive: true),
                const SizedBox(width: 8),
                _buildStepIndicator(isActive: true),
                const SizedBox(width: 8),
                _buildStepIndicator(isActive: true),
              ],
            ),

            const SizedBox(height: 40),

            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 24.0),
              child: Text(
                'Rules & Regulations',
                style: TextStyle(
                  fontSize: 28,
                  fontWeight: FontWeight.bold,
                  color: context.dipColors.textPrimary,
                ),
              ),
            ),

            const SizedBox(height: 32),

            // Rules List (Scrollable just in case on smaller screens)
            Expanded(
              child: SingleChildScrollView(
                padding: const EdgeInsets.symmetric(horizontal: 24.0),
                child: Column(
                  children: [
                    _buildRuleItem(
                      1,
                      'Your camera and audio will remain active during the entire assessment. Please stay in a quiet room.',
                    ),
                    const SizedBox(height: 24),
                    _buildRuleItem(
                      2,
                      'Do not switch apps, exit the app, minimize the screen, or open other tabs.',
                    ),
                    const SizedBox(height: 24),
                    _buildRuleItem(
                      3,
                      'Do not use mobile phones or any other secondary devices.',
                    ),
                    const SizedBox(height: 24),
                    _buildRuleItem(
                      4,
                      'Any suspicious activity will be flagged as malpractice and reported immediately.',
                    ),
                  ],
                ),
              ),
            ),

            // Agreement Checkbox
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 24.0),
              child: Row(
                children: [
                  SizedBox(
                    width: 24,
                    height: 24,
                    child: Checkbox(
                      value: _isAgreed,
                      activeColor: context.dipColors.brand1,
                      side: BorderSide(
                        color: context.dipColors.textPrimary,
                        width: 2,
                      ),
                      onChanged: (value) {
                        setState(() {
                          _isAgreed = value ?? false;
                        });
                      },
                    ),
                  ),
                  const SizedBox(width: 16),
                  Expanded(
                    child: Text(
                      'I have read and agree to all the rules.',
                      style: TextStyle(
                        fontSize: 16,
                        fontWeight: FontWeight.w500,
                        color: context.dipColors.textPrimary,
                      ),
                    ),
                  ),
                ],
              ),
            ),

            // Final Action Button
            Padding(
              padding: const EdgeInsets.symmetric(
                horizontal: 32.0,
                vertical: 32.0,
              ),
              child: SizedBox(
                width: double.infinity,
                height: 56,
                child: ElevatedButton(
                  style: ElevatedButton.styleFrom(
                    backgroundColor: _isAgreed
                        ? context.dipColors.brand1
                        : context.dipColors.brand1.withValues(alpha: 0.5),
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(28),
                    ),
                  ),
                  onPressed: _isAgreed
                      ? () {
                          debugPrint(
                            "Assessment Initiated! Moving to Live Interview...",
                          );
                          // 🟢 THE FIX: Navigate to the Live Interview Screen
                          Navigator.pushReplacement(
                            context,
                            MaterialPageRoute(
                              builder: (context) => const LiveInterviewScreen(),
                            ),
                          );
                        }
                      : null,
                  child: const Text(
                    'Start Assessment',
                    style: TextStyle(
                      fontSize: 16,
                      color: Colors.white,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  // Custom Widget to build the numbered list items exactly like the design
  Widget _buildRuleItem(int number, String text) {
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Container(
          width: 28,
          height: 28,
          decoration: BoxDecoration(
            color: context.dipColors.brand1.withValues(alpha: 0.2),
            shape: BoxShape.circle,
          ),
          child: Center(
            child: Text(
              number.toString(),
              style: TextStyle(
                color: context.dipColors.brand1,
                fontWeight: FontWeight.bold,
                fontSize: 14,
              ),
            ),
          ),
        ),
        const SizedBox(width: 16),
        Expanded(
          child: Text(
            text,
            style: TextStyle(
              fontSize: 16,
              color: context.dipColors.textSecondary,
              height: 1.4,
            ),
          ),
        ),
      ],
    );
  }

  Widget _buildStepIndicator({required bool isActive}) {
    return Container(
      height: 6,
      width: 40,
      decoration: BoxDecoration(
        color: isActive ? context.dipColors.brand1 : context.dipColors.border,
        borderRadius: BorderRadius.circular(3),
      ),
    );
  }
}
