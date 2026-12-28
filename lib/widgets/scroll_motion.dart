import 'dart:async';
import 'package:flutter/material.dart';

/// Menyediakan akses posisi scroll vertikal dari `AppScaffold` ke seluruh seksi halaman
/// untuk keperluan Scroll Reveal dan Parallax yang ringan tanpa polling / timer terus-menerus.
class PageScrollScope extends InheritedNotifier<ValueNotifier<double>> {
  const PageScrollScope({
    super.key,
    required ValueNotifier<double> scrollOffset,
    required super.child,
  }) : super(notifier: scrollOffset);

  static ValueNotifier<double>? maybeOf(BuildContext context) {
    return context
        .dependOnInheritedWidgetOfExactType<PageScrollScope>()
        ?.notifier;
  }

  /// Mengecek apakah pengguna mengaktifkan preferensi aksesibilitas Reduced Motion.
  static bool prefersReducedMotion(BuildContext context) {
    final mq = MediaQuery.maybeOf(context);
    if (mq == null) return false;
    return mq.disableAnimations || mq.accessibleNavigation;
  }
}

enum RevealDirection {
  up,
  left,
  right,
  subtleScale,
}

/// Widget Scroll Reveal yang memunculkan elemen secara bertahap (fade + translate / subtle scale)
/// hanya satu kali ketika elemen memasuki area pandang layar (viewport).
///
/// - Menghormati preferensi `reducedMotion` (langsung tampil tanpa animasi).
/// - Setelah animasi selesai, listener scroll dilepas sehingga hemat CPU/GPU.
class ScrollReveal extends StatefulWidget {
  final Widget child;
  final Duration delay;
  final Duration duration;
  final RevealDirection direction;
  final double distance;
  final double triggerViewportFraction;

  const ScrollReveal({
    super.key,
    required this.child,
    this.delay = Duration.zero,
    this.duration = const Duration(milliseconds: 560),
    this.direction = RevealDirection.up,
    this.distance = 22.0,
    this.triggerViewportFraction = 0.92,
  });

  @override
  State<ScrollReveal> createState() => _ScrollRevealState();
}

class _ScrollRevealState extends State<ScrollReveal>
    with SingleTickerProviderStateMixin {
  AnimationController? _controller;
  Animation<double>? _curved;
  ValueNotifier<double>? _scrollNotifier;
  Timer? _delayTimer;
  bool _hasTriggered = false;

  @override
  void initState() {
    super.initState();
    _controller = AnimationController(
      vsync: this,
      duration: widget.duration,
    );
    _curved = CurvedAnimation(
      parent: _controller!,
      curve: Curves.easeOutCubic,
    );
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) _evaluateVisibility();
    });
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (PageScrollScope.prefersReducedMotion(context)) {
      _completeImmediately();
      return;
    }

    final nextNotifier = PageScrollScope.maybeOf(context);
    if (_scrollNotifier != nextNotifier) {
      _scrollNotifier?.removeListener(_evaluateVisibility);
      _scrollNotifier = nextNotifier;
      if (!_hasTriggered) {
        _scrollNotifier?.addListener(_evaluateVisibility);
      }
    }
  }

  void _completeImmediately() {
    _hasTriggered = true;
    _scrollNotifier?.removeListener(_evaluateVisibility);
    _delayTimer?.cancel();
    _controller?.value = 1.0;
  }

  void _evaluateVisibility() {
    if (!mounted || _hasTriggered) return;

    if (PageScrollScope.prefersReducedMotion(context)) {
      _completeImmediately();
      return;
    }

    final renderObj = context.findRenderObject();
    if (renderObj is! RenderBox || !renderObj.hasSize) return;

    final viewportHeight = MediaQuery.sizeOf(context).height;
    final globalOffset = renderObj.localToGlobal(Offset.zero);
    final triggerLine = viewportHeight * widget.triggerViewportFraction;

    if (globalOffset.dy <= triggerLine) {
      _hasTriggered = true;
      _scrollNotifier?.removeListener(_evaluateVisibility);

      if (widget.delay == Duration.zero) {
        _controller?.forward();
      } else {
        _delayTimer = Timer(widget.delay, () {
          if (mounted) _controller?.forward();
        });
      }
    }
  }

  @override
  void dispose() {
    _scrollNotifier?.removeListener(_evaluateVisibility);
    _delayTimer?.cancel();
    _controller?.dispose();
    super.dispose();
  }

  Offset _computeOffset(double progress) {
    final remaining = 1.0 - progress;
    switch (widget.direction) {
      case RevealDirection.up:
        return Offset(0, widget.distance * remaining);
      case RevealDirection.left:
        return Offset(-widget.distance * remaining, 0);
      case RevealDirection.right:
        return Offset(widget.distance * remaining, 0);
      case RevealDirection.subtleScale:
        return Offset(0, (widget.distance * 0.5) * remaining);
    }
  }

  @override
  Widget build(BuildContext context) {
    if (PageScrollScope.prefersReducedMotion(context) || _curved == null) {
      return widget.child;
    }

    return AnimatedBuilder(
      animation: _curved!,
      child: widget.child,
      builder: (context, child) {
        final t = _curved!.value;
        if (t >= 0.999) return child!;

        Widget transformed = Transform.translate(
          offset: _computeOffset(t),
          child: child,
        );

        if (widget.direction == RevealDirection.subtleScale) {
          transformed = Transform.scale(
            scale: 0.975 + (0.025 * t),
            child: transformed,
          );
        }

        return Opacity(
          opacity: t.clamp(0.0, 1.0),
          child: transformed,
        );
      },
    );
  }
}

/// Efek Parallax ringan berbasis posisi scroll vertikal.
/// Digunakan secara terbatas pada foto latar Hero dan gambar lanskap profil desa.
class ParallaxLayer extends StatelessWidget {
  final Widget child;
  final double speed;
  final double maxShift;

  const ParallaxLayer({
    super.key,
    required this.child,
    this.speed = 0.22,
    this.maxShift = 64.0,
  });

  @override
  Widget build(BuildContext context) {
    if (PageScrollScope.prefersReducedMotion(context)) {
      return child;
    }

    final notifier = PageScrollScope.maybeOf(context);
    if (notifier == null) return child;

    return ValueListenableBuilder<double>(
      valueListenable: notifier,
      child: child,
      builder: (context, scrollOffset, staticChild) {
        final shift = (scrollOffset * speed).clamp(-maxShift, maxShift);
        return Transform.translate(
          offset: Offset(0, shift),
          child: staticChild,
        );
      },
    );
  }
}
