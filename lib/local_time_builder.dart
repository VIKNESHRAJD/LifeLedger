import 'dart:async';

import 'package:material_ui/material_ui.dart';

/// Refreshes the dashboard from the device clock, not a cached launch time.
/// Only changes in the displayed local hour/day (or zone) rebuild the UI.
class LocalTimeBuilder extends StatefulWidget {
  final Widget Function(BuildContext context, DateTime now) builder;
  final DateTime Function()? clock;

  const LocalTimeBuilder({super.key, required this.builder, this.clock});

  @override
  State<LocalTimeBuilder> createState() => _LocalTimeBuilderState();
}

class _LocalTimeBuilderState extends State<LocalTimeBuilder>
    with WidgetsBindingObserver {
  late DateTime _now;
  Timer? _timer;

  DateTime _read() => (widget.clock?.call() ?? DateTime.now()).toLocal();

  @override
  void initState() {
    super.initState();
    _now = _read();
    WidgetsBinding.instance.addObserver(this);
    _start();
  }

  void _start() {
    _timer?.cancel();
    _timer = Timer.periodic(const Duration(seconds: 15), (_) => _refresh());
  }

  void _refresh() {
    if (!mounted) {
      return;
    }
    final next = _read();
    if (next.year != _now.year ||
        next.month != _now.month ||
        next.day != _now.day ||
        next.hour != _now.hour ||
        next.timeZoneOffset != _now.timeZoneOffset) {
      setState(() => _now = next);
    }
  }

  @override
  void didUpdateWidget(covariant LocalTimeBuilder oldWidget) {
    super.didUpdateWidget(oldWidget);
    _now = _read();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed) {
      _refresh();
      _start();
    } else if (state == AppLifecycleState.paused ||
        state == AppLifecycleState.hidden ||
        state == AppLifecycleState.detached) {
      _timer?.cancel();
      _timer = null;
    }
  }

  @override
  void dispose() {
    _timer?.cancel();
    WidgetsBinding.instance.removeObserver(this);
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => widget.builder(context, _now);
}
