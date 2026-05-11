import 'dart:async';
import 'dart:io';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_database/firebase_database.dart';
import 'package:firebase_storage/firebase_storage.dart';
import 'package:uuid/uuid.dart';
import 'package:sunshine_life_hub/features/team_collaboration/models/message_model.dart';
import 'package:sunshine_life_hub/features/team_collaboration/services/firebase_data_service.dart';
import 'package:sunshine_life_hub/features/team_collaboration/config/firebase_schema.dart';
import 'package:sunshine_life_hub/features/team_collaboration/providers/firebase_data_provider.dart';

/// Communication State
class CommunicationState {
  final List<ChannelModel> channels;
  final String? selectedChannelId;
  final ChannelModel? selectedChannel;
  final Map<String, List<MessageModel>> channelMessages;
  final Map<String, List<TypingIndicator>> typingIndicators;
  final Map<String, int> unreadCounts;
  final bool isLoading;
  final String? error;
  final DateTime? lastUpdated;

  const CommunicationState({
    this.channels = const [],
    this.selectedChannelId,
    this.selectedChannel,
    this.channelMessages = const {},
    this.typingIndicators = const {},
    this.unreadCounts = const {},
    this.isLoading = false,
    this.error,
    this.lastUpdated,
  });

  CommunicationState copyWith({
    List<ChannelModel>? channels,
    String? selectedChannelId,
    ChannelModel? selectedChannel,
    Map<String, List<MessageModel>>? channelMessages,
    Map<String, List<TypingIndicator>>? typingIndicators,
    Map<String, int>? unreadCounts,
    bool? isLoading,
    String? error,
    DateTime? lastUpdated,
  }) {
    return CommunicationState(
      channels: channels ?? this.channels,
      selectedChannelId: selectedChannelId ?? this.selectedChannelId,
      selectedChannel: selectedChannel ?? this.selectedChannel,
      channelMessages: channelMessages ?? this.channelMessages,
      typingIndicators: typingIndicators ?? this.typingIndicators,
      unreadCounts: unreadCounts ?? this.unreadCounts,
      isLoading: isLoading ?? this.isLoading,
      error: error ?? this.error,
      lastUpdated: lastUpdated ?? this.lastUpdated,
    );
  }

  // Helper getters
  List<MessageModel> get currentChannelMessages => 
      selectedChannelId != null ? channelMessages[selectedChannelId!] ?? [] : [];
  
  List<TypingIndicator> get currentChannelTyping => 
      selectedChannelId != null ? typingIndicators[selectedChannelId!] ?? [] : [];
  
  int get totalUnreadCount => unreadCounts.values.fold(0, (sum, count) => sum + count);
  
  List<ChannelModel> get teamChannels => 
      channels.where((c) => c.type == ChannelType.team).toList();
  
  List<ChannelModel> get projectChannels => 
      channels.where((c) => c.type == ChannelType.project).toList();
  
  List<ChannelModel> get directChannels => 
      channels.where((c) => c.type == ChannelType.direct).toList();
  
  List<ChannelModel> get groupChannels => 
      channels.where((c) => c.type == ChannelType.group).toList();
}

/// Communication Controller
class CommunicationController extends Notifier<CommunicationState> {
  late final FirebaseDataService _dataService;
  late final FirebaseFirestore _firestore;
  late final FirebaseStorage _storage;
  late final FirebaseAuth _auth;
  final Uuid _uuid = const Uuid();

  // Stream subscriptions
  final Map<String, StreamSubscription> _subscriptions = {};
  Timer? _typingTimer;

  @override
  CommunicationState build() {
    _dataService = ref.watch(firebaseDataServiceProvider);
    _firestore = FirebaseFirestore.instance;
    _storage = FirebaseStorage.instance;
    _auth = FirebaseAuth.instance;
    Future.microtask(_initializeChannels);
    ref.onDispose(() {
      for (final subscription in _subscriptions.values) {
        subscription.cancel();
      }
      _subscriptions.clear();
      _typingTimer?.cancel();
    });
    return const CommunicationState();
  }

