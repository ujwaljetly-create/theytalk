import 'package:flutter/material.dart';
import 'agent_art.dart';
import 'theme.dart';

class NeonPanel extends StatelessWidget {
  const NeonPanel({super.key, required this.child, this.padding = const EdgeInsets.all(15),
    this.accent = false, this.color, this.onTap});
  final Widget child;
  final EdgeInsetsGeometry padding;
  final bool accent;
  final Color? color;
  final VoidCallback? onTap;
  @override
  Widget build(BuildContext context) {
    final radius = BorderRadius.circular(17);
    return Container(
      decoration: BoxDecoration(
        borderRadius: radius,
        gradient: accent ? TheyTalkTheme.edge : null,
        color: accent ? null : TheyTalkTheme.line,
        boxShadow: accent ? const [
          BoxShadow(color: Color(0x338B39DC), blurRadius: 13, spreadRadius: 0),
          BoxShadow(color: Color(0x1948E7EF), blurRadius: 8),
        ] : null,
      ),
      padding: const EdgeInsets.all(1),
      child: Material(
        color: color ?? TheyTalkTheme.surface,
        borderRadius: BorderRadius.circular(16), clipBehavior: Clip.antiAlias,
        child: InkWell(onTap: onTap, child: Padding(padding: padding, child: child)),
      ),
    );
  }
}

class NeonButton extends StatelessWidget {
  const NeonButton({super.key, required this.label, this.icon, required this.onPressed,
    this.busy = false, this.small = false});
  final String label;
  final IconData? icon;
  final VoidCallback? onPressed;
  final bool busy, small;
  @override
  Widget build(BuildContext context) {
    final enabled = onPressed != null && !busy;
    return Container(
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(small ? 13 : 17),
        gradient: enabled ? TheyTalkTheme.gradient : null,
        color: enabled ? null : TheyTalkTheme.panel,
        border: Border.all(color: enabled ? const Color(0xFFAB89F4) : TheyTalkTheme.line),
        boxShadow: enabled ? const [BoxShadow(color: Color(0x448C49EB), blurRadius: 15)] : null,
      ),
      child: Material(color: Colors.transparent, borderRadius: BorderRadius.circular(17),
        child: InkWell(onTap: enabled ? onPressed : null, borderRadius: BorderRadius.circular(17),
          child: Padding(padding: EdgeInsets.symmetric(horizontal: 14, vertical: small ? 10 : 15),
            child: Row(mainAxisAlignment: MainAxisAlignment.center, mainAxisSize: MainAxisSize.min, children: [
              if (busy) const SizedBox(width: 18, height: 18, child: CircularProgressIndicator(strokeWidth: 2))
              else if (icon != null) Icon(icon, color: enabled ? Colors.white : TheyTalkTheme.muted, size: small ? 19 : 23),
              if (busy || icon != null) const SizedBox(width: 8),
              Flexible(child: Text(label, textAlign: TextAlign.center, style: TextStyle(
                color: enabled ? Colors.white : TheyTalkTheme.muted, fontSize: small ? 13 : 16,
                fontWeight: FontWeight.w800))),
            ]),
          ),
        ),
      ),
    );
  }
}

class TheyTalkLogo extends StatelessWidget {
  const TheyTalkLogo({super.key, this.size = 42});
  final double size;
  @override
  Widget build(BuildContext context) => SizedBox(width: size, height: size,
    child: CustomPaint(painter: _TalkLogoPainter()));
}

class _TalkLogoPainter extends CustomPainter {
  @override
  void paint(Canvas canvas, Size size) {
    final s = size.width / 48;
    canvas.save(); canvas.scale(s);
    final path = Path()
      ..moveTo(8, 34)..quadraticBezierTo(3, 29, 3, 21)
      ..quadraticBezierTo(3, 7, 18, 7)..lineTo(30, 7)
      ..quadraticBezierTo(45, 7, 45, 21)..quadraticBezierTo(45, 35, 30, 35)
      ..lineTo(20, 35)..lineTo(9, 43)..close();
    final shader = const LinearGradient(colors: [TheyTalkTheme.purple, TheyTalkTheme.cyan])
      .createShader(const Rect.fromLTWH(0, 0, 48, 48));
    final paint = Paint()..shader = shader..style = PaintingStyle.stroke..strokeWidth = 3.4
      ..strokeJoin = StrokeJoin.round..strokeCap = StrokeCap.round;
    canvas.drawPath(path, Paint()..shader = shader..style = PaintingStyle.stroke..strokeWidth = 6
      ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 6));
    canvas.drawPath(path, paint);
    for (final x in [15.0, 24.0, 33.0]) {
      canvas.drawCircle(Offset(x, 21), 2.6, Paint()..color = TheyTalkTheme.cyan);
    }
    canvas.restore();
  }
  @override
  bool shouldRepaint(covariant CustomPainter oldDelegate) => false;
}

