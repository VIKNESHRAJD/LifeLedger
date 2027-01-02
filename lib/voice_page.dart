import 'dart:async';

import 'package:material_ui/material_ui.dart';
import 'package:flutter/services.dart';

import 'voice_draft.dart';
import 'harmony_ui.dart';

class VoiceStatus {
  const VoiceStatus({
    this.available = false,
    this.en = false,
    this.ta = false,
    this.auto = false,
  });

  final bool available, en, ta, auto;

  bool ready(String mode) => switch (mode) {
    'en' => en,
    'ta' => ta,
    'auto' => auto,
    _ => false,
  };

  factory VoiceStatus.fromMap(Map<Object?, Object?> data) => VoiceStatus(
    available: data['available'] == true,
    en: data['en'] == true,
    ta: data['ta'] == true,
    auto: data['auto'] == true,
  );
}

class VoiceResult {
  const VoiceResult(this.text, this.language);
  final String text, language;
}

abstract interface class VoiceBackend {
  Future<VoiceStatus> status();
  Future<VoiceStatus> download(String mode);
  Future<VoiceStatus> clear();
  Future<bool> start(String mode);
  Future<VoiceResult> finish();
  Future<void> cancel();
}

class TinyAsrBackend implements VoiceBackend {
  const TinyAsrBackend();
  static const _channel = MethodChannel('lifeledger/voice');

  Future<VoiceStatus> _status(String method, [String? mode]) async {
    final data = await _channel.invokeMethod<Map<Object?, Object?>>(
      method,
      mode == null ? null : {'mode': mode},
    );
    return VoiceStatus.fromMap(data ?? {});
  }

  @override
  Future<VoiceStatus> status() async {
    try {
      return await _status('status');
    } on MissingPluginException {
      return const VoiceStatus();
    }
  }

  @override
  Future<VoiceStatus> download(String mode) => _status('download', mode);

  @override
  Future<VoiceStatus> clear() => _status('clear');

  @override
  Future<bool> start(String mode) async =>
      await _channel.invokeMethod<bool>('start', {'mode': mode}) ?? false;

  @override
  Future<VoiceResult> finish() async {
    final data = await _channel.invokeMethod<Map<Object?, Object?>>('finish');
    final text = data?['text'];
    final language = data?['language'];
    if (text is! String ||
        text.trim().isEmpty ||
        (language != 'en' && language != 'ta')) {
      throw const FormatException('No valid transcript returned.');
    }
    return VoiceResult(text, language as String);
  }

  @override
  Future<void> cancel() => _channel.invokeMethod<void>('cancel');
}

class VoicePage extends StatefulWidget {
  const VoicePage({super.key, this.backend = const TinyAsrBackend()});
  final VoiceBackend backend;

  @override
  State<VoicePage> createState() => _VoicePageState();
}

class _VoicePageState extends State<VoicePage> with WidgetsBindingObserver {
  final _text = TextEditingController();
  VoiceStatus _status = const VoiceStatus();
  String _mode = 'en';
  String? _operation, _message, _language;
  bool _recording = false;
  Timer? _timer;
  int _generation = 0;