  // ─── INITIALIZATION ─────────────────────────────────────────────────────────

  /// Kullanıcının kanallarını yükler
  Future<void> _initializeChannels() async {
    try {
      final user = _auth.currentUser;
      if (user == null) return;

      state = state.copyWith(isLoading: true, error: null);

      // Kullanıcının katıldığı kanalları dinle (index gerektirmeyen sorgu)
      final channelsQuery = _firestore
          .collection(FirestorePaths.channels)
          .where('participants', arrayContains: user.uid);

      _subscriptions['channels'] = channelsQuery.snapshots().listen(
        (snapshot) {
          final channels = snapshot.docs.map((doc) {
            return ChannelModel.fromFirestore(doc);
          }).toList()
            ..sort((a, b) => b.updatedAt.compareTo(a.updatedAt)); // client-side sort

          state = state.copyWith(
            channels: channels,
            isLoading: false,
            lastUpdated: DateTime.now(),
          );

          // Her kanal için okunmamış mesaj sayısını hesapla
          _updateUnreadCounts();
        },
        onError: (error) {
          state = state.copyWith(
            isLoading: false,
            error: 'Kanallar yüklenirken hata: ${error.toString()}',
            lastUpdated: DateTime.now(),
          );
        },
      );

    } catch (e) {
      state = state.copyWith(
        isLoading: false,
        error: 'İletişim sistemi başlatılamadı: ${e.toString()}',
        lastUpdated: DateTime.now(),
      );
    }
  }

  // ─── CHANNEL MANAGEMENT ────────────────────────────────────────────────────

  /// Yeni kanal oluşturur
  Future<ChannelModel?> createChannel({
    required String name,
    required ChannelType type,
    required List<String> participants,
    String? teamId,
    String? projectId,
    String? description,
    bool isPrivate = false,
  }) async {
    try {
      final user = _auth.currentUser;
      if (user == null) throw Exception('Kullanıcı girişi yapılmamış');

      final channelId = _uuid.v4();
      final now = DateTime.now();

      // Katılımcılara oluşturanı da ekle
      final allParticipants = Set<String>.from(participants);
      allParticipants.add(user.uid);

      final channel = ChannelModel(
        id: channelId,
        name: name,
        type: type,
        createdBy: user.uid,
        participants: allParticipants.toList(),
        teamId: teamId,
        projectId: projectId,
        description: description,
        isPrivate: isPrivate,
        createdAt: now,
        updatedAt: now,
      );

      await _firestore
          .collection(FirestorePaths.channels)
          .doc(channelId)
          .set(channel.toFirestore());

      // Sistem mesajı ekle
      await _sendSystemMessage(
        channelId,
        '${user.displayName ?? 'Kullanıcı'} kanalı oluşturdu',
      );

      return channel;

    } catch (e) {
      state = state.copyWith(
        error: 'Kanal oluşturma hatası: ${e.toString()}',
        lastUpdated: DateTime.now(),
      );
      return null;
    }
  }

  /// Direkt mesaj kanalı oluşturur veya mevcut olanı bulur
  Future<ChannelModel?> createOrGetDirectChannel(String otherUserId) async {
    try {
      final user = _auth.currentUser;
      if (user == null) throw Exception('Kullanıcı girişi yapılmamış');

      // Mevcut direkt kanalı ara
      final existingChannels = state.channels.where((channel) =>
          channel.type == ChannelType.direct &&
          channel.participants.contains(user.uid) &&
          channel.participants.contains(otherUserId) &&
          channel.participants.length == 2).toList();

      if (existingChannels.isNotEmpty) {
        return existingChannels.first;
      }

      // Yeni direkt kanal oluştur
      return await createChannel(
        name: 'Direkt Mesaj',
        type: ChannelType.direct,
        participants: [otherUserId],
        isPrivate: true,
      );

    } catch (e) {
      state = state.copyWith(
        error: 'Direkt kanal oluşturma hatası: ${e.toString()}',
        lastUpdated: DateTime.now(),
      );
      return null;
    }
  }

