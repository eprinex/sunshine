import 'package:firebase_core/firebase_core.dart';
import 'package:firebase_database/firebase_database.dart';

const kFirebaseRtdbUrl =
    'https://superapp-9d985-default-rtdb.europe-west1.firebasedatabase.app';

FirebaseDatabase get firebaseRtdb => FirebaseDatabase.instanceFor(
      app: Firebase.app(),
      databaseURL: kFirebaseRtdbUrl,
    );

class RealtimeDbPaths {
  static String teamDrawingLiveChanges(String teamId, String projectId) =>
      'teams/$teamId/drawings/$projectId/liveChanges';
  static String teamDrawingAnnotations(String teamId, String projectId) =>
      'teams/$teamId/drawings/$projectId/annotations';
  static String teamDrawingDeletions(String teamId, String projectId) =>
      'teams/$teamId/drawings/$projectId/deletions';
  static String teamDrawingActiveUsers(String teamId, String projectId) =>
      'teams/$teamId/drawings/$projectId/activeUsers';
  static String teamDrawingFrozen(String teamId, String projectId) =>
      'teams/$teamId/drawings/$projectId/frozen';
  static String teamDrawingObjects3d(String teamId, String projectId) =>
      'teams/$teamId/drawings/$projectId/objects3d';
  static String userPresence(String userId) => 'presence/$userId';
  static String projectActiveUsers(String projectId) => 'projects/$projectId/activeUsers';
  static String drawingActiveUsers(String drawingId) => 'drawings/$drawingId/activeUsers';
  static String drawingLiveChanges(String drawingId) => 'drawings/$drawingId/liveChanges';
  static String drawingCursors(String drawingId) => 'drawings/$drawingId/cursors';
  static String webrtcSignaling(String roomId) => 'webrtc/signaling/$roomId';
  static String webrtcRooms(String roomId) => 'webrtc/rooms/$roomId';
  static String webrtcParticipants(String roomId) => 'webrtc/rooms/$roomId/participants';
  static const String connectionInfo = '.info/connected';
  static String pingTest(String userId) => 'test/ping/$userId';
}

class RealtimeDbStructures {
  static Map<String, dynamic> projectActiveUser({
    required String displayName,
    String? photoUrl,
    required String status,
    dynamic lastSeen,
    String? currentFile,
    String? currentLayer,
    Map<String, dynamic>? cursorPosition,
    required String projectId,
  }) =>
      {
        'displayName': displayName,
        'photoUrl': photoUrl,
        'status': status,
        'lastSeen': lastSeen ?? DateTime.now().millisecondsSinceEpoch,
        'currentFile': currentFile,
        'currentLayer': currentLayer,
        'cursorPosition': cursorPosition,
        'projectId': projectId,
      };

  static Map<String, dynamic> webrtcParticipant({
    required String displayName,
    String? photoUrl,
    required int joinedAt,
    bool? isVideoEnabled,
    bool? isAudioEnabled,
  }) =>
      {
        'displayName': displayName,
        'photoUrl': photoUrl,
        'joinedAt': joinedAt,
        'isVideoEnabled': isVideoEnabled ?? true,
        'isAudioEnabled': isAudioEnabled ?? true,
      };
}
