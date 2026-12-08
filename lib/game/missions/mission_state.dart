/// High-level mission lifecycle states.
enum MissionState {
  briefing,
  active,
  completed,
}

/// Objective completion summary status for mission reporting & HUD display.
enum MissionCompletionStatus {
  incomplete,
  inProgress,
  completed,
}

extension MissionStateLabels on MissionState {
  String get displayLabel {
    switch (this) {
      case MissionState.briefing:
        return 'BRIEFING';
      case MissionState.active:
        return 'IN PROGRESS';
      case MissionState.completed:
        return 'COMPLETED';
    }
  }
}

extension MissionCompletionStatusLabels on MissionCompletionStatus {
  String get displayLabel {
    switch (this) {
      case MissionCompletionStatus.incomplete:
        return 'INCOMPLETE';
      case MissionCompletionStatus.inProgress:
        return 'IN PROGRESS';
      case MissionCompletionStatus.completed:
        return 'COMPLETED';
    }
  }
}
