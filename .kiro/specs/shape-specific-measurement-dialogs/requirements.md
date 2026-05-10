# Requirements Document

## Introduction

This document specifies requirements for a shape-specific measurement dialog system in the Sunshine Life Hub annotation feature. The current system uses a generic settings dialog for all shape types, which leads to two critical issues: (1) user-entered measurements and labels are not displayed on the canvas, and (2) each shape type has unique measurement properties that require specialized input interfaces. This feature will create dedicated settings dialogs for each shape type (triangle, rectangle, circle, line, arrow, point, angle, polygon, freehand) with appropriate measurement fields, and ensure all entered data is properly rendered on the canvas.

## Glossary

- **Annotation_System**: The Flutter-based drawing and measurement system in lib/features/annotate/
- **Settings_Dialog**: The UI component that allows users to configure annotation properties
- **Interactive_Painter**: The CustomPainter class responsible for rendering annotations on canvas
- **Annotation_Model**: The data model representing an annotation with all its properties
- **Measurement_Field**: A specific numeric property of a shape (e.g., side length, angle, radius)
- **Canvas_Renderer**: The component that draws annotations and their measurements on screen
- **Shape_Type**: The geometric type of an annotation (triangle, rectangle, circle, etc.)
- **Label_Display**: The visual representation of user-entered names and measurements on canvas

## Requirements

### Requirement 1: Display User-Entered Labels and Names on Canvas

**User Story:** As a user, I want to see the names and labels I enter in the settings dialog displayed on my annotations, so that I can identify and document my measurements.

#### Acceptance Criteria

1. WHEN a user enters a name in the settings dialog, THE Interactive_Painter SHALL display the name on the canvas at the configured label placement position
2. WHEN a user enters a label in the settings dialog, THE Interactive_Painter SHALL display the label on the canvas at the configured label placement position
3. WHEN both name and label are provided, THE Interactive_Painter SHALL display both values according to the labelSeparate configuration
4. IF labelSeparate is true, THEN THE Interactive_Painter SHALL display the name at labelPlacement and measurements at measurementPlacement
5. IF labelSeparate is false, THEN THE Interactive_Painter SHALL display name and measurements together at labelPlacement
6. THE Interactive_Painter SHALL apply all label customization properties (labelColor, labelFontSize, labelBoxOpacity, labelBoxColor, labelBoxPadding) when rendering labels

### Requirement 2: Triangle-Specific Settings Dialog

**User Story:** As a user, I want a specialized settings dialog for triangles that allows me to enter 3 side lengths and 3 angle measurements, so that I can fully document triangle dimensions.

#### Acceptance Criteria

1. WHEN a user opens settings for a triangle annotation, THE Annotation_System SHALL display a triangle-specific dialog
2. THE Triangle_Settings_Dialog SHALL provide input fields for side1Measurement, side2Measurement, and side3Measurement with unit selection
3. THE Triangle_Settings_Dialog SHALL provide input fields for angle1Measurement, angle2Measurement, and angle3Measurement in degrees
4. THE Triangle_Settings_Dialog SHALL display triangle subtype selection (equilateral, right, isosceles, obtuse, acute, scalene)
5. WHEN the user saves the dialog, THE Annotation_System SHALL update the annotation model with all entered measurements
6. THE Interactive_Painter SHALL display all non-zero side measurements at the midpoint of each corresponding edge
7. THE Interactive_Painter SHALL display all non-zero angle measurements near each corresponding vertex

### Requirement 3: Rectangle and Square Settings Dialog

**User Story:** As a user, I want a specialized settings dialog for rectangles and squares that allows me to enter width and height measurements, so that I can document rectangular dimensions.

#### Acceptance Criteria

1. WHEN a user opens settings for a rectangle annotation, THE Annotation_System SHALL display a rectangle-specific dialog
2. THE Rectangle_Settings_Dialog SHALL provide input fields for side1Measurement (width) and side2Measurement (height) with unit selection
3. THE Rectangle_Settings_Dialog SHALL display quadrilateral subtype selection (square, rectangle, parallelogram, trapezoid, rhombus, kite)
4. IF the subtype is square, THEN THE Rectangle_Settings_Dialog SHALL show a single dimension field that applies to all sides
5. IF the subtype is rectangle, THEN THE Rectangle_Settings_Dialog SHALL show separate width and height fields
6. WHEN the user saves the dialog, THE Annotation_System SHALL update the annotation model with entered measurements
7. THE Interactive_Painter SHALL display width measurement below the rectangle center
8. THE Interactive_Painter SHALL display height measurement to the right of the rectangle center

### Requirement 4: Circle Settings Dialog

**User Story:** As a user, I want a specialized settings dialog for circles that allows me to enter radius, diameter, circumference, and area, so that I can document circular measurements comprehensively.

#### Acceptance Criteria

