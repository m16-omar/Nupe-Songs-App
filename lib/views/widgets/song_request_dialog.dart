import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import '../../controllers/auth_controller.dart';

/// Opens the form for asking Nupe Studio to add a song.
void showSongRequestDialog(BuildContext context, {String title = ''}) {
  if (!context.read<AuthController>().isAuthenticated) {
    ScaffoldMessenger.of(context).showSnackBar(
      const SnackBar(content: Text('Sign in to request a song')),
    );
    return;
  }
  showDialog<void>(
    context: context,
    builder: (_) => _SongRequestDialog(
      title: title.trim(),
      messenger: ScaffoldMessenger.of(context),
    ),
  );
}

class _SongRequestDialog extends StatefulWidget {
  const _SongRequestDialog({required this.title, required this.messenger});

  final String title;
  final ScaffoldMessengerState messenger;

  @override
  State<_SongRequestDialog> createState() => _SongRequestDialogState();
}

class _SongRequestDialogState extends State<_SongRequestDialog> {
  final _form = GlobalKey<FormState>();
  late final _title = TextEditingController(text: widget.title);
  final _artist = TextEditingController();
  final _note = TextEditingController();
  bool _sending = false;
  String? _error;

  @override
  void dispose() {
    _title.dispose();
    _artist.dispose();
    _note.dispose();
    super.dispose();
  }

  Future<void> _send() async {
    if (_sending || !_form.currentState!.validate()) return;
    setState(() {
      _sending = true;
      _error = null;
    });
    final (ok, message) = await context.read<AuthController>().requestSong(
          title: _title.text,
          artist: _artist.text,
          note: _note.text,
        );
    if (!mounted) return;
    if (!ok) {
      setState(() {
        _sending = false;
        _error = message;
      });
      return;
    }
    Navigator.of(context).pop();
    widget.messenger.showSnackBar(SnackBar(content: Text(message)));
  }

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      scrollable: true,
      title: const Text('Request a song'),
      content: Form(
        key: _form,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const Text("Can't find a song? Tell us and we'll try to add it."),
            const SizedBox(height: 16),
            TextFormField(
              controller: _title,
              autofocus: true,
              maxLength: 120,
              textCapitalization: TextCapitalization.words,
              textInputAction: TextInputAction.next,
              decoration: const InputDecoration(labelText: 'Song title', counterText: ''),
              validator: (v) => (v ?? '').trim().isEmpty ? 'Enter the song title' : null,
            ),
            const SizedBox(height: 12),
            TextFormField(
              controller: _artist,
              maxLength: 120,
              textCapitalization: TextCapitalization.words,
              textInputAction: TextInputAction.next,
              decoration: const InputDecoration(labelText: 'Artist (optional)', counterText: ''),
            ),
            const SizedBox(height: 12),
            TextFormField(
              controller: _note,
              maxLength: 500,
              minLines: 2,
              maxLines: 4,
              textCapitalization: TextCapitalization.sentences,
              decoration: const InputDecoration(
                labelText: 'Note (optional)',
                hintText: 'A lyric, album or link that helps us find it',
                counterText: '',
              ),
            ),
            if (_error != null) ...[
              const SizedBox(height: 12),
              Text(_error!, style: TextStyle(color: Theme.of(context).colorScheme.error)),
            ],
          ],
        ),
      ),
      actions: [
        TextButton(onPressed: () => Navigator.of(context).pop(), child: const Text('Cancel')),
        FilledButton(
          onPressed: _sending ? null : _send,
          child: Text(_sending ? 'Sending…' : 'Send request'),
        ),
      ],
    );
  }
}