  /// Kanala katılır
  Future<void> joinChannel(String channelId) async {
    try {
      final user = _auth.currentUser;
      if (user == null) throw Exception('Kullanıcı girişi yapılmamış');

      await _firestore
          .collection(FirestorePaths.channels)
          .doc(channelId)
          .update({
        'participants': FieldValue.arrayUnion([user.uid]),
        'updatedAt': FieldValue.serverTimestamp(),
      });

      // Sistem mesajı ekle
      await _sendSystemMessage(
        channelId,
        '${user.displayName ?? 'Kullanıcı'} kanala katıldı',
      );

    } catch (e) {
      state = state.copyWith(
        error: 'Kanala katılım hatası: ${e.toString()}',
        lastUpdated: DateTime.now(),
      );
    }
  }

  /// Kanaldan ayrılır
  Future<void> leaveChannel(String channelId) async {
    try {
      final user = _auth.currentUser;
      if (user == null) throw Exception('Kullanıcı girişi yapılmamış');

      await _firestore
          .collection(FirestorePaths.channels)
          .doc(channelId)
          .update({
        'participants': FieldValue.arrayRemove([user.uid]),
        'updatedAt': FieldValue.serverTimestamp(),
      });

      // Sistem mesajı ekle
      await _sendSystemMessage(
        channelId,
        '${user.displayName ?? 'Kullanıcı'} kanaldan ayrıldı',
      );

      // Seçili kanal ise seçimi temizle
      if (state.selectedChannelId == channelId) {
        selectChannel(null);
      }

    } catch (e) {
      state = state.copyWith(
        error: 'Kanaldan ayrılma hatası: ${e.toString()}',
        lastUpdated: DateTime.now(),
      );
    }
  }

  /// Kanal seçer ve mesajları yükler
  Future<void> selectChannel(String? channelId) async {
    try {
      // Önceki kanal mesajlarını dinlemeyi durdur
      if (state.selectedChannelId != null) {
        _subscriptions['messages_${state.selectedChannelId}']?.cancel();
        _subscriptions['typing_${state.selectedChannelId}']?.cancel();
      }

      if (channelId == null) {
        state = state.copyWith(
          selectedChannelId: null,
          selectedChannel: null,
          lastUpdated: DateTime.now(),
        );
        return;
      }

      final channel = state.channels.where((c) => c.id == channelId).firstOrNull;
      if (channel == null) return;

      state = state.copyWith(
        selectedChannelId: channelId,
        selectedChannel: channel,
        lastUpdated: DateTime.now(),
      );

      // Mesajları dinlemeye başla
      await _startListeningToMessages(channelId);
      
      // Typing indicator'ları dinle
      await _startListeningToTyping(channelId);

      // Kanalı okundu olarak işaretle
      await _markChannelAsRead(channelId);

    } catch (e) {
      state = state.copyWith(
        error: 'Kanal seçme hatası: ${e.toString()}',
        lastUpdated: DateTime.now(),
      );
    }
  }

  // ─── MESSAGE MANAGEMENT ────────────────────────────────────────────────────

