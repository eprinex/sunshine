# Design Document: Shape-Specific Measurement Dialogs

## Overview

This design document specifies the implementation of shape-specific measurement dialog system for the Sunshine Life Hub annotation feature. The system will replace the generic settings dialog with specialized dialogs for each shape type (triangle, rectangle, circle, line, arrow, point, angle, polygon, freehand), ensuring that user-entered measurements are properly displayed on the canvas and persisted across sessions.

### Problem Statement

The current annotation system has two critical issues:
1. User-entered measurements and labels are not displayed on the canvas
2. Each shape type has unique measurement properties that require specialized input interfaces

### Solution Overview

- **Factory Pattern**: Create a `SettingsDialogFactory` that instantiates the appropriate dialog based on annotation type
- **Base Dialog Class**: Implement `BaseShapeDialog` with common functionality (name, description, color, stroke width, label customization)
- **Shape-Specific Dialogs**: Create specialized dialogs for each shape type with appropriate measurement fields
- **Canvas Rendering**: Enhance `InteractivePainter` to display all measurements and labels with zoom-aware scaling
- **Persistence**: Ensure all measurements are serialized/deserialized through `Annotation` model

---

## Architecture

### High-Level Architecture Diagram

```
┌─────────────────────────────────────────────────────────────┐
│                    Annotation System                         │
├─────────────────────────────────────────────────────────────┤
│                                                               │
│  ┌──────────────────────────────────────────────────────┐   │
│  │         SettingsDialogFactory                        │   │
│  │  - Receives Annotation                              │   │
│  │  - Determines type                                  │   │
│  │  - Returns appropriate dialog                       │   │
│  └──────────────────────────────────────────────────────┘   │
│                          │                                    │
│         ┌────────────────┼────────────────┐                  │
│         ▼                ▼                ▼                  │
│  ┌─────────────┐  ┌─────────────┐  ┌─────────────┐          │
│  │ Triangle    │  │ Rectangle   │  │ Circle      │          │
│  │ Dialog      │  │ Dialog      │  │ Dialog      │          │
│  └─────────────┘  └─────────────┘  └─────────────┘          │
│         │                │                │                  │
│         └────────────────┼────────────────┘                  │
│                          │                                    │
│                          ▼                                    │
│              ┌──────────────────────┐                        │
│              │ BaseShapeDialog      │                        │
│              │ (Common UI/Logic)    │                        │
│              └──────────────────────┘                        │
│                          │                                    │
│         ┌────────────────┴────────────────┐                  │
│         ▼                                  ▼                  │
│  ┌──────────────────┐          ┌──────────────────┐          │
│  │ AnnotateController          │ InteractivePainter          │
│  │ (State Management)          │ (Canvas Rendering)          │
│  └──────────────────┘          └──────────────────┘          │
│         │                                  │                  │
│         └──────────────┬───────────────────┘                  │
│                        ▼                                      │
│              ┌──────────────────────┐                        │
│              │ Annotation Model     │                        │
│              │ (Data Persistence)   │                        │
│              └──────────────────────┘                        │
│                                                               │
└─────────────────────────────────────────────────────────────┘
```

### Data Flow

```
User Input (Settings Dialog)
         │
         ▼
Dialog collects measurements
         │
         ▼
updateAnnotation() called on AnnotateController
         │
         ▼
Annotation model updated with measurements
         │
         ▼
Auto-save triggered
         │
         ▼
InteractivePainter reads measurements
         │
         ▼
Canvas renders labels and measurements
         │
         ▼
User sees measurements on canvas
```

---

## Components and Interfaces

### 1. SettingsDialogFactory

**Purpose**: Factory pattern implementation to create appropriate dialog based on annotation type

**Location**: `lib/features/annotate/dialogs/settings_dialog_factory.dart`

