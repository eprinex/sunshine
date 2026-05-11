import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:sunshine_life_hub/features/team_collaboration/controllers/design_engine_controller.dart';
import 'package:sunshine_life_hub/features/team_collaboration/models/drawing_element.dart';
import 'package:sunshine_life_hub/features/team_collaboration/models/drawing_model.dart';
import 'package:sunshine_life_hub/features/team_collaboration/widgets/drawing_canvas.dart';
import 'package:sunshine_life_hub/features/team_collaboration/widgets/active_users_widget.dart';

/// Takım çizim merkezi - tam ekran, araçlı çizim alanı
class DesignCanvasScreen extends ConsumerStatefulWidget {
  final String drawingId;
  final String projectName;

  const DesignCanvasScreen({
    super.key,
    required this.drawingId,
    this.projectName = 'Çizim Alanı',
  });

  @override
  ConsumerState<DesignCanvasScreen> createState() => _DesignCanvasScreenState();
}

class _DesignCanvasScreenState extends ConsumerState<DesignCanvasScreen> {
  bool _showLayersPanel = false;
  bool _showUsersPanel = false;

  @override
  Widget build(BuildContext context) {
    final designState = ref.watch(designEngineControllerProvider);
    final designController = ref.read(designEngineControllerProvider.notifier);
    final theme = Theme.of(context);
    final isDark = theme.brightness == Brightness.dark;

    // Başarı ve hata mesajlarını dinle
    ref.listen<DesignEngineState>(designEngineControllerProvider, (prev, next) {
      if (next.successMessage != null && next.successMessage != prev?.successMessage) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(next.successMessage!),
            backgroundColor: Colors.green,
            duration: const Duration(seconds: 2),
          ),
        );
        designController.clearSuccessMessage();
      }
      if (next.error != null && next.error != prev?.error) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(next.error!),
            backgroundColor: Colors.red,
          ),
        );
      }
    });

    return Scaffold(
      backgroundColor:
          isDark ? const Color(0xFF1A1A2E) : const Color(0xFFF0F2F5),
      appBar: AppBar(
        backgroundColor: isDark ? const Color(0xFF16213E) : Colors.white,
        elevation: 0,
        leading: IconButton(
          icon: const Icon(Icons.arrow_back_ios_new_rounded),
          onPressed: () => Navigator.of(context).pop(),
        ),
        title: Row(
          children: [
            Container(
              padding: const EdgeInsets.all(6),
              decoration: BoxDecoration(
                color: const Color(0xFF06B6D4).withOpacity(0.15),
                borderRadius: BorderRadius.circular(8),
              ),
              child: const Icon(Icons.brush_rounded,
                  color: Color(0xFF06B6D4), size: 18),
            ),
            const SizedBox(width: 10),
            Flexible(
              child: Text(
                widget.projectName,
                style: TextStyle(
                  fontWeight: FontWeight.w700,
                  fontSize: 16,
                  color: isDark ? Colors.white : Colors.grey[900],
                ),
                overflow: TextOverflow.ellipsis,
              ),
            ),
          ],
        ),
        actions: [
          // Kaydet & Yayımla butonu
          if (designState.hasUnsavedChanges || designState.isSaving)
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 2),
              child: designState.isSaving
                  ? const SizedBox(
                      width: 32, height: 32,
                      child: Padding(
                        padding: EdgeInsets.all(6),
                        child: CircularProgressIndicator(strokeWidth: 2),
                      ),
                    )
                  : FilledButton.icon(
                      onPressed: () => designController.saveAndPublish(),
                      icon: const Icon(Icons.cloud_upload_rounded, size: 16),
                      label: const Text('Yayımla', style: TextStyle(fontSize: 11)),
                      style: FilledButton.styleFrom(
                        backgroundColor: Colors.green,
                        padding: const EdgeInsets.symmetric(horizontal: 8),
                        minimumSize: const Size(0, 30),
                      ),
                    ),
            ),
          IconButton(
            icon: Icon(
              designState.isCanvasFrozen
                  ? Icons.lock_rounded
                  : Icons.lock_open_rounded,
              color: designState.isCanvasFrozen ? Colors.orange : null,
            ),
            tooltip: designState.isCanvasFrozen
                ? 'Canvas Kilidi Aç'
                : 'Canvas Dondur',
            onPressed: () {
              if (designState.isCanvasFrozen) {
                designController.unfreezeCanvas();
              } else {
                designController.freezeCanvas();
              }
            },
          ),
          IconButton(
            icon: const Icon(Icons.group_rounded),
            tooltip: 'Aktif Kullanıcılar',
            onPressed: () => setState(() {
              _showUsersPanel = !_showUsersPanel;
              if (_showUsersPanel) _showLayersPanel = false;
            }),
          ),
          IconButton(
            icon: const Icon(Icons.layers_rounded),
            tooltip: 'Katmanlar',
            onPressed: () => setState(() {
              _showLayersPanel = !_showLayersPanel;
              if (_showLayersPanel) _showUsersPanel = false;
            }),
          ),
          const SizedBox(width: 4),
        ],
      ),
      body: Row(
        children: [
          // ── SOL ARAÇ ÇUBUĞU
          _ToolbarPanel(
            selectedTool: designState.selectedTool,
            selectedColor:
                designState.currentStyle.strokeColor ?? Colors.black,
            onToolSelected: (tool) => designController.selectTool(tool),
            onColorSelected: (color) => designController.updateStyle(
              DrawingStyle(
                strokeColor: color,
                strokeWidth: designState.currentStyle.strokeWidth,
                fillColor: designState.currentStyle.fillColor,
                opacity: designState.currentStyle.opacity,
              ),
            ),
          ),

          // ── ANA ÇİZİM ALANI
          Expanded(
            child: Stack(
              children: [
                DrawingCanvas(
                  drawingId: widget.drawingId,
                  backgroundColor:
                      isDark ? const Color(0xFF1E1E2E) : Colors.white,
                ),
                Positioned(
                  bottom: 12,
                  left: 0,
                  right: 0,
                  child: Center(
                    child: Container(
                      padding: const EdgeInsets.symmetric(
                          horizontal: 12, vertical: 6),
                      decoration: BoxDecoration(
                        color: Colors.black.withOpacity(0.6),
                        borderRadius: BorderRadius.circular(20),
                      ),
                      child: Text(
                        _toolName(designState.selectedTool),
                        style: const TextStyle(
                            color: Colors.white, fontSize: 12),
                      ),
                    ),
                  ),
                ),
              ],
            ),
          ),

          // ── SAĞ PANEL
          if (_showLayersPanel || _showUsersPanel)
            AnimatedContainer(
              duration: const Duration(milliseconds: 250),
              width: 220,
              decoration: BoxDecoration(
                color: isDark ? const Color(0xFF16213E) : Colors.white,
                border: Border(
                  left: BorderSide(
                    color: isDark
                        ? Colors.white.withOpacity(0.08)
                        : Colors.grey.withOpacity(0.15),
                  ),
                ),
              ),
              child: Column(
                children: [
                  Row(
                    children: [
                      _PanelTab(
                        label: 'Katmanlar',
                        icon: Icons.layers_rounded,
                        isActive: _showLayersPanel,
                        onTap: () => setState(() {
                          _showLayersPanel = true;
                          _showUsersPanel = false;
                        }),
                      ),
                      _PanelTab(
                        label: 'Kullanıcılar',
                        icon: Icons.group_rounded,
                        isActive: _showUsersPanel,
                        onTap: () => setState(() {
                          _showUsersPanel = true;
                          _showLayersPanel = false;
                        }),
                      ),
                    ],
                  ),
                  const Divider(height: 1),
                  Expanded(
                    child: _showLayersPanel
                        ? _LayersPanel(
                            layers: designState.layers,
                            selectedLayerId: designState.selectedLayerId,
                            onLayerSelect: (id) =>
                                designController.selectLayer(id),
                            onLayerToggle: (id, visible) =>
                                designController
                                    .toggleLayerVisibility(id, visible),
                            onAddLayer: () =>
                                designController.addLayer('Yeni Katman'),
                          )
                        : ActiveUsersWidget(projectId: widget.drawingId),
                  ),
                ],
              ),
            ),
        ],
      ),
    );
  }

  String _toolName(DrawingTool tool) {
    switch (tool) {
      case DrawingTool.select:
        return '🖱️ Seçim Aracı';
      case DrawingTool.pen:
        return '✏️ Serbest Çizim';
      case DrawingTool.line:
        return '📏 Çizgi';
      case DrawingTool.rectangle:
        return '▭ Dikdörtgen';
      case DrawingTool.circle:
        return '○ Daire';
      case DrawingTool.text:
        return '📝 Metin';
      case DrawingTool.eraser:
        return '🧹 Silgi';
      case DrawingTool.pan:
        return '✋ Kaydır';
      default:
        return 'Araç Seç';
    }
  }
}

