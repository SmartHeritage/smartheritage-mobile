import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../../l10n/l10n.dart';
import '../../services/api_client.dart';
import '../../state/auth_state.dart';

enum VisitorTransferResult { confirmed, retry }

class VisitorTransferDialog extends StatefulWidget {
  const VisitorTransferDialog({super.key, required this.challengeId});

  final String challengeId;

  @override
  State<VisitorTransferDialog> createState() => _VisitorTransferDialogState();
}

class _VisitorTransferDialogState extends State<VisitorTransferDialog> {
  final _formKey = GlobalKey<FormState>();
  final _code = TextEditingController();
  bool _busy = false;
  String? _error;

  @override
  void dispose() {
    _code.dispose();
    super.dispose();
  }

  Future<void> _confirm() async {
    if (_busy || !(_formKey.currentState?.validate() ?? false)) return;
    setState(() {
      _busy = true;
      _error = null;
    });
    try {
      await AuthController.instance.confirmVisitorTransfer(
        challengeId: widget.challengeId,
        otp: _code.text,
      );
      if (!mounted) return;
      Navigator.of(context).pop(VisitorTransferResult.confirmed);
    } on ApiException catch (error) {
      if (!mounted) return;
      final l10n = context.l10n;
      setState(() {
        _busy = false;
        _error = switch (error.statusCode) {
          400 || 410 => l10n.visitorTransferCodeRejected,
          429 => l10n.visitorTransferRateLimited,
          _ => error.isNetwork ? error.message : l10n.visitorTransferFailed,
        };
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    return PopScope(
      canPop: !_busy,
      child: AlertDialog(
        scrollable: true,
        title: Text(l10n.visitorTransferTitle),
        content: Form(
          key: _formKey,
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(l10n.visitorTransferInfo),
              const SizedBox(height: 16),
              TextFormField(
                key: const ValueKey('visitor-session-otp'),
                controller: _code,
                enabled: !_busy,
                keyboardType: TextInputType.number,
                textInputAction: TextInputAction.done,
                autofillHints: const [AutofillHints.oneTimeCode],
                inputFormatters: [
                  FilteringTextInputFormatter.digitsOnly,
                  LengthLimitingTextInputFormatter(6),
                ],
                decoration: InputDecoration(labelText: l10n.fieldResetCode),
                validator: (value) =>
                    value?.length == 6 ? null : l10n.invalidResetCode,
                onFieldSubmitted: (_) => _confirm(),
              ),
              if (_error case final error?) ...[
                const SizedBox(height: 12),
                Semantics(
                  liveRegion: true,
                  child: Text(
                    error,
                    style: TextStyle(
                      color: Theme.of(context).colorScheme.error,
                    ),
                  ),
                ),
                TextButton(
                  onPressed: _busy
                      ? null
                      : () => Navigator.of(
                          context,
                        ).pop(VisitorTransferResult.retry),
                  child: Text(l10n.visitorTransferRetry),
                ),
              ],
            ],
          ),
        ),
        actions: [
          TextButton(
            onPressed: _busy ? null : () => Navigator.of(context).pop(),
            child: Text(l10n.cancel),
          ),
          FilledButton(
            onPressed: _busy ? null : _confirm,
            child: _busy
                ? const SizedBox.square(
                    dimension: 18,
                    child: CircularProgressIndicator(strokeWidth: 2),
                  )
                : Text(l10n.visitorTransferConfirm),
          ),
        ],
      ),
    );
  }
}