```dart
class SettingsDialogFactory {
  /// Creates the appropriate settings dialog for the given annotation
  static Widget createDialog(Annotation annotation) {
    switch (annotation.type) {
      case AnnotationType.triangle:
        return TriangleSettingsDialog(annotation: annotation);
      case AnnotationType.rectangle:
        return RectangleSettingsDialog(annotation: annotation);
      case AnnotationType.circle:
        return CircleSettingsDialog(annotation: annotation);
      case AnnotationType.line:
        return LineSettingsDialog(annotation: annotation);
      case AnnotationType.arrow:
        return ArrowSettingsDialog(annotation: annotation);
      case AnnotationType.point:
        return PointSettingsDialog(annotation: annotation);
      case AnnotationType.angle:
        return AngleSettingsDialog(annotation: annotation);
      case AnnotationType.polygon:
        return PolygonSettingsDialog(annotation: annotation);
      case AnnotationType.freehand:
        return FreehandSettingsDialog(annotation: annotation);
      default:
        return GenericSettingsDialog(annotation: annotation);
    }
  }
}
```

### 2. BaseShapeDialog

**Purpose**: Base class with common functionality for all shape-specific dialogs

**Location**: `lib/features/annotate/dialogs/base_shape_dialog.dart`

**Key Features**:
- Common UI sections (name, description, color, stroke width, label customization)
- Shared state management
- Common validation logic
- Label placement and customization controls

```dart
abstract class BaseShapeDialog extends ConsumerStatefulWidget {
  final Annotation annotation;
  
  const BaseShapeDialog({required this.annotation});
  
  @override
  ConsumerState<BaseShapeDialog> createState() => _BaseShapeDialogState();
}

abstract class BaseShapeDialogState<T extends BaseShapeDialog> 
    extends ConsumerState<T> {
  // Common properties
  late TextEditingController nameController;
  late TextEditingController descriptionController;
  late Color selectedColor;
  late double strokeWidth;
  late LabelPlacement labelPlacement;
  late Color labelColor;
  late double labelFontSize;
  late double labelBoxOpacity;
  late Color labelBoxColor;
  late double labelBoxPadding;
  late bool labelSeparate;
  late LabelPlacement measurementPlacement;
  
  @override
  void initState() {
    super.initState();
    _initializeCommonProperties();
  }
  
  void _initializeCommonProperties() {
    nameController = TextEditingController(text: widget.annotation.name ?? '');
    descriptionController = TextEditingController(
      text: widget.annotation.description ?? ''
    );
    selectedColor = Color(widget.annotation.colorValue);
    strokeWidth = widget.annotation.strokeWidth;
    labelPlacement = widget.annotation.labelPlacement;
    labelColor = widget.annotation.labelColor != null
        ? Color(widget.annotation.labelColor!)
        : selectedColor;
    labelFontSize = widget.annotation.labelFontSize;
    labelBoxOpacity = widget.annotation.labelBoxOpacity;
    labelBoxColor = widget.annotation.labelBoxColor != null
        ? Color(widget.annotation.labelBoxColor!)
        : Colors.white;
    labelBoxPadding = widget.annotation.labelBoxPadding;
    labelSeparate = widget.annotation.labelSeparate;
    measurementPlacement = widget.annotation.measurementPlacement 
        ?? LabelPlacement.center;
  }
  
  /// Build shape-specific measurement fields
  /// Implemented by subclasses
  Widget buildMeasurementFields();
  
  /// Collect shape-specific measurements
  /// Implemented by subclasses
  Map<String, dynamic> collectMeasurements();
  
  /// Build the complete dialog UI
  @override
  Widget build(BuildContext context) {
    return Dialog(
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
      child: Container(
        constraints: const BoxConstraints(maxHeight: 600),
        padding: const EdgeInsets.all(20),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            _buildHeader(),
            const SizedBox(height: 20),
            Flexible(
              child: SingleChildScrollView(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    _buildCommonSection(),
                    const SizedBox(height: 20),
                    buildMeasurementFields(),
                    const SizedBox(height: 20),
                    _buildLabelCustomizationSection(),
                    const SizedBox(height: 20),
                    _buildActionButtons(),
                  ],
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
  
  Widget _buildHeader() { /* ... */ }
  Widget _buildCommonSection() { /* ... */ }
  Widget _buildLabelCustomizationSection() { /* ... */ }
  Widget _buildActionButtons() { /* ... */ }
  
  void _saveAndClose() {
    final measurements = collectMeasurements();
    ref.read(annotateControllerProvider.notifier).updateAnnotation(
      id: widget.annotation.id,
      name: nameController.text,
      description: descriptionController.text,
      colorValue: selectedColor.value,
      strokeWidth: strokeWidth,
      labelPlacement: labelPlacement,
      labelColor: labelColor.value,
      labelFontSize: labelFontSize,
      labelBoxOpacity: labelBoxOpacity,
      labelBoxColor: labelBoxColor.value,
      labelBoxPadding: labelBoxPadding,
      labelSeparate: labelSeparate,
      measurementPlacement: measurementPlacement,
      ...measurements,
    );
    Navigator.pop(context);
  }
}
```

