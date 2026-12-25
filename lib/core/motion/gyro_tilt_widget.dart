import 'dart:async';
import 'package:material_ui/material_ui.dart';
import 'package:sensors_plus/sensors_plus.dart';

class GyroTiltWidget extends StatefulWidget {
  final Widget child;
  final double maxTiltAngle;

  const GyroTiltWidget({
    super.key,
    required this.child,
    this.maxTiltAngle = 0.08,
  });

  @override
  State<GyroTiltWidget> createState() => _GyroTiltWidgetState();
}

class _GyroTiltWidgetState extends State<GyroTiltWidget> {
  StreamSubscription<GyroscopeEvent>? _gyroSubscription;
  double _pitch = 0.0; // Rotation around X-axis
  double _roll = 0.0;  // Rotation around Y-axis

  @override
  void initState() {
    super.initState();
    _startGyroscope();
  }

  void _startGyroscope() {
    _gyroSubscription = gyroscopeEventStream().listen(
      (event) {
        if (!mounted) return;
        setState(() {
          // Accumulate smooth tilt offset with damping
          _pitch = (_pitch + event.x * 0.005).clamp(-widget.maxTiltAngle, widget.maxTiltAngle);
          _roll = (_roll + event.y * 0.005).clamp(-widget.maxTiltAngle, widget.maxTiltAngle);
        });
      },
      onError: (_) {
        // Fallback jika perangkat tidak memiliki sensor gyro
      },
    );
  }

  @override
  void dispose() {
    _gyroSubscription?.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final reduceMotion = MediaQuery.disableAnimationsOf(context);
    if (reduceMotion) return widget.child;

    return Transform(
      transform: Matrix4.identity()
        ..setEntry(3, 2, 0.001) // Perspective coefficient
        ..rotateX(_pitch)
        ..rotateY(_roll),
      alignment: Alignment.center,
      child: widget.child,
    );
  }
}
