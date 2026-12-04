import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:intl/intl.dart' hide TextDirection;
import 'package:url_launcher/url_launcher.dart';

import '../../../app/localization/app_strings.dart';
import '../../../app/providers.dart';
import '../../../app/theme/app_theme.dart';
import '../../../core/errors/app_failure.dart';
import '../../../core/widgets/common.dart';
import '../../../shared/models/visit_models.dart';
import '../../access/application/access_controller.dart';
import '../../favorites/application/favorites_controller.dart' show ownerToken, visitOwner;
import '../data/donation_repository.dart';

final donationRepositoryProvider = Provider<DonationRepository>((ref) => DonationRepository(ref.watch(apiClientProvider)));

final donationHistoryProvider = FutureProvider.autoDispose<List<Donation>>((ref) {
  final session = visitOwner(ref);
  if (session == null) throw const AppFailure(FailureCode.sessionMissing);
  return ref.watch(donationRepositoryProvider).history(session: session);
});

String purposeLabel(AppStrings s, String purpose) => switch (purpose) {
      'education' => s.purposeEducation,
      'conservation' => s.purposeConservation,
      _ => s.purposeHeritage,
    };

class DonationScreen extends ConsumerStatefulWidget {
  const DonationScreen({super.key});

  @override
  ConsumerState<DonationScreen> createState() => _DonationScreenState();
}

class _DonationScreenState extends ConsumerState<DonationScreen> {
  int? _amount = 100;
  String _purpose = donationPurposes.first;
  final _custom = TextEditingController();
  bool _busy = false;
  DonationStart? _started;
  Donation? _latest;
  String? _error;

  @override
  void dispose() {
    _custom.dispose();
    super.dispose();
  }

