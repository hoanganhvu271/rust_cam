import 'dart:async';
import 'dart:typed_data';
import 'dart:ui' as ui;
import 'package:camera/camera.dart';
import 'package:flutter/material.dart';
import 'package:pixel_world/src/rust/api/simple.dart';
import 'package:pixel_world/src/rust/frb_generated.dart';

void main() async {
  WidgetsFlutterBinding.ensureInitialized();
  await RustLib.init();
  final cameras = await availableCameras();

  final backCamera = cameras.first;

  runApp(MaterialApp(
    debugShowCheckedModeBanner: false,
    theme: ThemeData.dark(),
    home: PixelCameraScreen(camera: backCamera),
  ));
}

class PixelCameraScreen extends StatefulWidget {
  final CameraDescription camera;
  const PixelCameraScreen({super.key, required this.camera});

  @override
  State<PixelCameraScreen> createState() => _PixelCameraScreenState();
}

class _PixelCameraScreenState extends State<PixelCameraScreen> {
  CameraController? _controller;
  Uint32List? _pixelColors;
  ui.Image? _currentFrame;

  bool _isProcessing = false;
  final int _blockSize = 8;

  @override
  void initState() {
    super.initState();
    _initCamera();
  }

  Future<void> _initCamera() async {
    _controller = CameraController(
      widget.camera,
      ResolutionPreset.medium,
      enableAudio: false,
      imageFormatGroup: ImageFormatGroup.yuv420,
    );

    try {
      await _controller!.initialize();
      _controller!.startImageStream((CameraImage image) {
        if (_isProcessing) return;
        _processFrame(image);
      });
    } catch (e) {
      debugPrint("Camera Error: $e");
    }
    if (mounted) setState(() {});
  }

  Future<void> _processFrame(CameraImage image) async {
    if (_isProcessing) return;
    _isProcessing = true;

    // Gọi hàm Rust convert full màu
    final rgbaBytes = getFullCameraImage(
      yPlane: image.planes[0].bytes,
      uPlane: image.planes[1].bytes,
      vPlane: image.planes[2].bytes,
      width: image.width,
      height: image.height,
      yStride: image.planes[0].bytesPerRow,
      uvStride: image.planes[1].bytesPerRow,
      uvPixelStride: image.planes[1].bytesPerPixel!,
    );

    final completer = Completer<ui.Image>();
    ui.decodeImageFromPixels(
      rgbaBytes,
      image.width,
      image.height,
      ui.PixelFormat.rgba8888,
          (img) => completer.complete(img),
    );

    final uiImage = await completer.future;

    if (mounted) {
      setState(() {
        _currentFrame?.dispose();
        _currentFrame = uiImage;
      });
    }
    _isProcessing = false;
  }

  @override
  Widget build(BuildContext context) {
    if (_controller == null || !_controller!.value.isInitialized) {
      return const Scaffold(body: Center(child: CircularProgressIndicator()));
    }

    return Scaffold(
      backgroundColor: Colors.black,
      body: Stack(
        fit: StackFit.expand,
        children: [
          if (_currentFrame != null)
            CustomPaint(
              painter: CameraRawPainter(image: _currentFrame!),
            )
          else
            const Center(child: Text("CONNECTING TO RUST CORE...")),

          // HUD Overlay
          Positioned(
            top: 60,
            left: 20,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Text("LIVE_PIXEL_STREAM",
                    style: TextStyle(color: Colors.greenAccent, fontWeight: FontWeight.bold, letterSpacing: 1.2)),
                // Text("RES: $_currentWidth x $_currentHeight",
                //     style: const TextStyle(color: Colors.white70, fontSize: 10)),
                const SizedBox(height: 4),
                Container(width: 100, height: 2, color: Colors.greenAccent.withOpacity(0.5)),
              ],
            ),
          ),
        ],
      ),
    );
  }

  @override
  void dispose() {
    _controller?.dispose();
    super.dispose();
  }
}

class CameraRawPainter extends CustomPainter {
  final ui.Image image;

  CameraRawPainter({required this.image});

  @override
  void paint(Canvas canvas, Size size) {
    double scale = size.height / image.width;

    canvas.save();
    canvas.translate(size.width / 2, size.height / 2);
    canvas.rotate(1.5708);
    canvas.translate(-image.width / 2 * scale, -image.height / 2 * scale);

    canvas.scale(scale);
    canvas.drawImage(image, Offset.zero, Paint());

    canvas.restore();
  }

  @override
  bool shouldRepaint(covariant CustomPainter oldDelegate) => true;
}

extension StepExtension on num {
  num step(num s) => (this / s).floor() * s;
}