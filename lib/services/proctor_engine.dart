import 'dart:async';
import 'package:flutter/material.dart';

// 🟢 NEW: Data class to structure your RAG reporting data later
class MalpracticeLog {
  final DateTime timestamp;
  final int questionIndex;
  final String violationReason;
  final int strikeNumber;

  MalpracticeLog({
    required this.timestamp,
    required this.questionIndex,
    required this.violationReason,
    required this.strikeNumber,
  });

  Map<String, dynamic> toJson() => {
    "timestamp": timestamp.toIso8601String(),
    "questionIndex": questionIndex,
    "violationReason": violationReason,
    "strikeNumber": strikeNumber,
  };
}

class ProctorEngine with WidgetsBindingObserver {
  final BuildContext context;

  // 🟢 UPDATED: The callback now passes the evidence log back to the main screen!
  final Function(List<MalpracticeLog> evidenceLog) onAutoSubmit;

  int _strikes = 0;
  bool _isDisposed = false;
  bool _isMonitoring = false;
  bool _isWarningActive = false;

  // 🟢 NEW: The Evidence Array
  final List<MalpracticeLog> _evidenceLog = [];

  Timer? _noFaceTimer;
  Timer? _multiFaceTimer;
  Timer? _lookingAwayTimer;

  // 🟢 NEW: Voice memory parameters to prevent pause-resets
  DateTime? _firstMultiVoiceDetection;
  Timer? _voiceCooldownTimer;

  ProctorEngine({required this.context, required this.onAutoSubmit}) {
    WidgetsBinding.instance.addObserver(this);
  }

  void startMonitoring() {
    _isMonitoring = true;
    debugPrint("Proctor Engine: Monitoring Started");
  }

  // 🔴 LIFECYCLE MONITOR
  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (_isDisposed || !_isMonitoring || _isWarningActive) return;

