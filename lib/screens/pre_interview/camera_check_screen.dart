import 'dart:io' show Platform;
import 'package:camera/camera.dart';
import 'package:flutter/foundation.dart' show WriteBuffer, kIsWeb;
import 'package:flutter/material.dart';
import 'package:google_mlkit_face_detection/google_mlkit_face_detection.dart';
import 'package:permission_handler/permission_handler.dart';
import '../../theme/app_theme.dart';
import 'doc_verification_screen.dart';

class CameraCheckScreen extends StatefulWidget {
  const CameraCheckScreen({super.key});

  @override
  State<CameraCheckScreen> createState() => _CameraCheckScreenState();
}

class _CameraCheckScreenState extends State<CameraCheckScreen> {
  CameraController? _controller;
  FaceDetector? _faceDetector;

  bool _isProcessing = false;
  int _frameCount = 0;
  bool _hasPermission = false;

  // 🟢 NEW: Liveness & State Tracking Variables
  int _faceCount = 0;
  bool _hasDetectedEyesClosed = false;
  bool _isVerified = false;
  String _instructionText = "Looking for your face...";
  Color _statusColor = Colors.orange;

  @override
  void initState() {
    super.initState();

    // WEB BYPASS: Instantly pass the checks and skip camera init
    if (kIsWeb) {
      _hasPermission = true;
      _faceCount = 1;
      _isVerified = true;
      _instructionText = "Web Test Mode: Verification Bypassed";
      _statusColor = Colors.green;
      return;
    }

    // MOBILE FLOW: Initialize real AI with Classification (needed for eyes)
    _faceDetector = FaceDetector(
      options: FaceDetectorOptions(
        enableClassification: true, 
        enableTracking: true,
        performanceMode: FaceDetectorMode.fast,
      ),
    );
    _requestPermissionAndStart();
  }

