import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:opennutritracker/core/data/repository/day_journal_repository.dart';
import 'package:opennutritracker/core/presentation/widgets/app_card.dart';
import 'package:opennutritracker/core/styles/dimens.dart';
import 'package:opennutritracker/core/utils/rating_scale.dart';
import 'package:opennutritracker/generated/l10n.dart';

/// Rating and commentary for one day. Give it a key per day, so switching
/// days builds a fresh state.
class DayEvaluationCard extends StatefulWidget {
  final String dayKey;
  final DayJournalRepository repository;
  final Future<void> Function() onSendToClaude;

  const DayEvaluationCard({
    super.key,
    required this.dayKey,
    required this.repository,
    required this.onSendToClaude,
  });

  @override
  State<DayEvaluationCard> createState() => _DayEvaluationCardState();
}

class _DayEvaluationCardState extends State<DayEvaluationCard> {
  final _controller = TextEditingController();
  late DayEvaluation _saved;
  bool _editing = false;
  bool _expanded = false;
  bool _sending = false;

  @override
  void initState() {
    super.initState();
    _saved =
        widget.repository.evaluation(widget.dayKey) ?? const DayEvaluation();
    _controller.text = _saved.text;
  }

  @override
  void dispose() {
    // Leaving the day with unsaved text must not lose it.
    if (_editing && _controller.text != _saved.text) {
      unawaited(
        widget.repository.saveEvaluation(
          widget.dayKey,
          DayEvaluation(rating: _saved.rating, text: _controller.text),
        ),
      );
    }
    _controller.dispose();
    super.dispose();
  }

  Future<void> _save(DayEvaluation value) async {
    await widget.repository.saveEvaluation(widget.dayKey, value);
    if (mounted) setState(() => _saved = value);
  }

  Future<void> _paste() async {
    final data = await Clipboard.getData(Clipboard.kTextPlain);
    final text = data?.text;
    if (text == null || text.isEmpty || !mounted) return;
    setState(() => _controller.text = text);
  }

  Future<void> _send() async {
    setState(() => _sending = true);
    try {
      await widget.onSendToClaude();
    } finally {
      if (mounted) setState(() => _sending = false);
    }
  }

  Widget _ratingPicker(BuildContext context) {
    return DropdownButton<int>(
      value: _saved.rating ?? -1,
      underline: const SizedBox(),
      items: [
        DropdownMenuItem(value: -1, child: Text(S.of(context).ratingNoneLabel)),
        for (var rating = 0; rating <= 10; rating++)
          DropdownMenuItem(
            value: rating,
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                Icon(Icons.circle, size: 14, color: ratingColors(rating).fill),
                const SizedBox(width: Dimens.spacing8),
                Text('$rating / 10'),
              ],
            ),
          ),
      ],
      onChanged: (value) => _save(
        DayEvaluation(
          rating: value == null || value < 0 ? null : value,
          text: _saved.text,
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final s = S.of(context);
    final textTheme = Theme.of(context).textTheme;
    return Padding(
      padding: const EdgeInsets.symmetric(
        horizontal: Dimens.spacing16,
        vertical: Dimens.spacing8,
      ),
      child: AppCard(
        padding: const EdgeInsets.all(Dimens.spacing16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Row(
              children: [
                Expanded(
                  child: Text(
                    s.evaluationLabel,
                    style: textTheme.titleMedium?.copyWith(
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                ),
                Semantics(
                  identifier: 'diary-evaluation-rating',
                  child: _ratingPicker(context),
                ),
              ],
            ),
            const SizedBox(height: Dimens.spacing8),
            if (_editing)
              Semantics(
                identifier: 'diary-evaluation-field',
                child: TextField(
                  controller: _controller,
                  minLines: 10,
                  maxLines: null,
                  keyboardType: TextInputType.multiline,
                  decoration: InputDecoration(
                    hintText: s.evaluationHint,
                    border: const OutlineInputBorder(),
                  ),
                ),
              )
            else if (_saved.text.trim().isNotEmpty)
              Semantics(
                identifier: 'diary-evaluation-expand',
                child: InkWell(
                  onTap: () => setState(() => _expanded = !_expanded),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        _saved.text,
                        maxLines: _expanded ? null : 4,
                        overflow: _expanded ? null : TextOverflow.ellipsis,
                      ),
                      Center(
                        child: Icon(
                          _expanded
                              ? Icons.expand_less_rounded
                              : Icons.expand_more_rounded,
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            const SizedBox(height: Dimens.spacing8),
            Wrap(
              alignment: WrapAlignment.end,
              spacing: Dimens.spacing8,
              children: _editing
                  ? [
                      TextButton(
                        onPressed: _paste,
                        child: Text(s.evaluationPasteAction),
                      ),
                      TextButton(
                        onPressed: () => setState(() {
                          _controller.text = _saved.text;
                          _editing = false;
                        }),
                        child: Text(s.dialogCancelLabel),
                      ),
                      FilledButton(
                        onPressed: () async {
                          await _save(
                            DayEvaluation(
                              rating: _saved.rating,
                              text: _controller.text,
                            ),
                          );
                          if (mounted) setState(() => _editing = false);
                        },
                        child: Text(s.evaluationSaveAction),
                      ),
                    ]
                  : [
                      TextButton.icon(
                        onPressed: () => setState(() => _editing = true),
                        icon: const Icon(Icons.edit_outlined),
                        label: Text(s.evaluationEditAction),
                      ),
                      FilledButton.tonalIcon(
                        onPressed: _sending ? null : _send,
                        icon: const Icon(Icons.send_rounded),
                        label: Text(s.sendToClaudeAction),
                      ),
                    ],
            ),
          ],
        ),
      ),
    );
  }
}
