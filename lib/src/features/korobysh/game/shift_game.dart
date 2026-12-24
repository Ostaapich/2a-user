import 'package:flutter/material.dart';
import 'package:twoalogisticcabineuser/src/core/utils/locale_text.dart';

import 'journey_parcel.dart';
import 'scene.dart';
import 'warehouse_art.dart';
import 'mission_brief.dart';

part 'shift_art.dart';
part 'shift_delivery_art.dart';
part 'shift_delivery.dart';
part 'shift_sorting.dart';

class DeliveryLesson extends StatelessWidget {
  const DeliveryLesson({
    super.key,
    required this.stage,
    required this.onWin,
    this.parcel,
    this.onStepChanged,
  });
  final VoidCallback? onStepChanged;
  final JourneyParcel? parcel;
  final int stage;
  final VoidCallback onWin;
  @override
  Widget build(BuildContext context) => _DeliveryRound(
    key: ValueKey((stage, parcel?.variant)),
    stage: stage,
    parcel: parcel,
    misrouted: parcel?.misrouted ?? false,
    onDone: onWin,
    onStepChanged: onStepChanged,
  );
}

/// Fictional deliveries and a local calendar. Only a finished shift leaves here.
class ShiftGame extends StatefulWidget {
  const ShiftGame({
    super.key,
    required this.stage,
    required this.onWin,
    required this.photoFirst,
    this.onPrecision,
  });

  final int stage;
  final VoidCallback onWin;
  final bool photoFirst;
  final ValueChanged<int>? onPrecision;

  @override
  State<ShiftGame> createState() => _ShiftGameState();
}

enum _Job { address, queue, shelf }

class _ShiftGameState extends State<ShiftGame> {
  int step = 0;
  int correct = 0, attempts = 0;
  bool done = false;

  @override
  void didUpdateWidget(ShiftGame oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (widget.stage != oldWidget.stage ||
        widget.photoFirst != oldWidget.photoFirst) {
      step = 0;
      correct = attempts = 0;
      done = false;
    }
  }

  @override
  Widget build(BuildContext context) {
    final level = widget.stage - 1;
    final jobs = [
      if (widget.photoFirst) _Job.shelf,
      if (level.isEven) _Job.address,
      _Job.queue,
      if (level.isOdd) _Job.address,
      if (!widget.photoFirst) _Job.shelf,
    ];
    final job = jobs[step];
    final current = (step, widget.stage, widget.photoFirst);
    void decision(bool valid) {
      if (!mounted ||
          done ||
          current != (step, widget.stage, widget.photoFirst)) {
        return;
      }
      attempts++;
      if (valid) correct++;
    }

    void advance() {
      if (!mounted ||
          done ||
          current != (step, widget.stage, widget.photoFirst)) {
        return;
      }
      if (step == jobs.length - 1) {
        done = true;
        if (attempts > 0) widget.onPrecision?.call(correct * 100 ~/ attempts);
        widget.onWin();
      } else {
        setState(() => step++);
      }
    }

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Row(
          children: [
            for (var i = 0; i < jobs.length; i++) ...[
              if (i > 0) const SizedBox(width: 4),
              Expanded(
                child: Container(
                  height: 4,
                  decoration: BoxDecoration(
                    borderRadius: BorderRadius.circular(4),
                    color: i < step
                        ? jade
                        : i == step
                        ? warehouseGold
                        : hairline,
                  ),
                ),
              ),
            ],
            const SizedBox(width: 12),
            Text(
              '${step + 1} / ${jobs.length}',
              style: _title.copyWith(color: jade, fontSize: 13),
            ),
          ],
        ),
        const SizedBox(height: 6),
        KeyedSubtree(
          key: ValueKey(current),
          child: job == _Job.shelf
              ? _SortingRound(
                  stage: widget.stage,
                  photoFirst: widget.photoFirst,
                  onDecision: decision,
                  onDone: advance,
                )
              : _DeliveryRound(
                  stage: widget.stage,
                  misrouted: job == _Job.address,
                  onDecision: decision,
                  onDone: advance,
                ),
        ),
      ],
    );
  }
}

class _PhaseTitle extends StatefulWidget {
  const _PhaseTitle(this.label, {this.style, this.scrollToStart = true});
  final TextStyle? style;
  final bool scrollToStart;
  final String label;

  @override
  State<_PhaseTitle> createState() => _PhaseTitleState();
}

// All rounds share the dialog's scroll view. A new task starts with the
// dragon's hint, even if the player was at the bottom of a long receipt.
class _PhaseTitleState extends State<_PhaseTitle> {
  @override
  void initState() {
    super.initState();
    _showStart();
  }

  @override
  void didUpdateWidget(_PhaseTitle oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.label != widget.label) _showStart();
  }

  void _showStart() {
    if (!widget.scrollToStart) return;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      final position = Scrollable.maybeOf(context)?.position;
      if (position != null &&
          position.hasPixels &&
          position.hasContentDimensions &&
          position.pixels > position.minScrollExtent) {
        position.jumpTo(position.minScrollExtent);
      }
    });
  }

  @override
  Widget build(BuildContext context) => Semantics(
    header: true,
    child: Text(
      widget.label,
      style: widget.style ?? _title.copyWith(color: ink, fontSize: 18),
    ),
  );
}

class _Guide extends StatelessWidget {
  const _Guide(this.message, {this.retry = false});
  final String message;
  final bool retry;

  @override
  Widget build(BuildContext context) => Row(
    children: [
      TweenAnimationBuilder<double>(
        key: ValueKey(message),
        duration: warehouseMotion(context, 380),
        tween: Tween(begin: retry ? -.2 : .14, end: 0),
        curve: Curves.easeOutBack,
        builder: (_, angle, child) =>
            Transform.rotate(angle: angle, child: child),
        child: const WarehouseArt.hud(1, width: 52),
      ),
      const SizedBox(width: 8),
      Expanded(
        child: Semantics(
          liveRegion: true,
          child: Text(
            message,
            style: TextStyle(
              fontSize: 14,
              height: 1.24,
              fontWeight: FontWeight.w600,
              color: retry ? brass : ink,
            ),
          ),
        ),
      ),
    ],
  );
}

class _ShiftAction extends StatelessWidget {
  const _ShiftAction({
    required this.id,
    required this.label,
    required this.icon,
    required this.onTap,
    this.primary = true,
  });
  final String id, label;
  final IconData icon;
  final VoidCallback onTap;
  final bool primary;

  @override
  Widget build(BuildContext context) => FilledButton.icon(
    key: ValueKey('shift-$id'),
    style: FilledButton.styleFrom(
      minimumSize: const Size(0, 48),
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(15)),
      backgroundColor: primary ? warehouseGold : const Color(0xff31454a),
      foregroundColor: primary ? warehouseInk : ink,
    ),
    onPressed: onTap,
    icon: Icon(icon, size: 20),
    label: Text(
      label,
      style: const TextStyle(fontWeight: FontWeight.w800),
      textAlign: TextAlign.center,
    ),
  );
}
