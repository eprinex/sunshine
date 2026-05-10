import 'package:sunshine_life_hub/models/backup/backup_enums.dart';

class BackupException implements Exception {
  final String message;
  final BackupErrorType type;
  final dynamic originalError;

  BackupException(this.message, this.type, [this.originalError]);

  @override
  String toString() => 'BackupException: $message';
}

class ErrorMessages {
  static const networkError = 'İnternet bağlantısı yok. Lütfen bağlantınızı kontrol edin.';
  static const authError = 'Oturum süreniz dolmuş. Lütfen tekrar giriş yapın.';
  static const permissionError = 'Bu işlem için yetkiniz yok.';
  static const quotaExceeded = 'Depolama alanınız dolu. Lütfen eski dosyaları silin.';
  static const fileNotFound = 'Dosya bulunamadı.';
  static const corruptedData = 'Veri bozuk. Lütfen destek ekibiyle iletişime geçin.';
  static const versionMismatch = 'Yedek versiyonu uyumsuz. Uygulama güncellemesi gerekebilir.';
  static const unknownError = 'Beklenmeyen bir hata oluştu. Lütfen tekrar deneyin.';

  static String getMessageForType(BackupErrorType type) {
    switch (type) {
      case BackupErrorType.networkError:
        return networkError;
      case BackupErrorType.authenticationError:
        return authError;
      case BackupErrorType.permissionError:
        return permissionError;
      case BackupErrorType.quotaExceeded:
        return quotaExceeded;
      case BackupErrorType.fileNotFound:
        return fileNotFound;
      case BackupErrorType.corruptedData:
        return corruptedData;
      case BackupErrorType.versionMismatch:
        return versionMismatch;
      case BackupErrorType.unknown:
        return unknownError;
    }
  }
}
