import 'package:cloud_functions/cloud_functions.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

final paymentRepositoryProvider = Provider<PaymentRepository>((ref) {
  return PaymentRepository(FirebaseFunctions.instance);
});

class PaymentRepository {
  const PaymentRepository(this._functions);

  final FirebaseFunctions _functions;

  Future<PaymentLinkResult> createPaymentLink({
    required String eventId,
    int quantity = 1,
  }) async {
    final HttpsCallable callable = _functions.httpsCallable(
      'createPaymentLink',
      options: HttpsCallableOptions(timeout: const Duration(seconds: 20)),
    );

    final HttpsCallableResult<Object?> response = await callable.call(
      <String, Object?>{'eventId': eventId, 'quantity': quantity},
    );

    final Map<String, dynamic> data = Map<String, dynamic>.from(
      response.data as Map<Object?, Object?>,
    );

    return PaymentLinkResult(
      registrationId: data['registrationId'] as String,
      checkoutUrl: data['checkoutUrl'] as String?,
      isFree: data['isFree'] as bool? ?? false,
    );
  }
}

class PaymentLinkResult {
  const PaymentLinkResult({
    required this.registrationId,
    required this.checkoutUrl,
    required this.isFree,
  });

  final String registrationId;
  final String? checkoutUrl;
  final bool isFree;
}
