import 'dart:math' as math;

/// Geometrik şekiller için hesaplama yardımcıları
class GeometryCalculator {
  // ==================== DAİRE ====================
  
  /// Yarıçaptan çap hesapla
  static double calculateDiameter(double radius) {
    return radius * 2;
  }
  
  /// Çaptan yarıçap hesapla
  static double calculateRadius(double diameter) {
    return diameter / 2;
  }
  
  /// Daire alanı hesapla (π * r²)
  static double calculateCircleArea(double radius) {
    return math.pi * radius * radius;
  }
  
  /// Daire çevresi hesapla (2 * π * r)
  static double calculateCircumference(double radius) {
    return 2 * math.pi * radius;
  }
  
  // ==================== ÜÇGEN ====================
  
  /// Pisagor teoremi ile hipotenüsü hesapla (dik üçgen için)
  static double calculateHypotenuse(double side1, double side2) {
    return math.sqrt(side1 * side1 + side2 * side2);
  }
  
  /// Pisagor teoremi ile dik kenarı hesapla (dik üçgen için)
  static double calculateSideFromHypotenuse(double hypotenuse, double knownSide) {
    if (hypotenuse <= knownSide) return 0;
    return math.sqrt(hypotenuse * hypotenuse - knownSide * knownSide);
  }
  
  /// İki açıdan üçüncü açıyı hesapla (toplamları 180°)
  static double? calculateThirdAngle(double angle1, double angle2) {
    final sum = angle1 + angle2;
    if (sum >= 180 || sum < 0) return null;
    return 180 - sum;
  }
  
  /// Üç açının toplamının 180° olup olmadığını kontrol et
  static bool isValidTriangleAngles(double angle1, double angle2, double angle3) {
    final sum = angle1 + angle2 + angle3;
    return (sum - 180).abs() < 0.01; // Floating point tolerance
  }
  
  /// Üçgen alanı (Heron formülü)
  static double? calculateTriangleArea(double side1, double side2, double side3) {
    // Üçgen eşitsizliği kontrolü
    if (side1 + side2 <= side3 || 
        side1 + side3 <= side2 || 
        side2 + side3 <= side1) {
      return null;
    }
    
    final s = (side1 + side2 + side3) / 2; // Yarı çevre
    final area = math.sqrt(s * (s - side1) * (s - side2) * (s - side3));
    return area;
  }
  
  /// Dik üçgen alanı (basit formül)
  static double calculateRightTriangleArea(double base, double height) {
    return (base * height) / 2;
  }
  
  // ==================== DİKDÖRTGEN ====================
  
  /// Dikdörtgen alanı
  static double calculateRectangleArea(double width, double height) {
    return width * height;
  }
  
  /// Dikdörtgen çevresi
  static double calculateRectanglePerimeter(double width, double height) {
    return 2 * (width + height);
  }
  
  /// Dikdörtgen köşegeni (Pisagor)
  static double calculateRectangleDiagonal(double width, double height) {
    return math.sqrt(width * width + height * height);
  }
  
  // ==================== KARE ====================
  
  /// Kare alanı
  static double calculateSquareArea(double side) {
    return side * side;
  }
  
  /// Kare çevresi
  static double calculateSquarePerimeter(double side) {
    return 4 * side;
  }
  
  /// Kare köşegeni
  static double calculateSquareDiagonal(double side) {
    return side * math.sqrt(2);
  }
  
  // ==================== YARDIMCI FONKSİYONLAR ====================
  
  /// Radyan'dan derece'ye çevir
  static double radiansToDegrees(double radians) {
    return radians * 180 / math.pi;
  }
  
  /// Derece'den radyan'a çevir
  static double degreesToRadians(double degrees) {
    return degrees * math.pi / 180;
  }
  
  /// İki nokta arası mesafe
  static double distanceBetweenPoints(double x1, double y1, double x2, double y2) {
    final dx = x2 - x1;
    final dy = y2 - y1;
    return math.sqrt(dx * dx + dy * dy);
  }
  
  /// Sayıyı belirli ondalık basamağa yuvarla
  static double roundToDecimal(double value, int decimals) {
    final factor = math.pow(10, decimals);
    return (value * factor).round() / factor;
  }
  
  // ==================== AKILLI ÖNERİLER ====================
  
  /// Dik üçgen mi kontrol et (Pisagor teoremi)
  static bool isRightTriangle(double side1, double side2, double side3) {
    final sides = [side1, side2, side3]..sort();
    final a = sides[0];
    final b = sides[1];
    final c = sides[2]; // En uzun kenar
    
    // Pisagor teoremi: a² + b² = c²
    final sumOfSquares = a * a + b * b;
    final hypotenuseSquare = c * c;
    
    return (sumOfSquares - hypotenuseSquare).abs() < 0.01;
  }
  
  /// Eşkenar üçgen mi kontrol et
  static bool isEquilateralTriangle(double side1, double side2, double side3) {
    return (side1 - side2).abs() < 0.01 &&
           (side2 - side3).abs() < 0.01 &&
           (side1 - side3).abs() < 0.01;
  }
  
  /// İkizkenar üçgen mi kontrol et
  static bool isIsoscelesTriangle(double side1, double side2, double side3) {
    return (side1 - side2).abs() < 0.01 ||
           (side2 - side3).abs() < 0.01 ||
           (side1 - side3).abs() < 0.01;
  }
}
