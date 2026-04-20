class GreetingHelper {
  static String getDynamicGreeting() {
    final hour = DateTime.now().hour;
    
    if (hour >= 5 && hour < 12) {
      return _getMorningGreeting();
    } else if (hour >= 12 && hour < 17) {
      return _getAfternoonGreeting();
    } else if (hour >= 17 && hour < 22) {
      return _getEveningGreeting();
    } else {
      return _getNightGreeting();
    }
  }
  
  static String _getMorningGreeting() {
    final greetings = [
      'Günaydın! ☀️ Harika bir gün olacak',
      'Günaydın! 🌅 Enerjik bir gün diliyorum',
      'Güne güzel başladınız! ☕',
      'Günaydın! 🌞 Bugün harikasınız',
      'Güzel bir sabah! 🌻 Keyifli günler',
    ];
    return greetings[DateTime.now().day % greetings.length];
  }
  
  static String _getAfternoonGreeting() {
    final greetings = [
      'İyi öğlenler! 🌤️ Keyifli bir öğle arası',
      'Harika bir öğlen! ☀️ Enerjiniz bol olsun',
      'İyi öğlenler! 🌿 Dinlenmeyi unutmayın',
      'Güzel bir gün geçiriyorsunuz! 🌸',
      'İyi öğlenler! 🎯 Hedeflerinize yakınsınız',
    ];
    return greetings[DateTime.now().day % greetings.length];
  }
  
  static String _getEveningGreeting() {
    final greetings = [
      'İyi akşamlar! 🌆 Keyifli bir akşam',
      'Güzel bir akşam! 🌇 Rahatla zamanı',
      'İyi akşamlar! ✨ Huzurlu bir gece olsun',
      'Akşamınız aydınlık olsun! 🌙',
      'İyi akşamlar! 🎨 Kendinize zaman ayırın',
    ];
    return greetings[DateTime.now().day % greetings.length];
  }
  
  static String _getNightGreeting() {
    final greetings = [
      'İyi geceler! 🌙 Tatlı rüyalar',
      'Huzurlu bir gece! ⭐ İyi uykular',
      'Gece gece ne arıyorsun! 😴 Dinlen biraz',
      'İyi geceler! 🌛 Yarın yeni bir gün',
      'Sessiz bir gece! 🌠 İyi uykular',
    ];
    return greetings[DateTime.now().day % greetings.length];
  }
}