// ─── ARAÇ ÇUBUĞU ─────────────────────────────────────────────────────────────

class _ToolbarPanel extends StatelessWidget {
  final DrawingTool selectedTool;
  final Color selectedColor;
  final void Function(DrawingTool) onToolSelected;
  final void Function(Color) onColorSelected;

  const _ToolbarPanel({
    required this.selectedTool,
    required this.selectedColor,
    required this.onToolSelected,
    required this.onColorSelected,
  });

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    return Container(
      width: 56,
      decoration: BoxDecoration(
        color: isDark ? const Color(0xFF16213E) : Colors.white,
        border: Border(
          right: BorderSide(
            color: isDark
                ? Colors.white.withOpacity(0.08)
                : Colors.grey.withOpacity(0.15),
          ),
        ),
      ),
      child: Column(
        children: [
          const SizedBox(height: 8),
          _ToolBtn(icon: Icons.mouse_rounded, tool: DrawingTool.select, selected: selectedTool, onTap: onToolSelected, tooltip: 'Seç'),
          _ToolBtn(icon: Icons.gesture_rounded, tool: DrawingTool.pen, selected: selectedTool, onTap: onToolSelected, tooltip: 'Kalem'),
          _ToolBtn(icon: Icons.horizontal_rule_rounded, tool: DrawingTool.line, selected: selectedTool, onTap: onToolSelected, tooltip: 'Çizgi'),
          _ToolBtn(icon: Icons.rectangle_outlined, tool: DrawingTool.rectangle, selected: selectedTool, onTap: onToolSelected, tooltip: 'Dikdörtgen'),
          _ToolBtn(icon: Icons.circle_outlined, tool: DrawingTool.circle, selected: selectedTool, onTap: onToolSelected, tooltip: 'Daire'),
          _ToolBtn(icon: Icons.text_fields_rounded, tool: DrawingTool.text, selected: selectedTool, onTap: onToolSelected, tooltip: 'Metin'),
          _ToolBtn(icon: Icons.auto_fix_high_rounded, tool: DrawingTool.eraser, selected: selectedTool, onTap: onToolSelected, tooltip: 'Silgi'),
          _ToolBtn(icon: Icons.pan_tool_rounded, tool: DrawingTool.pan, selected: selectedTool, onTap: onToolSelected, tooltip: 'Kaydır'),
          const Spacer(),
          GestureDetector(
            onTap: () async {
              final colors = [
                Colors.black, Colors.white, Colors.red,
                Colors.blue, Colors.green, Colors.orange,
                Colors.purple, Colors.teal, Colors.pink,
              ];
              await showDialog(
                context: context,
                builder: (ctx) => AlertDialog(
                  title: const Text('Renk Seç'),
                  content: Wrap(
                    spacing: 8,
                    runSpacing: 8,
                    children: colors
                        .map((c) => GestureDetector(
                              onTap: () {
                                onColorSelected(c);
                                Navigator.pop(ctx);
                              },
                              child: Container(
                                width: 36,
                                height: 36,
                                decoration: BoxDecoration(
                                  color: c,
                                  shape: BoxShape.circle,
                                  border: Border.all(
                                      color: Colors.grey, width: 1),
                                ),
                              ),
                            ))
                        .toList(),
                  ),
                ),
              );
            },
            child: Container(
              margin: const EdgeInsets.all(8),
              width: 32,
              height: 32,
              decoration: BoxDecoration(
                color: selectedColor,
                shape: BoxShape.circle,
                border: Border.all(color: Colors.grey, width: 2),
              ),
            ),
          ),
          const SizedBox(height: 8),
        ],
      ),
    );
  }
}