    if (state == AppLifecycleState.inactive ||
        state == AppLifecycleState.paused) {
      // Backgrounding is so severe, we log it as happening on the "current" unknown question (pass -1 or 0)
      registerMalpractice(
        reason: "App backgrounded or minimized. You must stay in the app.",
        currentQuestionIndex: 0,
      );
    }
  }

  // 🔴 FACE MONITOR
  void processFaceState({
    required int faceCount,
    required bool isLookingAway,
    required int
    currentQuestionIndex, // 🟢 NEW: We must know what question they are on
  }) {
    if (_isDisposed || !_isMonitoring || _isWarningActive) return;

    if (faceCount == 0) {
      _multiFaceTimer?.cancel();
      _lookingAwayTimer?.cancel();

      if (_noFaceTimer == null || !_noFaceTimer!.isActive) {
        _noFaceTimer = Timer(const Duration(seconds: 3), () {
          registerMalpractice(
            reason: "Face not visible in the frame for over 3 seconds.",
            currentQuestionIndex: currentQuestionIndex,
          );
        });
      }
    } else if (faceCount > 1) {
      _noFaceTimer?.cancel();
      _lookingAwayTimer?.cancel();

      if (_multiFaceTimer == null || !_multiFaceTimer!.isActive) {
        _multiFaceTimer = Timer(const Duration(seconds: 3), () {
          registerMalpractice(
            reason: "Multiple faces detected in the frame for over 3 seconds.",
            currentQuestionIndex: currentQuestionIndex,
          );
        });
      }
    } else if (faceCount == 1) {
      _noFaceTimer?.cancel();
      _multiFaceTimer?.cancel();

      if (isLookingAway) {
        if (_lookingAwayTimer == null || !_lookingAwayTimer!.isActive) {
          _lookingAwayTimer = Timer(const Duration(seconds: 3), () {
            registerMalpractice(
              reason: "Looking away from the screen for over 3 seconds.",
              currentQuestionIndex: currentQuestionIndex,
            );
          });
        }
      } else {
        _lookingAwayTimer?.cancel();
      }
    }
  }

  // 🔴 VOICE MONITOR WITH PERSISTENT MEMORY
  void processAudioState({
    required bool multipleVoicesDetected,
    required int currentQuestionIndex,
  }) {
    if (_isDisposed || !_isMonitoring || _isWarningActive) return;

    if (multipleVoicesDetected) {
      // 1. Cancel the cooldown timer because a voice was heard again
      _voiceCooldownTimer?.cancel();

      // 2. Lock in the absolute timestamp when the malpractice window started
      _firstMultiVoiceDetection ??= DateTime.now();

      // 3. Evaluate if they have been breaking the rules for 3 seconds cumulative
      if (DateTime.now().difference(_firstMultiVoiceDetection!).inSeconds >=
          3) {
        registerMalpractice(
          reason: "Multiple distinct voices detected in the background.",
          currentQuestionIndex: currentQuestionIndex,
        );
        _firstMultiVoiceDetection =
            null; // Flush memory state after registering strike
      }

      // 4. Start a 4-second cooldown. If they stay completely quiet, wipe the slate clean.
      _voiceCooldownTimer = Timer(const Duration(seconds: 4), () {
        _firstMultiVoiceDetection = null;
      });
    }
  }

  void _cancelTimers() {
    _noFaceTimer?.cancel();
    _multiFaceTimer?.cancel();
    _lookingAwayTimer?.cancel();

    // 🟢 Clear voice memory architecture safely
    _voiceCooldownTimer?.cancel();
    _firstMultiVoiceDetection = null;
  }

  // ⚙️ THE STRIKE SYSTEM
  // 🟢 UPDATED: Now requires the question index and saves to the log
  void registerMalpractice({
    required String reason,
    required int currentQuestionIndex,
  }) {
    if (_isDisposed || !_isMonitoring || _isWarningActive) return;

    _cancelTimers();
    _isWarningActive = true;
    _strikes++;

    // 🟢 SAVE TO EVIDENCE LOG
    _evidenceLog.add(
      MalpracticeLog(
        timestamp: DateTime.now(),
        questionIndex: currentQuestionIndex,
        violationReason: reason,
        strikeNumber: _strikes,
      ),
    );

    if (_strikes >= 3) {
      _triggerAutoSubmit(reason);
    } else {
      _showWarningModal(reason, _strikes);
    }
  }

  // 🟢 FIXED: Visible Text for 1st and 2nd Warnings
  void _showWarningModal(String reason, int strikeNumber) {
    showDialog(
      context: context,
      barrierDismissible: false,
      builder: (BuildContext dialogContext) {
        return AlertDialog(
          backgroundColor: Colors.white,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(16),
          ),
          title: Row(
            children: [
              const Icon(
                Icons.warning_amber_rounded,
                color: Colors.red,
                size: 32,
              ),
              const SizedBox(width: 8),
              Text(
                "Warning $strikeNumber of 3",
                style: const TextStyle(
                  color: Colors.red,
                  fontWeight: FontWeight.bold,
                ),
              ),
            ],
          ),
          // 🟢 THE FIX: Added TextStyle to force the text to be black!
          content: Text(
            "$reason\n\nThis is a strict violation. If you reach 3 warnings, your interview will automatically submit.",
            style: const TextStyle(
              color: Colors.black, // Forces visibility on the white background
              fontSize: 16,
            ),
          ),
          actions: [
            ElevatedButton(
              style: ElevatedButton.styleFrom(
                backgroundColor: Colors.red,
                foregroundColor: Colors.white,
              ),
              onPressed: () {
                Navigator.of(dialogContext).pop();
                // Resume monitoring 2 seconds after they click 'I Understand'
                Future.delayed(const Duration(seconds: 2), () {
                  if (!_isDisposed) {
                    _isWarningActive = false;
                  }
                });
              },
              child: const Text("I Understand"),
            ),
          ],
        );
      },
    );
  }

  // 🟢 FUTURE-PROOF FIX: Safe Dialog Close & Visible Text
  void _triggerAutoSubmit(String finalReason) {
    _isWarningActive = true; 

    showDialog(
      context: context,
      barrierDismissible: false,
      builder: (BuildContext dialogContext) {
        return PopScope(
          canPop: false,
          child: AlertDialog(
            backgroundColor: Colors.white,
            title: const Text("Interview Terminated", style: TextStyle(color: Colors.red, fontWeight: FontWeight.bold)),
            content: Text(
              "You have reached 3 malpractice violations:\n$finalReason\n\nYour interview is being automatically submitted.",
              // 🟢 THE FIX: Force the text to be black so it doesn't disappear in Dark Mode!
              style: const TextStyle(color: Colors.black, fontSize: 16), 
            ),
          ),
        );
      },
    );

    // Wait exactly 3 seconds for the user to read the penalty
    Future.delayed(const Duration(seconds: 3), () {
      if (context.mounted) {
        // 🟢 1. Close the dialog cleanly using the root navigator
        Navigator.of(context, rootNavigator: true).pop();
        
        // 🟢 2. Tell the main screen to submit
        onAutoSubmit(_evidenceLog); 
      }
    });
  }

  // 🟢 NEW: Allow the main screen to fetch the log if they finish legally
  List<MalpracticeLog> getFinalEvidenceLog() {
    return _evidenceLog;
  }

  void dispose() {
    _isDisposed = true;
    _cancelTimers();
    WidgetsBinding.instance.removeObserver(this);
  }
}
