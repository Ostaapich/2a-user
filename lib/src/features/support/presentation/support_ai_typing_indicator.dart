import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../../../core/ui/cargo_design.dart';
import '../../../core/utils/locale_text.dart';

/// Ephemeral activity, deliberately separate from saved chat messages.
class SupportAiTypingIndicator extends StatefulWidget {
  const SupportAiTypingIndicator({super.key});

  @override
  State<SupportAiTypingIndicator> createState() =>
      _SupportAiTypingIndicatorState();
}

class _SupportAiTypingIndicatorState extends State<SupportAiTypingIndicator>
    with SingleTickerProviderStateMixin {
  late final _animation = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 1100),
  );

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (MediaQuery.disableAnimationsOf(context) ||
        !TickerMode.valuesOf(context).enabled) {
      _animation.stop();
    } else if (!_animation.isAnimating) {
      _animation.repeat();
    }
  }

  @override
  void dispose() {
    _animation.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final label = tr(context, ru: 'Помощник печатает', zh: '助手正在输入');
    final design = CargoDesign(context);
    return Semantics(
      liveRegion: true,
      label: '$label…',
      child: ExcludeSemantics(
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.end,
          children: [
            Container(
              width: 32,
              height: 32,
              alignment: Alignment.center,
              decoration: BoxDecoration(
                color: design.muted,
                borderRadius: BorderRadius.circular(8),
              ),
              child: CargoIcon(
                'supportChatAvatar',
                width: 20,
                color: design.ink,
              ),
            ),
            const SizedBox(width: 8),
            Flexible(
              child: Container(
                padding: const EdgeInsets.symmetric(
                  horizontal: 12,
                  vertical: 9,
                ),
                decoration: design.box(radius: 13),
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Flexible(
                      child: Text(
                        label,
                        style: design.text(
                          13,
                          FontWeight.w600,
                          color: design.secondary,
                        ),
                      ),
                    ),
                    const SizedBox(width: 8),
                    AnimatedBuilder(
                      animation: _animation,
                      builder: (context, _) => Row(
                        mainAxisSize: MainAxisSize.min,
                        children: List.generate(3, (index) {
                          final phase = _animation.value - index / 3;
                          final opacity =
                              MediaQuery.disableAnimationsOf(context)
                              ? 0.65
                              : 0.35 +
                                    0.65 *
                                        (1 + math.sin(phase * math.pi * 2)) /
                                        2;
                          return Padding(
                            padding: EdgeInsets.only(left: index == 0 ? 0 : 4),
                            child: Opacity(
                              key: ValueKey('assistant-typing-dot-$index'),
                              opacity: opacity,
                              child: Container(
                                width: 5,
                                height: 5,
                                decoration: BoxDecoration(
                                  color: design.secondary,
                                  shape: BoxShape.circle,
                                ),
                              ),
                            ),
                          );
                        }),
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
