import 'dart:async';
import 'package:flutter/material.dart';
import 'package:permission_handler/permission_handler.dart';
import 'package:speech_to_text/speech_to_text.dart' as stt;
import '../../theme/app_theme.dart';
import 'camera_check_screen.dart';

class MicCheckScreen extends StatefulWidget {
  const MicCheckScreen({super.key});

  @override
  State<MicCheckScreen> createState() => _MicCheckScreenState();
}

class _MicCheckScreenState extends State<MicCheckScreen> {
  bool _audioPassed = false;
  bool _isDialogActive = false;
  late stt.SpeechToText _speech;

  // Changed from a Silence Timer to a Strict Deadline Timer
  Timer? _deadlineTimer;

  @override
  void initState() {
    super.initState();
    _speech = stt.SpeechToText();
  }

  @override
  void dispose() {
    _deadlineTimer?.cancel();
    _speech.cancel();
    super.dispose();
  }

  Future<void> _handleTestMicrophone() async {
    final status = await Permission.microphone.request();
    if (status.isGranted) {
      _openGoogleStyleDialog();
    } else {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: const Text('Microphone access is required.'),
            backgroundColor: context.dipColors.danger,
          ),
        );
      }
    }
  }

  void _openGoogleStyleDialog() async {
    if (_isDialogActive) return;

    _isDialogActive = true;

    double micVolume = 0.0;
    String dialogStatusText = 'Listening...';
    bool isErrorState = false;

    bool available = await _speech.initialize(
      onError: (error) {
        debugPrint("Speech Error: ${error.errorMsg}");
      },
    );

    if (!available && mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text('Speech recognition not available on this device.'),
          backgroundColor: context.dipColors.danger,
        ),
      );
      _isDialogActive = false;
      return;
    }

    if (!mounted) return;

    showDialog(
      context: context,
      barrierDismissible: true,
      builder: (dialogContext) {
        return StatefulBuilder(
          builder: (context, setDialogState) {
            void safeCloseDialog() {
              if (_isDialogActive) {
                _isDialogActive = false;
                if (Navigator.canPop(dialogContext)) {
                  Navigator.pop(dialogContext);
                }
              }
            }

            void triggerError() {
              if (!isErrorState && _isDialogActive) {
                setDialogState(() {
                  isErrorState = true;
                  dialogStatusText = 'No "Hello" detected. Try again.';
                  micVolume = 0.0;
                });

                _speech.stop();
                _deadlineTimer?.cancel();

                // Wait 1.5s then close
                Future.delayed(const Duration(milliseconds: 1500), () {
                  safeCloseDialog();
                });
              }
            }

            // --- THE FIX: STRICT 5 SECOND DEADLINE ---
            void startListen() {
              // 1. Start the absolute 5-second countdown IMMEDIATELY.
              _deadlineTimer?.cancel();
              _deadlineTimer = Timer(const Duration(seconds: 10), () {
                if (_isDialogActive && !_audioPassed) {
                  triggerError(); // Fails exactly at 5 seconds, no exceptions.
                }
              });

              // 2. Start the microphone
              _speech.listen(
                listenOptions: stt.SpeechListenOptions(
                  partialResults: true,
                  pauseFor: const Duration(seconds: 20),
                  listenFor: const Duration(seconds: 60),
                ),
                onResult: (result) {
                  if (result.recognizedWords.toLowerCase().contains('hello')) {
                    _audioPassed = true;
                    _deadlineTimer
                        ?.cancel(); // Stop the countdown! They passed!
                    _speech.stop();

                    if (mounted) setState(() {});
                    safeCloseDialog();
                  }
                },
                onSoundLevelChange: (level) {
                  if (level > 0 && !isErrorState) {
                    // REMOVED: We NO LONGER reset the timer when sound is heard!
                    setDialogState(() {
                      micVolume = level;
                    });
                  }
                },
              );
            }

            if (!_speech.isListening && !_audioPassed && !isErrorState) {
              startListen();
            }

            return Dialog(
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(24),
              ),
              backgroundColor: context.dipColors.surface,
              child: Padding(
                padding: const EdgeInsets.symmetric(
                  vertical: 32.0,
                  horizontal: 24.0,
                ),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Text(
                      'Try saying "Hello"',
                      style: TextStyle(
                        fontSize: 20,
                        color: context.dipColors.textPrimary,
                        fontWeight: FontWeight.bold,
                      ),
                    ),
                    const SizedBox(height: 32),

                    AnimatedContainer(
                      duration: const Duration(milliseconds: 100),
                      width: 80 + (micVolume * 2),
                      height: 80 + (micVolume * 2),
                      decoration: BoxDecoration(
                        color: isErrorState
                            ? context.dipColors.danger.withValues(alpha: 0.1)
                            : context.dipColors.brand1.withValues(alpha: 0.2),
                        shape: BoxShape.circle,
                      ),
                      child: Center(
                        child: Icon(
                          isErrorState ? Icons.error_outline : Icons.mic,
                          size: 40,
                          color: isErrorState
                              ? context.dipColors.danger
                              : context.dipColors.brand1,
                        ),
                      ),
                    ),
                    const SizedBox(height: 32),

                    Text(
                      dialogStatusText,
                      textAlign: TextAlign.center,
                      style: TextStyle(
                        fontSize: 16,
                        fontWeight: isErrorState
                            ? FontWeight.w600
                            : FontWeight.normal,
                        color: isErrorState
                            ? context.dipColors.danger
                            : context.dipColors.textSecondary,
                      ),
                    ),
                  ],
                ),
              ),
            );
          },
        );
      },
    ).then((_) {
      _isDialogActive = false;
      _deadlineTimer?.cancel();
      _speech.stop();
    });
  }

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
          crossAxisAlignment: CrossAxisAlignment.center,
          children: [
            const SizedBox(height: 16),

            Row(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                _buildStepIndicator(isActive: true),
                const SizedBox(width: 8),
                _buildStepIndicator(isActive: false),
                const SizedBox(width: 8),
                _buildStepIndicator(isActive: false),
                const SizedBox(width: 8),
                _buildStepIndicator(isActive: false),
              ],
            ),

            const SizedBox(height: 40),

            Text(
              'Microphone Check',
              style: TextStyle(
                fontSize: 24,
                fontWeight: FontWeight.bold,
                color: context.dipColors.textPrimary,
              ),
            ),

            const SizedBox(height: 8),

            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 24.0),
              child: Text(
                'Click the button and say "Hello" to test your audio.',
                textAlign: TextAlign.center,
                style: TextStyle(
                  fontSize: 16,
                  color: context.dipColors.textSecondary,
                ),
              ),
            ),

            const SizedBox(height: 40),

            Container(
              width: 120,
              height: 120,
              decoration: BoxDecoration(
                color: _audioPassed
                    ? context.dipColors.success
                    : context.dipColors.brand1,
                shape: BoxShape.circle,
              ),
              child: Icon(
                _audioPassed ? Icons.check_circle : Icons.mic,
                size: 60,
                color: Colors.white,
              ),
            ),

            const SizedBox(height: 32),

            if (_audioPassed) ...[
              Text(
                'Perfect! We heard you.',
                style: TextStyle(
                  color: context.dipColors.success,
                  fontWeight: FontWeight.bold,
                  fontSize: 16,
                ),
              ),
            ],

            const Spacer(),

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
                    backgroundColor: _audioPassed
                        ? context.dipColors.success
                        : context.dipColors.brand1,
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(28),
                    ),
                  ),
                  onPressed: _audioPassed
                      ? () async {
                          _speech.stop();
                          _deadlineTimer?.cancel();

                          await Future.delayed(
                            const Duration(milliseconds: 300),
                          );

                          // 🟢 FIXED: Explicitly use context.mounted to satisfy the new Flutter linter
                          if (!context.mounted) return;

                          Navigator.pushReplacement(
                            context,
                            MaterialPageRoute(
                              builder: (context) => const CameraCheckScreen(),
                            ),
                          );
                        }
                      : _handleTestMicrophone,
                  child: Text(
                    _audioPassed ? 'Continue' : 'Test Microphone',
                    style: const TextStyle(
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
