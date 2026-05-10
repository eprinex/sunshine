typedef ProgressCallback = void Function(ProgressInfo info);

class ProgressInfo {
  final String operation;
  final int current;
  final int total;
  final String? currentItem;

  double get percentage => total > 0 ? (current / total) * 100 : 0;

  const ProgressInfo({
    required this.operation,
    required this.current,
    required this.total,
    this.currentItem,
  });
}