  /// Mesaj gönderir
  Future<MessageModel?> sendMessage({
    required String channelId,
    required String content,
    MessageType type = MessageType.text,
    String? replyToId,
    List<File>? files,
    List<String>? attachmentUrls,
    Map<String, dynamic>? metadata,
  }) async {
    try {
      final user = _auth.currentUser;
      if (user == null) throw Exception('Kullanıcı girişi yapılmamış');

      final messageId = _uuid.v4();
      final now = DateTime.now();

      // Dosyaları yükle ve önceden yüklenenlerle birleştir
      List<String> finalFileUrls = List.from(attachmentUrls ?? []);
      if (files != null && files.isNotEmpty) {
        finalFileUrls.addAll(await _uploadFiles(channelId, files));
      }

      final message = MessageModel(
        id: messageId,
        channelId: channelId,
        senderId: user.uid,
        senderName: user.displayName ?? 'Bilinmeyen Kullanıcı',
        senderPhotoUrl: user.photoURL,
        content: content,
        type: type,
        replyToId: replyToId,
        fileUrls: finalFileUrls,
        metadata: metadata ?? {},
        createdAt: now,
        readBy: [user.uid], // Gönderen otomatik olarak okumuş sayılır
      );

      // Firestore'a kaydet
      await _firestore
          .collection(FirestorePaths.messages)
          .doc(messageId)
          .set(message.toFirestore());

      // Kanal güncelleme zamanını güncelle
      await _firestore
          .collection(FirestorePaths.channels)
          .doc(channelId)
          .update({
        'updatedAt': FieldValue.serverTimestamp(),
      });

      // Typing indicator'ı temizle
      await _stopTyping(channelId);

      return message;

    } catch (e) {
      state = state.copyWith(
        error: 'Mesaj gönderme hatası: ${e.toString()}',
        lastUpdated: DateTime.now(),
      );
      return null;
    }
  }

  /// Sistem mesajı gönderir
  Future<void> _sendSystemMessage(String channelId, String content) async {
    try {
      final messageId = _uuid.v4();
      final now = DateTime.now();

      final message = MessageModel(
        id: messageId,
        channelId: channelId,
        senderId: 'system',
        senderName: 'Sistem',
        content: content,
        type: MessageType.system,
        createdAt: now,
      );

      await _firestore
          .collection(FirestorePaths.messages)
          .doc(messageId)
          .set(message.toFirestore());

    } catch (e) {
      print('Sistem mesajı gönderme hatası: $e');
    }
  }

  /// Mesajı düzenler
  Future<void> editMessage(String messageId, String newContent) async {
    try {
      final user = _auth.currentUser;
      if (user == null) throw Exception('Kullanıcı girişi yapılmamış');

      await _firestore
          .collection(FirestorePaths.messages)
          .doc(messageId)
          .update({
        'content': newContent,
        'isEdited': true,
        'editedAt': FieldValue.serverTimestamp(),
      });

    } catch (e) {
      state = state.copyWith(
        error: 'Mesaj düzenleme hatası: ${e.toString()}',
        lastUpdated: DateTime.now(),
      );
    }
  }

  /// Mesajı siler
  Future<void> deleteMessage(String messageId) async {
    try {
      await _firestore
          .collection(FirestorePaths.messages)
          .doc(messageId)
          .delete();

    } catch (e) {
      state = state.copyWith(
        error: 'Mesaj silme hatası: ${e.toString()}',
        lastUpdated: DateTime.now(),
      );
    }
  }

  /// Mesaja reaksiyon ekler
  Future<void> addReaction(String messageId, String emoji) async {
    try {
      final user = _auth.currentUser;
      if (user == null) throw Exception('Kullanıcı girişi yapılmamış');

      await _firestore
          .collection(FirestorePaths.messages)
          .doc(messageId)
          .update({
        'reactions.$emoji': FieldValue.increment(1),
      });

    } catch (e) {
      state = state.copyWith(
        error: 'Reaksiyon ekleme hatası: ${e.toString()}',
        lastUpdated: DateTime.now(),
      );
    }
  }

  // ─── TYPING INDICATORS ─────────────────────────────────────────────────────

  /// Yazma durumunu başlatır
  Future<void> startTyping(String channelId) async {
    try {
      final user = _auth.currentUser;
      if (user == null) return;

      final typingData = TypingIndicator(
        userId: user.uid,
        userName: user.displayName ?? 'Bilinmeyen Kullanıcı',
        channelId: channelId,
        timestamp: DateTime.now(),
      );

      // Realtime Database'e yazma durumunu kaydet
      await FirebaseDatabase.instance
          .ref('typing/$channelId/${user.uid}')
          .set(typingData.toMap());

      // 5 saniye sonra otomatik olarak temizle
      _typingTimer?.cancel();
      _typingTimer = Timer(const Duration(seconds: 5), () {
        _stopTyping(channelId);
      });

    } catch (e) {
      print('Typing başlatma hatası: $e');
    }
  }