class _ToolBtn extends StatelessWidget {
  final IconData icon;
  final DrawingTool tool;
  final DrawingTool selected;
  final void Function(DrawingTool) onTap;
  final String tooltip;

  const _ToolBtn({
    required this.icon,
    required this.tool,
    required this.selected,
    required this.onTap,
    required this.tooltip,
  });

  @override
  Widget build(BuildContext context) {
    final isSelected = tool == selected;
    return Tooltip(
      message: tooltip,
      preferBelow: false,
      child: GestureDetector(
        onTap: () => onTap(tool),
        child: AnimatedContainer(
          duration: const Duration(milliseconds: 150),
          margin: const EdgeInsets.symmetric(vertical: 3, horizontal: 6),
          width: 40,
          height: 40,
          decoration: BoxDecoration(
            color: isSelected
                ? const Color(0xFF06B6D4).withOpacity(0.2)
                : Colors.transparent,
            borderRadius: BorderRadius.circular(10),
            border: isSelected
                ? Border.all(color: const Color(0xFF06B6D4), width: 1.5)
                : null,
          ),
          child: Icon(
            icon,
            size: 20,
            color: isSelected ? const Color(0xFF06B6D4) : Colors.grey,
          ),
        ),
      ),
    );
  }
}

// ─── KATMANLAR PANELİ ─────────────────────────────────────────────────────────

