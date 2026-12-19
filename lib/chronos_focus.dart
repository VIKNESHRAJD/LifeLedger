import 'dart:async';

import 'package:material_ui/material_ui.dart';

import 'atlas_appearance.dart';
import 'chronos_model.dart';
import 'rhythm_model.dart';

class ChronosFocusPage extends StatefulWidget {
  final RhythmStore repository;
  const ChronosFocusPage({super.key, required this.repository});
  @override
  State<ChronosFocusPage> createState() => _ChronosFocusPageState();
}

class _ChronosFocusPageState extends State<ChronosFocusPage> {
  Timer? ticker;
  DateTime? started, deadline;
  int minutes = 25, remaining = 25 * 60, rating = 3;
  String category = 'Study';
  String? sessionId;
  bool finished = false, saving = false, saved = false, isBreak = false;

  bool get running => ticker != null;
  void notice(String message) {
    if (mounted) {
      ScaffoldMessenger.of(context)
          .showSnackBar(SnackBar(content: Text(message)));
    }
  }

  void start({bool shortBreak = false}) {
    final now = DateTime.now();
    if (!shortBreak && !chronosCanStart(now, minutes)) {
      notice('Choose a focus session that ends before midnight.');
      return;
    }
    ticker?.cancel();
    setState(() {
      isBreak = shortBreak;
      started = now;
      sessionId = shortBreak ? null : rhythmId();
      deadline = now.add(Duration(minutes: shortBreak ? 5 : minutes));
      remaining = (shortBreak ? 5 : minutes) * 60;
      finished = false;
      saved = false;
    });
    ticker = Timer.periodic(const Duration(seconds: 1), (_) {
      if (!mounted) {
        return;
      }
      final next = chronosRemaining(
        deadline!,
        DateTime.now(),
        (isBreak ? 5 : minutes) * 60,
      );
      if (next == 0) {
        ticker?.cancel();
        ticker = null;
      }
      setState(() {
        remaining = next;
        finished = next == 0;
      });
    });
  }

  void reset() {
    ticker?.cancel();
    ticker = null;
    setState(() {
      started = null;
      deadline = null;
      sessionId = null;
      finished = false;
      saved = false;
      isBreak = false;
      remaining = minutes * 60;
    });
  }

  Future<void> log() async {
    if (!finished ||
        isBreak ||
        saving ||
        saved ||
        started == null ||
        sessionId == null) {
      return;
    }
    final start = started!;
    final id = sessionId!;
    final row = RhythmSession(
      id: id,
      day: rhythmDay(start),
      category: category,
      minute: start.hour * 60 + start.minute,
      duration: minutes,
      focus: rating,
    );
    setState(() => saving = true);
    try {
      final data = await widget.repository.read();
      if (data.sessions.any((s) => s.id == id)) {
        if (mounted) {
          setState(() => saved = true);
        }
        return;
      }
      if (data.sessions.any(
        (s) =>
            s.day == row.day &&
            RhythmBlock(
              s.minute,
              s.minute + s.duration,
            ).overlaps(row.minute, row.duration),
      )) {
        notice('Another focus session overlaps. Review Rhythm history.');
        return;
      }
      await widget.repository.save(data.add(row));
      if (mounted) {
        setState(() => saved = true);
      }
      notice('Saved to Rhythm history.');
    } catch (_) {
      notice('Could not save. Your existing sessions were not replaced.');
    } finally {
      if (mounted) {
        setState(() => saving = false);
      }
    }
  }

  @override
  void dispose() {
    ticker?.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final total = (isBreak ? 5 : minutes) * 60;
    final idle = !running && !finished;
    return Scaffold(
      appBar: AppBar(title: const Text('Focus timer')),
      body: SafeArea(
        child: ListView(
          padding: const EdgeInsets.all(16),
          children: [
            AtlasGlass(
              padding: const EdgeInsets.all(20),
              child: Column(
                children: [
                  Text(
                    isBreak ? 'Break' : category,
                    style: Theme.of(context).textTheme.titleLarge,
                  ),
                  const SizedBox(height: 20),
                  SizedBox(
                    width: 184,
                    height: 184,
                    child: Stack(
                      alignment: Alignment.center,
                      children: [
                        SizedBox.expand(
                          child: CircularProgressIndicator(
                            value: (1 - remaining / total)
                                .clamp(0.0, 1.0)
                                .toDouble(),
                            strokeWidth: 9,
                          ),
                        ),
                        Semantics(
                          label:
                              '${remaining ~/ 60} minutes ${remaining % 60} seconds remaining',
                          child: Padding(
                            padding: const EdgeInsets.all(22),
                            child: FittedBox(
                              fit: BoxFit.scaleDown,
                              child: Text(
                                chronosClock(remaining),
                                style: Theme.of(context).textTheme.displaySmall,
                              ),
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(height: 20),
                  if (idle) ...[
                    Wrap(
                      spacing: 8,
                      runSpacing: 6,
                      children: [
                        for (final n in rhythmDurations)
                          ChoiceChip(
                            label: Text('$n min'),
                            selected: minutes == n,
                            onSelected: (_) => setState(() {
                              minutes = n;
                              remaining = n * 60;
                              isBreak = false;
                            }),
                          ),
                      ],
                    ),
                    DropdownButton<String>(
                      isExpanded: true,
                      value: category,
                      items: [
                        for (final c in rhythmCategories)
                          DropdownMenuItem(value: c, child: Text(c)),
                      ],
                      onChanged: (value) {
                        if (value != null) {
                          setState(() => category = value);
                        }
                      },
                    ),
                    FilledButton.icon(
                      onPressed: () => start(),
                      icon: const Icon(Icons.play_arrow),
                      label: const Text('Start focus'),
                    ),
                  ],
                  if (running)
                    OutlinedButton(
                      onPressed: reset,
                      child: const Text('Cancel timer'),
                    ),
                  if (finished && !isBreak && !saved) ...[
                    const Text('How focused were you?'),
                    Wrap(
                      spacing: 8,
                      children: [
                        for (var n = 1; n <= 5; n++)
                          ChoiceChip(
                            label: Text('$n'),
                            selected: rating == n,
                            onSelected: saving
                                ? null
                                : (_) => setState(() => rating = n),
                          ),
                      ],
                    ),
                    FilledButton(
                      onPressed: saving ? null : log,
                      child: const Text('Save completed session'),
                    ),
                    TextButton(
                      onPressed: saving ? null : reset,
                      child: const Text('Discard'),
                    ),
                  ],
                  if (finished && saved) ...[
                    const Text('Session saved'),
                    FilledButton(
                      onPressed: () => start(shortBreak: true),
                      child: const Text('Start 5-minute break'),
                    ),
                    TextButton(
                      onPressed: reset,
                      child: const Text('New focus session'),
                    ),
                  ],
                  if (finished && isBreak)
                    FilledButton(
                      onPressed: reset,
                      child: const Text('Return to focus'),
                    ),
                ],
              ),
            ),
            const SizedBox(height: 12),
            const Text(
              'The timer uses elapsed wall time. Leaving this screen or restarting the app discards an unsaved session. No background alarm is guaranteed. Only save a session you actually completed.',
            ),
          ],
        ),
      ),
    );
  }
}
