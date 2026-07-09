import 'package:google_mlkit_face_detection/google_mlkit_face_detection.dart';

class FaceDetectorService {
  final FaceDetector _faceDetector = FaceDetector(
    options: FaceDetectorOptions(
      performanceMode: FaceDetectorMode.fast,
    ),
  );

  Future<int> detectFaces(InputImage inputImage) async {
    final List<Face> faces = await _faceDetector.processImage(inputImage);
    return faces.length;
  }

  void dispose() {
    _faceDetector.close();
  }
}