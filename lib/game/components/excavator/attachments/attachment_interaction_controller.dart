import '../../../missions/mission_manager.dart';
import '../../../missions/objectives/construction_objective_type.dart';
import '../../construction_object/physics/construction_object_physics_manager.dart';
import '../excavator_component.dart';
import 'excavator_attachment_manager.dart';
import 'grapple_attachment.dart';
import 'hydraulic_breaker_attachment.dart';

/// Interaction controller for percussive breaker impact and grapple grab/release actions.
class AttachmentInteractionController {
  AttachmentInteractionController({
    required this.excavator,
    required this.attachmentManager,
    required this.missionManager,
    ConstructionObjectPhysicsManager? physicsManager,
  }) : physicsManager = physicsManager ??
            ConstructionObjectPhysicsManager(missionManager: missionManager);

  final ExcavatorComponent excavator;
  final ExcavatorAttachmentManager attachmentManager;
  final MissionManager missionManager;
  final ConstructionObjectPhysicsManager physicsManager;

  /// Executes breaker percussive impact stroke against candidate debris obstacles.
  /// Returns `true` if a target obstacle was broken and cleared.
  bool performBreakerAction({
    required double worldX,
    required double reachRadius,
    HydraulicBreakerAttachment? breakerComponent,
  }) {
    if (!attachmentManager.isBreakerActive) return false;

    final activeBreaker = breakerComponent ??
        (attachmentManager.activeAttachmentComponent is HydraulicBreakerAttachment
            ? attachmentManager.activeAttachmentComponent as HydraulicBreakerAttachment
            : null);

    activeBreaker?.triggerImpactStroke();

    final toolTip = attachmentManager.getActiveToolTipWorldPosition();

    // Delegate damage progression & destruction to physics manager
    final outcome = physicsManager.processBreakerImpact(
      toolTipX: worldX,
      toolTipY: toolTip.y,
      reachRadius: reachRadius,
    );

    if (!outcome.success) {
      // Check matching obstacle clearing objectives in range
      for (final obj in missionManager.config.objectives) {
        if (obj.type == ConstructionObjectiveType.obstacleClearing && obj.containsPrimaryX(worldX)) {
          final objId = obj.targetObjectId ?? 'rubble_01';
          final objType = obj.targetObjectType ?? 'concreteRubble';
          return missionManager.recordDebrisClear(
            objectId: objId,
            objectType: objType,
            worldX: worldX,
          );
        }
      }
    }

    return outcome.success;
  }

  /// Executes grapple grab or release action for transport/placement materials.
  /// Returns `true` if grab or release state mutated.
  bool performGrappleAction({
    required double worldX,
    GrappleAttachment? grappleComponent,
  }) {
    if (!attachmentManager.isGrappleActive) return false;

    final activeGrapple = grappleComponent ??
        (attachmentManager.activeAttachmentComponent is GrappleAttachment
            ? attachmentManager.activeAttachmentComponent as GrappleAttachment
            : null);

    final isCurrentlyCarrying = attachmentManager.preservedCarriedObjectId != null ||
        (activeGrapple != null && activeGrapple.isCarrying);

    if (isCurrentlyCarrying) {
      // RELEASE ACTION: deliver or place carried material
      final carriedId = attachmentManager.preservedCarriedObjectId ?? activeGrapple?.carriedObjectId ?? 'material_01';
      final carriedType = attachmentManager.preservedCarriedObjectType ?? activeGrapple?.carriedObjectType ?? 'concretePipe';

      final outcome = physicsManager.processGrappleRelease(
        objectId: carriedId,
        worldX: worldX,
        groundY: excavator.groundY,
      );

      bool deliveredOrPlaced = outcome.success &&
          (outcome.releasedObject?.isDelivered == true || outcome.releasedObject?.isPlaced == true);

      if (!deliveredOrPlaced) {
        for (final obj in missionManager.config.objectives) {
          if (obj.type == ConstructionObjectiveType.materialTransport && obj.containsSecondaryX(worldX)) {
            deliveredOrPlaced = missionManager.recordDelivery(
              objectId: carriedId,
              objectType: carriedType,
              worldX: worldX,
            );
            if (deliveredOrPlaced) break;
          } else if (obj.type == ConstructionObjectiveType.precisionPlacement && obj.containsSecondaryX(worldX)) {
            deliveredOrPlaced = missionManager.recordPrecisionPlace(
              objectId: carriedId,
              objectType: carriedType,
              worldX: worldX,
            );
            if (deliveredOrPlaced) break;
          }
        }
      }

      // Clear carried item state
      attachmentManager.preservedCarriedObjectId = null;
      attachmentManager.preservedCarriedObjectType = null;
      if (activeGrapple != null) {
        activeGrapple.carriedObjectId = null;
        activeGrapple.carriedObjectType = null;
        activeGrapple.jawOpeningRatio = 0.8; // Open jaws
      }
      excavator.carriedMaterialType = null;
      return true;
    } else {
      // GRAB ACTION: pick up material item from pickup zone
      final toolTip = attachmentManager.getActiveToolTipWorldPosition();
      final outcome = physicsManager.processGrappleGrab(
        toolTipX: worldX,
        toolTipY: toolTip.y,
        reachRadius: 80.0,
      );

      if (outcome.success && outcome.grippedObject != null) {
        final targetId = outcome.grippedObject!.id;
        final targetType = outcome.grippedObject!.type;

        attachmentManager.preservedCarriedObjectId = targetId;
        attachmentManager.preservedCarriedObjectType = targetType;
        if (activeGrapple != null) {
          activeGrapple.carriedObjectId = targetId;
          activeGrapple.carriedObjectType = targetType;
          activeGrapple.jawOpeningRatio = 0.1; // Clamp jaws shut
        }
        excavator.carriedMaterialType = targetType;
        return true;
      }

      for (final obj in missionManager.config.objectives) {
        if ((obj.type == ConstructionObjectiveType.materialTransport ||
                obj.type == ConstructionObjectiveType.precisionPlacement) &&
            obj.containsPrimaryX(worldX)) {
          final targetId = obj.targetObjectId ?? 'pipe_01';
          final targetType = obj.targetObjectType ?? 'concretePipe';

          attachmentManager.preservedCarriedObjectId = targetId;
          attachmentManager.preservedCarriedObjectType = targetType;
          if (activeGrapple != null) {
            activeGrapple.carriedObjectId = targetId;
            activeGrapple.carriedObjectType = targetType;
            activeGrapple.jawOpeningRatio = 0.1; // Clamp jaws shut
          }
          excavator.carriedMaterialType = targetType;

          missionManager.recordPickup(
            objectId: targetId,
            objectType: targetType,
            worldX: worldX,
          );
          return true;
        }
      }
    }
    return false;
  }
}
