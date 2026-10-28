import 'dart:math';

const _companyCodeAlphabet = 'ABCDEFGHJKLMNPQRSTUVWXYZ23456789';

String generateCompanyCode({Random? random}) {
  final secureRandom = random ?? Random.secure();
  final suffix = List.generate(
    12,
    (_) => _companyCodeAlphabet[
      secureRandom.nextInt(_companyCodeAlphabet.length)
    ],
  ).join();
  return 'ORG-$suffix';
}

bool isValidCompanyCode(String value) =>
    RegExp(r'^ORG-[A-Z0-9]{12}$').hasMatch(value);

class CompanyRegistrationResult {
  const CompanyRegistrationResult({required this.companyCode});

  final String companyCode;
}