1. WHEN a user opens settings for a circle annotation, THE Annotation_System SHALL display a circle-specific dialog
2. THE Circle_Settings_Dialog SHALL provide input fields for radiusMeasurement and diameterMeasurement with unit selection
3. THE Circle_Settings_Dialog SHALL provide checkboxes for showRadius, showCircumference, and showArea
4. WHEN showRadius is true, THE Interactive_Painter SHALL draw a line from center to edge and display the radius value at the midpoint
5. WHEN showCircumference is true, THE Interactive_Painter SHALL calculate and display the circumference value (2πr) near the circle
6. WHEN showArea is true, THE Interactive_Painter SHALL calculate and display the area value (πr²) near the circle
7. WHEN the user enters radiusMeasurement, THE Circle_Settings_Dialog SHALL auto-calculate and display diameterMeasurement
8. WHEN the user enters diameterMeasurement, THE Circle_Settings_Dialog SHALL auto-calculate and display radiusMeasurement

### Requirement 5: Line and Arrow Settings Dialog

**User Story:** As a user, I want a specialized settings dialog for lines and arrows that allows me to enter length measurements and configure arrow endpoints, so that I can document linear dimensions and directional indicators.

#### Acceptance Criteria

1. WHEN a user opens settings for a line annotation, THE Annotation_System SHALL display a line-specific dialog
2. THE Line_Settings_Dialog SHALL provide an input field for length measurement with unit selection
3. WHEN a user opens settings for an arrow annotation, THE Annotation_System SHALL display an arrow-specific dialog
4. THE Arrow_Settings_Dialog SHALL provide an input field for length measurement with unit selection
5. THE Arrow_Settings_Dialog SHALL provide arrow endpoint style selectors for arrowStartStyle and arrowEndStyle (arrow, line, circle, filledCircle, none)
6. WHEN the user saves the dialog, THE Annotation_System SHALL update the annotation model with entered measurements and styles
7. THE Interactive_Painter SHALL display the length measurement at the midpoint of the line or arrow
8. THE Interactive_Painter SHALL render arrow endpoints according to the selected styles

### Requirement 6: Point Settings Dialog

**User Story:** As a user, I want a specialized settings dialog for point annotations that allows me to enter a name or label, so that I can mark and identify specific locations.

#### Acceptance Criteria

1. WHEN a user opens settings for a point annotation, THE Annotation_System SHALL display a point-specific dialog
2. THE Point_Settings_Dialog SHALL provide an input field for name/label
3. THE Point_Settings_Dialog SHALL provide color and size customization options
4. WHEN the user saves the dialog, THE Annotation_System SHALL update the annotation model with the entered name
5. THE Interactive_Painter SHALL display the name near the point marker
6. THE Interactive_Painter SHALL render the point with the selected color and size

### Requirement 7: Angle Settings Dialog

**User Story:** As a user, I want a specialized settings dialog for angle annotations that allows me to enter the angle measurement in degrees, so that I can document angular measurements.

#### Acceptance Criteria

1. WHEN a user opens settings for an angle annotation, THE Annotation_System SHALL display an angle-specific dialog
2. THE Angle_Settings_Dialog SHALL provide an input field for angle measurement in degrees
3. THE Angle_Settings_Dialog SHALL provide an option to display the angle arc
4. WHEN the user saves the dialog, THE Annotation_System SHALL update the annotation model with the entered angle
5. THE Interactive_Painter SHALL display the angle measurement near the vertex
6. IF display arc is enabled, THEN THE Interactive_Painter SHALL draw an arc between the two angle rays

### Requirement 8: Polygon Settings Dialog

**User Story:** As a user, I want a specialized settings dialog for polygons that allows me to enter measurements for each side, so that I can document multi-sided shapes.

#### Acceptance Criteria

1. WHEN a user opens settings for a polygon annotation, THE Annotation_System SHALL display a polygon-specific dialog
2. THE Polygon_Settings_Dialog SHALL provide input fields for N side measurements where N is the number of polygon vertices
3. THE Polygon_Settings_Dialog SHALL display polygon subtype selection (pentagon, hexagon, heptagon, octagon, nonagon, decagon)
4. THE Polygon_Settings_Dialog SHALL dynamically adjust the number of measurement fields based on the polygon subtype
5. WHEN the user saves the dialog, THE Annotation_System SHALL update the annotation model with all entered measurements
6. THE Interactive_Painter SHALL display each non-zero side measurement at the midpoint of the corresponding edge

### Requirement 9: Freehand Settings Dialog

**User Story:** As a user, I want a specialized settings dialog for freehand annotations that allows me to enter a name and description, so that I can label and describe irregular shapes.

#### Acceptance Criteria

1. WHEN a user opens settings for a freehand annotation, THE Annotation_System SHALL display a freehand-specific dialog
2. THE Freehand_Settings_Dialog SHALL provide input fields for name and description
3. THE Freehand_Settings_Dialog SHALL provide color and stroke width customization options
4. WHEN the user saves the dialog, THE Annotation_System SHALL update the annotation model with entered values
5. THE Interactive_Painter SHALL display the name at the center of the freehand shape's bounding box
6. THE Interactive_Painter SHALL render the freehand path with the selected color and stroke width

