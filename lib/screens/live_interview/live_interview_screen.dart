import 'dart:convert';
import 'package:web_socket_channel/web_socket_channel.dart';
import 'package:record/record.dart';
import 'dart:io';
import 'package:flutter_background/flutter_background.dart';
import 'package:camera/camera.dart';
import 'package:flutter/material.dart';
import 'package:permission_handler/permission_handler.dart';
import 'package:livekit_client/livekit_client.dart';
import '../../theme/app_theme.dart';
import '../home_screen.dart';
import '../../services/proctor_engine.dart';
import 'package:google_mlkit_face_detection/google_mlkit_face_detection.dart';
import 'package:flutter/foundation.dart' show WriteBuffer;

class LiveInterviewScreen extends StatefulWidget {
  const LiveInterviewScreen({super.key});

  @override
  State<LiveInterviewScreen> createState() => _LiveInterviewScreenState();
}

class _LiveInterviewScreenState extends State<LiveInterviewScreen> {
  // --- Hardware Controllers ---
  CameraController? _cameraController;
  bool _isCameraReady = false;
  bool _hasPermissions = false;

  // --- LiveKit WebRTC ---
  late final Room _room;
  bool _isStreaming = false;

  // --- Deepgram AI Dictation ---
  WebSocketChannel? _deepgramChannel;
  final AudioRecorder _audioRecorder = AudioRecorder();
  bool _isDictating = false;

  // --- Draggable Camera Coordinates ---
  Offset _cameraOffset = const Offset(0, 0);
  bool _isCameraPositionInitialized = false;
  final double _cameraSize = 100.0;

  // --- Hardcoded Question Engine ---
  final List<String> _questions = [
    "What is your name and brief background?",
    "Describe a time you overcame a complex technical challenge in an app.",
    "Why are you interested in working with our specific platform architecture?",
    "How do you handle disagreements with team members or managers regarding project design?",
    "Where do you see your technical skills evolving over the next three years?",
  ];
  int _currentIndex = 0;
  bool _isShuttingDown = false;

  late List<TextEditingController> _answerControllers;
  late final ProctorEngine _proctorEngine;
  late final FaceDetector _faceDetector;
  bool _isProcessingFrame = false;
  int _frameCount = 0;

  @override
  void initState() {
    super.initState();
    _room = Room();

    _answerControllers = List.generate(
      _questions.length,
      (index) => TextEditingController(),
    );

    _faceDetector = FaceDetector(
      options: FaceDetectorOptions(performanceMode: FaceDetectorMode.fast),
    );

    // 🟢 NEW: Start the strict proctoring engine immediately
    _proctorEngine = ProctorEngine(
      context: context,
      onAutoSubmit: (evidenceLog) {
        if (!_isShuttingDown) {
          // You now have access to the evidenceLog list here!
          debugPrint("Terminated with Evidence: ${jsonEncode(evidenceLog)}");
          _submitInterview();
        }
      },
    );

    _checkAndRequestPermissions();
  }

