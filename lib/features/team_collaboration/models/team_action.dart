/// Takım işlemleri enum'u
enum TeamAction {
  /// Takım yönetimi (üye ekleme/çıkarma, rol değiştirme)
  manageTeam,
  
  /// Çizim oluşturma ve düzenleme
  createDrawing,
  editDrawing,
  deleteDrawing,
  viewDrawings,
  editDrawings,
  deleteDrawings,
  
  /// Proje yönetimi
  createProject,
  editProject,
  deleteProject,
  
  /// Canvas kontrolü (freeze/unfreeze)
  freezeCanvas,
  unfreezeCanvas,
  
  /// Undo işlemleri
  undoChanges,
  undoBlockChanges,
  
  /// Mesajlaşma
  sendMessage,
  deleteMessage,
  
  /// Dosya paylaşımı
  uploadFile,
  deleteFile,
  
  /// Audit log görüntüleme
  viewAuditLogs,
  
  /// Video konferans başlatma
  startVideoCall,
  
  /// Template yönetimi
  manageTemplates,
}

/// TeamAction için extension metodları
extension TeamActionExtension on TeamAction {
  /// İşlem adı
  String get name {
    switch (this) {
      case TeamAction.manageTeam:
        return 'manage_team';
      case TeamAction.createDrawing:
        return 'create_drawing';
      case TeamAction.editDrawing:
        return 'edit_drawing';
      case TeamAction.deleteDrawing:
        return 'delete_drawing';
      case TeamAction.viewDrawings:
        return 'view_drawings';
      case TeamAction.editDrawings:
        return 'edit_drawings';
      case TeamAction.deleteDrawings:
        return 'delete_drawings';
      case TeamAction.createProject:
        return 'create_project';
      case TeamAction.editProject:
        return 'edit_project';
      case TeamAction.deleteProject:
        return 'delete_project';
      case TeamAction.freezeCanvas:
        return 'freeze_canvas';
      case TeamAction.unfreezeCanvas:
        return 'unfreeze_canvas';
      case TeamAction.undoChanges:
        return 'undo_changes';
      case TeamAction.undoBlockChanges:
        return 'undo_block_changes';
      case TeamAction.sendMessage:
        return 'send_message';
      case TeamAction.deleteMessage:
        return 'delete_message';
      case TeamAction.uploadFile:
        return 'upload_file';
      case TeamAction.deleteFile:
        return 'delete_file';
      case TeamAction.viewAuditLogs:
        return 'view_audit_logs';
      case TeamAction.startVideoCall:
        return 'start_video_call';
      case TeamAction.manageTemplates:
        return 'manage_templates';
    }
  }

  /// İşlem açıklaması
  String get description {
    switch (this) {
      case TeamAction.manageTeam:
        return 'Takım yönetimi';
      case TeamAction.createDrawing:
        return 'Çizim oluşturma';
      case TeamAction.editDrawing:
        return 'Çizim düzenleme';
      case TeamAction.deleteDrawing:
        return 'Çizim silme';
      case TeamAction.viewDrawings:
        return 'Çizimleri görüntüleme';
      case TeamAction.editDrawings:
        return 'Çizimleri düzenleme';
      case TeamAction.deleteDrawings:
        return 'Çizimleri silme';
      case TeamAction.createProject:
        return 'Proje oluşturma';
      case TeamAction.editProject:
        return 'Proje düzenleme';
      case TeamAction.deleteProject:
        return 'Proje silme';
      case TeamAction.freezeCanvas:
        return 'Canvas dondurma';
      case TeamAction.unfreezeCanvas:
        return 'Canvas açma';
      case TeamAction.undoChanges:
        return 'Değişiklikleri geri alma';
      case TeamAction.undoBlockChanges:
        return 'Blok değişiklikleri geri alma';
      case TeamAction.sendMessage:
        return 'Mesaj gönderme';
      case TeamAction.deleteMessage:
        return 'Mesaj silme';
      case TeamAction.uploadFile:
        return 'Dosya yükleme';
      case TeamAction.deleteFile:
        return 'Dosya silme';
      case TeamAction.viewAuditLogs:
        return 'Audit log görüntüleme';
      case TeamAction.startVideoCall:
        return 'Video konferans başlatma';
      case TeamAction.manageTemplates:
        return 'Template yönetimi';
    }
  }

  /// Sadece Team_Captain'ın yapabileceği işlemler
  bool get requiresTeamCaptain {
    switch (this) {
      case TeamAction.freezeCanvas:
      case TeamAction.unfreezeCanvas:
      case TeamAction.undoChanges:
      case TeamAction.undoBlockChanges:
      case TeamAction.deleteProject:
        return true;
      default:
        return false;
    }
  }

  /// Admin veya Team_Captain'ın yapabileceği işlemler
  bool get requiresAdminOrCaptain {
    switch (this) {
      case TeamAction.manageTeam:
      case TeamAction.createProject:
      case TeamAction.editProject:
      case TeamAction.deleteDrawing:
      case TeamAction.manageTemplates:
      case TeamAction.viewAuditLogs:
        return true;
      default:
        return requiresTeamCaptain;
    }
  }

  /// Tüm takım üyelerinin yapabileceği işlemler
  bool get allowsAllMembers {
    switch (this) {
      case TeamAction.createDrawing:
      case TeamAction.editDrawing:
      case TeamAction.sendMessage:
      case TeamAction.uploadFile:
      case TeamAction.startVideoCall:
        return true;
      default:
        return false;
    }
  }
}