  /// Yazma durumunu durdurur
  Future<void> _stopTyping(String channelId) async {
    try {
      final user = _auth.currentUser;
      if (user == null) return;

      await FirebaseDatabase.instance
          .ref('typing/$channelId/${user.uid}')
          .remove();

      _typingTimer?.cancel();

    } catch (e) {
      print('Typing durdurma hatası: $e');
    }
  }

  // ─── STREAM LISTENERS ──────────────────────────────────────────────────────

  /// Mesajları dinlemeye başlar
  Future<void> _startListeningToMessages(String channelId) async {
    try {
      final messagesQuery = _firestore
          .collection(FirestorePaths.messages)
          .where('channelId', isEqualTo: channelId)
          .limit(50);

      _subscriptions['messages_$channelId'] = messagesQuery.snapshots().listen(
        (snapshot) {
          final messages = snapshot.docs.map((doc) {
            return MessageModel.fromFirestore(doc);
          }).toList();

          // Reply mesajlarını yükle
          _loadReplyMessages(messages);

          final updatedChannelMessages = Map<String, List<MessageModel>>.from(state.channelMessages);
          updatedChannelMessages[channelId] = messages;

          state = state.copyWith(
            channelMessages: updatedChannelMessages,
            lastUpdated: DateTime.now(),
          );
        },
        onError: (error) {
          state = state.copyWith(
            error: 'Mesajlar yüklenirken hata: ${error.toString()}',
            lastUpdated: DateTime.now(),
          );
        },
      );

    } catch (e) {
      state = state.copyWith(
        error: 'Mesaj dinleme hatası: ${e.toString()}',
        lastUpdated: DateTime.now(),
      );
    }
  }

  /// Typing indicator'ları dinler
  Future<void> _startListeningToTyping(String channelId) async {
    try {
      final typingRef = FirebaseDatabase.instance.ref('typing/$channelId');

      _subscriptions['typing_$channelId'] = typingRef.onValue.listen(
        (event) {
          final data = event.snapshot.value;
          final typingList = <TypingIndicator>[];

          if (data != null && data is Map) {
            for (final entry in data.entries) {
              try {
                final typingData = Map<String, dynamic>.from(entry.value);
                final typing = TypingIndicator.fromMap(typingData);
                
                // Süresi dolmamış ve kendi kullanıcısı olmayan typing'leri ekle
                if (!typing.isExpired && typing.userId != _auth.currentUser?.uid) {
                  typingList.add(typing);
                }
              } catch (e) {
                print('Typing parse hatası: $e');
              }
            }
          }

          final updatedTypingIndicators = Map<String, List<TypingIndicator>>.from(state.typingIndicators);
          updatedTypingIndicators[channelId] = typingList;

          state = state.copyWith(
            typingIndicators: updatedTypingIndicators,
            lastUpdated: DateTime.now(),
          );
        },
        onError: (error) {
          print('Typing dinleme hatası: $error');
        },
      );

    } catch (e) {
      print('Typing dinleme başlatma hatası: $e');
    }
  }

  // ─── FILE HANDLING ─────────────────────────────────────────────────────────

  /// Dosyaları Firebase Storage'a yükler
  Future<List<String>> _uploadFiles(String channelId, List<File> files) async {
    final fileUrls = <String>[];

    for (final file in files) {
      try {
        final fileName = '${_uuid.v4()}_${file.path.split('/').last}';
        final storageRef = _storage.ref(
          StoragePaths.messageAttachments(channelId)
        ).child(fileName);

        final uploadTask = storageRef.putFile(file);
        final snapshot = await uploadTask;
        final downloadUrl = await snapshot.ref.getDownloadURL();
        
        fileUrls.add(downloadUrl);
      } catch (e) {
        print('Dosya yükleme hatası: $e');
      }
    }

    return fileUrls;
  }

  // ─── UTILITY METHODS ────────────────────────────────────────────────────────

