import 'package:flutter/material.dart';

import '../models/visit.dart';
import 'outcome_style.dart';

typedef SaveVisit = Future<void> Function(
  String shopName,
  Outcome outcome,
  String? note,
);

class LogVisitScreen extends StatefulWidget {
  const LogVisitScreen({super.key, required this.onSave});

  final SaveVisit onSave;

  @override
  State<LogVisitScreen> createState() => _LogVisitScreenState();
}

class _LogVisitScreenState extends State<LogVisitScreen> {
  final _formKey = GlobalKey<FormState>();
  final _shopName = TextEditingController();
  final _note = TextEditingController();
  Outcome? _outcome;
  bool _showOutcomeError = false;
  bool _saving = false;

  @override
  void dispose() {
    _shopName.dispose();
    _note.dispose();
    super.dispose();
  }

  Future<void> _save() async {
    final formIsValid = _formKey.currentState!.validate();
    final outcome = _outcome;
    setState(() => _showOutcomeError = outcome == null);
    if (!formIsValid || outcome == null) return;

    setState(() => _saving = true);
    await widget.onSave(_shopName.text.trim(), outcome, _note.text);
    if (!mounted) return;
    Navigator.of(context).maybePop();
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Scaffold(
      appBar: AppBar(title: const Text('Log a visit')),
      body: SafeArea(
        child: Form(
          key: _formKey,
          child: ListView(
            padding: const EdgeInsets.all(16),
            children: [
              TextFormField(
                controller: _shopName,
                decoration: const InputDecoration(
                  labelText: 'Shop name',
                  prefixIcon: Icon(Icons.storefront_outlined),
                ),
                textCapitalization: TextCapitalization.words,
                textInputAction: TextInputAction.next,
                validator: (value) => (value == null || value.trim().isEmpty)
                    ? 'Enter the shop name'
                    : null,
              ),
              const SizedBox(height: 20),
              Text('Outcome', style: theme.textTheme.titleSmall),
              const SizedBox(height: 8),
              Wrap(
                spacing: 8,
                runSpacing: 8,
                children: [
                  for (final outcome in Outcome.values)
                    ChoiceChip(
                      avatar: Icon(
                        outcome.icon,
                        size: 18,
                        color: _outcome == outcome
                            ? theme.colorScheme.onSecondaryContainer
                            : outcome.color,
                      ),
                      label: Text(outcome.label),
                      showCheckmark: false,
                      padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 8),
                      selected: _outcome == outcome,
                      onSelected: (_) => setState(() {
                        _outcome = outcome;
                        _showOutcomeError = false;
                      }),
                    ),
                ],
              ),
              if (_showOutcomeError)
                Padding(
                  padding: const EdgeInsets.only(top: 8),
                  child: Text(
                    'Choose an outcome',
                    style: TextStyle(color: theme.colorScheme.error),
                  ),
                ),
              const SizedBox(height: 20),
              TextFormField(
                controller: _note,
                decoration: const InputDecoration(
                  labelText: 'Note (optional)',
                  hintText: 'Stock levels, who you met, next step…',
                  alignLabelWithHint: true,
                ),
                maxLines: 4,
                maxLength: 500,
              ),
            ],
          ),
        ),
      ),
      bottomNavigationBar: SafeArea(
        child: Padding(
          padding: const EdgeInsets.fromLTRB(16, 8, 16, 12),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              FilledButton.icon(
                onPressed: _saving ? null : _save,
                icon: const Icon(Icons.check_rounded),
                label: const Text('Save visit'),
              ),
              const SizedBox(height: 8),
              Row(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  Icon(Icons.offline_bolt_outlined,
                      size: 14, color: theme.colorScheme.onSurfaceVariant),
                  const SizedBox(width: 4),
                  Flexible(
                    child: Text(
                      'Saved on this phone first. Uploads when there is signal.',
                      style: theme.textTheme.bodySmall
                          ?.copyWith(color: theme.colorScheme.onSurfaceVariant),
                    ),
                  ),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }
}
