import 'dart:io';
import 'package:flutter/material.dart';
import 'package:image_picker/image_picker.dart';
import 'package:mobile_scanner/mobile_scanner.dart';
import '../app.dart';
import '../services/barcode_from_image.dart';
import '../services/text_from_image.dart';
import 'result_screen.dart';

class ScanScreen extends StatefulWidget {
  const ScanScreen({super.key, this.openGalleryOnStart = false});
  static const route = '/scan';
  final bool openGalleryOnStart;

  @override
  State<ScanScreen> createState() => _ScanScreenState();
}

class _ScanScreenState extends State<ScanScreen> with SingleTickerProviderStateMixin {
  final _controller = MobileScannerController(detectionSpeed: DetectionSpeed.noDuplicates, facing: CameraFacing.back);
  final _picker = ImagePicker();
  final _imageScanner = BarcodeFromImage();
  final _textScanner = TextFromImage();

  bool _navigated = false;
  bool _busyPicking = false;
  bool _handledStartArg = false;

  @override
  void dispose() { _controller.dispose(); super.dispose(); }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (_handledStartArg) return;
    _handledStartArg = true;
    final routeArgs = ModalRoute.of(context)?.settings.arguments;
    final shouldOpenGallery = widget.openGalleryOnStart || (routeArgs is bool && routeArgs);
    if (shouldOpenGallery) WidgetsBinding.instance.addPostFrameCallback((_) { if (mounted) _pickBarcodeImage(); });
  }

  void _onDetect(BarcodeCapture capture) {
    if (_navigated) return;
    final raw = capture.barcodes.isEmpty ? null : (capture.barcodes.first.rawValue ?? capture.barcodes.first.displayValue);
    var code = raw?.trim() ?? '';
    // Strip any non-digit characters (e.g., GS1 ]C1 prefixes which are common)
    code = code.replaceAll(RegExp(r'\D'), '');
    if (code.length < 8 || code.length > 14) return;
    _navigated = true;
    Navigator.of(context).pushReplacementNamed(ResultScreen.route, arguments: ResultArgs(barcode: code));
  }

  Future<void> _pickBarcodeImage() async {
    if (_busyPicking || _navigated) return;
    setState(() => _busyPicking = true);
    try {
      final xfile = await _picker.pickImage(source: ImageSource.gallery);
      if (!mounted) return;
      if (xfile == null) return;
      final code = await _imageScanner.scanFileForNumericBarcode(File(xfile.path));
      if (!mounted) return;
      if (code == null) { ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('No readable barcode found.'))); return; }
      _navigated = true;
      Navigator.of(context).pushReplacementNamed(ResultScreen.route, arguments: ResultArgs(barcode: code));
    } catch (_) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('Could not read that image.')));
    } finally {
      if (mounted) setState(() => _busyPicking = false);
    }
  }

  Future<void> _pickOcrImage() async {
    if (_busyPicking || _navigated) return;
    setState(() => _busyPicking = true);
    try {
      final xfile = await _picker.pickImage(source: ImageSource.camera);
      if (!mounted) return;
      if (xfile == null) return;
      final text = await _textScanner.scanFileForText(File(xfile.path));
      if (!mounted) return;
      if (text == null || text.length < 10) { 
        ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('Could not read enough text from image.'))); 
        return; 
      }
      _navigated = true;
      Navigator.of(context).pushReplacementNamed(ResultScreen.route, arguments: ResultArgs(ocrText: text));
    } catch (_) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('Failed to read image text.')));
    } finally {
      if (mounted) setState(() => _busyPicking = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      extendBodyBehindAppBar: true,
      appBar: AppBar(
        backgroundColor: Colors.transparent,
        foregroundColor: Colors.white,
        elevation: 0,
        title: const Text('Scan Barcode', style: TextStyle(color: Colors.white)),
        actions: [
          IconButton(tooltip: 'Upload image', onPressed: _busyPicking ? null : _pickBarcodeImage, icon: const Icon(Icons.image_rounded)),
          IconButton(tooltip: 'Flash', onPressed: () => _controller.toggleTorch(), icon: const Icon(Icons.flash_on_rounded)),
          IconButton(tooltip: 'Flip', onPressed: () => _controller.switchCamera(), icon: const Icon(Icons.cameraswitch_rounded)),
        ],
      ),
      body: Stack(children: [
        // Camera
        MobileScanner(controller: _controller, onDetect: _onDetect),

        // Vignette
        Container(
          decoration: BoxDecoration(
            gradient: RadialGradient(
              center: Alignment.center, radius: 0.85,
              colors: [Colors.transparent, Colors.black.withValues(alpha: 0.6)],
            ),
          ),
        ),

        // Glowing Animated Scanner Overlay
        const _ScannerOverlay(),

        // Hint chip
        Positioned(
          bottom: 0, left: 0, right: 0,
          child: SafeArea(
            child: Padding(
              padding: const EdgeInsets.only(bottom: 32, left: 24, right: 24),
              child: Container(
                padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 14),
                decoration: BoxDecoration(
                  color: Colors.black.withValues(alpha: 0.6),
                  borderRadius: BorderRadius.circular(16),
                  border: Border.all(color: Colors.white.withValues(alpha: 0.12)),
                ),
                child: Row(mainAxisAlignment: MainAxisAlignment.center, children: [
                  Container(width: 8, height: 8, decoration: const BoxDecoration(color: AppColors.primary, shape: BoxShape.circle)),
                  const SizedBox(width: 10),
                  const Text('Align barcode inside the frame',
                      style: TextStyle(color: Colors.white, fontSize: 13.5, fontWeight: FontWeight.w600)),
                ]),
              ),
            ),
          ),
        ),

        // OCR Fallback Button
        Positioned(
          top: 100, left: 0, right: 0,
          child: Center(
            child: FilledButton.icon(
              onPressed: _busyPicking ? null : _pickOcrImage,
              style: FilledButton.styleFrom(
                backgroundColor: AppColors.surface,
                foregroundColor: AppColors.ink,
                padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 12),
                elevation: 4,
              ),
              icon: const Icon(Icons.document_scanner_rounded, size: 20, color: AppColors.primary),
              label: const Text('Barcode not working? Scan Ingredients'),
            ),
          ),
        ),

        // Loading overlay
        if (_busyPicking)
          Container(
            color: Colors.black.withValues(alpha: 0.70),
            child: Center(
              child: Column(mainAxisSize: MainAxisSize.min, children: [
                const SizedBox(
                  width: 50, height: 50,
                  child: CircularProgressIndicator(color: Color(0xFF10B981), strokeWidth: 3),
                ),
                const SizedBox(height: 20),
                Text('Scanning image…', style: TextStyle(color: Colors.white, fontWeight: FontWeight.w600, fontSize: 16)),
              ]),
            ),
          ),
      ]),
    );
  }
}