  /// Reply mesajlarını yükler
  Future<void> _loadReplyMessages(List<MessageModel> messages) async {
    try {
      final replyIds = messages
          .where((m) => m.replyToId != null)
          .map((m) => m.replyToId!)
          .toSet();

      if (replyIds.isEmpty) return;

      final replyMessages = <String, MessageModel>{};
      
      for (final replyId in replyIds) {
        try {
          final doc = await _firestore
              .collection(FirestorePaths.messages)
              .doc(replyId)
              .get();
          
          if (doc.exists) {
            replyMessages[replyId] = MessageModel.fromFirestore(doc);
          }
        } catch (e) {
          print('Reply mesaj yükleme hatası: $e');
        }
      }

      // Reply mesajlarını ana mesajlara ekle
      for (int i = 0; i < messages.length; i++) {
        if (messages[i].replyToId != null && replyMessages.containsKey(messages[i].replyToId)) {
          messages[i] = messages[i].copyWith(
            replyToMessage: replyMessages[messages[i].replyToId],
          );
        }
      }

    } catch (e) {
      print('Reply mesajları yükleme hatası: $e');
    }
  }

  /// Kanalı okundu olarak işaretler
  Future<void> _markChannelAsRead(String channelId) async {
    try {
      final user = _auth.currentUser;
      if (user == null) return;

      await _firestore
          .collection(FirestorePaths.channels)
          .doc(channelId)
          .update({
        'lastReadBy.${user.uid}': FieldValue.serverTimestamp(),
      });

    } catch (e) {
      print('Kanal okundu işaretleme hatası: $e');
    }
  }

  /// Okunmamış mesaj sayılarını günceller
  void _updateUnreadCounts() {
    final user = _auth.currentUser;
    if (user == null) return;

    final unreadCounts = <String, int>{};
    
    for (final channel in state.channels) {
      // Bu kanal için okunmamış mesaj sayısını hesapla
      // Şimdilik basit bir implementasyon
      unreadCounts[channel.id] = channel.unreadCount;
    }

    state = state.copyWith(
      unreadCounts: unreadCounts,
      lastUpdated: DateTime.now(),
    );
  }

  /// Hata durumunu temizler
  void clearError() {
    state = state.copyWith(error: null);
  }

  /// Debug bilgilerini getirir
  Map<String, dynamic> getDebugInfo() {
    return {
      'channelCount': state.channels.length,
      'selectedChannelId': state.selectedChannelId,
      'messageCount': state.channelMessages.length,
      'totalUnreadCount': state.totalUnreadCount,
      'isLoading': state.isLoading,
      'error': state.error,
      'lastUpdated': state.lastUpdated?.toIso8601String(),
    };
  }
}

// Providers
final communicationControllerProvider = 
    NotifierProvider<CommunicationController, CommunicationState>(CommunicationController.new);

// Helper providers
final channelsProvider = Provider<List<ChannelModel>>((ref) {
  return ref.watch(communicationControllerProvider).channels;
});

final selectedChannelProvider = Provider<ChannelModel?>((ref) {
  return ref.watch(communicationControllerProvider).selectedChannel;
});

final currentChannelMessagesProvider = Provider<List<MessageModel>>((ref) {
  return ref.watch(communicationControllerProvider).currentChannelMessages;
});

final currentChannelTypingProvider = Provider<List<TypingIndicator>>((ref) {
  return ref.watch(communicationControllerProvider).currentChannelTyping;
});

final totalUnreadCountProvider = Provider<int>((ref) {
  return ref.watch(communicationControllerProvider).totalUnreadCount;
});

final teamChannelsProvider = Provider<List<ChannelModel>>((ref) {
  return ref.watch(communicationControllerProvider).teamChannels;
});

final projectChannelsProvider = Provider<List<ChannelModel>>((ref) {
  return ref.watch(communicationControllerProvider).projectChannels;
});

final directChannelsProvider = Provider<List<ChannelModel>>((ref) {
  return ref.watch(communicationControllerProvider).directChannels;
});