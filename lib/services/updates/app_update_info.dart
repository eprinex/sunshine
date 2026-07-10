class AppUpdateInfo {
  final int currentBuild;
  final int latestBuild;
  final int minBuild;
  final String title;
  final String message;
  final String apkUrl;
  final bool forceUpdate;

  const AppUpdateInfo({
    required this.currentBuild,
    required this.latestBuild,
    required this.minBuild,
    required this.title,
    required this.message,
    required this.apkUrl,
    required this.forceUpdate,
  });

  bool get hasUpdate => currentBuild < latestBuild;
  bool get mustUpdate => currentBuild < minBuild;
  bool get shouldPrompt => (hasUpdate || mustUpdate) && apkUrl.isNotEmpty;
}
