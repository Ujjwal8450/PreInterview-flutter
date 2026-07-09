import 'package:flutter/material.dart';
import '../theme/app_theme.dart';
import '../services/auth_service.dart';
import 'login_screen.dart';
// 1. ADDED: Import the new Mic Check Screen
import 'pre_interview/mic_check_screen.dart'; 

class HomeScreen extends StatefulWidget {
  const HomeScreen({super.key});

  @override
  State<HomeScreen> createState() => _HomeScreenState();
}

class _HomeScreenState extends State<HomeScreen> {
  String _userName = 'Student';

  final List<Map<String, dynamic>> _interviews = [
    {
      'title': 'Senior Flutter Developer',
      'company': 'Tech Corp Innovations',
      'duration': '45 Mins',
      'date': 'Today, 3:00 PM',
      'status': 'Pending',
    },
    {
      'title': 'Mobile App Architect',
      'company': 'Global Systems Inc.',
      'duration': '60 Mins',
      'date': 'Tomorrow, 11:30 AM',
      'status': 'Pending',
    },
    {
      'title': 'UI/UX Mobile Engineer',
      'company': 'Creative Designs LLC',
      'duration': '30 Mins',
      'date': 'Oct 24, 10:00 AM',
      'status': 'Completed',
    },
  ];

  @override
  void initState() {
    super.initState();
    _loadUserData();
  }

  Future<void> _loadUserData() async {
    final details = await AuthService.getUserDetails();
    if (details['name'] != null && details['name']!.isNotEmpty) {
      setState(() {
        _userName = details['name']!;
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: context.dipColors.bgPrimary,
      appBar: AppBar(
        backgroundColor: context.dipColors.brand1,
        elevation: 0,
        title: Text(
          'Dipstick Dashboard',
          style: TextStyle(color: context.dipColors.textInverse),
        ),
        actions: [
          IconButton(
            icon: Icon(Icons.logout, color: context.dipColors.textInverse),
            onPressed: () async {
              await AuthService.logout();
              
              if (!context.mounted) return; 
              
              Navigator.pushReplacement(
                context,
                MaterialPageRoute(builder: (context) => const LoginScreen()),
              );
            },
          )
        ],
      ),
      body: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Padding(
            padding: const EdgeInsets.all(24.0),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  'Welcome back,',
                  style: TextStyle(
                    color: context.dipColors.textSecondary,
                    fontSize: 16,
                  ),
                ),
                const SizedBox(height: 4),
                Text(
                  _userName,
                  style: TextStyle(
                    color: context.dipColors.textPrimary,
                    fontSize: 28,
                    fontWeight: FontWeight.bold,
                  ),
                ),
                const SizedBox(height: 24),
                Text(
                  'Your Upcoming Interviews',
                  style: TextStyle(
                    color: context.dipColors.textPrimary,
                    fontSize: 18,
                    fontWeight: FontWeight.w600,
                  ),
                ),
              ],
            ),
          ),
          Expanded(
            child: ListView.builder(
              padding: const EdgeInsets.symmetric(horizontal: 24.0),
              itemCount: _interviews.length,
              itemBuilder: (context, index) {
                final interview = _interviews[index];
                final isCompleted = interview['status'] == 'Completed';

                return Container(
                  margin: const EdgeInsets.only(bottom: 16),
                  padding: const EdgeInsets.all(20),
                  decoration: BoxDecoration(
                    color: context.dipColors.surface,
                    borderRadius: BorderRadius.circular(16),
                    border: Border.all(color: context.dipColors.border),
                    boxShadow: [
                      BoxShadow(
                        color: Colors.black.withValues(alpha: 0.05),
                        blurRadius: 10,
                        offset: const Offset(0, 4),
                      ),
                    ],
                  ),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Container(
                            padding: const EdgeInsets.all(12),
                            decoration: BoxDecoration(
                              color: context.dipColors.brand1.withValues(alpha: 0.1),
                              borderRadius: BorderRadius.circular(12),
                            ),
                            child: Icon(
                              Icons.work_outline,
                              color: context.dipColors.brand1,
                            ),
                          ),
                          const SizedBox(width: 16),
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                  interview['title'],
                                  style: TextStyle(
                                    color: context.dipColors.textPrimary,
                                    fontSize: 18,
                                    fontWeight: FontWeight.bold,
                                  ),
                                ),
                                const SizedBox(height: 4),
                                Text(
                                  interview['company'],
                                  style: TextStyle(
                                    color: context.dipColors.textSecondary,
                                    fontSize: 14,
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ],
                      ),
                      const Padding(
                        padding: EdgeInsets.symmetric(vertical: 16),
                        child: Divider(height: 1),
                      ),
                      Row(
                        mainAxisAlignment: MainAxisAlignment.spaceBetween,
                        children: [
                          Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Row(
                                children: [
                                  Icon(Icons.calendar_today, size: 14, color: context.dipColors.textSecondary),
                                  const SizedBox(width: 6),
                                  Text(
                                    interview['date'],
                                    style: TextStyle(color: context.dipColors.textSecondary, fontSize: 13),
                                  ),
                                ],
                              ),
                              const SizedBox(height: 6),
                              Row(
                                children: [
                                  Icon(Icons.access_time, size: 14, color: context.dipColors.textSecondary),
                                  const SizedBox(width: 6),
                                  Text(
                                    interview['duration'],
                                    style: TextStyle(color: context.dipColors.textSecondary, fontSize: 13),
                                  ),
                                ],
                              ),
                            ],
                          ),
                          ElevatedButton(
                            // 2. UPDATED: Navigate to the Mic Check flow!
                            onPressed: isCompleted ? null : () {
                              Navigator.push(
                                context,
                                MaterialPageRoute(
                                  builder: (context) => const MicCheckScreen(),
                                ),
                              );
                            },
                            style: ElevatedButton.styleFrom(
                              backgroundColor: isCompleted ? context.dipColors.border : context.dipColors.brand1,
                              foregroundColor: isCompleted ? context.dipColors.textSecondary : context.dipColors.textInverse,
                              elevation: 0,
                              shape: RoundedRectangleBorder(
                                borderRadius: BorderRadius.circular(8),
                              ),
                            ),
                            child: Text(isCompleted ? 'Completed' : 'Start'),
                          ),
                        ],
                      ),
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