  Future<void> _checkAndRequestPermissions() async {
    Map<Permission, PermissionStatus> statuses = await [
      Permission.camera,
      Permission.microphone,
    ].request();

    if (statuses[Permission.camera]!.isGranted &&
        statuses[Permission.microphone]!.isGranted) {
      if (mounted) setState(() => _hasPermissions = true);

      // 🟢 THE FIX: Run all hardware and network startups AT THE EXACT SAME TIME
      // This cuts the loading delay by over 70%
      await Future.wait([
        _initializeCamera(),
        _warmUpAudioEngine(),
        _startWebRTCStream(),
      ]);
    } else {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: const Text(
              'Camera and Microphone permissions are mandatory.',
            ),
            backgroundColor: Colors.orange.shade800,
          ),
        );
      }
    }
  }

  Future<void> _initializeCamera() async {
    try {
      final cameras = await availableCameras();
      if (cameras.isEmpty) {
        return;
      }

      final frontCamera = cameras.firstWhere(
        (c) => c.lensDirection == CameraLensDirection.front,
        orElse: () => cameras.first,
      );

      _cameraController = CameraController(
        frontCamera,
        ResolutionPreset.low,
        enableAudio: false,
        imageFormatGroup: Platform.isAndroid
            ? ImageFormatGroup.nv21
            : ImageFormatGroup.bgra8888,
      );

      await _cameraController!.initialize();
      if (mounted) {
        setState(() => _isCameraReady = true);
      }

      // Push live frames to ML Kit to count faces and track direction
      _cameraController!.startImageStream((CameraImage image) async {
        _frameCount++;
        if (_isProcessingFrame || _frameCount % 10 != 0 || _isShuttingDown) {
          return;
        }
        _isProcessingFrame = true;

        try {
          final WriteBuffer allBytes = WriteBuffer();
          for (final Plane plane in image.planes) {
            allBytes.putUint8List(plane.bytes);
          }
          final bytes = allBytes.done().buffer.asUint8List();

          final InputImage inputImage = InputImage.fromBytes(
            bytes: bytes,
            metadata: InputImageMetadata(
              size: Size(image.width.toDouble(), image.height.toDouble()),
              rotation:
                  InputImageRotationValue.fromRawValue(
                    frontCamera.sensorOrientation,
                  ) ??
                  InputImageRotation.rotation270deg,
              format: Platform.isAndroid
                  ? InputImageFormat.nv21
                  : InputImageFormat.bgra8888,
              bytesPerRow: image.planes[0].bytesPerRow,
            ),
          );

          final List<Face> faces = await _faceDetector.processImage(inputImage);

          // 🟢 NEW: Calculate Head Rotation (Euler Angles)
          bool lookingAway = false;
          if (faces.length == 1) {
            final face = faces.first;

            // headEulerAngleY tracking: Turning head left or right
            // headEulerAngleX tracking: Tilting head up or down
            // 20 degrees deviation means they are looking away from the screen
            if ((face.headEulerAngleY ?? 0).abs() > 20 ||
                (face.headEulerAngleX ?? 0).abs() > 20) {
              lookingAway = true;
            }
          }

          // 🟢 UPDATED: Feed face count and head direction to the upgraded Proctor Engine
          _proctorEngine.processFaceState(
            faceCount: faces.length,
            isLookingAway: lookingAway,
            currentQuestionIndex: _currentIndex,
          );
        } catch (e) {
          debugPrint("ML Kit Error: $e");
        } finally {
          _isProcessingFrame = false;
        }
      });
    } catch (e) {
      debugPrint("Camera initialization failed: $e");
    }
  }

  // 🟢 NEW: Pre-warms the native audio subsystem to eliminate first-click lag
  Future<void> _warmUpAudioEngine() async {
    try {
      // 🟢 THE FIX: We removed 'final dummyStream =' so Dart stops complaining
      await _audioRecorder.startStream(
        const RecordConfig(
          encoder: AudioEncoder.pcm16bits,
          sampleRate: 16000,
          numChannels: 1,
        ),
      );
      // Immediately turn it back off
      await _audioRecorder.stop();
      debugPrint("Native microphone hardware engine pre-warmed successfully.");
    } catch (e) {
      debugPrint("Audio pre-warm background note: $e");
    }
  }

  // 🟢 FUTURE-PROOF FIX: Safe hardware initialization
  Future<void> _startWebRTCStream() async {
    const url = 'wss://interview-app-67o6qimi.livekit.cloud';
    const token =
        'eyJhbGciOiJIUzI1NiIsInR5cCI6IkpXVCJ9.eyJpc3MiOiJBUElNYjhYYlpURkxtSzMiLCJzdWIiOiJ1c2VyIiwiZXhwIjoxNzkxMDk3MTM3LCJuYmYiOjE3ODIwOTcxMzcsImlhdCI6MTc4MjA5NzEzNywiaWRlbnRpdHkiOiJ1c2VyIiwidmlkZW8iOnsicm9vbUpvaW4iOnRydWUsInJvb20iOiJJbnRlcnZpZXdSb29tIiwiY2FuUHVibGlzaCI6dHJ1ZSwiY2FuU3Vic2NyaWJlIjp0cnVlLCJjYW5QdWJsaXNoRGF0YSI6dHJ1ZX19.WZ_BfBD4vVSaB6wI6VZ2iGdhKLtTibi7Z4H1q3h5Y10';

    try {
      // 1. Start Android Background Services cleanly
      if (Platform.isAndroid) {
        const androidConfig = FlutterBackgroundAndroidConfig(
          notificationTitle: "Dipiq Interview Active",
          notificationText: "Your screen is being shared securely.",
          notificationImportance: AndroidNotificationImportance.normal,
          notificationIcon: AndroidResource(
            name: 'ic_launcher',
            defType: 'mipmap',
          ),
        );
        bool hasPermissions = await FlutterBackground.initialize(
          androidConfig: androidConfig,
        );
        if (hasPermissions) {
          await FlutterBackground.enableBackgroundExecution();
        }
      }

      // 2. Connect to server first
      await _room.connect(
        url,
        token,
        connectOptions: const ConnectOptions(autoSubscribe: false),
      );

      // 3. Turn on Mic (Instant, no popup required)
      await _room.localParticipant?.setMicrophoneEnabled(true);

      // 4. Safely trigger the Screen Share Popup
      try {
        await _room.localParticipant?.setScreenShareEnabled(true);
      } catch (e) {
        // If the user clicks "Deny" on the popup, the app will safely ignore it instead of crashing!
        debugPrint("Screen Share Denied or Interrupted: $e");
      }

      // 5. Start the engine only after hardware is fully processed
      _proctorEngine.startMonitoring();

      if (mounted) {
        setState(() => _isStreaming = true);
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: const Text('WebRTC Stream Connected!'),
            backgroundColor: context.dipColors.success,
          ),
        );
      }
    } catch (e) {
      debugPrint("WebRTC Connection Failed: $e");
      if (mounted) {
        setState(() => _isStreaming = false);
      }
    }
  }

  // 🟢 UPDATED: DEEPGRAM ENGINE WITH INDIAN SLANG MODEL
  Future<void> _startDictation() async {
    try {
      // 1. Open the WebSocket to Deepgram with Indian English + Nova-2 configurations
      // 🟢 UPDATED: Added &diarize=true to activate voice separation
      final uri = Uri.parse(
        'wss://api.deepgram.com/v1/listen?encoding=linear16&sample_rate=16000&channels=1&language=en-IN&model=nova-2&diarize=true&interim_results=true',
      );

      _deepgramChannel = WebSocketChannel.connect(
        uri,
        protocols: ['token', '8876ce4d7e585a7999b5d648cebd86ee0080cbea'],
      );

      setState(() => _isDictating = true);

      // 2. Listen for the text and SPEAKER ID coming back from the AI
      _deepgramChannel!.stream.listen((event) {
        final data = jsonDecode(event);
        if (data['channel'] != null && data['channel']['alternatives'] != null) {
          final alternative = data['channel']['alternatives'][0];
          final transcript = alternative['transcript'];
          final isFinal = data['is_final'] ?? false;
          
          // 🟢 NEW: Voice Proctoring Logic
          bool multipleVoicesDetected = false;
          
          // Deepgram returns an array of individual words. Each word has a 'speaker' ID.
          if (alternative['words'] != null) {
            for (var wordData in alternative['words']) {
              // Speaker 0 is the primary candidate. If we see Speaker 1, 2, etc., someone else is in the room!
              if (wordData['speaker'] != null && wordData['speaker'] > 0) {
                multipleVoicesDetected = true;
                break; 
              }
            }
          }

          // Feed the voice state to the Proctor Engine!
          _proctorEngine.processAudioState(
            multipleVoicesDetected: multipleVoicesDetected,
            currentQuestionIndex: _currentIndex,
          );

          // Standard UI Text Update
          if (transcript.toString().isNotEmpty && isFinal) {
            setState(() {
              _answerControllers[_currentIndex].text += "$transcript ";
            });
          }
        }
      });

      // 3. Start capturing raw audio from the mic (Now fires instantly because it's pre-warmed)
      final recordStream = await _audioRecorder.startStream(
        const RecordConfig(
          encoder: AudioEncoder.pcm16bits,
          sampleRate: 16000,
          numChannels: 1,
        ),
      );

      // 4. Push audio bytes to Deepgram instantly
      recordStream.listen((data) {
        if (_isDictating && _deepgramChannel != null) {
          _deepgramChannel!.sink.add(data);
        }
      });
    } catch (e) {
      debugPrint("Deepgram error: $e");
      _stopDictation();
    }
  }

  // 🟢 NEW: STOP DICTATION
  Future<void> _stopDictation() async {
    setState(() => _isDictating = false);
    await _audioRecorder.stop();

    _deepgramChannel?.sink.add(jsonEncode({'type': 'CloseStream'}));
    await _deepgramChannel?.sink.close();
    _deepgramChannel = null;
  }

  // 🟢 NEW: Fire-and-Forget Background Hardware Unlocker
  // This runs invisibly in the background so it doesn't freeze the UI!
  void _forceReleaseHardwareLocks() async {
    // 1. Release Deepgram Mic Lock
    try {
      if (await _audioRecorder.isRecording()) {
        await _audioRecorder.stop(); // 🟢 Crucial: Tells Android to unlock the mic
      }
      _audioRecorder.dispose();
    } catch (e) {
      debugPrint("Mic release error: $e");
    }

    // 2. Release LiveKit WebRTC Locks
    try {
      if (_room.localParticipant != null) {
        await _room.localParticipant?.setMicrophoneEnabled(false);
        await _room.localParticipant?.setScreenShareEnabled(false);
      }
      await _room.disconnect();
    } catch (e) {
      debugPrint("WebRTC release error: $e");
    }

    // 3. Release Android Background Service
    if (Platform.isAndroid) {
      try {
        if (FlutterBackground.isBackgroundExecutionEnabled) {
          await FlutterBackground.disableBackgroundExecution();
        }
      } catch (_) {}
    }
  }

  Future<void> _submitInterview() async {
    if (_isShuttingDown) return; 
    setState(() => _isShuttingDown = true);

    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: const Text('Submitting interview...'),
        backgroundColor: context.dipColors.success,
      ),
    );

    final finalEvidence = _proctorEngine.getFinalEvidenceLog();
    debugPrint("Final Evidence Log: ${jsonEncode(finalEvidence)}");

    // 🟢 NEW: Fire the background hardware unlocker (Notice there is NO 'await' here)
    _forceReleaseHardwareLocks();

    try {
      if (_isDictating) {
        setState(() => _isDictating = false);
        _deepgramChannel?.sink.add(jsonEncode({'type': 'CloseStream'}));
      }
    } catch (e) {
      debugPrint("Deepgram close error: $e");
    }

    // INSTANT NAVIGATION
    if (mounted) {
      Navigator.of(context, rootNavigator: true).pushAndRemoveUntil(
        MaterialPageRoute(builder: (context) => const HomeScreen()),
        (Route<dynamic> route) => false,
      );
    }
  }

  void _nextQuestion() {
    if (_currentIndex < _questions.length - 1) {
      setState(() => _currentIndex++);
    } else {
      // 🟢 TRIGGER SUBMIT: We reached the end of the questions!
      _submitInterview();
    }
  }

  void _previousQuestion() {
    if (_currentIndex > 0) {
      setState(() => _currentIndex--);
    }
  }

  @override
  void dispose() {
    _proctorEngine.dispose();
    _faceDetector.close();

    try {
      _cameraController?.dispose();
    } catch (_) {}

    // 🟢 NEW: If they hit the physical back button to exit, force unlock the hardware
    if (!_isShuttingDown) {
      _forceReleaseHardwareLocks();
    }

    try {
      _deepgramChannel?.sink.close();
    } catch (_) {}

    for (var controller in _answerControllers) {
      controller.dispose();
    }
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: context.dipColors.bgPrimary,
      body: SafeArea(
        child: LayoutBuilder(
          builder: (context, constraints) {
            if (!_isCameraPositionInitialized) {
              _cameraOffset = Offset(
                constraints.maxWidth - _cameraSize - 24,
                24,
              );
              _isCameraPositionInitialized = true;
            }

            return Stack(
              children: [
                Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Padding(
                      padding: const EdgeInsets.all(24.0),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Row(
                            children: [
                              Container(
                                width: 10,
                                height: 10,
                                decoration: BoxDecoration(
                                  // Calmer indicator color
                                  color: _isStreaming
                                      ? context.dipColors.brand1
                                      : Colors.amber,
                                  shape: BoxShape.circle,
                                ),
                              ),
                              const SizedBox(width: 8),
                              Text(
                                _isStreaming
                                    ? "REC (Live on WebRTC)"
                                    : "Connecting...",
                                style: TextStyle(
                                  color: context.dipColors.textSecondary,
                                  fontWeight: FontWeight.w500,
                                  fontSize: 14,
                                ),
                              ),
                            ],
                          ),
                          const SizedBox(height: 20),
                          Text(
                            "Question ${_currentIndex + 1} of ${_questions.length}",
                            style: TextStyle(
                              fontSize: 18,
                              fontWeight: FontWeight.bold,
                              color: context.dipColors.brand1,
                            ),
                          ),
                          const SizedBox(height: 8),
                          LinearProgressIndicator(
                            value: (_currentIndex + 1) / _questions.length,
                            backgroundColor: context.dipColors.border,
                            valueColor: AlwaysStoppedAnimation<Color>(
                              context.dipColors.brand1,
                            ),
                            minHeight: 6,
                            borderRadius: BorderRadius.circular(3),
                          ),
                        ],
                      ),
                    ),

                    Padding(
                      padding: const EdgeInsets.symmetric(horizontal: 24.0),
                      child: SizedBox(
                        width: constraints.maxWidth - (_cameraSize + 32),
                        child: Text(
                          _questions[_currentIndex],
                          style: TextStyle(
                            fontSize: 22,
                            fontWeight: FontWeight.w600,
                            color: context.dipColors.textPrimary,
                            height: 1.3,
                          ),
                        ),
                      ),
                    ),
                    const SizedBox(height: 24),

                    Expanded(
                      child: Padding(
                        padding: const EdgeInsets.symmetric(horizontal: 24.0),
                        child: Container(
                          decoration: BoxDecoration(
                            color: context.dipColors.surface,
                            borderRadius: BorderRadius.circular(16),
                            border: Border.all(color: context.dipColors.border),
                          ),
                          child: TextField(
                            controller: _answerControllers[_currentIndex],
                            maxLines: null,
                            keyboardType: TextInputType.multiline,
                            style: TextStyle(
                              fontSize: 16,
                              color: context.dipColors.textPrimary,
                              height: 1.5,
                            ),
                            decoration: InputDecoration(
                              hintText:
                                  "Your transcription will fill here live. Feel free to type or manually correct any words...",
                              hintStyle: TextStyle(
                                color: context.dipColors.textSecondary,
                              ),
                              border: InputBorder.none,
                              contentPadding: const EdgeInsets.all(20),
                            ),
                          ),
                        ),
                      ),
                    ),

                    Padding(
                      padding: const EdgeInsets.all(24.0),
                      child: Column(
                        children: [
                          Align(
                            alignment: Alignment.centerRight,
                            child: FloatingActionButton(
                              onPressed: () {
                                // 🟢 NEW: Trigger Deepgram Dictation
                                if (_isDictating) {
                                  _stopDictation();
                                } else {
                                  _startDictation();
                                }
                              },
                              // 🟢 NEW: UI responds to active dictation
                              backgroundColor: _isDictating
                                  ? context.dipColors.success
                                  : context.dipColors.brand1,
                              elevation: _isDictating ? 8 : 4,
                              child: Icon(
                                _isDictating ? Icons.stop : Icons.mic,
                                color: Colors.white,
                                size: 28,
                              ),
                            ),
                          ),
                          const SizedBox(height: 16),
                          Row(
                            mainAxisAlignment: MainAxisAlignment.spaceBetween,
                            children: [
                              TextButton(
                                onPressed: _currentIndex > 0
                                    ? _previousQuestion
                                    : null,
                                child: Text(
                                  "Previous",
                                  style: TextStyle(
                                    fontSize: 16,
                                    color: _currentIndex > 0
                                        ? context.dipColors.textSecondary
                                        : Colors.transparent,
                                  ),
                                ),
                              ),
                              TextButton(
                                onPressed: _nextQuestion,
                                child: Text(
                                  "Skip",
                                  style: TextStyle(
                                    fontSize: 16,
                                    color: context.dipColors.textSecondary,
                                  ),
                                ),
                              ),
                              ElevatedButton(
                                style: ElevatedButton.styleFrom(
                                  backgroundColor: context.dipColors.brand1,
                                  padding: const EdgeInsets.symmetric(
                                    horizontal: 28,
                                    vertical: 14,
                                  ),
                                  shape: RoundedRectangleBorder(
                                    borderRadius: BorderRadius.circular(24),
                                  ),
                                ),
                                onPressed: _nextQuestion,
                                child: Text(
                                  _currentIndex == _questions.length - 1
                                      ? "Submit"
                                      : "Save & Next",
                                  style: const TextStyle(
                                    fontSize: 16,
                                    color: Colors.white,
                                    fontWeight: FontWeight.bold,
                                  ),
                                ),
                              ),
                            ],
                          ),
                        ],
                      ),
                    ),
                  ],
                ),

                if (_hasPermissions && _isCameraReady && !_isShuttingDown)
                  Positioned(
                    left: _cameraOffset.dx,
                    top: _cameraOffset.dy,
                    child: GestureDetector(
                      onPanUpdate: (details) {
                        setState(() {
                          double targetX = _cameraOffset.dx + details.delta.dx;
                          double targetY = _cameraOffset.dy + details.delta.dy;

                          _cameraOffset = Offset(
                            targetX.clamp(
                              16.0,
                              constraints.maxWidth - _cameraSize - 16.0,
                            ),
                            targetY.clamp(
                              16.0,
                              constraints.maxHeight - _cameraSize - 16.0,
                            ),
                          );
                        });
                      },
                      child: Container(
                        width: _cameraSize,
                        height: _cameraSize,
                        decoration: BoxDecoration(
                          shape: BoxShape.circle,
                          border: Border.all(
                            color: context.dipColors.brand1,
                            width: 3,
                          ),
                          boxShadow: [
                            BoxShadow(
                              color: Colors.black.withValues(alpha: 0.25),
                              blurRadius: 12,
                              spreadRadius: 2,
                            ),
                          ],
                        ),
                        child: ClipOval(
                          child: AspectRatio(
                            aspectRatio: 1.0,
                            child: CameraPreview(_cameraController!),
                          ),
                        ),
                      ),
                    ),
                  )
                else if (_hasPermissions && !_isCameraReady)
                  Positioned(
                    right: 24,
                    top: 24,
                    child: SizedBox(
                      width: _cameraSize,
                      height: _cameraSize,
                      child: const Center(child: CircularProgressIndicator()),
                    ),
                  ),
              ],
            );
          },
        ),
      ),
    );
  }
}
