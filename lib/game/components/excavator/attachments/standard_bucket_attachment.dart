import '../excavator_bucket_soil.dart';
import '../excavator_parts.dart';
import 'excavator_attachment.dart';
import 'excavator_attachment_definition.dart';

/// Attachment component wrapping the standard digging bucket and soil storage.
class StandardBucketAttachment extends ExcavatorAttachment {
  StandardBucketAttachment({
    required this.bucket,
    super.position,
    super.size,
    super.anchor,
  }) : super(
          definition: ExcavatorAttachmentDefinition.standardBucketDef,
        ) {
    add(bucket);
  }

  final ExcavatorBucket bucket;

  ExcavatorBucketSoil get soilStorage =>
      bucket.soilStorage ?? ExcavatorBucketSoil();
}
