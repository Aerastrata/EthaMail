import 'package:flutter/material.dart';

import '../theme.dart';

/// The EthaMail mark: a teal rounded square with a white envelope.
class EthMark extends StatelessWidget {
  const EthMark({super.key, this.size = 28});
  final double size;

  @override
  Widget build(BuildContext context) => CustomPaint(
    size: Size.square(size),
    painter: _MarkPainter(EthLogo.of(context)),
  );
}

class _MarkPainter extends CustomPainter {
  _MarkPainter(this.logo);
  final EthLogo logo;

  @override
  void paint(Canvas canvas, Size size) {
    // Drawn on the original 32x32 grid.
    canvas.scale(size.width / 32);
    const rect = Rect.fromLTWH(0, 0, 32, 32);
    canvas.drawRRect(
      RRect.fromRectAndRadius(rect, const Radius.circular(9)),
      Paint()
        ..shader = LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [logo.start, logo.end],
        ).createShader(rect),
    );
    Paint stroke(double opacity) => Paint()
      ..color = Colors.white.withValues(alpha: opacity)
      ..style = PaintingStyle.stroke
      ..strokeWidth = 2.2
      ..strokeCap = StrokeCap.round
      ..strokeJoin = StrokeJoin.round;
    // Envelope flap.
    canvas.drawPath(
      Path()
        ..moveTo(7, 11.5)
        ..lineTo(16, 18)
        ..lineTo(25, 11.5),
      stroke(1),
    );
    // Envelope body.
    canvas.drawPath(
      Path()
        ..moveTo(7, 11.5)
        ..lineTo(7, 21)
        ..arcToPoint(
          const Offset(8.5, 22.5),
          radius: const Radius.circular(1.5),
          clockwise: false,
        )
        ..lineTo(23.5, 22.5)
        ..arcToPoint(
          const Offset(25, 21),
          radius: const Radius.circular(1.5),
          clockwise: false,
        )
        ..lineTo(25, 11.5),
      stroke(0.55),
    );
  }

  @override
  bool shouldRepaint(_MarkPainter old) => old.logo != logo;
}

/// "EthaMail" with "Mail" in the brand teal.
class EthWordmark extends StatelessWidget {
  const EthWordmark({super.key, this.size = 26, this.fontSize = 19});
  final double size;
  final double fontSize;

  @override
  Widget build(BuildContext context) {
    final e = Eth.of(context);
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        EthMark(size: size),
        SizedBox(width: size * 0.4),
        Text.rich(
          TextSpan(
            text: 'Etha',
            children: [
              TextSpan(
                text: 'Mail',
                style: TextStyle(color: EthLogo.of(context).word),
              ),
            ],
          ),
          style: TextStyle(
            fontSize: fontSize,
            fontWeight: FontWeight.w600,
            letterSpacing: -0.3,
            color: e.ink,
          ),
        ),
      ],
    );
  }
}
