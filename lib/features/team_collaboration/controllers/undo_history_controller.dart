import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:sunshine_life_hub/features/team_collaboration/models/drawing_model.dart';
import 'package:sunshine_life_hub/features/team_collaboration/services/undo_history_service.dart';
import 'package:sunshine_life_hub/features/team_collaboration/services/firebase_realtime_service.dart';
import 'package:sunshine_life_hub/features/team_collaboration/providers/firebase_data_provider.dart';

class UndoHistoryState {
  final bool isLoading;
  final String? error;

  UndoHistoryState({this.isLoading = false, this.error});

  UndoHistoryState copyWith({bool? isLoading, String? error}) {
    return UndoHistoryState(
      isLoading: isLoading ?? this.isLoading,
      error: error ?? this.error,
    );
  }
}

class UndoHistoryController extends Notifier<UndoHistoryState> {
  late UndoHistoryService _service;
  late FirebaseRealtimeService _realtimeService;

  @override
  UndoHistoryState build() {
    _service = ref.watch(undoHistoryServiceProvider);
    _realtimeService = ref.watch(firebaseRealtimeServiceProvider);
    return UndoHistoryState();
  }

  /// Her çizim eylemini geçmişe kaydeder
  Future<void> saveChange(DrawingChange change) async {
    try {
      await _service.saveChangeToHistory(change);
    } catch (e) {
      // Arka plan işlemi olduğu için sadece logla yetiniyoruz
      print('Change history save error: $e');
    }
  }

  /// Tekil geri alma işlemini yönetir
  Future<void> undoIndividualChange(String drawingId, DrawingChange change) async {
    state = state.copyWith(isLoading: true, error: null);
    try {
      // 1. Firestore history güncelle
      await _service.undoChange(
        drawingId: drawingId,
        changeId: change.id,
      );

      // 2. Realtime DB üzerinden diğer istemcilere ters işlemi bildir
      final reverseChange = _createReverseChange(change);
      await _realtimeService.broadcastDrawingChange(reverseChange);
      
      state = state.copyWith(isLoading: false);
    } catch (e) {
      state = state.copyWith(isLoading: false, error: e.toString());
    }
  }

  /// Blok geri alma işlemini yönetir
  Future<void> undoBlockChanges(String drawingId, String targetUserId, DateTime since) async {
    state = state.copyWith(isLoading: true, error: null);
    try {
      // 1. Firestore üzerinden tümünü isUndone yap
      final undoneChanges = await _service.undoBlockChanges(
        drawingId: drawingId,
        targetUserId: targetUserId,
        since: since,
      );

      // 2. Ters işlemleri Realtime DB üzerinden yayınla
      for (final change in undoneChanges) {
        final reverseChange = _createReverseChange(change);
        await _realtimeService.broadcastDrawingChange(reverseChange);
      }

      state = state.copyWith(isLoading: false);
    } catch (e) {
      state = state.copyWith(isLoading: false, error: e.toString());
    }
  }

  /// Orijinal değişikliğin tersini (reverse) oluşturur
  DrawingChange _createReverseChange(DrawingChange original) {
    ChangeType reverseType;
    Map<String, dynamic> reverseData = {};

    switch (original.type) {
      case ChangeType.add:
        reverseType = ChangeType.delete;
        reverseData = {'id': original.data['id']};
        break;
      case ChangeType.delete:
        reverseType = ChangeType.add;
        reverseData = original.data;
        break;
      case ChangeType.update:
        reverseType = ChangeType.update;
        // Gerçek implementasyonda objenin eski durumu data içine basılır
        // Şimdilik aynen yayınlıyoruz.
        reverseData = original.data; 
        break;
      default:
        reverseType = original.type;
        reverseData = original.data;
    }

    return DrawingChange(
      id: 'undo_${original.id}',
      drawingId: original.drawingId,
      userId: original.userId, 
      type: reverseType,
      data: reverseData,
      timestamp: DateTime.now(),
      parentChangeId: original.id,
    );
  }
}

final undoHistoryControllerProvider = NotifierProvider<UndoHistoryController, UndoHistoryState>(UndoHistoryController.new);