### 3. Shape-Specific Dialog Classes

#### TriangleSettingsDialog

**Location**: `lib/features/annotate/dialogs/triangle_settings_dialog.dart`

**Measurement Fields**:
- side1Measurement, side2Measurement, side3Measurement (with unit)
- angle1Measurement, angle2Measurement, angle3Measurement (in degrees)
- triangleSubtype selector

#### RectangleSettingsDialog

**Location**: `lib/features/annotate/dialogs/rectangle_settings_dialog.dart`

**Measurement Fields**:
- side1Measurement (width) with unit
- side2Measurement (height) with unit
- quadrilateralSubtype selector
- Dynamic field adjustment based on subtype

#### CircleSettingsDialog

**Location**: `lib/features/annotate/dialogs/circle_settings_dialog.dart`

**Measurement Fields**:
- radiusMeasurement with unit
- diameterMeasurement with unit (auto-calculated)
- showRadius checkbox
- showCircumference checkbox
- showArea checkbox

#### LineSettingsDialog

**Location**: `lib/features/annotate/dialogs/line_settings_dialog.dart`

**Measurement Fields**:
- Length measurement with unit

#### ArrowSettingsDialog

**Location**: `lib/features/annotate/dialogs/arrow_settings_dialog.dart`

**Measurement Fields**:
- Length measurement with unit
- arrowStartStyle selector
- arrowEndStyle selector

#### PointSettingsDialog

**Location**: `lib/features/annotate/dialogs/point_settings_dialog.dart`

**Measurement Fields**:
- Name/label field
- Color and size customization

#### AngleSettingsDialog

**Location**: `lib/features/annotate/dialogs/angle_settings_dialog.dart`

**Measurement Fields**:
- Angle measurement in degrees
- Display arc checkbox

#### PolygonSettingsDialog

**Location**: `lib/features/annotate/dialogs/polygon_settings_dialog.dart`

**Measurement Fields**:
- Dynamic side measurement fields (N fields based on vertex count)
- polygonSubtype selector
- Dynamic field adjustment based on subtype

#### FreehandSettingsDialog

**Location**: `lib/features/annotate/dialogs/freehand_settings_dialog.dart`

**Measurement Fields**:
- Name field
- Description field
- Color and stroke width customization

### 4. Enhanced InteractivePainter

**Location**: `lib/features/annotate/interactive_painter.dart`

**New Methods**:
- `_drawMeasurementLabels()`: Render all measurement values on canvas
- `_drawNameLabel()`: Render annotation name
- `_calculateLabelPosition()`: Position labels based on placement enum
- `_getZoomAdjustedFontSize()`: Scale font size inversely with zoom

**Key Enhancements**:
- Display measurements for all shape types
- Apply zoom-aware font scaling
- Render label backgrounds with customization
- Support separate label and measurement placement

---

## Data Models

### Annotation Model Extensions

The `Annotation` model already contains all necessary fields. No changes needed to the model itself.

**Existing Measurement Fields**:
```dart
// Triangle
double? angle1Measurement;
double? angle2Measurement;
double? angle3Measurement;
double? side1Measurement;
double? side2Measurement;
double? side3Measurement;
double? side4Measurement;

// Circle
double? radiusMeasurement;
double? diameterMeasurement;
bool showRadius;
bool showCircumference;
bool showArea;

// Label customization
int? labelColor;
double labelFontSize;
double labelBoxOpacity;
int? labelBoxColor;
double labelBoxPadding;
bool labelSeparate;
LabelPlacement? measurementPlacement;

// Arrow
ArrowEndStyle arrowStartStyle;
ArrowEndStyle arrowEndStyle;

// Shape subtypes
TriangleSubtype? triangleSubtype;
QuadrilateralSubtype? quadrilateralSubtype;
PolygonSubtype? polygonSubtype;
```