class _ScannerOverlay extends StatefulWidget {
  const _ScannerOverlay();
  @override
  State<_ScannerOverlay> createState() => _ScannerOverlayState();
}

class _ScannerOverlayState extends State<_ScannerOverlay> with SingleTickerProviderStateMixin {
  late final AnimationController _ctrl = AnimationController(vsync: this, duration: const Duration(milliseconds: 1500))..repeat(reverse: true);

  @override
  void dispose() { _ctrl.dispose(); super.dispose(); }

  @override
  Widget build(BuildContext context) {
    return AnimatedBuilder(
      animation: _ctrl,
      builder: (ctx, _) {
        final t = Curves.easeInOutSine.transform(_ctrl.value);
        return Center(
          child: SizedBox(
            width: 250, height: 250,
            child: Stack(
              children: [
                // Scan line
                Positioned(
                  top: 10 + (230 * t),
                  left: 10, right: 10,
                  child: Container(
                    height: 3,
                    decoration: BoxDecoration(
                      color: const Color(0xFF10B981),
                      boxShadow: [BoxShadow(color: const Color(0xFF10B981).withValues(alpha: 0.8), blurRadius: 12, spreadRadius: 2)],
                    ),
                  ),
                ),
                // Custom glowing brackets
                CustomPaint(
                  painter: _BracketsPainter(glow: t),
                  size: const Size(250, 250),
                ),
              ],
            ),
          ),
        );
      },
    );
  }
}

class _BracketsPainter extends CustomPainter {
  const _BracketsPainter({required this.glow});
  final double glow;

  @override
  void paint(Canvas canvas, Size size) {
    final paint = Paint()..color = const Color(0xFF10B981)..style = PaintingStyle.stroke..strokeWidth = 4..strokeCap = StrokeCap.round;
    final glowPaint = Paint()..color = const Color(0xFF10B981).withValues(alpha: 0.3 + 0.3 * glow)..style = PaintingStyle.stroke..strokeWidth = 8..strokeCap = StrokeCap.round..maskFilter = const MaskFilter.blur(BlurStyle.normal, 8);
    
    const double l = 40; const double r = 24;
    final w = size.width; final h = size.height;

    void drawCorner(double dx, double dy, bool flipX, bool flipY) {
      final path = Path();
      double sx = flipX ? -1 : 1;
      double sy = flipY ? -1 : 1;
      path.moveTo(dx + (l * sx), dy); path.lineTo(dx + (r * sx), dy);
      path.arcToPoint(Offset(dx, dy + (r * sy)), radius: const Radius.circular(r), clockwise: flipX == flipY ? false : true);
      path.lineTo(dx, dy + (l * sy));
      canvas.drawPath(path, glowPaint);
      canvas.drawPath(path, paint);
    }

    drawCorner(0, 0, false, false);
    drawCorner(w, 0, true, false);
    drawCorner(0, h, false, true);
    drawCorner(w, h, true, true);
  }

  @override
  bool shouldRepaint(covariant _BracketsPainter old) => old.glow != glow;
}
