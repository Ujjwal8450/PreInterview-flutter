import 'dart:io' show Platform;
import 'package:camera/camera.dart';
import 'package:flutter/foundation.dart' show WriteBuffer, kIsWeb;
import 'package:flutter/material.dart';
import 'package:google_mlkit_text_recognition/google_mlkit_text_recognition.dart';
import 'package:permission_handler/permission_handler.dart';
import '../../theme/app_theme.dart';
import 'rules_regulations_screen.dart';

class DocVerificationScreen extends StatefulWidget {
  const DocVerificationScreen({super.key});

  @override
  State<DocVerificationScreen> createState() => _DocVerificationScreenState();
}

class _DocVerificationScreenState extends State<DocVerificationScreen> {
  CameraController? _controller;
  TextRecognizer? _textRecognizer;

  bool _docVerified = false;
  bool _isProcessing = false;
  int _frameCount = 0;
  bool _hasPermission = false;

  @override
  void initState() {
    super.initState();

    if (kIsWeb) {
      _hasPermission = true;
      Future.delayed(const Duration(seconds: 2), () {
        if (mounted) setState(() => _docVerified = true);
      });
      return;
    }

    _textRecognizer = TextRecognizer(script: TextRecognitionScript.latin);

    // 🟢 THE FIX: Wait 500ms to ensure the previous screen's camera is fully turned off
    Future.delayed(const Duration(milliseconds: 500), () {
      if (mounted) _requestPermissionAndStart();
    });
  }

  Future<void> _requestPermissionAndStart() async {
    final status = await Permission.camera.request();
    if (status.isGranted) {
      if (mounted) setState(() => _hasPermission = true);
      _initializeCamera();
    } else {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: const Text('Camera access is required.'),
            backgroundColor: context.dipColors.danger,
          ),
        );
      }
    }
  }

  Future<void> _initializeCamera() async {
    try {
      final cameras = await availableCameras();
      if (cameras.isEmpty) return;

      final frontCamera = cameras.firstWhere(
        (c) => c.lensDirection == CameraLensDirection.front,
        orElse: () => cameras.first,
      );

      _controller = CameraController(
        frontCamera,
        ResolutionPreset.medium,
        enableAudio: false,
        imageFormatGroup: Platform.isAndroid
            ? ImageFormatGroup.nv21
            : ImageFormatGroup.bgra8888,
      );

      await _controller!.initialize();

      if (mounted) {
        _controller!.startImageStream((CameraImage image) async {
          // Guard to prevent processing after success
          if (_docVerified || _isProcessing) return;

          _frameCount++;
          if (_frameCount % 15 != 0) return;

          _isProcessing = true;

          try {
            final inputImage = _convertImageSafely(image, frontCamera);
            if (inputImage != null && _textRecognizer != null) {
              final RecognizedText recognizedText = await _textRecognizer!
                  .processImage(inputImage);

              if (recognizedText.text.trim().length > 10) {
                if (mounted) {
                  setState(() => _docVerified = true);

                  // 🟢 THE FREEZE: Stop the stream and pause the UI on the exact captured frame
                  try {
                    await _controller!.stopImageStream();
                    await _controller!.pausePreview();
                  } catch (e) {
                    debugPrint("Could not freeze preview: $e");
                  }
                }
              }
            }
          } catch (e) {
            debugPrint("OCR processing error: $e");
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

  InputImage? _convertImageSafely(CameraImage image, CameraDescription camera) {
    if (kIsWeb) return null;

    final WriteBuffer allBytes = WriteBuffer();
    for (final Plane plane in image.planes) {
      allBytes.putUint8List(plane.bytes);
    }
    final bytes = allBytes.done().buffer.asUint8List();

    final Size imageSize = Size(
      image.width.toDouble(),
      image.height.toDouble(),
    );
    final InputImageRotation rotation =
        InputImageRotationValue.fromRawValue(camera.sensorOrientation) ??
        InputImageRotation.rotation270deg;

    final InputImageFormat format = Platform.isIOS
        ? InputImageFormat.bgra8888
        : InputImageFormat.nv21;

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
    _textRecognizer?.close();
    _controller?.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final bool isCameraReady =
        _hasPermission &&
        _controller != null &&
        _controller!.value.isInitialized;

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
                _buildStepIndicator(isActive: true),
                const SizedBox(width: 8),
                _buildStepIndicator(isActive: false),
              ],
            ),
            const SizedBox(height: 40),
            Text(
              'Document Verification',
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
                kIsWeb
                    ? 'Web Test Mode: Simulating scan...'
                    : 'Hold your ID card inside the frame until the text is detected.',
                textAlign: TextAlign.center,
                style: TextStyle(
                  fontSize: 16,
                  color: context.dipColors.textSecondary,
                ),
              ),
            ),
            const SizedBox(height: 40),

            Container(
              width: 300,
              height: 200,
              decoration: BoxDecoration(
                borderRadius: BorderRadius.circular(16),
                border: Border.all(
                  color: _docVerified
                      ? context.dipColors.success
                      : context.dipColors.border,
                  width: 4,
                ),
              ),
              child: ClipRRect(
                borderRadius: BorderRadius.circular(12),
                child: kIsWeb
                    ? Container(
                        color: context.dipColors.surface,
                        child: Column(
                          mainAxisAlignment: MainAxisAlignment.center,
                          children: [
                            Icon(
                              _docVerified
                                  ? Icons.check_circle
                                  : Icons.document_scanner,
                              size: 56,
                              color: _docVerified
                                  ? context.dipColors.success
                                  : context.dipColors.brand1,
                            ),
                            const SizedBox(height: 16),
                            Text(
                              _docVerified ? "Scan Complete" : "Scanning...",
                              style: TextStyle(
                                color: _docVerified
                                    ? context.dipColors.success
                                    : context.dipColors.textPrimary,
                                fontWeight: FontWeight.bold,
                              ),
                            ),
                          ],
                        ),
                      )
                    : (isCameraReady
                          ? Stack(
                              fit: StackFit.expand,
                              children: [
                                CameraPreview(_controller!),
                                // 🟢 THE UI FREEZE EFFECT: Add a green tint and checkmark over the frozen ID
                                if (_docVerified)
                                  Container(
                                    color: context.dipColors.success.withValues(
                                      alpha: 0.3,
                                    ),
                                    child: const Center(
                                      child: Icon(
                                        Icons.check_circle,
                                        size: 64,
                                        color: Colors.white,
                                      ),
                                    ),
                                  ),
                              ],
                            )
                          : Container(
                              color: context.dipColors.surface,
                              child: const Center(
                                child: CircularProgressIndicator(),
                              ),
                            )),
              ),
            ),

            const SizedBox(height: 32),
            Text(
              _docVerified
                  ? 'Valid document detected!'
                  : 'Looking for readable text...',
              style: TextStyle(
                color: _docVerified
                    ? context.dipColors.success
                    : context.dipColors.textSecondary,
                fontWeight: _docVerified ? FontWeight.bold : FontWeight.normal,
                fontSize: 16,
              ),
            ),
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
                    backgroundColor: _docVerified
                        ? context.dipColors.success
                        : context.dipColors.brand1.withValues(alpha: 0.5),
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(28),
                    ),
                  ),
                  onPressed: _docVerified
                      ? () {
                          Navigator.pushReplacement(
                            context,
                            MaterialPageRoute(
                              builder: (context) =>
                                  const RulesRegulationsScreen(),
                            ),
                          );
                        }
                      : null,
                  child: const Text(
                    'Continue',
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