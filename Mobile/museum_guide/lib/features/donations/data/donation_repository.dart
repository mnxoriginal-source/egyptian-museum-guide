import 'package:flutter/foundation.dart';

import '../../../core/errors/app_failure.dart';
import '../../../core/network/api_client.dart';
import '../../../shared/models/visit_models.dart';

const donationPurposes = ['heritage_preservation', 'education', 'conservation'];
const suggestedDonationAmounts = [50, 100, 200, 500];
const maxDonationEgp = 1000000;

bool isValidDonationAmount(int? amount) => amount != null && amount >= 1 && amount <= maxDonationEgp;

@immutable
class DonationStart {
  const DonationStart({required this.donation, required this.sandbox, this.checkoutUrl});
  final Donation donation;
  final bool sandbox;
  final Uri? checkoutUrl;
}

/// Donations go through /api/donations under the visit session. Only the payment
/// provider's signed callback can mark a donation confirmed; this client never does.
class DonationRepository {
  DonationRepository(this._api);
  final ApiClient _api;

  Future<DonationStart> initiate({required String session, required int amountEgp, required String purpose}) async {
    if (!isValidDonationAmount(amountEgp) || !donationPurposes.contains(purpose)) {
      throw const AppFailure(FailureCode.invalidInput);
    }
    final data = (await _api.ok(_api.post('/api/donations', session: session, body: {'amount_egp': amountEgp, 'purpose': purpose}))).map;
    final url = data['checkout_url'] as String?;
    final checkout = url == null ? null : Uri.tryParse(url);
    if (checkout != null && checkout.scheme != 'https') throw const AppFailure(FailureCode.paymentUnavailable, 'insecure_checkout_url');
    return DonationStart(
      donation: Donation.fromJson(Map<String, dynamic>.from(data['donation'] as Map)),
      sandbox: data['mode'] == 'sandbox',
      checkoutUrl: checkout,
    );
  }

  Future<Donation> status({required String session, required String donationId}) async {
    final data = (await _api.ok(_api.get('/api/donations/${Uri.encodeComponent(donationId)}', session: session))).map;
    return Donation.fromJson(Map<String, dynamic>.from(data['donation'] as Map));
  }

  Future<List<Donation>> history({required String session}) async {
    final data = (await _api.ok(_api.get('/api/donations', session: session))).map;
    return [for (final d in (data['donations'] as List? ?? const [])) Donation.fromJson(Map<String, dynamic>.from(d as Map))];
  }
}
