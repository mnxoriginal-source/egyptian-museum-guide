import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../app/localization/app_strings.dart';
import '../../../app/providers.dart';
import '../../../core/network/api_client.dart';
import '../../../core/widgets/common.dart';

/// Lets the person running the app point it at the museum API (a PC on the same
/// Wi-Fi, or an HTTPS server). Tests the address with GET /health before saving.
Future<void> showServerAddressDialog(BuildContext context) => showDialog<void>(
      context: context,
      builder: (_) => const _ServerAddressDialog(),
    );

class _ServerAddressDialog extends ConsumerStatefulWidget {
  const _ServerAddressDialog();

  @override
  ConsumerState<_ServerAddressDialog> createState() => _ServerAddressDialogState();
}

class _ServerAddressDialogState extends ConsumerState<_ServerAddressDialog> {
  late final _controller = TextEditingController(text: ref.read(appConfigProvider).apiBaseUrl);
  bool _busy = false;
  String? _message;
  bool _ok = false;

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  Future<bool> _test(String url) async {
    final api = ApiClient(config: ref.read(buildConfigProvider).copyWith(apiBaseUrl: url), timeout: const Duration(seconds: 6));
    try {
      return (await api.get('/health')).ok;
    } on Object {
      return false;
    }
  }

  Future<void> _check({required bool save}) async {
    final s = AppStrings.of(context);
    final url = ServerUrlController.normalize(_controller.text);
    if (url == null) {
      setState(() {
        _message = s.invalidServerAddress;
        _ok = false;
      });
      return;
    }
    setState(() {
      _busy = true;
      _message = null;
    });
    final reachable = await _test(url);
    if (!mounted) return;
    setState(() {
      _busy = false;
      _ok = reachable;
      _message = reachable ? s.connectionOk : s.connectionFailed;
    });
    if (save && reachable) {
      await ref.read(serverUrlProvider.notifier).set(url);
      if (mounted) Navigator.pop(context);
    }
  }

  @override
  Widget build(BuildContext context) {
    final s = AppStrings.of(context);
    return AlertDialog(
      title: Text(s.serverAddress),
      content: SizedBox(
        width: 420,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text(s.serverAddressHelp, style: Theme.of(context).textTheme.bodySmall),
            const SizedBox(height: 12),
            TextField(
              controller: _controller,
              autofocus: true,
              keyboardType: TextInputType.url,
              textDirection: TextDirection.ltr,
              autocorrect: false,
              decoration: const InputDecoration(hintText: '192.168.1.20:5080'),
              onSubmitted: (_) => _check(save: true),
            ),
            if (_message != null) ...[
              const SizedBox(height: 12),
              NoticeBanner(
                message: _message!,
                tone: _ok ? NoticeTone.success : NoticeTone.error,
                icon: _ok ? Icons.check_circle_outline_rounded : Icons.wifi_off_rounded,
              ),
            ],
          ],
        ),
      ),
      actions: [
        if (ref.watch(serverUrlProvider) != null)
          TextButton(
            onPressed: _busy
                ? null
                : () async {
                    await ref.read(serverUrlProvider.notifier).reset();
                    if (context.mounted) Navigator.pop(context);
                  },
            child: Text(s.useDefault),
          ),
        TextButton(onPressed: _busy ? null : () => _check(save: false), child: Text(s.testConnection)),
        FilledButton(
          onPressed: _busy ? null : () => _check(save: true),
          child: _busy ? const SizedBox(width: 18, height: 18, child: CircularProgressIndicator(strokeWidth: 2)) : Text(s.save),
        ),
      ],
    );
  }
}
