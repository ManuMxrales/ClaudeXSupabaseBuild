import 'package:material_ui/material_ui.dart';

import '../core/models.dart';
import 'theme.dart';

Color hexColor(String hex) => Color(int.parse(hex.replaceFirst('#', ''), radix: 16) | 0xFF000000);

/// El logo de `public/logo.svg` (4 cuadros sobre fondo índigo) dibujado con widgets.
class Logo extends StatelessWidget {
  const Logo({super.key, this.size = 40, this.shadow = false});

  final double size;
  final bool shadow;

  @override
  Widget build(BuildContext context) {
    final u = size / 512;
    Widget square(double left, double top, Color color) => Positioned(
          left: left * u,
          top: top * u,
          width: 124 * u,
          height: 124 * u,
          child: DecoratedBox(
            decoration: BoxDecoration(color: color, borderRadius: BorderRadius.circular(28 * u)),
          ),
        );
    return Container(
      width: size,
      height: size,
      decoration: BoxDecoration(
        color: C.indigo600,
        borderRadius: BorderRadius.circular(112 * u),
        boxShadow: shadow
            ? [BoxShadow(color: C.indigo600.withValues(alpha: 0.35), blurRadius: 24, offset: const Offset(0, 10))]
            : null,
      ),
      child: Stack(
        children: [
          square(120, 120, Colors.white),
          square(268, 120, Colors.white.withValues(alpha: 0.7)),
          square(120, 268, Colors.white.withValues(alpha: 0.7)),
          square(268, 268, C.emerald400),
        ],
      ),
    );
  }
}

enum AvatarSize { sm, md }

class Avatar extends StatelessWidget {
  const Avatar({super.key, required this.p, this.online = false, this.size = AvatarSize.md});

  final Participant p;
  final bool online;
  final AvatarSize size;

  static double dimension(AvatarSize size) => size == AvatarSize.sm ? 24 : 36;

  @override
  Widget build(BuildContext context) {
    final dim = dimension(size);
    final initial = p.name.trim().isEmpty ? '?' : p.name.trim().characters.first.toUpperCase();
    return Tooltip(
      message: p.name,
      child: SizedBox(
        width: dim,
        height: dim,
        child: Stack(
          clipBehavior: Clip.none,
          children: [
            Container(
              width: dim,
              height: dim,
              alignment: Alignment.center,
              decoration: BoxDecoration(
                color: hexColor(p.color),
                shape: BoxShape.circle,
                border: Border.all(color: Colors.white, width: 2),
              ),
              child: Text(
                initial,
                style: TextStyle(
                  color: Colors.white,
                  fontWeight: FontWeight.w600,
                  fontSize: size == AvatarSize.sm ? 10 : 14,
                  height: 1,
                ),
              ),
            ),
            if (online)
              Positioned(
                right: -2,
                bottom: -2,
                child: Container(
                  width: 12,
                  height: 12,
                  decoration: BoxDecoration(
                    color: C.emerald400,
                    shape: BoxShape.circle,
                    border: Border.all(color: Colors.white, width: 2),
                  ),
                ),
              ),
          ],
        ),
      ),
    );
  }
}

/// Avatares encimados (`-space-x-*` de Tailwind).
class AvatarStack extends StatelessWidget {
  const AvatarStack({super.key, required this.people, this.size = AvatarSize.sm, this.overlap = 6});

  final List<Participant> people;
  final AvatarSize size;
  final double overlap;

  @override
  Widget build(BuildContext context) {
    final dim = Avatar.dimension(size);
    final step = dim - overlap;
    return SizedBox(
      height: dim,
      width: people.isEmpty ? 0 : step * (people.length - 1) + dim,
      child: Stack(
        children: [
          for (final (i, p) in people.indexed)
            Positioned(left: i * step, child: Avatar(p: p, size: size)),
        ],
      ),
    );
  }
}

class Spinner extends StatelessWidget {
  const Spinner({super.key});

  @override
  Widget build(BuildContext context) => const SizedBox(
        width: 32,
        height: 32,
        child: CircularProgressIndicator(strokeWidth: 4, color: C.indigo600, backgroundColor: C.indigo200),
      );
}

class Centered extends StatelessWidget {
  const Centered({super.key, required this.children});

  final List<Widget> children;

  @override
  Widget build(BuildContext context) => Scaffold(
        body: SafeArea(
          child: Center(
            child: Padding(
              padding: const EdgeInsets.all(24),
              child: DefaultTextStyle.merge(
                textAlign: TextAlign.center,
                style: const TextStyle(color: C.slate600, fontSize: 16),
                child: Column(mainAxisSize: MainAxisSize.min, spacing: 16, children: children),
              ),
            ),
          ),
        ),
      );
}

/// Botón con el efecto `active:scale-[0.98]` de la web.
class PressableScale extends StatefulWidget {
  const PressableScale({super.key, required this.child, required this.onTap, this.scale = 0.98});

  final Widget child;
  final VoidCallback? onTap;
  final double scale;

  @override
  State<PressableScale> createState() => _PressableScaleState();
}

class _PressableScaleState extends State<PressableScale> {
  bool _down = false;

  void _set(bool v) {
    if (widget.onTap != null && v != _down) setState(() => _down = v);
  }

  @override
  Widget build(BuildContext context) => GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTapDown: (_) => _set(true),
        onTapUp: (_) => _set(false),
        onTapCancel: () => _set(false),
        onTap: widget.onTap,
        child: AnimatedScale(
          scale: _down ? widget.scale : 1,
          duration: const Duration(milliseconds: 100),
          child: widget.child,
        ),
      );
}

/// Contenedor centrado con ancho máximo (`mx-auto max-w-md`).
class MaxWidth extends StatelessWidget {
  const MaxWidth({super.key, required this.child, this.maxWidth = 448});

  final Widget child;
  final double maxWidth;

  @override
  // heightFactor: 1 → solo centra a lo ancho; sin él, en una barra inferior se estira a toda la pantalla.
  Widget build(BuildContext context) => Center(
        heightFactor: 1,
        child: ConstrainedBox(constraints: BoxConstraints(maxWidth: maxWidth), child: child),
      );
}