---

## Correctness Properties

Before writing correctness properties, I need to analyze the acceptance criteria to determine which are testable through property-based testing.


### Prework Analysis Summary

After analyzing all 15 requirements with their acceptance criteria, I've classified them as follows:

**Property-Based Testing Applicable**: YES

The feature includes many universal properties suitable for PBT:
- Label rendering at correct positions (for any name/label/placement)
- Measurement persistence (for any entered values)
- Zoom-aware scaling (for any zoom level)
- Unit conversion and display (for any unit)
- Validation logic (for any input values)
- Factory pattern behavior (for any annotation type)
- Serialization/deserialization (for any measurement values)

**Property Reflection**: After reviewing all identified properties, I've consolidated redundant ones:
- Properties 1.1, 1.2, 1.3 can be combined into one comprehensive label rendering property
- Properties 2.6, 2.7 (triangle measurements) follow the same pattern as 3.7, 3.8 (rectangle measurements) and 8.6 (polygon measurements) - these can be generalized into one measurement rendering property
- Properties 4.4, 4.5, 4.6 (circle display options) can be combined into one conditional rendering property
- Properties 4.7, 4.8 (radius/diameter auto-calculation) can be combined into one bidirectional calculation property

---

## Correctness Properties

*A property is a characteristic or behavior that should hold true across all valid executions of a system—essentially, a formal statement about what the system should do. Properties serve as the bridge between human-readable specifications and machine-verifiable correctness guarantees.*

### Property 1: Label Rendering at Configured Positions

*For any* annotation with a name, label, and label placement configuration, the Interactive_Painter SHALL render the name and/or label at the position specified by labelPlacement (or measurementPlacement if labelSeparate is true).

**Validates: Requirements 1.1, 1.2, 1.3, 1.4, 1.5**

### Property 2: Label Customization Application

*For any* annotation with label customization properties (labelColor, labelFontSize, labelBoxOpacity, labelBoxColor, labelBoxPadding), the Interactive_Painter SHALL apply all customization properties when rendering labels.

**Validates: Requirement 1.6**

### Property 3: Measurement Persistence

*For any* annotation with entered measurements (side measurements, angle measurements, radius, diameter, etc.), when the annotation is saved and then loaded, all measurements SHALL be preserved exactly as entered.

**Validates: Requirements 2.5, 3.6, 4.7, 4.8, 5.6, 6.4, 7.4, 8.5, 9.4, 11.1, 11.2, 11.3, 11.4, 11.5, 11.6**

### Property 4: Measurement Display on Canvas

*For any* annotation with non-zero measurements, the Interactive_Painter SHALL display each measurement at the appropriate position on the canvas (edge midpoints for side measurements, vertices for angle measurements, etc.).

**Validates: Requirements 2.6, 2.7, 3.7, 3.8, 5.7, 6.5, 7.5, 8.6, 9.5**

### Property 5: Conditional Rendering Based on Display Flags

*For any* annotation with display flags (showRadius, showCircumference, showArea, display arc), the Interactive_Painter SHALL render the corresponding element if and only if the flag is true.

**Validates: Requirements 4.4, 4.5, 4.6, 7.6**

### Property 6: Circle Measurement Auto-Calculation

*For any* circle annotation, if the user enters a radius measurement, the diameter SHALL be auto-calculated as 2 × radius, and vice versa (if diameter is entered, radius SHALL be calculated as diameter ÷ 2).

**Validates: Requirements 4.7, 4.8**

### Property 7: Dynamic UI Field Adjustment

*For any* annotation with dynamic field counts (polygons with N sides, rectangles with different subtypes), the Settings_Dialog SHALL display the correct number of measurement input fields matching the shape's properties.

**Validates: Requirements 3.4, 3.5, 8.2, 8.4**

### Property 8: Factory Pattern Type Determination

