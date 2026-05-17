import 'package:flutter/material.dart';
import 'package:sunshine_life_hub/features/team_collab/templates/industrial_templates_data.dart';
import 'package:sunshine_life_hub/features/team_collab/three_d/canvas_3d_params.dart';
import 'package:sunshine_life_hub/features/team_collab/three_d/industrial_3d_renderer.dart';

class Industrial3DViewerScreen extends StatefulWidget {
  final IndustrialTemplate template;

  const Industrial3DViewerScreen({super.key, required this.template});

  @override
  State<Industrial3DViewerScreen> createState() => _Industrial3DViewerScreenState();
}

class _Industrial3DViewerScreenState extends State<Industrial3DViewerScreen> {
  double _yaw = -0.6;
  double _pitch = 0.35;
  double _zoom = 1.0;

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: Text('${widget.template.name} - 3D'),
        actions: [
          IconButton(
            tooltip: 'Görünümü sıfırla',
            icon: const Icon(Icons.refresh),
            onPressed: () => setState(() {
              _yaw = -0.6;
              _pitch = 0.35;
              _zoom = 1.0;
            }),
          ),
        ],
      ),
      body: GestureDetector(
        onScaleUpdate: (details) {
          setState(() {
            if (details.scale != 1.0) {
              _zoom = (_zoom * details.scale).clamp(0.5, 3.0);
            } else {
              _yaw += details.focalPointDelta.dx * 0.012;
              _pitch = (_pitch + details.focalPointDelta.dy * 0.012).clamp(-1.4, 1.4);
            }
          });
        },
        child: Container(
          color: const Color(0xFF0B1220),
          width: double.infinity,
          child: CustomPaint(
            painter: _PreviewPainter(
              templateId: widget.template.id,
              yaw: _yaw,
              pitch: _pitch,
              zoom: _zoom,
            ),
            child: const SizedBox.expand(),
          ),
        ),
      ),
    );
  }
}

class _PreviewPainter extends CustomPainter {
  final String templateId;
  final double yaw;
  final double pitch;
  final double zoom;

  _PreviewPainter({
    required this.templateId,
    required this.yaw,
    required this.pitch,
    required this.zoom,
  });

  @override
  void paint(Canvas canvas, Size size) {
    final pad = size.shortestSide * 0.12 / zoom;
    final rect = Rect.fromLTWH(pad, pad, size.width - pad * 2, size.height - pad * 2);
    Industrial3dRenderer.paintInRect(
      canvas,
      rect,
      templateId: templateId,
      yaw: yaw,
      pitch: pitch,
      params: Canvas3dParams.fromTemplateId(templateId),
    );
  }

  @override
  bool shouldRepaint(covariant _PreviewPainter oldDelegate) =>
      oldDelegate.yaw != yaw ||
      oldDelegate.pitch != pitch ||
      oldDelegate.zoom != zoom ||
      oldDelegate.templateId != templateId;
}
