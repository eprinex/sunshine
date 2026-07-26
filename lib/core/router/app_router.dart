import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:sunshine_life_hub/core/router/auth_route_guard.dart';
import 'package:sunshine_life_hub/features/annotate/folder_detail_screen.dart';
import 'package:sunshine_life_hub/features/annotate/screens/incoming_shares_screen.dart';
import 'package:sunshine_life_hub/features/documents/screens/external_file_import_screen.dart';
import 'package:sunshine_life_hub/features/documents/services/external_file_import_service.dart';
import 'package:sunshine_life_hub/features/navigation_hub/navigation_hub_screen.dart';
import 'package:sunshine_life_hub/features/settings/settings_screen.dart';
import 'package:sunshine_life_hub/features/settings/error_report_screen.dart';
import 'package:sunshine_life_hub/features/settings/support_screen.dart';
import 'package:sunshine_life_hub/features/settings/support_ticket_chat_screen.dart';
import 'package:sunshine_life_hub/features/settings/update_check_screen.dart';
import 'package:sunshine_life_hub/features/commemorate/commemorate_screen.dart';
import 'package:sunshine_life_hub/features/team_collab/screens/team_collaboration_entry.dart';
import 'package:sunshine_life_hub/features/onboarding/onboarding_screen.dart';

import 'package:sunshine_life_hub/features/work/work_screen.dart';
import 'package:sunshine_life_hub/features/games/games_screen.dart';
import 'package:sunshine_life_hub/features/friends/screens/friends_screen.dart';
import 'package:sunshine_life_hub/features/chat/conversations_screen.dart';
import 'package:sunshine_life_hub/features/games/draw_guess/screens/draw_guess_entry_screen.dart';
import 'package:sunshine_life_hub/features/games/draw_guess/screens/draw_guess_lobby_screen.dart';
import 'package:sunshine_life_hub/features/games/draw_guess/screens/draw_guess_play_screen.dart';
import 'package:sunshine_life_hub/features/games/draw_guess/screens/draw_guess_score_screen.dart';
import 'package:sunshine_life_hub/features/splash/splash_screen.dart';
import 'package:sunshine_life_hub/features/auth/auth_screen.dart';
import 'package:sunshine_life_hub/features/auth/screens/google_login_screen.dart';
import 'package:sunshine_life_hub/features/auth/screens/profile_screen.dart';
import 'package:sunshine_life_hub/features/cloud/screens/cloud_auth_screen.dart';
import 'package:sunshine_life_hub/features/notifications/notification_inbox_screen.dart';
import 'package:sunshine_life_hub/features/meal_menu/screens/meal_menu_screen.dart';
import 'package:sunshine_life_hub/features/meal_menu/screens/meal_menu_admin_screen.dart';
import 'package:sunshine_life_hub/services/notifications/notification_router.dart';
import 'package:sunshine_life_hub/screens/backup_screen.dart';

final routerProvider = Provider<GoRouter>((ref) {
  final authRefresh = AuthRouterRefresh();
  ref.onDispose(authRefresh.dispose);

  final router = GoRouter(
    initialLocation: '/splash',
    refreshListenable: authRefresh,
    redirect: AuthRouteGuard.redirect,
    routes: [
      GoRoute(
        path: '/cloud-auth',
        builder: (context, state) => const CloudAuthScreen(),
      ),
      GoRoute(
        path: '/splash',
        builder: (context, state) => const SplashScreen(),
      ),
      GoRoute(
        path: '/onboarding',
        builder: (context, state) => const OnboardingScreen(),
      ),
      GoRoute(
        path: '/',
        builder: (context, state) => const NavigationHubScreen(),
      ),
      GoRoute(
        path: '/annotate',
        builder: (context, state) {
          final folderId = state.uri.queryParameters['folderId'];
          return FolderDetailScreen(
            folderId: (folderId != null && folderId.isNotEmpty) ? folderId : null,
          );
        },
      ),
      GoRoute(
        path: '/external-import',
        builder: (context, state) {
          final files = state.extra;
          if (files is! List<ExternalImportFile> || files.isEmpty) {
            return const FolderDetailScreen();
          }
          return ExternalFileImportScreen(files: files);
        },
      ),
      GoRoute(
        path: '/team-collaboration',
        builder: (context, state) => TeamCollaborationEntry(
          teamId: state.uri.queryParameters['teamId'],
          tab: state.uri.queryParameters['tab'],
          conversationId: state.uri.queryParameters['conversationId'],
          folderId: state.uri.queryParameters['folderId'],
        ),
      ),
      GoRoute(path: '/auth', builder: (context, state) => const AuthScreen()),
      GoRoute(
        path: '/google-login',
        builder: (context, state) => const GoogleLoginScreen(),
      ),
      GoRoute(
        path: '/profile',
        builder: (context, state) => const ProfileScreen(),
      ),
      GoRoute(path: '/work', builder: (context, state) => const WorkScreen()),
      GoRoute(path: '/games', builder: (context, state) => const GamesScreen()),
      GoRoute(
        path: '/friends',
        builder: (context, state) => const FriendsScreen(),
      ),
      GoRoute(
        path: '/conversations',
        builder: (context, state) => const ConversationsScreen(),
      ),
      GoRoute(
        path: '/konusmalarim',
        redirect: (context, state) => '/conversations',
      ),
      GoRoute(
        path: '/games/draw-guess',
        builder: (context, state) => const DrawGuessEntryScreen(),
      ),
      GoRoute(
        path: '/games/draw-guess/room/:roomId',
        builder: (context, state) =>
            DrawGuessLobbyScreen(roomId: state.pathParameters['roomId']!),
      ),
      GoRoute(
        path: '/games/draw-guess/room/:roomId/play',
        builder: (context, state) =>
            DrawGuessPlayScreen(roomId: state.pathParameters['roomId']!),
      ),
      GoRoute(
        path: '/games/draw-guess/room/:roomId/score',
        builder: (context, state) =>
            DrawGuessScoreScreen(roomId: state.pathParameters['roomId']!),
      ),
      GoRoute(
        path: '/settings',
        builder: (context, state) => const SettingsScreen(),
      ),
      GoRoute(
        path: '/error-report',
        builder: (context, state) => const ErrorReportScreen(),
      ),
      GoRoute(
        path: '/support',
        builder: (context, state) => const SupportScreen(),
      ),
      GoRoute(
        path: '/support/ticket/:ticketId',
        builder: (context, state) => SupportTicketChatScreen(
          ticketId: state.pathParameters['ticketId']!,
        ),
      ),
      GoRoute(
        path: '/update-check',
        builder: (context, state) => const UpdateCheckScreen(),
      ),
      GoRoute(
        path: '/commemorate',
        builder: (context, state) => CommemorateScreen.fromState(state),
      ),
      GoRoute(
        path: '/backup',
        builder: (context, state) => const BackupScreen(),
      ),
      GoRoute(
        path: '/incoming-shares',
        builder: (context, state) => const IncomingSharesScreen(),
      ),
      GoRoute(
        path: '/notifications',
        builder: (context, state) => const NotificationInboxScreen(),
      ),
      GoRoute(
        path: '/meal-menu',
        builder: (context, state) => const MealMenuScreen(),
      ),
      GoRoute(
        path: '/meal-menu/admin',
        builder: (context, state) {
          final teamId = state.uri.queryParameters['teamId'] ?? '';
          return MealMenuAdminScreen(teamId: teamId);
        },
      ),
    ],
  );

  NotificationRouter.attach(router);
  return router;
});
