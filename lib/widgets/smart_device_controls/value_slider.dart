import 'dart:async';

import 'package:material_ui/material_ui.dart';

/// A slider that calls [onChosen] when released, and stays there until the
/// device reports having followed.
class ValueSlider extends StatefulWidget {
  final IconData icon;
  final String label;

  /// Null when unknown.
  final double? value;
  final double min;
  final double max;
  final double step;

  /// How far from the chosen value the device may end up.
  final double tolerance;
  final String Function(double value)? format;

  /// The colours along it.
  final List<Color>? track;
  final ValueChanged<double> onChosen;

  const ValueSlider({
    super.key,
    required this.icon,
    required this.label,
    required this.value,
    required this.min,
    required this.max,
    this.step = 1,
    this.tolerance = 1,
    this.format,
    this.track,
    required this.onChosen,
  });

  @override
  State<ValueSlider> createState() => _ValueSliderState();
}

class _ValueSliderState extends State<ValueSlider> {
  double? _chosen;
  bool _isDragging = false;
  Timer? _giveUp;

  @override
  void didUpdateWidget(ValueSlider oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (_isDragging) return;
    if ((_chosen, widget.value) case (final chosen?, final value?)
        when (chosen - value).abs() <= widget.tolerance) {
      _release();
    }
  }

  @override
  void dispose() {
    _giveUp?.cancel();
    super.dispose();
  }

  void _release() {
    _giveUp?.cancel();
    _chosen = null;
  }

  double _snap(double value) => ((value / widget.step).round() * widget.step)
      .clamp(widget.min, widget.max);

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final value = _chosen ?? widget.value;
    final shown = (value ?? widget.min).clamp(widget.min, widget.max);
    final track = widget.track;
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 4),
      child: Column(
        children: [
          Row(
            spacing: 8,
            children: [
              Icon(widget.icon, size: 20),
              Expanded(
                child: Text(widget.label, style: theme.textTheme.labelLarge),
              ),
              if ((value, widget.format) case (_?, final format?))
                Text(format(shown)),
            ],
          ),
          Stack(
            alignment: .center,
            children: [
              if (track != null)
                Positioned.fill(
                  left: 24,
                  right: 24,
                  child: Center(
                    child: Container(
                      height: 12,
                      decoration: BoxDecoration(
                        borderRadius: BorderRadius.circular(6),
                        gradient: LinearGradient(colors: track),
                        border: Border.all(
                          color: theme.colorScheme.outlineVariant,
                        ),
                      ),
                    ),
                  ),
                ),
              Slider(
                value: shown,
                min: widget.min,
                max: widget.max,
                activeColor: track == null ? null : Colors.transparent,
                inactiveColor: track == null ? null : Colors.transparent,
                thumbColor: theme.colorScheme.primary,
                semanticFormatterCallback: widget.format,
                onChanged: (value) => setState(() {
                  _giveUp?.cancel();
                  _isDragging = true;
                  _chosen = _snap(value);
                }),
                onChangeEnd: (value) {
                  _isDragging = false;
                  // Refused, or changed by someone else meanwhile.
                  _giveUp = Timer(
                    const Duration(seconds: 4),
                    () => setState(_release),
                  );
                  widget.onChosen(_chosen ?? _snap(value));
                },
              ),
            ],
          ),
        ],
      ),
    );
  }
}
