import 'package:material_ui/material_ui.dart';

/// Reusable single-field prompt dialog that owns and safely disposes its
/// [TextEditingController] in [State.dispose] after the pop animation ends.
class TextPromptDialog extends StatefulWidget {
  final String title;
  final String initialValue;
  final String? labelText;
  final String confirmLabel;
  final TextInputType? keyboardType;

  const TextPromptDialog({
    super.key,
    required this.title,
    this.initialValue = '',
    this.labelText,
    this.confirmLabel = 'Save',
    this.keyboardType,
  });

  static Future<String?> show(
    BuildContext context, {
    required String title,
    String initialValue = '',
    String? labelText,
    String confirmLabel = 'Save',
    TextInputType? keyboardType,
  }) {
    return showDialog<String>(
      context: context,
      builder: (_) => TextPromptDialog(
        title: title,
        initialValue: initialValue,
        labelText: labelText,
        confirmLabel: confirmLabel,
        keyboardType: keyboardType,
      ),
    );
  }

  @override
  State<TextPromptDialog> createState() => _TextPromptDialogState();
}

class _TextPromptDialogState extends State<TextPromptDialog> {
  late final TextEditingController _ctrl;
  String? _errorText;

  @override
  void initState() {
    super.initState();
    _ctrl = TextEditingController(text: widget.initialValue);
    _ctrl.addListener(() {
      if (_errorText != null) {
        setState(() => _errorText = null);
      }
    });
  }

  @override
  void dispose() {
    _ctrl.dispose();
    super.dispose();
  }

  void _cancel() {
    FocusManager.instance.primaryFocus?.unfocus();
    Navigator.of(context).pop();
  }

  void _submit([String? value]) {
    final trimmed = (value ?? _ctrl.text).trim();
    if (trimmed.isEmpty) {
      setState(() => _errorText = 'Please enter a valid value');
      return;
    }
    FocusManager.instance.primaryFocus?.unfocus();
    Navigator.of(context).pop(trimmed);
  }

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      title: Text(widget.title),
      content: TextField(
        controller: _ctrl,
        autofocus: true,
        keyboardType: widget.keyboardType,
        decoration: InputDecoration(
          labelText: widget.labelText,
          errorText: _errorText,
          border: const OutlineInputBorder(),
        ),
        onSubmitted: _submit,
      ),
      actions: [
        TextButton(
          onPressed: _cancel,
          child: const Text('Cancel'),
        ),
        FilledButton(
          onPressed: () => _submit(),
          child: Text(widget.confirmLabel),
        ),
      ],
    );
  }
}

