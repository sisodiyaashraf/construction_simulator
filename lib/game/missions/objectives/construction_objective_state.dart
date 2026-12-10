/// Serialized state snapshot of a single objective for cold restart persistence.
class ConstructionObjectiveState {
  const ConstructionObjectiveState({
    required this.objectiveId,
    required this.currentValue,
    required this.isCompleted,
    this.processedIds = const <String>[],
    this.depthAchievedPx = 0.0,
  });

  factory ConstructionObjectiveState.initial(String objectiveId) =>
      ConstructionObjectiveState(
        objectiveId: objectiveId,
        currentValue: 0.0,
        isCompleted: false,
        processedIds: const <String>[],
        depthAchievedPx: 0.0,
      );

  final String objectiveId;
  final double currentValue;
  final bool isCompleted;
  final List<String> processedIds;
  final double depthAchievedPx;

  Map<String, dynamic> toJson() => {
        'objective_id': objectiveId,
        'current_value': currentValue,
        'is_completed': isCompleted,
        'processed_ids': processedIds,
        'depth_achieved_px': depthAchievedPx,
      };

  factory ConstructionObjectiveState.fromJson(Map<String, dynamic> json) {
    final id = json['objective_id'];
    if (id is! String || id.isEmpty) {
      throw const FormatException('Invalid objective_id in state');
    }
    final val = json['current_value'];
    final completed = json['is_completed'];
    final rawIds = json['processed_ids'];
    final depth = json['depth_achieved_px'];

    return ConstructionObjectiveState(
      objectiveId: id,
      currentValue: (val is num && val.toDouble().isFinite) ? val.toDouble() : 0.0,
      isCompleted: completed is bool ? completed : false,
      processedIds: rawIds is List ? rawIds.map((e) => e.toString()).toList() : const [],
      depthAchievedPx: (depth is num && depth.toDouble().isFinite) ? depth.toDouble() : 0.0,
    );
  }

  ConstructionObjectiveState copyWith({
    String? objectiveId,
    double? currentValue,
    bool? isCompleted,
    List<String>? processedIds,
    double? depthAchievedPx,
  }) {
    return ConstructionObjectiveState(
      objectiveId: objectiveId ?? this.objectiveId,
      currentValue: currentValue ?? this.currentValue,
      isCompleted: isCompleted ?? this.isCompleted,
      processedIds: processedIds ?? this.processedIds,
      depthAchievedPx: depthAchievedPx ?? this.depthAchievedPx,
    );
  }
}