*For any* annotation type, the SettingsDialogFactory SHALL determine the annotation type correctly and return the appropriate shape-specific dialog class (or a generic fallback for unsupported types).

**Validates: Requirements 10.2, 10.3, 10.5**

### Property 9: Zoom-Aware Font Scaling

*For any* zoom level, the Interactive_Painter SHALL scale label font sizes inversely with zoom to maintain readability, with effective font size clamped between a minimum (at zoom > 1.5) and maximum (at zoom < 0.7).

**Validates: Requirements 12.1, 12.2, 12.3, 12.4, 12.5, 12.6**

### Property 10: Unit Display and Persistence

*For any* measurement with a selected unit, the Settings_Dialog SHALL display the unit label next to the measurement field, the Interactive_Painter SHALL append the unit label to the rendered measurement, and the unit SHALL be persisted with the annotation.

**Validates: Requirements 13.1, 13.2, 13.3, 13.4, 13.5, 13.6**

### Property 11: Input Validation

*For any* measurement input, the Settings_Dialog SHALL validate the input and display appropriate error/warning indicators for non-numeric values, negative values, or invalid combinations (e.g., triangle angles summing > 180°).

**Validates: Requirements 14.1, 14.2, 14.3, 14.5**

### Property 12: Null vs Zero Distinction

*For any* measurement field, if the field is left empty, the Annotation_System SHALL treat it as null (not set) rather than zero, and this distinction SHALL be preserved through serialization and deserialization.

**Validates: Requirement 11.6, 14.5**

### Property 13: Arrow Endpoint Rendering

*For any* arrow annotation with selected endpoint styles (arrowStartStyle, arrowEndStyle), the Interactive_Painter SHALL render the arrow endpoints according to the selected styles (arrow, line, circle, filledCircle, or none).

**Validates: Requirement 5.8**

### Property 14: Turkish Locale Number Formatting

*For any* measurement value displayed in the Settings_Dialog or on the canvas, the number SHALL be formatted according to Turkish locale conventions (comma as decimal separator).

**Validates: Requirement 15.3**

---

## Error Handling

### Validation Errors

1. **Non-numeric Input**: Display error indicator, prevent saving with invalid data
2. **Negative Values**: Display warning, allow saving (informational only)
3. **Invalid Angle Sum**: For triangles, display warning if angles sum > 180°
4. **Empty Fields**: Treat as null, not zero

### Persistence Errors

1. **Auto-save Failure**: Log error, retry on next state change
2. **Load Failure**: Display error dialog, allow user to retry or discard
3. **Serialization Error**: Log error, skip problematic annotation

### UI Errors

1. **Dialog Creation Failure**: Return generic fallback dialog
2. **Rendering Error**: Skip problematic annotation, continue rendering others

---

## Testing Strategy

### Unit Tests

**Dialog Creation and Initialization**:
- Test each shape-specific dialog initializes with correct annotation data
- Test factory returns correct dialog for each annotation type
- Test fallback dialog for unsupported types

**Measurement Input and Validation**:
- Test non-numeric input validation
- Test negative value warnings
- Test triangle angle sum validation
- Test empty field handling (null vs zero)

**Auto-Calculation**:
- Test circle radius/diameter auto-calculation
- Test rectangle dimension adjustment based on subtype
- Test polygon field count adjustment based on subtype

**Persistence**:
- Test measurements are saved to annotation model
- Test measurements are persisted through auto-save
- Test measurements are restored when loading project
- Test null values are preserved (not converted to zero)

**Localization**:
- Test all UI text is in Turkish
- Test Turkish geometric terminology
- Test Turkish number formatting

### Property-Based Tests

**Label Rendering** (Property 1):
- Generate random name/label strings and label placements
- Verify rendered output contains name/label at correct position
- Test with labelSeparate true/false
- Minimum 100 iterations

**Measurement Persistence** (Property 3):
- Generate random measurement values for each shape type
- Save annotation, load project, verify measurements restored
- Test with null values, zero values, and positive values
- Minimum 100 iterations

**Measurement Display** (Property 4):
- Generate random measurements for each shape type
- Verify each non-zero measurement appears at correct position
- Test with various zoom levels
- Minimum 100 iterations