class _LayersPanel extends StatelessWidget {
  final List<Layer> layers;
  final String? selectedLayerId;
  final void Function(String) onLayerSelect;
  final void Function(String, bool) onLayerToggle;
  final VoidCallback onAddLayer;

  const _LayersPanel({
    required this.layers,
    required this.selectedLayerId,
    required this.onLayerSelect,
    required this.onLayerToggle,
    required this.onAddLayer,
  });

  @override
  Widget build(BuildContext context) {
    return Column(
      children: [
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 6),
          child: Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              const Text('Katmanlar',
                  style:
                      TextStyle(fontWeight: FontWeight.w600, fontSize: 13)),
              IconButton(
                icon: const Icon(Icons.add_rounded, size: 18),
                onPressed: onAddLayer,
                tooltip: 'Katman Ekle',
                padding: EdgeInsets.zero,
                constraints: const BoxConstraints(),
              ),
            ],
          ),
        ),
        Expanded(
          child: layers.isEmpty
              ? const Center(
                  child: Text('Katman yok',
                      style:
                          TextStyle(color: Colors.grey, fontSize: 12)))
              : ListView.builder(
                  itemCount: layers.length,
                  itemBuilder: (context, i) {
                    final layer = layers[i];
                    final isSelected = layer.id == selectedLayerId;
                    return GestureDetector(
                      onTap: () => onLayerSelect(layer.id),
                      child: Container(
                        margin: const EdgeInsets.symmetric(
                            horizontal: 8, vertical: 2),
                        padding: const EdgeInsets.symmetric(
                            horizontal: 8, vertical: 6),
                        decoration: BoxDecoration(
                          color: isSelected
                              ? const Color(0xFF06B6D4).withOpacity(0.15)
                              : Colors.transparent,
                          borderRadius: BorderRadius.circular(8),
                        ),
                        child: Row(
                          children: [
                            GestureDetector(
                              onTap: () =>
                                  onLayerToggle(layer.id, !layer.visible),
                              child: Icon(
                                layer.visible
                                    ? Icons.visibility_rounded
                                    : Icons.visibility_off_rounded,
                                size: 16,
                                color: layer.visible
                                    ? const Color(0xFF06B6D4)
                                    : Colors.grey,
                              ),
                            ),
                            const SizedBox(width: 8),
                            Expanded(
                              child: Text(
                                layer.name,
                                style: TextStyle(
                                  fontSize: 12,
                                  fontWeight: isSelected
                                      ? FontWeight.w600
                                      : FontWeight.normal,
                                ),
                                overflow: TextOverflow.ellipsis,
                              ),
                            ),
                            if (layer.locked)
                              const Icon(Icons.lock_rounded,
                                  size: 12, color: Colors.orange),
                          ],
                        ),
                      ),
                    );
                  },
                ),
        ),
      ],
    );
  }
}

// ─── PANEL SEKME ─────────────────────────────────────────────────────────────

class _PanelTab extends StatelessWidget {
  final String label;
  final IconData icon;
  final bool isActive;
  final VoidCallback onTap;

  const _PanelTab({
    required this.label,
    required this.icon,
    required this.isActive,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return Expanded(
      child: GestureDetector(
        onTap: onTap,
        child: Container(
          padding: const EdgeInsets.symmetric(vertical: 10),
          decoration: BoxDecoration(
            border: Border(
              bottom: BorderSide(
                color: isActive
                    ? const Color(0xFF06B6D4)
                    : Colors.transparent,
                width: 2,
              ),
            ),
          ),
          child: Row(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Icon(icon,
                  size: 14,
                  color:
                      isActive ? const Color(0xFF06B6D4) : Colors.grey),
              const SizedBox(width: 4),
              Text(
                label,
                style: TextStyle(
                  fontSize: 11,
                  fontWeight: isActive
                      ? FontWeight.w600
                      : FontWeight.normal,
                  color:
                      isActive ? const Color(0xFF06B6D4) : Colors.grey,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