  Future<void> _requestPermissionAndStart() async {
    final status = await Permission.camera.request();
    if (status.isGranted) {
      if (mounted) setState(() => _hasPermission = true);
      _initializeCamera();
    } else {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text('Camera access is required.'),
            backgroundColor: Colors.orange, // Soft warning color
          ),
        );
      }
    }
  }

  Future<void> _initializeCamera() async {
    try {
      final cameras = await availableCameras();
      if (cameras.isEmpty) return;

      final front = cameras.firstWhere(
        (c) => c.lensDirection == CameraLensDirection.front,
        orElse: () => cameras.first,
      );

      _controller = CameraController(
        front,
        ResolutionPreset.medium, // Upgraded to medium for better eye detection
        enableAudio: false,
        imageFormatGroup: Platform.isAndroid
            ? ImageFormatGroup.nv21
            : ImageFormatGroup.bgra8888,
      );

      await _controller!.initialize();

      if (mounted) {
        _controller!.startImageStream((CameraImage image) async {
          _frameCount++;
          // Process every 10th frame to save battery
          if (_isProcessing || _frameCount % 10 != 0 || _isVerified) return;

          _isProcessing = true;

          try {
            final inputImage = _convertImageSafely(image, front);
            if (inputImage != null && _faceDetector != null) {
              final List<Face> faces = await _faceDetector!.processImage(inputImage);
              
              final Size imageSize = Size(image.width.toDouble(), image.height.toDouble());
              _evaluateLiveness(faces, imageSize);
            }
          } catch (e) {
            debugPrint("Face processing error: $e");
          } finally {
            _isProcessing = false;
          }
        });
        setState(() {});
      }
    } catch (e) {
      debugPrint("Camera Init Error: $e");
    }
  }

  // 🟢 NEW: The Liveness Engine
  void _evaluateLiveness(List<Face> faces, Size imageSize) {
    if (mounted && _faceCount != faces.length) {
      setState(() => _faceCount = faces.length);
    }

    if (faces.isEmpty) {
      _updateStatus("No face detected in frame", Colors.orange);
      _hasDetectedEyesClosed = false; 
      return;
    }

    if (faces.length > 1) {
      _updateStatus("Multiple faces detected! Must be alone.", Colors.orange);
      _hasDetectedEyesClosed = false;
      return;
    }

    final face = faces.first;

    // Distance Check
    final smallestImageDimension = imageSize.width < imageSize.height ? imageSize.width : imageSize.height;
    if (face.boundingBox.width < (smallestImageDimension * 0.25)) {
      _updateStatus("Please move closer to the camera", Colors.orange);
      return;
    }

    // Blink Sequence
    if (face.leftEyeOpenProbability != null && face.rightEyeOpenProbability != null) {
      final leftEye = face.leftEyeOpenProbability!;
      final rightEye = face.rightEyeOpenProbability!;

      if (leftEye < 0.2 && rightEye < 0.2) {
        _hasDetectedEyesClosed = true; // Eyes closed registered
      }

      if (_hasDetectedEyesClosed && leftEye > 0.75 && rightEye > 0.75) {
        // Blink complete!
        if (mounted) {
          setState(() {
            _isVerified = true;
            _instructionText = "Identity Verified!";
            _statusColor = context.dipColors.success;
          });
        }
        return;
      }

      if (!_hasDetectedEyesClosed) {
        _updateStatus("Please BLINK your eyes to verify", Colors.blue);
      } else {
        _updateStatus("Open your eyes...", Colors.blue);
      }
    }
  }

  void _updateStatus(String text, Color color) {
    if (_instructionText != text && mounted) {
      setState(() {
        _instructionText = text;
        _statusColor = color;
      });
    }
  }

  InputImage? _convertImageSafely(CameraImage image, CameraDescription camera) {
    if (kIsWeb) return null; 

    final WriteBuffer allBytes = WriteBuffer();
    for (final Plane plane in image.planes) {
      allBytes.putUint8List(plane.bytes);
    }
    final bytes = allBytes.done().buffer.asUint8List();

    final Size imageSize = Size(image.width.toDouble(), image.height.toDouble());
    final InputImageRotation rotation =
        InputImageRotationValue.fromRawValue(camera.sensorOrientation) ??
        InputImageRotation.rotation270deg;

    final InputImageFormat format = Platform.isAndroid
        ? InputImageFormat.nv21
        : InputImageFormat.bgra8888;

    return InputImage.fromBytes(
      bytes: bytes,
      metadata: InputImageMetadata(
        size: imageSize,
        rotation: rotation,
        format: format,
        bytesPerRow: image.planes[0].bytesPerRow,
      ),
    );
  }

  @override
  void dispose() {
    _faceDetector?.close();
    _controller?.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final bool isCameraReady = _hasPermission && _controller != null && _controller!.value.isInitialized;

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
                _buildStepIndicator(isActive: true),
                const SizedBox(width: 8),
                _buildStepIndicator(isActive: false),
                const SizedBox(width: 8),
                _buildStepIndicator(isActive: false),
              ],
            ),
            const SizedBox(height: 40),
            Text(
              'Camera Check',
              style: TextStyle(
                fontSize: 24,
                fontWeight: FontWeight.bold,
                color: context.dipColors.textPrimary,
              ),
            ),
            const SizedBox(height: 16),
            
            // 🟢 NEW: Dynamic Instruction Text
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 24.0),
              child: Text(
                _instructionText,
                textAlign: TextAlign.center,
                style: TextStyle(
                  fontSize: 18,
                  fontWeight: FontWeight.bold,
                  color: _statusColor,
                ),
              ),
            ),
            
            const SizedBox(height: 40),

            // Camera Circle
            Container(
              width: 250,
              height: 250,
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                border: Border.all(
                  color: _statusColor,
                  width: 6,
                ),
              ),
              child: ClipOval(
                child: kIsWeb
                    ? Container(
                        color: context.dipColors.surface,
                        child: Column(
                          mainAxisAlignment: MainAxisAlignment.center,
                          children: [
                            Icon(Icons.developer_mode, size: 64, color: context.dipColors.success),
                            const SizedBox(height: 16),
                            Text("Web Test\nActive", textAlign: TextAlign.center, style: TextStyle(color: context.dipColors.success, fontWeight: FontWeight.bold)),
                          ],
                        ),
                      )
                    : (isCameraReady
                          ? AspectRatio(aspectRatio: 1, child: CameraPreview(_controller!))
                          : Container(color: context.dipColors.surface, child: const Center(child: CircularProgressIndicator()))),
              ),
            ),
            const Spacer(),

            // Continue Button
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 32.0, vertical: 32.0),
              child: SizedBox(
                width: double.infinity,
                height: 56,
                child: ElevatedButton(
                  style: ElevatedButton.styleFrom(
                    // 🟢 CHANGED: Button only active if _isVerified is true
                    backgroundColor: _isVerified ? context.dipColors.success : context.dipColors.brand1.withValues(alpha: 0.5),
                    shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(28)),
                  ),
                  onPressed: _isVerified
                      ? () {
                          Navigator.pushReplacement(
                            context,
                            MaterialPageRoute(builder: (context) => const DocVerificationScreen()),
                          );
                        }
                      : null,
                  child: Text(
                    _isVerified ? 'Continue' : 'Awaiting Verification...',
                    style: const TextStyle(fontSize: 16, color: Colors.white, fontWeight: FontWeight.w600),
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