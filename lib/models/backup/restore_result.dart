class RestoreResult {
  final bool success;
  final int projectsRestored;
  final int tasksRestored;
  final int photosRestored;
  final int annotationsRestored;
  final String? errorMessage;
  final Duration duration;

  RestoreResult.success({
    required this.projectsRestored,
    required this.tasksRestored,
    required this.photosRestored,
    required this.annotationsRestored,
    required this.duration,
  })  : success = true,
        errorMessage = null;

  RestoreResult.failure(this.errorMessage, this.duration)
      : success = false,
        projectsRestored = 0,
        tasksRestored = 0,
        photosRestored = 0,
        annotationsRestored = 0;
}