**Conditional Rendering** (Property 5):
- Generate annotations with display flags true/false
- Verify elements render only when flags are true
- Test all display flag combinations
- Minimum 100 iterations

**Circle Auto-Calculation** (Property 6):
- Generate random radius values, verify diameter = 2 × radius
- Generate random diameter values, verify radius = diameter ÷ 2
- Test round-trip: radius → diameter → radius
- Minimum 100 iterations

**Factory Pattern** (Property 8):
- Generate annotations of all supported types
- Verify factory returns correct dialog class
- Test unsupported type returns fallback
- Minimum 100 iterations

**Zoom Scaling** (Property 9):
- Generate random zoom levels and font sizes
- Verify font size scales inversely with zoom
- Verify clamping at zoom < 0.7 and zoom > 1.5
- Minimum 100 iterations

**Unit Display** (Property 10):
- Generate random measurements with all supported units
- Verify unit label displayed in dialog and on canvas
- Verify unit persisted with annotation
- Minimum 100 iterations

**Input Validation** (Property 11):
- Generate random invalid inputs (non-numeric, negative, invalid combinations)
- Verify appropriate error/warning indicators displayed
- Verify validation doesn't prevent saving (warnings only)
- Minimum 100 iterations

**Null vs Zero** (Property 12):
- Generate annotations with null and zero measurements
- Serialize and deserialize
- Verify null values preserved (not converted to zero)
- Minimum 100 iterations

### Integration Tests

**End-to-End Dialog Flow**:
- Create annotation → Open settings → Enter measurements → Save → Verify on canvas
- Test for each shape type
- Test with various measurement values and customizations

**Project Persistence**:
- Create project with multiple annotations
- Save project
- Close and reopen project
- Verify all measurements and customizations preserved

**Zoom and Pan**:
- Create annotations with measurements
- Zoom in/out
- Verify measurements remain readable
- Verify label positions adjust correctly

---

## File Organization

```
lib/features/annotate/
├── dialogs/
│   ├── settings_dialog_factory.dart          # Factory pattern
│   ├── base_shape_dialog.dart                # Base class
│   ├── triangle_settings_dialog.dart         # Triangle-specific
│   ├── rectangle_settings_dialog.dart        # Rectangle-specific
│   ├── circle_settings_dialog.dart           # Circle-specific
│   ├── line_settings_dialog.dart             # Line-specific
│   ├── arrow_settings_dialog.dart            # Arrow-specific
│   ├── point_settings_dialog.dart            # Point-specific
│   ├── angle_settings_dialog.dart            # Angle-specific
│   ├── polygon_settings_dialog.dart          # Polygon-specific
│   ├── freehand_settings_dialog.dart         # Freehand-specific
│   ├── generic_settings_dialog.dart          # Fallback dialog
│   └── shared_dialog_widgets.dart            # Reusable dialog components
├── annotation_model.dart                     # (existing, no changes)
├── annotate_controller.dart                  # (existing, enhanced)
├── interactive_painter.dart                  # (existing, enhanced)
└── annotation_settings_dialog.dart           # (existing, deprecated)
```

---

## Class Hierarchy

```
BaseShapeDialog (abstract)
├── TriangleSettingsDialog
├── RectangleSettingsDialog
├── CircleSettingsDialog
├── LineSettingsDialog
├── ArrowSettingsDialog
├── PointSettingsDialog
├── AngleSettingsDialog
├── PolygonSettingsDialog
├── FreehandSettingsDialog
└── GenericSettingsDialog (fallback)
```

---

## Method Signatures (Pseudocode)

### SettingsDialogFactory

```dart
class SettingsDialogFactory {
  static Widget createDialog(Annotation annotation) {
    // Determine annotation type and return appropriate dialog
  }
}
```

### BaseShapeDialog

```dart
abstract class BaseShapeDialog extends ConsumerStatefulWidget {
  // Abstract methods for subclasses
  Widget buildMeasurementFields();
  Map<String, dynamic> collectMeasurements();
  
  // Common methods
  void _initializeCommonProperties();
  void _saveAndClose();
  Widget _buildHeader();
  Widget _buildCommonSection();
  Widget _buildLabelCustomizationSection();
  Widget _buildActionButtons();
}
```

