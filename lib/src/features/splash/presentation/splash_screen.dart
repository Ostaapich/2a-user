import 'package:flutter/material.dart';

import '../../../core/ui/cargo_launch.dart';
import '../../../core/ui/freight/freight_scene.dart';
import '../../auth/presentation/auth_pixso.dart';

/// A still version of the same loader remains after a tap or with reduced
/// motion. The launch controller owns the only moving scene and feedback.
class SplashScreen extends StatelessWidget {
  const SplashScreen({super.key});

  static const _still = AlwaysStoppedAnimation(FreightFrame());

  @override
  Widget build(BuildContext context) {
    final label = cargoLoadingLabel(context);
    return CargoLaunchPending(
      child: Scaffold(
        backgroundColor: AuthPalette.of(context).background,
        body: Semantics(
          liveRegion: true,
          label: label,
          child: Stack(
            fit: StackFit.expand,
            children: [
              CustomPaint(painter: FreightLaunch(_still)),
              CargoLoadingStatus(label: label, frame: _still),
            ],
          ),
        ),
      ),
    );
  }
}
