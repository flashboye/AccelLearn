// lib/widgets/shimmer_loading.dart
import 'package:flutter/material.dart';

/// A shimmer/skeleton loading effect for placeholder content.
///
/// Usage:
///   ShimmerBox(width: 200, height: 16)           // single line
///   ShimmerCard(height: 120)                       // full-width card
///   ShimmerList(itemCount: 5, itemHeight: 72)     // list of items
///
class ShimmerBox extends StatefulWidget {
  final double width;
  final double height;
  final double borderRadius;

  const ShimmerBox({
    super.key,
    required this.width,
    required this.height,
    this.borderRadius = 8,
  });

  @override
  State<ShimmerBox> createState() => _ShimmerBoxState();
}

class _ShimmerBoxState extends State<ShimmerBox>
    with SingleTickerProviderStateMixin {
  late final AnimationController _ctrl;

  @override
  void initState() {
    super.initState();
    _ctrl = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 1200),
    )..repeat();
  }

  @override
  void dispose() {
    _ctrl.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final baseColor = isDark ? const Color(0xFF1E2A3B) : const Color(0xFFE8ECF0);
    final highlightColor = isDark ? const Color(0xFF2A3A50) : const Color(0xFFF5F6FA);

    return AnimatedBuilder(
      animation: _ctrl,
      builder: (context, child) {
        return Container(
          width: widget.width,
          height: widget.height,
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(widget.borderRadius),
            gradient: LinearGradient(
              begin: Alignment(-1.0 + 2.0 * _ctrl.value, 0),
              end: Alignment(-1.0 + 2.0 * _ctrl.value + 1.0, 0),
              colors: [baseColor, highlightColor, baseColor],
              stops: const [0.0, 0.5, 1.0],
            ),
          ),
        );
      },
    );
  }
}

/// A full-width shimmer card placeholder
class ShimmerCard extends StatelessWidget {
  final double height;
  final double borderRadius;

  const ShimmerCard({super.key, this.height = 120, this.borderRadius = 14});

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 12),
      child: ShimmerBox(
        width: double.infinity,
        height: height,
        borderRadius: borderRadius,
      ),
    );
  }
}

/// A list of shimmer items for loading screens
class ShimmerList extends StatelessWidget {
  final int itemCount;
  final double itemHeight;
  final EdgeInsets padding;

  const ShimmerList({
    super.key,
    this.itemCount = 5,
    this.itemHeight = 72,
    this.padding = const EdgeInsets.all(16),
  });

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: padding,
      child: Column(
        children: List.generate(itemCount, (i) => Padding(
          padding: const EdgeInsets.only(bottom: 12),
          child: Row(
            children: [
              ShimmerBox(width: 48, height: 48, borderRadius: 12),
              const SizedBox(width: 14),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    ShimmerBox(width: double.infinity, height: 14),
                    const SizedBox(height: 8),
                    ShimmerBox(width: 140, height: 12),
                  ],
                ),
              ),
            ],
          ),
        )),
      ),
    );
  }
}

/// A dashboard-style shimmer with header + card grid
class ShimmerDashboard extends StatelessWidget {
  const ShimmerDashboard({super.key});

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.all(16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          // Header area
          const ShimmerBox(width: 180, height: 20),
          const SizedBox(height: 6),
          const ShimmerBox(width: 120, height: 14),
          const SizedBox(height: 20),

          // Stats row
          const Row(
            children: [
              Expanded(child: ShimmerBox(width: double.infinity, height: 80)),
              SizedBox(width: 12),
              Expanded(child: ShimmerBox(width: double.infinity, height: 80)),
              SizedBox(width: 12),
              Expanded(child: ShimmerBox(width: double.infinity, height: 80)),
            ],
          ),
          const SizedBox(height: 20),

          // Cards
          const ShimmerCard(height: 140),
          const ShimmerCard(height: 100),
          const ShimmerCard(height: 100),
        ],
      ),
    );
  }
}