### InteractivePainter Enhancements

```dart
class InteractivePainter extends CustomPainter {
  // New methods
  void _drawMeasurementLabels(Canvas canvas, Annotation ann);
  void _drawNameLabel(Canvas canvas, Annotation ann);
  Offset _calculateLabelPosition(Annotation ann, LabelPlacement placement);
  double _getZoomAdjustedFontSize(double baseFontSize);
  
  // Enhanced methods
  void _drawAnnotation(Canvas canvas, Annotation ann);
  void _drawTriangle(Canvas canvas, Annotation ann, Paint paint);
  void _drawRectangle(Canvas canvas, Annotation ann, Paint paint);
  void _drawCircle(Canvas canvas, Annotation ann, Paint paint);
}
```

### AnnotateController Enhancements

```dart
class AnnotateController extends Notifier<AnnotateState> {
  // Existing method (already supports all measurement fields)
  void updateAnnotation({
    required String id,
    // ... all measurement parameters
  });
}
```

---

## Integration Points

### 1. Dialog Invocation

**Current**: `AnnotationSettingsDialog` opened directly
**New**: Use `SettingsDialogFactory.createDialog(annotation)` to get appropriate dialog

**Location**: `lib/features/annotate/screens/annotate_screen.dart` or wherever dialog is opened

```dart
// Before
showDialog(
  context: context,
  builder: (context) => AnnotationSettingsDialog(annotation: annotation),
);

// After
showDialog(
  context: context,
  builder: (context) => SettingsDialogFactory.createDialog(annotation),
);
```

### 2. Canvas Rendering

**Current**: `InteractivePainter` renders shapes but not measurements
**New**: Enhanced `InteractivePainter` renders measurements and labels

**Location**: `lib/features/annotate/interactive_painter.dart`

```dart
// In _drawAnnotation method, after drawing shape
_drawMeasurementLabels(canvas, ann);
_drawNameLabel(canvas, ann);
```

### 3. State Management

**Current**: `AnnotateController.updateAnnotation()` already supports all measurement fields
**New**: No changes needed - existing method handles all measurements

---

## Turkish Localization

### Geometric Terms

| English | Turkish |
|---------|---------|
| Side | Kenar |
| Angle | Açı |
| Radius | Yarıçap |
| Diameter | Çap |
| Circumference | Çevre |
| Area | Alan |
| Width | Genişlik |
| Height | Yükseklik |
| Length | Uzunluk |
| Vertex | Köşe |
| Edge | Kenar |
| Arc | Yay |

### UI Labels

| English | Turkish |
|---------|---------|
| Settings | Ayarlar |
| Measurements | Ölçümler |
| Label | Etiket |
| Name | Ad |
| Description | Açıklama |
| Color | Renk |
| Stroke Width | Çizgi Kalınlığı |
| Unit | Birim |
| Save | Kaydet |
| Cancel | İptal |
| Display | Göster |
| Show | Göster |
| Hide | Gizle |

---

## Dependencies

### Existing Dependencies (No New Dependencies Required)

- `flutter_riverpod`: State management
- `flutter`: UI framework
- `sunshine_life_hub/core/units/units.dart`: Unit definitions
- `sunshine_life_hub/core/theme/accent_controller.dart`: Theme colors

---

## Backward Compatibility

- Existing `Annotation` model is fully compatible (all measurement fields already exist)
- Existing `AnnotateController` is fully compatible (updateAnnotation already supports all fields)
- Existing `InteractivePainter` will be enhanced (no breaking changes)
- Old `AnnotationSettingsDialog` can be deprecated gradually

---

## Future Enhancements

1. **Measurement History**: Track measurement changes over time
2. **Measurement Templates**: Save and reuse common measurement configurations
3. **Batch Operations**: Apply measurements to multiple annotations at once
4. **Measurement Validation Rules**: Define custom validation rules per project
5. **Measurement Export**: Export measurements to CSV/PDF
6. **Measurement Comparison**: Compare measurements across annotations