  Future<void> _continue() async {
    final s = AppStrings.of(context);
    if (!isValidDonationAmount(_amount)) {
      setState(() => _error = s.invalidAmount);
      return;
    }
    setState(() {
      _busy = true;
      _error = null;
    });
    try {
      // Donations belong to the visit session (not available in the development preview).
      final session = ownerToken(ref.read(accessControllerProvider).session);
      if (session == null) throw const AppFailure(FailureCode.signInRequired, 'no_identity');
      final start = await ref.read(donationRepositoryProvider).initiate(session: session, amountEgp: _amount!, purpose: _purpose);
      setState(() {
        _started = start;
        _latest = start.donation;
      });
      if (start.checkoutUrl != null) await launchUrl(start.checkoutUrl!, mode: LaunchMode.externalApplication);
    } on AppFailure catch (f) {
      setState(() => _error = f.detail == 'no_identity' ? s.donationNeedsIdentity : s.failure(f.code));
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _check() async {
    final id = _latest?.id;
    if (id == null) return;
    setState(() => _busy = true);
    try {
      final session = ownerToken(ref.read(accessControllerProvider).session);
      if (session == null) throw const AppFailure(FailureCode.sessionMissing);
      final d = await ref.read(donationRepositoryProvider).status(session: session, donationId: id);
      setState(() => _latest = d);
    } on AppFailure catch (f) {
      if (mounted) setState(() => _error = AppStrings.of(context).failure(f.code));
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final s = AppStrings.of(context);
    final started = _started;
    return Scaffold(
      appBar: AppBar(
        title: Text(s.donate),
        actions: [IconButton(tooltip: s.donationHistory, onPressed: () => context.push('/donate/history'), icon: const Icon(Icons.receipt_long_rounded))],
      ),
      body: ReadableWidth(
        maxWidth: 560,
        child: ListView(
          padding: const EdgeInsets.all(20),
          children: [
            Icon(Icons.volunteer_activism_rounded, size: 48, color: context.palette.gold),
            const SizedBox(height: 12),
            Text(s.donationTitle, textAlign: TextAlign.center, style: context.text.headlineMedium),
            const SizedBox(height: 8),
            Text(s.donationSubtitle, textAlign: TextAlign.center, style: context.text.bodyMedium?.copyWith(color: context.colors.onSurfaceVariant)),
            const SizedBox(height: 24),
            if (started == null) ...[
              Text(s.amountEgp, style: context.text.titleSmall),
              const SizedBox(height: 8),
              Wrap(spacing: 8, runSpacing: 8, children: [
                for (final v in suggestedDonationAmounts)
                  ChoiceChip(
                    label: Text(NumberFormat.decimalPattern(s.locale.code).format(v)),
                    selected: _amount == v && _custom.text.isEmpty,
                    onSelected: (_) => setState(() {
                      _amount = v;
                      _custom.clear();
                    }),
                  ),
              ]),
              const SizedBox(height: 12),
              TextField(
                controller: _custom,
                keyboardType: TextInputType.number,
                inputFormatters: [FilteringTextInputFormatter.digitsOnly, LengthLimitingTextInputFormatter(7)],
                decoration: InputDecoration(labelText: s.customAmount, suffixText: 'EGP'),
                onChanged: (v) => setState(() => _amount = int.tryParse(v)),
              ),
              const SizedBox(height: 16),
              DropdownButtonFormField<String>(
                initialValue: _purpose,
                decoration: InputDecoration(labelText: s.donationPurpose),
                items: [for (final p in donationPurposes) DropdownMenuItem(value: p, child: Text(purposeLabel(s, p)))],
                onChanged: (v) => setState(() => _purpose = v ?? _purpose),
              ),
              if (_error != null) ...[
                const SizedBox(height: 16),
                NoticeBanner(message: _error!, tone: NoticeTone.error, icon: Icons.error_outline_rounded),
              ],
              const SizedBox(height: 20),
              FilledButton.icon(
                onPressed: _busy ? null : _continue,
                icon: _busy ? const SizedBox(width: 18, height: 18, child: CircularProgressIndicator(strokeWidth: 2)) : const Icon(Icons.lock_rounded),
                label: Text(s.continueToPayment),
              ),
            ] else ...[
              if (started.sandbox)
                NoticeBanner(title: s.sandboxTitle, message: s.sandboxBody, tone: NoticeTone.warning, icon: Icons.science_outlined)
              else ...[
                _StatusNotice(status: _latest?.status ?? DonationStatus.pending),
                const SizedBox(height: 16),
                if (started.checkoutUrl != null && _latest?.status == DonationStatus.pending)
                  OutlinedButton.icon(
                    onPressed: () => launchUrl(started.checkoutUrl!, mode: LaunchMode.externalApplication),
                    icon: const Icon(Icons.open_in_new_rounded),
                    label: Text(s.openCheckout),
                  ),
                const SizedBox(height: 8),
                FilledButton(onPressed: _busy ? null : _check, child: Text(s.checkPaymentStatus)),
              ],
              if (_error != null) ...[
                const SizedBox(height: 16),
                NoticeBanner(message: _error!, tone: NoticeTone.error),
              ],
              const SizedBox(height: 12),
              TextButton(onPressed: () => context.push('/donate/history'), child: Text(s.donationHistory)),
            ],
          ],
        ),
      ),
    );
  }
}

class _StatusNotice extends StatelessWidget {
  const _StatusNotice({required this.status});
  final DonationStatus status;

  @override
  Widget build(BuildContext context) {
    final s = AppStrings.of(context);
    return switch (status) {
      DonationStatus.confirmed => NoticeBanner(message: s.paymentConfirmed, tone: NoticeTone.success, icon: Icons.check_circle_rounded),
      DonationStatus.failed => NoticeBanner(message: s.paymentFailed, tone: NoticeTone.error, icon: Icons.cancel_rounded),
      DonationStatus.refunded => NoticeBanner(message: s.statusRefunded, icon: Icons.undo_rounded),
      DonationStatus.pending => NoticeBanner(message: s.paymentPending, tone: NoticeTone.warning, icon: Icons.hourglass_top_rounded),
    };
  }
}

class DonationHistoryScreen extends ConsumerWidget {
  const DonationHistoryScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final s = AppStrings.of(context);
    final history = ref.watch(donationHistoryProvider);
    return Scaffold(
      appBar: AppBar(title: Text(s.donationHistory)),
      body: history.when(
        loading: () => const CenteredLoader(),
        error: (e, _) => ErrorState(error: e, onRetry: () => ref.invalidate(donationHistoryProvider)),
        data: (list) => list.isEmpty
            ? EmptyState(icon: Icons.receipt_long_outlined, title: s.noDonations)
            : ReadableWidth(
                child: ListView.separated(
                  padding: const EdgeInsets.all(16),
                  itemCount: list.length,
                  separatorBuilder: (_, _) => const SizedBox(height: 10),
                  itemBuilder: (_, i) => _DonationTile(donation: list[i]),
                ),
              ),
      ),
    );
  }
}

class _DonationTile extends StatelessWidget {
  const _DonationTile({required this.donation});
  final Donation donation;

  @override
  Widget build(BuildContext context) {
    final s = AppStrings.of(context);
    final status = switch (donation.status) {
      DonationStatus.pending => s.statusPending,
      DonationStatus.confirmed => s.statusConfirmed,
      DonationStatus.failed => s.statusFailed,
      DonationStatus.refunded => s.statusRefunded,
    };
    final date = DateFormat.yMMMd(s.locale.code).add_jm().format(donation.createdAt.toLocal());
    return Card(
      child: ListTile(
        leading: Icon(
          donation.status == DonationStatus.confirmed ? Icons.verified_rounded : Icons.receipt_outlined,
          color: donation.status == DonationStatus.confirmed ? context.palette.verified : context.palette.gold,
        ),
        title: Text('${NumberFormat.decimalPattern(s.locale.code).format(donation.amountEgp)} EGP · ${purposeLabel(s, donation.purpose)}'),
        subtitle: Text([date, status, if (donation.isSandbox) s.sandboxLabel].join(' · ')),
        trailing: donation.status == DonationStatus.confirmed
            ? IconButton(
                tooltip: s.receipt,
                icon: const Icon(Icons.copy_rounded),
                onPressed: () {
                  Clipboard.setData(ClipboardData(text: '${s.receipt}: ${donation.id}\n${donation.amountEgp} EGP\n${donation.confirmedAt?.toIso8601String() ?? ''}'));
                  showMessage(context, s.copied);
                },
              )
            : null,
      ),
    );
  }
}
