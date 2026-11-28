import 'package:flutter/foundation.dart';
import 'package:flutter/gestures.dart';
import 'package:flutter/material.dart';

/// Breakpoints Kimchi — phone / tablette / desktop (Material + web).
enum KimchiBreakpoint { compact, medium, expanded }

/// Layout adaptatif partage par le shell, les pages et les takeover.
abstract final class KimchiLayout {
  static const compactMax = 599.0;
  static const mediumMax = 1023.0;

  /// Largeur max du contenu lisible (pas de ligne a 1600 px).
  static const contentCompact = double.infinity;
  static const contentMedium = 720.0;
  static const contentExpanded = 960.0;

  /// Largeur du rail lateral (desktop / large tablette).
  static const railWidth = 88.0;
  static const railExtendedWidth = 220.0;

  static KimchiBreakpoint of(BuildContext context) {
    final width = MediaQuery.sizeOf(context).width;
    if (width <= compactMax) return KimchiBreakpoint.compact;
    if (width <= mediumMax) return KimchiBreakpoint.medium;
    return KimchiBreakpoint.expanded;
  }

  static bool useNavigationRail(BuildContext context) =>
      of(context) == KimchiBreakpoint.expanded;

  static bool useExtendedRail(BuildContext context) =>
      MediaQuery.sizeOf(context).width >= 1280;

  /// Largeur max du cadre de contenu selon le breakpoint.
  static double contentMaxWidth(BuildContext context) {
    return switch (of(context)) {
      KimchiBreakpoint.compact => contentCompact,
      KimchiBreakpoint.medium => contentMedium,
      KimchiBreakpoint.expanded => contentExpanded,
    };
  }

  /// Padding horizontal de page (16 phone → 24/32 plus large).
  /// [extraBottom] s'ajoute a la reserve dock (0 en mode rail).
  static EdgeInsets pagePadding(
    BuildContext context, {
    double top = 16,
    double extraBottom = 0,
  }) {
    final bp = of(context);
    final h = switch (bp) {
      KimchiBreakpoint.compact => 16.0,
      KimchiBreakpoint.medium => 24.0,
      KimchiBreakpoint.expanded => 32.0,
    };
    final dockReserve = useNavigationRail(context) ? 32.0 : 140.0;
    return EdgeInsets.fromLTRB(h, top, h, dockReserve + extraBottom);
  }

  /// Nombre de colonnes pour une grille de cartes restaurant / plats.
  static int cardColumns(BuildContext context) {
    final width = MediaQuery.sizeOf(context).width;
    final rail = useNavigationRail(context) ? railWidth : 0;
    final content = width - rail;
    if (content >= 1000) return 3;
    if (content >= 640) return 2;
    return 1;
  }
}

/// Cadre de contenu centre — remplace l'ancien `max-w-[430px]` fixe.
/// Phone : pleine largeur. Tablette/desktop : colonne centree lisible.
class KimchiContentFrame extends StatelessWidget {
  const KimchiContentFrame({
    super.key,
    required this.child,
    this.maxWidth,
    this.backgroundColor,
  });

  final Widget child;
  final double? maxWidth;
  final Color? backgroundColor;

  @override
  Widget build(BuildContext context) {
    final cap = maxWidth ?? KimchiLayout.contentMaxWidth(context);
    return ColoredBox(
      color: backgroundColor ?? const Color(0x00000000),
      child: Align(
        alignment: Alignment.topCenter,
        child: ConstrainedBox(
          constraints:
              BoxConstraints(maxWidth: cap.isFinite ? cap : double.infinity),
          child: child,
        ),
      ),
    );
  }
}

/// Scroll desktop/web : molette + drag souris + touch.
class KimchiScrollBehavior extends MaterialScrollBehavior {
  const KimchiScrollBehavior();

  @override
  Set<PointerDeviceKind> get dragDevices => {
        PointerDeviceKind.touch,
        PointerDeviceKind.mouse,
        PointerDeviceKind.trackpad,
        PointerDeviceKind.stylus,
      };

  @override
  ScrollPhysics getScrollPhysics(BuildContext context) {
    if (defaultTargetPlatform == TargetPlatform.iOS ||
        defaultTargetPlatform == TargetPlatform.macOS) {
      return const BouncingScrollPhysics(
          parent: AlwaysScrollableScrollPhysics());
    }
    return const ClampingScrollPhysics(
        parent: AlwaysScrollableScrollPhysics());
  }
}
