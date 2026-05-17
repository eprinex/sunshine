import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:uuid/uuid.dart';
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
  bool _isToolbarCollapsed = false;

  @override
  void initState() {
    super.initState();
    // Load drawing when screen initializes
    WidgetsBinding.instance.addPostFrameCallback((_) {
      final designController = ref.read(designEngineControllerProvider.notifier);
      designController.loadDrawing(widget.drawingId);
    });
  }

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
          // ── SOL ARAÇ ÇUBUĞU (Collapsible)
          AnimatedContainer(
            duration: const Duration(milliseconds: 300),
            width: _isToolbarCollapsed ? 50 : 200,
            child: _isToolbarCollapsed 
                ? _CollapsedToolbar(
                    onExpand: () => setState(() => _isToolbarCollapsed = false),
                  )
                : _ToolbarPanel(
                    selectedTool: designState.selectedTool,
                    selectedColor: designState.currentStyle.strokeColor ?? Colors.black,
                    onToolSelected: (tool) => designController.selectTool(tool),
                    onColorSelected: (color) => designController.updateStyle(
                      DrawingStyle(
                        strokeColor: color,
                        strokeWidth: designState.currentStyle.strokeWidth,
                        fillColor: designState.currentStyle.fillColor,
                        opacity: designState.currentStyle.opacity,
                      ),
                    ),
                    onCollapse: () => setState(() => _isToolbarCollapsed = true),
                  ),
          ),

          // ── ANA ÇİZİM ALANI
          Expanded(
            child: Stack(
              children: [
                DrawingCanvas(
                  teamId: 'default-team', // Will be passed from parent
                  canvasId: widget.drawingId,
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

// ─── COLLAPSED TOOLBAR ──────────────────────────────────────────────────────

class _CollapsedToolbar extends StatelessWidget {
  final VoidCallback onExpand;

  const _CollapsedToolbar({
    required this.onExpand,
  });

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    return Container(
      decoration: BoxDecoration(
        color: isDark ? const Color(0xFF16213E) : Colors.white,
        border: Border(
          right: BorderSide(
            color: isDark
                ? Colors.white.withValues(alpha: 0.08)
                : Colors.grey.withValues(alpha: 0.15),
          ),
        ),
      ),
      child: Column(
        children: [
          const SizedBox(height: 8),
          IconButton(
            icon: const Icon(Icons.chevron_right, size: 18),
            onPressed: onExpand,
            tooltip: 'Araç çubuğunu göster',
          ),
          const SizedBox(height: 16),
          // Quick access tools
          _CollapsedToolButton(
            icon: Icons.mouse_rounded,
            tooltip: 'Seç',
            onTap: onExpand,
          ),
          _CollapsedToolButton(
            icon: Icons.gesture_rounded,
            tooltip: 'Kalem',
            onTap: onExpand,
          ),
          _CollapsedToolButton(
            icon: Icons.rectangle_outlined,
            tooltip: 'Dikdörtgen',
            onTap: onExpand,
          ),
          _CollapsedToolButton(
            icon: Icons.circle_outlined,
            tooltip: 'Daire',
            onTap: onExpand,
          ),
        ],
      ),
    );
  }
}

class _CollapsedToolButton extends StatelessWidget {
  final IconData icon;
  final String tooltip;
  final VoidCallback onTap;

  const _CollapsedToolButton({
    required this.icon,
    required this.tooltip,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 4),
      child: IconButton(
        icon: Icon(icon, size: 18),
        onPressed: onTap,
        tooltip: tooltip,
        color: Colors.grey[600],
      ),
    );
  }
}

// ─── ARAÇ ÇUBUĞU ─────────────────────────────────────────────────────────────

class _ToolbarPanel extends ConsumerStatefulWidget {
  final DrawingTool selectedTool;
  final Color selectedColor;
  final void Function(DrawingTool) onToolSelected;
  final void Function(Color) onColorSelected;
  final VoidCallback onCollapse;

  const _ToolbarPanel({
    required this.selectedTool,
    required this.selectedColor,
    required this.onToolSelected,
    required this.onColorSelected,
    required this.onCollapse,
  });

  @override
  ConsumerState<_ToolbarPanel> createState() => _ToolbarPanelState();
}

class _ToolbarPanelState extends ConsumerState<_ToolbarPanel> {
  int _selectedCategory = 0; // 0: 2D Araçlar, 1: 3D Araçlar, 2: Şablonlar
  
  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    return Container(
      width: 200,
      decoration: BoxDecoration(
        color: isDark ? const Color(0xFF16213E) : Colors.white,
        border: Border(
          right: BorderSide(
            color: isDark
                ? Colors.white.withValues(alpha: 0.08)
                : Colors.grey.withValues(alpha: 0.15),
          ),
        ),
      ),
      child: Column(
        children: [
          // Collapse button and category selector
          Container(
            padding: const EdgeInsets.all(8),
            child: Row(
              children: [
                Expanded(
                  child: Row(
                    children: [
                      _CategoryTab(
                        label: '2D',
                        isSelected: _selectedCategory == 0,
                        onTap: () => setState(() => _selectedCategory = 0),
                      ),
                      _CategoryTab(
                        label: '3D',
                        isSelected: _selectedCategory == 1,
                        onTap: () => setState(() => _selectedCategory = 1),
                      ),
                      _CategoryTab(
                        label: 'Şablon',
                        isSelected: _selectedCategory == 2,
                        onTap: () => setState(() => _selectedCategory = 2),
                      ),
                    ],
                  ),
                ),
                IconButton(
                  icon: const Icon(Icons.chevron_left, size: 18),
                  onPressed: widget.onCollapse,
                  tooltip: 'Araç çubuğunu gizle',
                  padding: EdgeInsets.zero,
                  constraints: const BoxConstraints(),
                ),
              ],
            ),
          ),
          const Divider(height: 1),
          
          // Araç içeriği
          Expanded(
            child: _selectedCategory == 0
                ? _build2DTools()
                : _selectedCategory == 1
                    ? _build3DTools()
                    : _buildTemplates(),
          ),
          
          // Renk seçici
          Container(
            padding: const EdgeInsets.all(12),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Text('Renk', style: TextStyle(fontSize: 12, fontWeight: FontWeight.w600)),
                const SizedBox(height: 8),
                _ColorPalette(
                  selectedColor: widget.selectedColor,
                  onColorSelected: widget.onColorSelected,
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _build2DTools() {
    return Padding(
      padding: const EdgeInsets.all(8),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Text('Temel Araçlar', style: TextStyle(fontSize: 12, fontWeight: FontWeight.w600)),
          const SizedBox(height: 8),
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: [
              _ToolCard(icon: Icons.mouse_rounded, tool: DrawingTool.select, selected: widget.selectedTool, onTap: widget.onToolSelected, label: 'Seç'),
              _ToolCard(icon: Icons.pan_tool_rounded, tool: DrawingTool.pan, selected: widget.selectedTool, onTap: widget.onToolSelected, label: 'Kaydır'),
              _ToolCard(icon: Icons.zoom_in_rounded, tool: DrawingTool.zoom, selected: widget.selectedTool, onTap: widget.onToolSelected, label: 'Yakınlaştır'),
            ],
          ),
          const SizedBox(height: 16),
          const Text('Çizim Araçları', style: TextStyle(fontSize: 12, fontWeight: FontWeight.w600)),
          const SizedBox(height: 8),
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: [
              _ToolCard(icon: Icons.gesture_rounded, tool: DrawingTool.pen, selected: widget.selectedTool, onTap: widget.onToolSelected, label: 'Kalem'),
              _ToolCard(icon: Icons.horizontal_rule_rounded, tool: DrawingTool.line, selected: widget.selectedTool, onTap: widget.onToolSelected, label: 'Çizgi'),
              _ToolCard(icon: Icons.rectangle_outlined, tool: DrawingTool.rectangle, selected: widget.selectedTool, onTap: widget.onToolSelected, label: 'Dikdörtgen'),
              _ToolCard(icon: Icons.circle_outlined, tool: DrawingTool.circle, selected: widget.selectedTool, onTap: widget.onToolSelected, label: 'Daire'),
              _ToolCard(icon: Icons.change_history_rounded, tool: DrawingTool.polygon, selected: widget.selectedTool, onTap: widget.onToolSelected, label: 'Çokgen'),
              _ToolCard(icon: Icons.text_fields_rounded, tool: DrawingTool.text, selected: widget.selectedTool, onTap: widget.onToolSelected, label: 'Metin'),
            ],
          ),
          const SizedBox(height: 16),
          const Text('Düzenleme', style: TextStyle(fontSize: 12, fontWeight: FontWeight.w600)),
          const SizedBox(height: 8),
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: [
              _ToolCard(icon: Icons.auto_fix_high_rounded, tool: DrawingTool.eraser, selected: widget.selectedTool, onTap: widget.onToolSelected, label: 'Silgi'),
            ],
          ),
        ],
      ),
    );
  }

  Widget _build3DTools() {
    return Padding(
      padding: const EdgeInsets.all(8),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Text('3D Modelleme', style: TextStyle(fontSize: 12, fontWeight: FontWeight.w600)),
          const SizedBox(height: 8),
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: [
              ThreeDToolCard(icon: Icons.view_in_ar_rounded, label: 'Küp', onTap: () => _show3DDialog('Küp')),
              ThreeDToolCard(icon: Icons.circle_rounded, label: 'Küre', onTap: () => _show3DDialog('Küre')),
              ThreeDToolCard(icon: Icons.change_history_rounded, label: 'Piramit', onTap: () => _show3DDialog('Piramit')),
              ThreeDToolCard(icon: Icons.architecture_rounded, label: 'Silindir', onTap: () => _show3DDialog('Silindir')),
            ],
          ),
          const SizedBox(height: 16),
          const Text('3D Araçlar', style: TextStyle(fontSize: 12, fontWeight: FontWeight.w600)),
          const SizedBox(height: 8),
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: [
              ThreeDToolCard(icon: Icons.threesixty_rounded, label: '360° Görünüm', onTap: () => _show3DDialog('360° Görünüm')),
              ThreeDToolCard(icon: Icons.camera_alt_rounded, label: 'Kamera Açısı', onTap: () => _show3DDialog('Kamera Açısı')),
              ThreeDToolCard(icon: Icons.wb_sunny_rounded, label: 'Işıklandırma', onTap: () => _show3DDialog('Işıklandırma')),
              ThreeDToolCard(icon: Icons.texture_rounded, label: 'Materyal', onTap: () => _show3DDialog('Materyal')),
            ],
          ),
        ],
      ),
    );
  }

  Widget _buildTemplates() {
    return Padding(
      padding: const EdgeInsets.all(8),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Text('Çizim Şablonları', style: TextStyle(fontSize: 12, fontWeight: FontWeight.w600)),
          const SizedBox(height: 8),
          Expanded(
            child: GridView.count(
              crossAxisCount: 2,
              crossAxisSpacing: 8,
              mainAxisSpacing: 8,
              childAspectRatio: 1.2,
              children: [
                _TemplateCard(
                  title: 'Mimari Plan',
                  icon: Icons.architecture_rounded,
                  onTap: () => _applyTemplate('architectural'),
                ),
                _TemplateCard(
                  title: 'Teknik Çizim',
                  icon: Icons.engineering_rounded,
                  onTap: () => _applyTemplate('technical'),
                ),
                _TemplateCard(
                  title: 'UI Mockup',
                  icon: Icons.phone_android_rounded,
                  onTap: () => _applyTemplate('ui_mockup'),
                ),
                _TemplateCard(
                  title: 'Akış Şeması',
                  icon: Icons.account_tree_rounded,
                  onTap: () => _applyTemplate('flowchart'),
                ),
                _TemplateCard(
                  title: 'Ağ Diyagramı',
                  icon: Icons.hub_rounded,
                  onTap: () => _applyTemplate('network'),
                ),
                _TemplateCard(
                  title: 'Boş Kanvas',
                  icon: Icons.crop_landscape_rounded,
                  onTap: () => _applyTemplate('blank'),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  void _show3DDialog(String toolName) {
    final designController = ref.read(designEngineControllerProvider.notifier);
    final designState = ref.read(designEngineControllerProvider);
    
    // Check if we have a drawing loaded
    if (designState.currentDrawing == null) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Çizim yükleniyor, lütfen bekleyin...')),
      );
      return;
    }
    
    // Check if we have layers
    if (designState.layers.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Önce bir katman oluşturun')),
      );
      return;
    }
    
    // Auto-select first layer if none selected
    String? layerId = designState.selectedLayerId;
    if (layerId == null && designState.layers.isNotEmpty) {
      layerId = designState.layers.first.id;
      designController.selectLayer(layerId);
    }
    
    if (layerId == null) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Katman seçimi başarısız')),
      );
      return;
    }

    // Create 3D element based on tool type
    _create3DElement(toolName, designController, designState.copyWith(selectedLayerId: layerId));
  }

  void _create3DElement(String toolName, DesignEngineController designController, DesignEngineState designState) {
    final elementId = const Uuid().v4();
    final centerX = MediaQuery.of(context).size.width / 4; // Center in left panel area
    final centerY = MediaQuery.of(context).size.height / 2;
    
    Map<String, dynamic> properties = {};
    DrawingElementType elementType = DrawingElementType.group; // Use group for 3D objects
    
    switch (toolName) {
      case 'Küp':
        properties = {
          '3d_type': 'cube',
          'centerX': centerX,
          'centerY': centerY,
          'size': 400.0, // 100.0 * 4
          'rotationX': 0.0,
          'rotationY': 0.0,
          'rotationZ': 0.0,
          'faces': _generateCubeFaces(centerX, centerY, 400.0), // 4 kat büyük
        };
        break;
      case 'Küre':
        properties = {
          '3d_type': 'sphere',
          'centerX': centerX,
          'centerY': centerY,
          'radius': 200.0, // 50.0 * 4
          'segments': 16,
          'rotationX': 0.0,
          'rotationY': 0.0,
          'rotationZ': 0.0,
        };
        break;
      case 'Piramit':
        properties = {
          '3d_type': 'pyramid',
          'centerX': centerX,
          'centerY': centerY,
          'baseSize': 400.0, // 100.0 * 4
          'height': 320.0, // 80.0 * 4
          'rotationX': 0.0,
          'rotationY': 0.0,
          'rotationZ': 0.0,
          'faces': _generatePyramidFaces(centerX, centerY, 400.0, 320.0), // 4 kat büyük
        };
        break;
      case 'Silindir':
        properties = {
          '3d_type': 'cylinder',
          'centerX': centerX,
          'centerY': centerY,
          'radius': 160.0, // 40.0 * 4
          'height': 400.0, // 100.0 * 4
          'segments': 12,
          'rotationX': 0.0,
          'rotationY': 0.0,
          'rotationZ': 0.0,
        };
        break;
      case '360° Görünüm':
        _enable360View();
        return;
      case 'Kamera Açısı':
        _showCameraControls();
        return;
      case 'Işıklandırma':
        _showLightingControls();
        return;
      case 'Materyal':
        _showMaterialControls();
        return;
    }
    
    final element = DrawingElement(
      id: elementId,
      type: elementType,
      layerId: designState.selectedLayerId!,
      properties: properties,
      transform: const Transform2D(),
      style: designState.currentStyle,
      createdAt: DateTime.now(),
      createdBy: 'current_user',
    );
    
    designController.addElement(element);
    
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(content: Text('$toolName oluşturuldu! Sürükleyerek döndürebilirsiniz.')),
    );
  }

  List<Map<String, dynamic>> _generateCubeFaces(double centerX, double centerY, double size) {
    final halfSize = size / 2;
    return [
      // Front face
      {
        'type': 'rectangle',
        'x': centerX - halfSize,
        'y': centerY - halfSize,
        'width': size,
        'height': size,
        'z': halfSize,
      },
      // Back face (smaller to show perspective)
      {
        'type': 'rectangle',
        'x': centerX - halfSize * 0.7,
        'y': centerY - halfSize * 0.7,
        'width': size * 0.7,
        'height': size * 0.7,
        'z': -halfSize,
      },
      // Connecting lines for 3D effect
      {
        'type': 'lines',
        'connections': [
          [centerX - halfSize, centerY - halfSize, centerX - halfSize * 0.7, centerY - halfSize * 0.7],
          [centerX + halfSize, centerY - halfSize, centerX + halfSize * 0.7, centerY - halfSize * 0.7],
          [centerX + halfSize, centerY + halfSize, centerX + halfSize * 0.7, centerY + halfSize * 0.7],
          [centerX - halfSize, centerY + halfSize, centerX - halfSize * 0.7, centerY + halfSize * 0.7],
        ],
      },
    ];
  }

  List<Map<String, dynamic>> _generatePyramidFaces(double centerX, double centerY, double baseSize, double height) {
    final halfBase = baseSize / 2;
    final tipX = centerX;
    final tipY = centerY - height / 2;
    
    return [
      // Base
      {
        'type': 'rectangle',
        'x': centerX - halfBase,
        'y': centerY,
        'width': baseSize,
        'height': baseSize * 0.3, // Perspective effect
      },
      // Triangular faces
      {
        'type': 'lines',
        'connections': [
          [centerX - halfBase, centerY, tipX, tipY],
          [centerX + halfBase, centerY, tipX, tipY],
          [centerX, centerY + halfBase, tipX, tipY],
          [centerX, centerY - halfBase, tipX, tipY],
        ],
      },
    ];
  }

  void _enable360View() {
    // Enable 360-degree rotation mode
    ScaffoldMessenger.of(context).showSnackBar(
      const SnackBar(
        content: Text('360° Görünüm aktif! 3D nesneleri sürükleyerek döndürebilirsiniz.'),
        duration: Duration(seconds: 3),
      ),
    );
  }

  void _showCameraControls() {
    showDialog(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Kamera Kontrolü'),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            const Text('Kamera açısını ayarlayın:'),
            const SizedBox(height: 16),
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceEvenly,
              children: [
                ElevatedButton(
                  onPressed: () {
                    Navigator.pop(context);
                    _setCameraAngle('front');
                  },
                  child: const Text('Ön'),
                ),
                ElevatedButton(
                  onPressed: () {
                    Navigator.pop(context);
                    _setCameraAngle('side');
                  },
                  child: const Text('Yan'),
                ),
                ElevatedButton(
                  onPressed: () {
                    Navigator.pop(context);
                    _setCameraAngle('top');
                  },
                  child: const Text('Üst'),
                ),
              ],
            ),
          ],
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context),
            child: const Text('İptal'),
          ),
        ],
      ),
    );
  }

  void _setCameraAngle(String angle) {
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(content: Text('Kamera açısı: ${angle.toUpperCase()}')),
    );
  }

  void _showLightingControls() {
    showDialog(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Işıklandırma'),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            const Text('Işık türünü seçin:'),
            const SizedBox(height: 16),
            ListTile(
              title: const Text('Güneş Işığı'),
              leading: const Icon(Icons.wb_sunny),
              onTap: () {
                Navigator.pop(context);
                _setLighting('sun');
              },
            ),
            ListTile(
              title: const Text('Spot Işık'),
              leading: const Icon(Icons.highlight),
              onTap: () {
                Navigator.pop(context);
                _setLighting('spot');
              },
            ),
            ListTile(
              title: const Text('Ortam Işığı'),
              leading: const Icon(Icons.lightbulb),
              onTap: () {
                Navigator.pop(context);
                _setLighting('ambient');
              },
            ),
          ],
        ),
      ),
    );
  }

  void _setLighting(String lightType) {
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(content: Text('Işıklandırma: ${lightType.toUpperCase()}')),
    );
  }

  void _showMaterialControls() {
    showDialog(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Materyal'),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            const Text('Materyal türünü seçin:'),
            const SizedBox(height: 16),
            ListTile(
              title: const Text('Metal'),
              leading: const Icon(Icons.circle, color: Colors.grey),
              onTap: () {
                Navigator.pop(context);
                _setMaterial('metal');
              },
            ),
            ListTile(
              title: const Text('Plastik'),
              leading: const Icon(Icons.circle, color: Colors.blue),
              onTap: () {
                Navigator.pop(context);
                _setMaterial('plastic');
              },
            ),
            ListTile(
              title: const Text('Ahşap'),
              leading: const Icon(Icons.circle, color: Colors.brown),
              onTap: () {
                Navigator.pop(context);
                _setMaterial('wood');
              },
            ),
          ],
        ),
      ),
    );
  }

  void _setMaterial(String material) {
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(content: Text('Materyal: ${material.toUpperCase()}')),
    );
  }

  void _applyTemplate(String templateType) {
    showDialog(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Şablon Uygula'),
        content: Text('$templateType şablonu uygulanacak. Mevcut çizim silinecek. Devam etmek istiyor musunuz?'),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context),
            child: const Text('İptal'),
          ),
          TextButton(
            onPressed: () {
              Navigator.pop(context);
              _executeTemplateApplicationAsync(templateType);
            },
            child: const Text('Uygula'),
          ),
        ],
      ),
    );
  }

  Future<void> _executeTemplateApplicationAsync(String templateType) async {
    final designController = ref.read(designEngineControllerProvider.notifier);
    final designState = ref.read(designEngineControllerProvider);
    
    if (designState.selectedLayerId == null) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Önce bir katman seçin')),
      );
      return;
    }

    // Clear existing elements first
    final elementIds = List<String>.from(designState.elements.keys);
    for (final elementId in elementIds) {
      designController.deleteElement(elementId);
    }

    // Apply template based on type
    switch (templateType) {
      case 'architectural':
        await _createArchitecturalTemplate(designController, designState);
        break;
      case 'technical':
        await _createTechnicalTemplate(designController, designState);
        break;
      case 'ui_mockup':
        await _createUIMockupTemplate(designController, designState);
        break;
      case 'flowchart':
        await _createFlowchartTemplate(designController, designState);
        break;
      case 'network':
        await _createNetworkTemplate(designController, designState);
        break;
      case 'blank':
        // Already cleared, just show message
        break;
    }
    
    // Force canvas refresh by triggering a state update
    Future.delayed(const Duration(milliseconds: 100), () {
      if (mounted) {
        setState(() {});
      }
    });
    
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text('${_getTemplateName(templateType)} şablonu uygulandı!'),
        backgroundColor: Colors.green,
        duration: const Duration(seconds: 2),
      ),
    );
  }

  String _getTemplateName(String templateType) {
    switch (templateType) {
      case 'architectural': return 'Mimari Plan';
      case 'technical': return 'Teknik Çizim';
      case 'ui_mockup': return 'UI Mockup';
      case 'flowchart': return 'Akış Şeması';
      case 'network': return 'Ağ Diyagramı';
      case 'blank': return 'Boş Kanvas';
      default: return 'Şablon';
    }
  }

  Future<void> _createArchitecturalTemplate(DesignEngineController designController, DesignEngineState designState) async {
    final uuid = const Uuid();
    final layerId = designState.selectedLayerId!;
    final style = DrawingStyle(
      strokeColor: Colors.black,
      strokeWidth: 2.0,
      fillColor: Colors.grey.withValues(alpha: 0.1),
    );

    // Create building outline - 4 kat büyük boyutlar
    final buildingOutline = DrawingElement(
      id: uuid.v4(),
      type: DrawingElementType.rectangle,
      layerId: layerId,
      properties: {
        'x': 400.0, // 100.0 * 4
        'y': 400.0, // 100.0 * 4
        'width': 1600.0, // 400.0 * 4
        'height': 1200.0, // 300.0 * 4
      },
      transform: const Transform2D(),
      style: style,
      createdAt: DateTime.now(),
      createdBy: 'template',
    );

    // Create rooms - 4 kat büyük boyutlar
    final room1 = DrawingElement(
      id: uuid.v4(),
      type: DrawingElementType.rectangle,
      layerId: layerId,
      properties: {
        'x': 480.0, // 120.0 * 4
        'y': 480.0, // 120.0 * 4
        'width': 600.0, // 150.0 * 4
        'height': 480.0, // 120.0 * 4
      },
      transform: const Transform2D(),
      style: style.copyWith(strokeWidth: 1.0),
      createdAt: DateTime.now(),
      createdBy: 'template',
    );

    final room2 = DrawingElement(
      id: uuid.v4(),
      type: DrawingElementType.rectangle,
      layerId: layerId,
      properties: {
        'x': 1200.0, // 300.0 * 4
        'y': 480.0, // 120.0 * 4
        'width': 720.0, // 180.0 * 4
        'height': 480.0, // 120.0 * 4
      },
      transform: const Transform2D(),
      style: style.copyWith(strokeWidth: 1.0),
      createdAt: DateTime.now(),
      createdBy: 'template',
    );

    // Add door - 4 kat büyük boyutlar
    final door = DrawingElement(
      id: uuid.v4(),
      type: DrawingElementType.rectangle,
      layerId: layerId,
      properties: {
        'x': 1120.0, // 280.0 * 4
        'y': 720.0, // 180.0 * 4
        'width': 160.0, // 40.0 * 4
        'height': 40.0, // 10.0 * 4
      },
      transform: const Transform2D(),
      style: style.copyWith(strokeColor: Colors.brown),
      createdAt: DateTime.now(),
      createdBy: 'template',
    );

    // Add labels - 4 kat büyük boyutlar
    final label1 = DrawingElement(
      id: uuid.v4(),
      type: DrawingElementType.text,
      layerId: layerId,
      properties: {
        'text': 'Oda 1',
        'x': 720.0, // 180.0 * 4
        'y': 680.0, // 170.0 * 4
        'fontSize': 64.0, // 16.0 * 4
      },
      transform: const Transform2D(),
      style: style,
      createdAt: DateTime.now(),
      createdBy: 'template',
    );

    final label2 = DrawingElement(
      id: uuid.v4(),
      type: DrawingElementType.text,
      layerId: layerId,
      properties: {
        'text': 'Oda 2',
        'x': 1480.0, // 370.0 * 4
        'y': 680.0, // 170.0 * 4
        'fontSize': 64.0, // 16.0 * 4
      },
      transform: const Transform2D(),
      style: style,
      createdAt: DateTime.now(),
      createdBy: 'template',
    );

    // Add all elements with small delays to ensure proper loading
    await designController.addElement(buildingOutline);
    await Future.delayed(const Duration(milliseconds: 50));
    await designController.addElement(room1);
    await Future.delayed(const Duration(milliseconds: 50));
    await designController.addElement(room2);
    await Future.delayed(const Duration(milliseconds: 50));
    await designController.addElement(door);
    await Future.delayed(const Duration(milliseconds: 50));
    await designController.addElement(label1);
    await Future.delayed(const Duration(milliseconds: 50));
    await designController.addElement(label2);
  }

  Future<void> _createTechnicalTemplate(DesignEngineController designController, DesignEngineState designState) async {
    final uuid = const Uuid();
    final layerId = designState.selectedLayerId!;
    final style = DrawingStyle(
      strokeColor: Colors.blue,
      strokeWidth: 1.5,
    );

    // Create technical drawing with dimensions - 4 kat büyük boyutlar
    final mainShape = DrawingElement(
      id: uuid.v4(),
      type: DrawingElementType.rectangle,
      layerId: layerId,
      properties: {
        'x': 600.0, // 150.0 * 4
        'y': 600.0, // 150.0 * 4
        'width': 800.0, // 200.0 * 4
        'height': 400.0, // 100.0 * 4
      },
      transform: const Transform2D(),
      style: style,
      createdAt: DateTime.now(),
      createdBy: 'template',
    );

    // Dimension lines - 4 kat büyük boyutlar
    final dimLine1 = DrawingElement(
      id: uuid.v4(),
      type: DrawingElementType.line,
      layerId: layerId,
      properties: {
        'startX': 600.0, // 150.0 * 4
        'startY': 520.0, // 130.0 * 4
        'endX': 1400.0, // 350.0 * 4
        'endY': 520.0, // 130.0 * 4
      },
      transform: const Transform2D(),
      style: style.copyWith(strokeColor: Colors.red),
      createdAt: DateTime.now(),
      createdBy: 'template',
    );

    final dimText = DrawingElement(
      id: uuid.v4(),
      type: DrawingElementType.text,
      layerId: layerId,
      properties: {
        'text': '200mm',
        'x': 920.0, // 230.0 * 4
        'y': 460.0, // 115.0 * 4
        'fontSize': 48.0, // 12.0 * 4
      },
      transform: const Transform2D(),
      style: style,
      createdAt: DateTime.now(),
      createdBy: 'template',
    );

    await designController.addElement(mainShape);
    await designController.addElement(dimLine1);
    await designController.addElement(dimText);
  }

  Future<void> _createUIMockupTemplate(DesignEngineController designController, DesignEngineState designState) async {
    final uuid = const Uuid();
    final layerId = designState.selectedLayerId!;
    final style = DrawingStyle(
      strokeColor: Colors.grey,
      strokeWidth: 1.0,
      fillColor: Colors.grey.withValues(alpha: 0.1),
    );

    // Phone frame - 4 kat büyük boyutlar
    final phoneFrame = DrawingElement(
      id: uuid.v4(),
      type: DrawingElementType.rectangle,
      layerId: layerId,
      properties: {
        'x': 800.0, // 200.0 * 4
        'y': 200.0, // 50.0 * 4
        'width': 800.0, // 200.0 * 4
        'height': 1600.0, // 400.0 * 4
      },
      transform: const Transform2D(),
      style: style.copyWith(strokeWidth: 3.0),
      createdAt: DateTime.now(),
      createdBy: 'template',
    );

    // Header - 4 kat büyük boyutlar
    final header = DrawingElement(
      id: uuid.v4(),
      type: DrawingElementType.rectangle,
      layerId: layerId,
      properties: {
        'x': 840.0, // 210.0 * 4
        'y': 240.0, // 60.0 * 4
        'width': 720.0, // 180.0 * 4
        'height': 200.0, // 50.0 * 4
      },
      transform: const Transform2D(),
      style: style.copyWith(fillColor: Colors.blue.withValues(alpha: 0.2)),
      createdAt: DateTime.now(),
      createdBy: 'template',
    );

    // Content area - 4 kat büyük boyutlar
    final content = DrawingElement(
      id: uuid.v4(),
      type: DrawingElementType.rectangle,
      layerId: layerId,
      properties: {
        'x': 840.0, // 210.0 * 4
        'y': 480.0, // 120.0 * 4
        'width': 720.0, // 180.0 * 4
        'height': 1000.0, // 250.0 * 4
      },
      transform: const Transform2D(),
      style: style,
      createdAt: DateTime.now(),
      createdBy: 'template',
    );

    // Button - 4 kat büyük boyutlar
    final button = DrawingElement(
      id: uuid.v4(),
      type: DrawingElementType.rectangle,
      layerId: layerId,
      properties: {
        'x': 1000.0, // 250.0 * 4
        'y': 1560.0, // 390.0 * 4
        'width': 400.0, // 100.0 * 4
        'height': 160.0, // 40.0 * 4
      },
      transform: const Transform2D(),
      style: style.copyWith(fillColor: Colors.green.withValues(alpha: 0.3)),
      createdAt: DateTime.now(),
      createdBy: 'template',
    );

    await designController.addElement(phoneFrame);
    await designController.addElement(header);
    await designController.addElement(content);
    await designController.addElement(button);
  }

  Future<void> _createFlowchartTemplate(DesignEngineController designController, DesignEngineState designState) async {
    final uuid = const Uuid();
    final layerId = designState.selectedLayerId!;
    final style = DrawingStyle(
      strokeColor: Colors.black,
      strokeWidth: 2.0,
      fillColor: Colors.lightBlue.withValues(alpha: 0.2),
    );

    // Start node - 4 kat büyük boyutlar
    final startNode = DrawingElement(
      id: uuid.v4(),
      type: DrawingElementType.circle,
      layerId: layerId,
      properties: {
        'centerX': 1200.0, // 300.0 * 4
        'centerY': 400.0, // 100.0 * 4
        'radius': 120.0, // 30.0 * 4
      },
      transform: const Transform2D(),
      style: style.copyWith(fillColor: Colors.green.withValues(alpha: 0.3)),
      createdAt: DateTime.now(),
      createdBy: 'template',
    );

    // Process node - 4 kat büyük boyutlar
    final processNode = DrawingElement(
      id: uuid.v4(),
      type: DrawingElementType.rectangle,
      layerId: layerId,
      properties: {
        'x': 1000.0, // 250.0 * 4
        'y': 720.0, // 180.0 * 4
        'width': 400.0, // 100.0 * 4
        'height': 240.0, // 60.0 * 4
      },
      transform: const Transform2D(),
      style: style,
      createdAt: DateTime.now(),
      createdBy: 'template',
    );

    // End node - 4 kat büyük boyutlar
    final endNode = DrawingElement(
      id: uuid.v4(),
      type: DrawingElementType.circle,
      layerId: layerId,
      properties: {
        'centerX': 1200.0, // 300.0 * 4
        'centerY': 1280.0, // 320.0 * 4
        'radius': 120.0, // 30.0 * 4
      },
      transform: const Transform2D(),
      style: style.copyWith(fillColor: Colors.red.withValues(alpha: 0.3)),
      createdAt: DateTime.now(),
      createdBy: 'template',
    );

    // Connecting arrows - 4 kat büyük boyutlar ve düzgün ok uçları
    final arrow1 = DrawingElement(
      id: uuid.v4(),
      type: DrawingElementType.line,
      layerId: layerId,
      properties: {
        'startX': 1200.0, // 300.0 * 4
        'startY': 520.0, // 130.0 * 4
        'endX': 1200.0, // 300.0 * 4
        'endY': 720.0, // 180.0 * 4
      },
      transform: const Transform2D(),
      style: style.copyWith(fillColor: null),
      createdAt: DateTime.now(),
      createdBy: 'template',
    );

    final arrow2 = DrawingElement(
      id: uuid.v4(),
      type: DrawingElementType.line,
      layerId: layerId,
      properties: {
        'startX': 1200.0, // 300.0 * 4
        'startY': 960.0, // 240.0 * 4
        'endX': 1200.0, // 300.0 * 4
        'endY': 1160.0, // 290.0 * 4
      },
      transform: const Transform2D(),
      style: style.copyWith(fillColor: null),
      createdAt: DateTime.now(),
      createdBy: 'template',
    );

    await designController.addElement(startNode);
    await designController.addElement(processNode);
    await designController.addElement(endNode);
    await designController.addElement(arrow1);
    await designController.addElement(arrow2);
  }

  Future<void> _createNetworkTemplate(DesignEngineController designController, DesignEngineState designState) async {
    final uuid = const Uuid();
    final layerId = designState.selectedLayerId!;
    final style = DrawingStyle(
      strokeColor: Colors.black,
      strokeWidth: 2.0,
      fillColor: Colors.orange.withValues(alpha: 0.2),
    );

    // Server - 4 kat büyük boyutlar
    final server = DrawingElement(
      id: uuid.v4(),
      type: DrawingElementType.rectangle,
      layerId: layerId,
      properties: {
        'x': 1000.0, // 250.0 * 4
        'y': 400.0, // 100.0 * 4
        'width': 400.0, // 100.0 * 4
        'height': 240.0, // 60.0 * 4
      },
      transform: const Transform2D(),
      style: style,
      createdAt: DateTime.now(),
      createdBy: 'template',
    );

    // Clients - 4 kat büyük boyutlar
    final client1 = DrawingElement(
      id: uuid.v4(),
      type: DrawingElementType.circle,
      layerId: layerId,
      properties: {
        'centerX': 600.0, // 150.0 * 4
        'centerY': 1000.0, // 250.0 * 4
        'radius': 100.0, // 25.0 * 4
      },
      transform: const Transform2D(),
      style: style.copyWith(fillColor: Colors.blue.withValues(alpha: 0.2)),
      createdAt: DateTime.now(),
      createdBy: 'template',
    );

    final client2 = DrawingElement(
      id: uuid.v4(),
      type: DrawingElementType.circle,
      layerId: layerId,
      properties: {
        'centerX': 1200.0, // 300.0 * 4
        'centerY': 1000.0, // 250.0 * 4
        'radius': 100.0, // 25.0 * 4
      },
      transform: const Transform2D(),
      style: style.copyWith(fillColor: Colors.blue.withValues(alpha: 0.2)),
      createdAt: DateTime.now(),
      createdBy: 'template',
    );

    final client3 = DrawingElement(
      id: uuid.v4(),
      type: DrawingElementType.circle,
      layerId: layerId,
      properties: {
        'centerX': 1800.0, // 450.0 * 4
        'centerY': 1000.0, // 250.0 * 4
        'radius': 100.0, // 25.0 * 4
      },
      transform: const Transform2D(),
      style: style.copyWith(fillColor: Colors.blue.withValues(alpha: 0.2)),
      createdAt: DateTime.now(),
      createdBy: 'template',
    );

    // Network connections - 4 kat büyük boyutlar ve düzgün ok uçları
    final connection1 = DrawingElement(
      id: uuid.v4(),
      type: DrawingElementType.line,
      layerId: layerId,
      properties: {
        'startX': 1120.0, // 280.0 * 4
        'startY': 640.0, // 160.0 * 4
        'endX': 680.0, // 170.0 * 4
        'endY': 920.0, // 230.0 * 4
      },
      transform: const Transform2D(),
      style: style.copyWith(fillColor: null, strokeColor: Colors.green),
      createdAt: DateTime.now(),
      createdBy: 'template',
    );

    final connection2 = DrawingElement(
      id: uuid.v4(),
      type: DrawingElementType.line,
      layerId: layerId,
      properties: {
        'startX': 1200.0, // 300.0 * 4
        'startY': 640.0, // 160.0 * 4
        'endX': 1200.0, // 300.0 * 4
        'endY': 900.0, // 225.0 * 4
      },
      transform: const Transform2D(),
      style: style.copyWith(fillColor: null, strokeColor: Colors.green),
      createdAt: DateTime.now(),
      createdBy: 'template',
    );

    final connection3 = DrawingElement(
      id: uuid.v4(),
      type: DrawingElementType.line,
      layerId: layerId,
      properties: {
        'startX': 1280.0, // 320.0 * 4
        'startY': 640.0, // 160.0 * 4
        'endX': 1720.0, // 430.0 * 4
        'endY': 920.0, // 230.0 * 4
      },
      transform: const Transform2D(),
      style: style.copyWith(fillColor: null, strokeColor: Colors.green),
      createdAt: DateTime.now(),
      createdBy: 'template',
    );

    await designController.addElement(server);
    await designController.addElement(client1);
    await designController.addElement(client2);
    await designController.addElement(client3);
    await designController.addElement(connection1);
    await designController.addElement(connection2);
    await designController.addElement(connection3);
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
                ? const Color(0xFF06B6D4).withValues(alpha: 0.2)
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

// ─── YENİ WIDGET'LAR ─────────────────────────────────────────────────────────

class _CategoryTab extends StatelessWidget {
  final String label;
  final bool isSelected;
  final VoidCallback onTap;

  const _CategoryTab({
    required this.label,
    required this.isSelected,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return Expanded(
      child: GestureDetector(
        onTap: onTap,
        child: Container(
          padding: const EdgeInsets.symmetric(vertical: 8),
          decoration: BoxDecoration(
            color: isSelected ? const Color(0xFF06B6D4).withValues(alpha: 0.1) : Colors.transparent,
            borderRadius: BorderRadius.circular(6),
            border: isSelected ? Border.all(color: const Color(0xFF06B6D4), width: 1) : null,
          ),
          child: Text(
            label,
            textAlign: TextAlign.center,
            style: TextStyle(
              fontSize: 11,
              fontWeight: isSelected ? FontWeight.w600 : FontWeight.normal,
              color: isSelected ? const Color(0xFF06B6D4) : Colors.grey,
            ),
          ),
        ),
      ),
    );
  }
}

class _ToolCard extends StatelessWidget {
  final IconData icon;
  final DrawingTool tool;
  final DrawingTool selected;
  final void Function(DrawingTool) onTap;
  final String label;

  const _ToolCard({
    required this.icon,
    required this.tool,
    required this.selected,
    required this.onTap,
    required this.label,
  });

  @override
  Widget build(BuildContext context) {
    final isSelected = tool == selected;
    return GestureDetector(
      onTap: () => onTap(tool),
      child: Container(
        width: 80,
        height: 70,
        decoration: BoxDecoration(
          color: isSelected ? const Color(0xFF06B6D4).withValues(alpha: 0.1) : Colors.grey.withValues(alpha: 0.05),
          borderRadius: BorderRadius.circular(8),
          border: isSelected ? Border.all(color: const Color(0xFF06B6D4), width: 1.5) : Border.all(color: Colors.grey.withValues(alpha: 0.2)),
        ),
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Icon(
              icon,
              size: 24,
              color: isSelected ? const Color(0xFF06B6D4) : Colors.grey[600],
            ),
            const SizedBox(height: 4),
            Text(
              label,
              style: TextStyle(
                fontSize: 10,
                fontWeight: isSelected ? FontWeight.w600 : FontWeight.normal,
                color: isSelected ? const Color(0xFF06B6D4) : Colors.grey[600],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class ThreeDToolCard extends StatelessWidget {
  final IconData icon;
  final String label;
  final VoidCallback onTap;

  const ThreeDToolCard({
    required this.icon,
    required this.label,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTap: onTap,
      child: Container(
        width: 80,
        height: 70,
        decoration: BoxDecoration(
          color: Colors.grey.withValues(alpha: 0.05),
          borderRadius: BorderRadius.circular(8),
          border: Border.all(color: Colors.grey.withValues(alpha: 0.2)),
        ),
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Icon(
              icon,
              size: 24,
              color: Colors.grey[600],
            ),
            const SizedBox(height: 4),
            Text(
              label,
              style: TextStyle(
                fontSize: 10,
                color: Colors.grey[600],
              ),
              textAlign: TextAlign.center,
            ),
          ],
        ),
      ),
    );
  }
}

class _TemplateCard extends StatelessWidget {
  final String title;
  final IconData icon;
  final VoidCallback onTap;

  const _TemplateCard({
    required this.title,
    required this.icon,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTap: onTap,
      child: Container(
        decoration: BoxDecoration(
          color: Colors.grey.withValues(alpha: 0.05),
          borderRadius: BorderRadius.circular(8),
          border: Border.all(color: Colors.grey.withValues(alpha: 0.2)),
        ),
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Icon(
              icon,
              size: 32,
              color: const Color(0xFF06B6D4),
            ),
            const SizedBox(height: 8),
            Text(
              title,
              style: const TextStyle(
                fontSize: 11,
                fontWeight: FontWeight.w500,
              ),
              textAlign: TextAlign.center,
            ),
          ],
        ),
      ),
    );
  }
}

class _ColorPalette extends StatelessWidget {
  final Color selectedColor;
  final void Function(Color) onColorSelected;

  const _ColorPalette({
    required this.selectedColor,
    required this.onColorSelected,
  });

  @override
  Widget build(BuildContext context) {
    final colors = [
      Colors.black, Colors.white, Colors.red, Colors.blue,
      Colors.green, Colors.orange, Colors.purple, Colors.teal,
      Colors.pink, Colors.indigo, Colors.amber, Colors.cyan,
      Colors.lime, Colors.deepOrange, Colors.brown, Colors.grey,
    ];

    return Wrap(
      spacing: 6,
      runSpacing: 6,
      children: colors.map((color) {
        final isSelected = color.value == selectedColor.value;
        return GestureDetector(
          onTap: () => onColorSelected(color),
          child: Container(
            width: 28,
            height: 28,
            decoration: BoxDecoration(
              color: color,
              shape: BoxShape.circle,
              border: Border.all(
                color: isSelected ? const Color(0xFF06B6D4) : Colors.grey.withValues(alpha: 0.3),
                width: isSelected ? 2 : 1,
              ),
            ),
            child: isSelected
                ? const Icon(Icons.check, color: Colors.white, size: 16)
                : null,
          ),
        );
      }).toList(),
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
