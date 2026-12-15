import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';

/// FORGE design system: one place for colours, type and the shared building blocks.
class Forge {
  static const Color bg = Color(0xFF000000);
  static const Color white = Color(0xFFFFFFFF);
  static const Color grey = Color(0xFFA0A0A0);
  static const Color card = Color(0xFF111111);
  static const Color border = Color(0xFF222222);
  static const Color field = Color(0xFF1A1A1A);
  static const Color green = Color(0xFF4CAF50);
  static const Color red = Colors.redAccent;
  static const Color flame = Color(0xFFFF8A3D);

  static TextStyle display(double size, {Color color = white, double spacing = 2}) =>
      GoogleFonts.bebasNeue(color: color, fontSize: size, letterSpacing: spacing);

  static TextStyle body(double size,
          {Color color = white, FontWeight weight = FontWeight.w400, double? height}) =>
      GoogleFonts.dmSans(color: color, fontSize: size, fontWeight: weight, height: height);

  static BoxDecoration cardDecoration({double radius = 14}) => BoxDecoration(
        color: card,
        borderRadius: BorderRadius.circular(radius),
        border: Border.all(color: border),
      );

  static void snack(BuildContext context, String message, {bool error = true}) {
    ScaffoldMessenger.of(context).showSnackBar(SnackBar(
      content: Text(message, style: body(14)),
      backgroundColor: error ? red : const Color(0xFF222222),
    ));
  }

  /// Smooth fade + slight slide page transition used across the app.
  static Route<T> route<T>(Widget page) => PageRouteBuilder<T>(
        pageBuilder: (_, __, ___) => page,
        transitionDuration: const Duration(milliseconds: 280),
        reverseTransitionDuration: const Duration(milliseconds: 220),
        transitionsBuilder: (_, animation, __, child) {
          final curved = CurvedAnimation(parent: animation, curve: Curves.easeOutCubic);
          return FadeTransition(
            opacity: curved,
            child: SlideTransition(
              position: Tween(begin: const Offset(0, 0.03), end: Offset.zero).animate(curved),
              child: child,
            ),
          );
        },
      );
}

/// The standard FORGE card.
class ForgeCard extends StatelessWidget {
  final Widget child;
  final EdgeInsetsGeometry padding;
  final VoidCallback? onTap;
  const ForgeCard({Key? key, required this.child, this.padding = const EdgeInsets.all(16), this.onTap})
      : super(key: key);

  @override
  Widget build(BuildContext context) {
    final box = Container(width: double.infinity, padding: padding, decoration: Forge.cardDecoration(), child: child);
    return onTap == null ? box : GestureDetector(onTap: onTap, behavior: HitTestBehavior.opaque, child: box);
  }
}

/// White primary button with black Bebas label.
class ForgeButton extends StatelessWidget {
  final String label;
  final VoidCallback? onTap;
  final bool loading;
  final bool outlined;
  const ForgeButton({Key? key, required this.label, this.onTap, this.loading = false, this.outlined = false})
      : super(key: key);

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTap: loading ? null : onTap,
      child: AnimatedOpacity(
        duration: const Duration(milliseconds: 150),
        opacity: onTap == null ? 0.5 : 1,
        child: Container(
          width: double.infinity,
          padding: const EdgeInsets.symmetric(vertical: 16),
          decoration: BoxDecoration(
            color: outlined ? Colors.transparent : Forge.white,
            borderRadius: BorderRadius.circular(10),
            border: outlined ? Border.all(color: Forge.border) : null,
          ),
          child: Center(
            child: loading
                ? SizedBox(
                    height: 20,
                    width: 20,
                    child: CircularProgressIndicator(
                        strokeWidth: 2, color: outlined ? Forge.white : Colors.black))
                : Text(label,
                    style: Forge.display(18, color: outlined ? Forge.white : Colors.black)),
          ),
        ),
      ),
    );
  }
}

/// Simple top bar: back arrow + Bebas title + optional trailing widget.
class ForgeTopBar extends StatelessWidget {
  final String title;
  final Widget? trailing;
  const ForgeTopBar({Key? key, required this.title, this.trailing}) : super(key: key);

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(12, 12, 16, 8),
      child: Row(
        children: [
          IconButton(
            icon: const Icon(Icons.arrow_back_ios_new_rounded, color: Forge.white, size: 20),
            onPressed: () => Navigator.maybePop(context),
          ),
          const SizedBox(width: 4),
          Expanded(child: Text(title, style: Forge.display(28, spacing: 3))),
          if (trailing != null) trailing!,
        ],
      ),
    );
  }
}

/// Pulsing grey block used as a loading placeholder instead of a spinner.
class Skeleton extends StatefulWidget {
  final double height;
  final double? width;
  final double radius;
  const Skeleton({Key? key, this.height = 16, this.width, this.radius = 8}) : super(key: key);

  @override
  State<Skeleton> createState() => _SkeletonState();
}

class _SkeletonState extends State<Skeleton> with SingleTickerProviderStateMixin {
  late final AnimationController _c =
      AnimationController(vsync: this, duration: const Duration(milliseconds: 900))..repeat(reverse: true);

  @override
  void dispose() {
    _c.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return FadeTransition(
      opacity: Tween(begin: 0.35, end: 0.8).animate(_c),
      child: Container(
        height: widget.height,
        width: widget.width ?? double.infinity,
        decoration: BoxDecoration(color: const Color(0xFF1C1C1C), borderRadius: BorderRadius.circular(widget.radius)),
      ),
    );
  }
}

/// Small uppercase grey section label.
class SectionLabel extends StatelessWidget {
  final String text;
  final Widget? trailing;
  const SectionLabel(this.text, {Key? key, this.trailing}) : super(key: key);

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(top: 20, bottom: 10),
      child: Row(
        children: [
          Expanded(child: Text(text, style: Forge.display(16, color: Forge.grey))),
          if (trailing != null) trailing!,
        ],
      ),
    );
  }
}

String fmtKg(num kg) {
  if (kg < 0) return '-${fmtKg(-kg)}';
  if (kg >= 1000) return '${(kg / 1000).toStringAsFixed(kg >= 10000 ? 0 : 1)}t';
  return kg == kg.roundToDouble() ? kg.toInt().toString() : kg.toStringAsFixed(1);
}