### Requirement 10: Settings Dialog Factory

**User Story:** As a developer, I want a factory pattern that creates the appropriate settings dialog based on annotation type, so that the system is maintainable and extensible.

#### Acceptance Criteria

1. THE Annotation_System SHALL implement a Settings_Dialog_Factory class
2. WHEN the factory receives an annotation, THE Settings_Dialog_Factory SHALL determine the annotation type
3. THE Settings_Dialog_Factory SHALL instantiate and return the appropriate shape-specific dialog class
4. THE Settings_Dialog_Factory SHALL support all annotation types (triangle, rectangle, circle, line, arrow, point, angle, polygon, freehand, text, counter, note)
5. IF an unsupported annotation type is provided, THEN THE Settings_Dialog_Factory SHALL return a generic fallback dialog
6. THE Settings_Dialog_Factory SHALL be extensible to support new shape types without modifying existing code

### Requirement 11: Measurement Persistence

**User Story:** As a user, I want my entered measurements to be saved with the annotation, so that they persist across app sessions and project loads.

#### Acceptance Criteria

1. WHEN a user saves a settings dialog, THE Annotation_System SHALL update the annotation model in the controller state
2. THE Annotation_Controller SHALL trigger auto-save to persist the updated annotation
3. WHEN a project is loaded, THE Annotation_Storage_Service SHALL restore all annotation measurements from storage
4. THE Annotation_Model SHALL serialize all measurement fields (side1Measurement, side2Measurement, radiusMeasurement, etc.) to JSON
5. THE Annotation_Model SHALL deserialize all measurement fields from JSON when loading
6. FOR ALL measurement fields, THE Annotation_Model SHALL preserve null values to distinguish between "not set" and "set to zero"

### Requirement 12: Measurement Display Consistency

**User Story:** As a user, I want measurement displays to be consistent and readable at different zoom levels, so that I can always read my annotations clearly.

#### Acceptance Criteria

1. THE Interactive_Painter SHALL scale label font sizes inversely with zoom level to maintain readability
2. WHEN zoom is less than 0.7, THE Interactive_Painter SHALL use a maximum effective font size
3. WHEN zoom is greater than 1.5, THE Interactive_Painter SHALL use a minimum effective font size
4. THE Interactive_Painter SHALL apply the same scaling to measurement labels and name labels
5. THE Interactive_Painter SHALL maintain label box padding proportional to zoom level
6. THE Interactive_Painter SHALL ensure label backgrounds remain opaque enough to read against any background color

### Requirement 13: Unit Conversion Support

**User Story:** As a user, I want to enter measurements in my preferred unit (mm, cm, m, inch, foot) and have them displayed correctly, so that I can work with familiar units.

#### Acceptance Criteria

1. THE Settings_Dialog SHALL provide a unit selector dropdown with all supported units (mm, cm, m, inch, foot)
2. WHEN a user selects a unit, THE Settings_Dialog SHALL display the unit label next to all measurement input fields
3. WHEN measurements are displayed on canvas, THE Interactive_Painter SHALL append the unit label to the measurement value
4. THE Annotation_Model SHALL store the selected unit with each annotation
5. THE Annotation_System SHALL respect the user's global unit preference from SharedPreferences as the default
6. WHEN a user changes the unit in a settings dialog, THE Annotation_System SHALL update only that annotation's unit without affecting others

### Requirement 14: Validation and Error Handling

**User Story:** As a user, I want the system to validate my measurement inputs and provide helpful feedback, so that I can correct errors before saving.

#### Acceptance Criteria

1. WHEN a user enters a non-numeric value in a measurement field, THE Settings_Dialog SHALL display an error indicator
2. WHEN a user enters a negative value in a measurement field, THE Settings_Dialog SHALL display a warning
3. WHEN a user enters angle measurements that sum to more than 180° for a triangle, THE Settings_Dialog SHALL display a validation warning
4. THE Settings_Dialog SHALL allow saving even with validation warnings (warnings are informational, not blocking)
5. WHEN a measurement field is empty, THE Annotation_System SHALL treat it as null (not set) rather than zero
6. THE Settings_Dialog SHALL provide clear placeholder text (e.g., "0.0") to indicate expected input format

### Requirement 15: Accessibility and Localization

**User Story:** As a Turkish-speaking user, I want all dialog labels and messages in Turkish, so that I can use the feature in my native language.

#### Acceptance Criteria

1. THE Settings_Dialog SHALL display all labels, buttons, and messages in Turkish
2. THE Settings_Dialog SHALL use appropriate Turkish terminology for geometric terms (kenar, açı, yarıçap, çap, etc.)
3. THE Settings_Dialog SHALL format numbers according to Turkish locale conventions
4. THE Settings_Dialog SHALL support keyboard navigation for all input fields
5. THE Settings_Dialog SHALL provide sufficient color contrast for all text elements (WCAG AA compliance)
6. THE Settings_Dialog SHALL support screen reader accessibility for all interactive elements

