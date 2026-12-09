import 'package:flutter/material.dart';

/// Reusable campaign header displaying campaign title, completion tally, wallet
/// coin balance, and close button for [MissionSelectionOverlayWidget].
class CampaignHeaderWidget extends StatelessWidget {
  const CampaignHeaderWidget({
    required this.campaignTitle,
    required this.completedCount,
    required this.totalMissions,
    required this.walletBalance,
    required this.onClose,
    super.key,
  });

  final String campaignTitle;
  final int completedCount;
  final int totalMissions;
  final int walletBalance;
  final VoidCallback onClose;

  @override
  Widget build(BuildContext context) {
    return Row(
      children: [
        const Icon(Icons.map_rounded, color: Colors.amber, size: 17),
        const SizedBox(width: 6),
        Expanded(
          child: Text(
            campaignTitle,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: const TextStyle(
              color: Colors.amber,
              fontSize: 12.5,
              fontWeight: FontWeight.bold,
              fontFamily: 'monospace',
            ),
          ),
        ),
        Container(
          padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 3),
          decoration: BoxDecoration(
            color: Colors.lightGreenAccent.withAlpha(24),
            borderRadius: BorderRadius.circular(5),
            border: Border.all(color: Colors.lightGreenAccent.withAlpha(110)),
          ),
          child: Text(
            '$completedCount / $totalMissions COMPLETED',
            style: const TextStyle(
              color: Colors.lightGreenAccent,
              fontSize: 9.5,
              fontWeight: FontWeight.bold,
              fontFamily: 'monospace',
            ),
          ),
        ),
        const SizedBox(width: 6),
        Container(
          padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 3),
          decoration: BoxDecoration(
            color: Colors.amber.withAlpha(28),
            borderRadius: BorderRadius.circular(5),
            border: Border.all(color: Colors.amberAccent.withAlpha(130)),
          ),
          child: Text(
            '$walletBalance COINS',
            style: const TextStyle(
              color: Colors.amberAccent,
              fontSize: 9.5,
              fontWeight: FontWeight.bold,
              fontFamily: 'monospace',
            ),
          ),
        ),
        const SizedBox(width: 6),
        InkWell(
          key: const ValueKey('campaign_btn_close_selection'),
          onTap: onClose,
          borderRadius: BorderRadius.circular(6),
          // 36x36 keeps the header compact while staying comfortably tappable.
          child: const SizedBox(
            width: 36,
            height: 32,
            child: Icon(Icons.close, size: 18, color: Colors.white70),
          ),
        ),
      ],
    );
  }
}
