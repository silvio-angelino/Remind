import 'package:flutter/material.dart';

/// Il calendario di Remind: il contorno, la riga in alto e un solo punto,
/// il giorno dell'incarico.
///
/// Le stesse forme, sulla stessa griglia di 24, sono nell'icona dell'app,
/// nella schermata di avvio e negli avvisi (android/app/src/main/res) e
/// nella pagina web (web/index.html): se cambiano qui, cambiano anche lì.
class RemindIcon extends StatelessWidget {
  final double size;
  final Color color;

  const RemindIcon({super.key, required this.size, this.color = Colors.white});

  @override
  Widget build(BuildContext context) {
    return CustomPaint(
      size: Size.square(size),
      painter: _RemindIconPainter(color),
    );
  }
}

class _RemindIconPainter extends CustomPainter {
  final Color color;

  const _RemindIconPainter(this.color);

  @override
  void paint(Canvas canvas, Size size) {
    final line = Paint()
      ..color = color
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.7
      ..strokeCap = StrokeCap.round;

    canvas.scale(size.width / 24);
    canvas
      ..drawRRect(
        RRect.fromLTRBR(3.9, 5.1, 20.1, 20.6, const Radius.circular(3.7)),
        line,
      )
      ..drawLine(const Offset(3.9, 10), const Offset(20.1, 10), line)
      ..drawLine(const Offset(8.4, 3.2), const Offset(8.4, 6.4), line)
      ..drawLine(const Offset(15.6, 3.2), const Offset(15.6, 6.4), line)
      ..drawCircle(const Offset(15.5, 15.7), 1.6, Paint()..color = color);
  }

  @override
  bool shouldRepaint(_RemindIconPainter oldDelegate) =>
      oldDelegate.color != color;
}