  bool get _idle => _operation == null && !_recording;
  bool get _ready => _status.available && _status.ready(_mode);
  static const _labels = {
    'en': 'English',
    'ta': 'தமிழ் (Tamil)',
    'auto': 'Auto (English / Tamil)',
  };

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    unawaited(_refresh());
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    _generation++;
    _timer?.cancel();
    unawaited(_cancelBackend());
    _text.dispose();
    super.dispose();
  }

  Future<void> _cancelBackend() async {
    try {
      await widget.backend.cancel();
    } catch (_) {
      // Native Activity also stops recording when it loses foreground.
    }
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.inactive ||
        state == AppLifecycleState.hidden ||
        state == AppLifecycleState.paused ||
        state == AppLifecycleState.detached) {
      final audioOperation =
          _recording ||
          _operation == 'Starting' ||
          _operation == 'Transcribing';
      if (audioOperation || _text.text.isNotEmpty) {
        _generation++;
        _timer?.cancel();
        unawaited(_cancelBackend());
        if (mounted) {
          setState(() {
            _recording = false;
            if (audioOperation) _operation = null;
            _text.clear();
            _language = null;
            _message = 'Voice draft cleared when the app left the foreground.';
          });
        }
      }
    }
  }

  String _error(Object e) => e is PlatformException
      ? e.message ?? 'Voice operation failed.'
      : 'Voice operation unavailable. Please retry.';

  Future<void> _refresh() async {
    setState(() => _operation = 'Checking models');
    try {
      final value = await widget.backend.status();
      if (mounted) setState(() => _status = value);
    } catch (e) {
      if (mounted) setState(() => _message = _error(e));
    } finally {
      if (mounted) setState(() => _operation = null);
    }
  }

  Future<bool> _confirm(String title, String body) async =>
      await showDialog<bool>(
        context: context,
        builder: (c) => AlertDialog(
          title: Text(title),
          content: Text(body),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(c, false),
              child: const Text('Cancel'),
            ),
            FilledButton(
              onPressed: () => Navigator.pop(c, true),
              child: const Text('Continue'),
            ),
          ],
        ),
      ) ??
      false;

  Future<void> _download() async {
    if (!_idle) return;
    final mode = _mode;
    final consent = await _confirm(
      'Download local voice models?',
      'English needs about 34 MB, Tamil 39 MB, and Auto with both languages about 78 MB including helper models. Already verified files are reused. Only model downloads use the network; your speech is never sent.',
    );
    if (!mounted || !consent || !_idle) return;
    setState(() {
      _operation = 'Downloading and verifying models';
      _message = null;
    });
    try {
      final value = await widget.backend.download(mode);
      if (!value.available || !value.ready(mode)) {
        throw const FormatException('Model download was incomplete.');
      }
      if (mounted) {
        setState(() {
          _status = value;
          _message = 'Models installed. Dictation works offline.';
        });
      }
    } catch (e) {
      if (mounted) setState(() => _message = _error(e));
    } finally {
      if (mounted) setState(() => _operation = null);
    }
  }

  Future<void> _clear() async {
    if (!_idle) return;
    final yes = await _confirm(
      'Remove voice models?',
      'All downloaded voice language packs will be removed. Your ledger records are not affected.',
    );
    if (!mounted || !yes || !_idle) return;
    setState(() {
      _operation = 'Removing models';
      _message = null;
    });
    try {
      final value = await widget.backend.clear();
      if (mounted) {
        setState(() {
          _status = value;
          _message = 'Downloaded models removed.';
        });
      }
    } catch (e) {
      if (mounted) setState(() => _message = _error(e));
    } finally {
      if (mounted) setState(() => _operation = null);
    }
  }

  Future<void> _start() async {
    if (!_idle || !_ready) return;
    final generation = ++_generation;
    setState(() {
      _operation = 'Starting';
      _text.clear();
      _language = null;
      _message = null;
    });
    try {
      final started = await widget.backend.start(_mode);
      if (!mounted || generation != _generation) {
        if (started) await _cancelBackend();
        return;
      }
      setState(() {
        _recording = started;
        _message = started
            ? 'Listening locally…'
            : 'Grant microphone permission, then tap Record again.';
      });
      if (started) {
        _timer = Timer(const Duration(seconds: 30), () => unawaited(_stop()));
      }
    } catch (e) {
      if (mounted && generation == _generation) {
        setState(() => _message = _error(e));
      }
    } finally {
      if (mounted && generation == _generation) {
        setState(() => _operation = null);
      }
    }
  }

  Future<void> _stop() async {
    if (!_recording) return;
    _timer?.cancel();
    final generation = _generation;
    setState(() {
      _recording = false;
      _operation = 'Transcribing';
      _message = null;
    });
    try {
      final result = await widget.backend.finish();
      if (mounted && generation == _generation) {
        setState(() {
          _text.text = result.text;
          _language = _labels[result.language] ?? result.language;
          _message = 'Review and correct the transcript before using it.';
        });
      }
    } catch (e) {
      if (mounted && generation == _generation) {
        setState(() => _message = _error(e));
      }
    } finally {
      if (mounted && generation == _generation) {
        setState(() => _operation = null);
      }
    }
  }

  Future<void> _cancel() async {
    _generation++;
    _timer?.cancel();
    setState(() {
      _recording = false;
      _operation = 'Cancelling';
      _text.clear();
      _language = null;
      _message = 'Recording discarded.';
    });
    await _cancelBackend();
    if (mounted) setState(() => _operation = null);
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Scaffold(
      appBar: AppBar(title: const Text('Voice Intelligence')),
      body: SafeArea(
        child: Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 680),
            child: ListView(
              padding: const EdgeInsets.all(16),
              children: [
                HarmonySurface(
                  child: Padding(
                    padding: const EdgeInsets.all(16),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        Row(
                          children: [
                            HarmonyIcon(
                              icon: _recording ? Icons.mic : Icons.mic_outlined,
                              role: 'expense',
                            ),
                            const SizedBox(width: 12),
                            Expanded(
                              child: Text(
                                'Offline dictation',
                                style: theme.textTheme.titleLarge?.copyWith(
                                  fontWeight: FontWeight.w700,
                                ),
                              ),
                            ),
                          ],
                        ),
                        const SizedBox(height: 8),
                        const Text(
                          'TinyASR by Telegram. Audio stays in memory on this device; no cloud speech service. Up to 30 seconds per recording.',
                        ),
                        const SizedBox(height: 16),
                        DropdownButtonFormField<String>(
                          initialValue: _mode,
                          isExpanded: true,
                          decoration: const InputDecoration(
                            labelText: 'Speech language',
                          ),
                          items: [
                            for (final entry in _labels.entries)
                              DropdownMenuItem(
                                value: entry.key,
                                child: Text(entry.value),
                              ),
                          ],
                          onChanged: _idle
                              ? (value) => setState(() => _mode = value!)
                              : null,
                        ),
                        const SizedBox(height: 12),
                        Text(
                          !_status.available
                              ? 'Native engine unavailable on this build or device.'
                              : _ready
                              ? 'Selected models installed'
                              : 'Download required models to begin.',
                        ),
                        const SizedBox(height: 12),
                        OutlinedButton.icon(
                          onPressed: _idle && _status.available
                              ? _download
                              : null,
                          icon: const Icon(Icons.download_outlined),
                          label: Text(
                            _ready
                                ? 'Verify or repair models'
                                : 'Download selected models',
                          ),
                        ),
                        TextButton(
                          onPressed: _idle && _status.available ? _clear : null,
                          child: const Text('Remove downloaded models'),
                        ),
                        const Divider(height: 24),
                        if (_operation != null) ...[
                          const LinearProgressIndicator(),
                          const SizedBox(height: 8),
                          Text(_operation!),
                        ],
                        if (_recording) ...[
                          const SizedBox(height: 12),
                          Text(
                            'Recording · maximum 30 seconds',
                            style: theme.textTheme.titleMedium,
                          ),
                        ],
                        const SizedBox(height: 12),
                        FilledButton.icon(
                          onPressed: _recording
                              ? _stop
                              : (_idle && _ready ? _start : null),
                          icon: Icon(_recording ? Icons.stop : Icons.mic),
                          label: Text(
                            _recording ? 'Stop & transcribe' : 'Record voice',
                          ),
                        ),
                        if (_recording || _operation == 'Transcribing')
                          TextButton(
                            onPressed: _cancel,
                            child: const Text('Discard recording'),
                          ),
                      ],
                    ),
                  ),
                ),
                if (_message != null)
                  Padding(
                    padding: const EdgeInsets.symmetric(vertical: 12),
                    child: Semantics(liveRegion: true, child: Text(_message!)),
                  ),
                const SizedBox(height: HarmonyLayout.sectionGap),
                Semantics(
                  header: true,
                  child: Text(
                    'Editable transcript',
                    style: theme.textTheme.titleLarge?.copyWith(
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                ),
                if (_language != null) Text('Recognised language: $_language'),
                const SizedBox(height: 8),
                TextField(
                  controller: _text,
                  enabled: _idle,
                  minLines: 4,
                  maxLines: 8,
                  maxLength: 2000,
                  onChanged: (_) => setState(() {}),
                  decoration: const InputDecoration(
                    border: OutlineInputBorder(),
                    hintText:
                        'Your transcript appears here. You can also type it.',
                  ),
                ),
                const Text(
                  'Review numbers and language carefully. Auto selects one language per recording, not mixed-language transcription.',
                ),
                const SizedBox(height: 12),
                FilledButton(
                  onPressed: _idle && _text.text.trim().isNotEmpty
                      ? () => Navigator.pop(
                          context,
                          VoiceDraft.fromTranscript(_text.text),
                        )
                      : null,
                  child: const Text('Review as ledger entry'),
                ),
                OutlinedButton.icon(
                  onPressed: _idle && _text.text.trim().isNotEmpty
                      ? () async {
                          final yes = await _confirm(
                            'Copy transcript?',
                            'Clipboard text may be visible to other apps. Only copy text you intend to share.',
                          );
                          if (!mounted ||
                              !yes ||
                              !_idle ||
                              _text.text.trim().isEmpty) {
                            return;
                          }
                          await Clipboard.setData(
                            ClipboardData(text: _text.text),
                          );
                          if (mounted) {
                            setState(() => _message = 'Transcript copied.');
                          }
                        }
                      : null,
                  icon: const Icon(Icons.copy),
                  label: const Text('Copy transcript'),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