class SectionTitle extends StatelessWidget {
  const SectionTitle(this.title, {super.key, this.icon, this.action, this.onAction});
  final String title;
  final IconData? icon;
  final String? action;
  final VoidCallback? onAction;
  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.only(top: 20, bottom: 10),
    child: Row(children: [
      if (icon != null) ...[Icon(icon, color: TheyTalkTheme.cyan, size: 23), const SizedBox(width: 9)],
      Expanded(child: Text(title, style: const TextStyle(fontSize: 18, fontWeight: FontWeight.w800))),
      if (action != null && onAction != null)
        TextButton(onPressed: onAction, child: Text(action!, style: const TextStyle(color: TheyTalkTheme.cyan))),
    ]),
  );
}

class InitialAvatar extends StatelessWidget {
  const InitialAvatar({super.key, required this.name, this.size = 40});
  final String name;
  final double size;
  @override
  Widget build(BuildContext context) {
    final clean = name.trim();
    return Container(width: size, height: size, decoration: BoxDecoration(
      shape: BoxShape.circle, gradient: TheyTalkTheme.gradient,
      border: Border.all(color: const Color(0xFF70A5C0))),
      alignment: Alignment.center, child: Text(clean.isEmpty ? '?' : clean.characters.first.toUpperCase(),
        style: TextStyle(fontSize: size * .38, fontWeight: FontWeight.w800, color: Colors.white)));
  }
}

class AgentPortrait extends StatelessWidget {
  const AgentPortrait({super.key, required this.id, this.size = 56, this.portrait});
  final String id;
  final double size;
  final int? portrait;
  static int preset(String id) => id.codeUnits.fold<int>(0, (a, b) => (a + b) % agentPortraits.length);
  @override
  Widget build(BuildContext context) => Container(
    width: size, height: size,
    decoration: BoxDecoration(
      borderRadius: BorderRadius.circular(size * .21),
      gradient: TheyTalkTheme.edge,
    ),
    padding: const EdgeInsets.all(1.2),
    child: ClipRRect(borderRadius: BorderRadius.circular(size * .20),
      child: Image.memory(agentPortraits[(portrait ?? preset(id)).clamp(0, agentPortraits.length - 1).toInt()],
        fit: BoxFit.cover, gaplessPlayback: true)),
  );
}

class EmptyPanel extends StatelessWidget {
  const EmptyPanel({super.key, required this.icon, required this.title, required this.description,
    this.action, this.onAction});
  final IconData icon;
  final String title, description;
  final String? action;
  final VoidCallback? onAction;
  @override
  Widget build(BuildContext context) => NeonPanel(child: Column(
    crossAxisAlignment: CrossAxisAlignment.start, children: [
      Row(children: [
        Icon(icon, color: TheyTalkTheme.cyan, size: 28), const SizedBox(width: 12),
        Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Text(title, style: const TextStyle(fontSize: 15, fontWeight: FontWeight.w800)),
          const SizedBox(height: 4), Text(description, style: const TextStyle(color: TheyTalkTheme.muted, fontSize: 13)),
        ])),
      ]),
      if (action != null && onAction != null) ...[const SizedBox(height: 10),
        SizedBox(width: double.infinity, child: OutlinedButton(onPressed: onAction, child: Text(action!)))],
    ],
  ));
}

class StudioWidth extends StatelessWidget {
  const StudioWidth({super.key, required this.child});
  final Widget child;
  @override
  Widget build(BuildContext context) => Center(child: ConstrainedBox(
    constraints: const BoxConstraints(maxWidth: 760), child: child));
}
