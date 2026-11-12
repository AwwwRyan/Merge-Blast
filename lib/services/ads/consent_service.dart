import 'package:flutter/foundation.dart';

/// Privacy / consent hooks used by Settings (implemented with Google UMP).
abstract class ConsentService {
  /// Whether the "Privacy options" entry must be offered (e.g. GDPR regions).
  ValueListenable<bool> get privacyOptionsRequired;

  /// Shows Google's privacy options form so the user can change consent.
  Future<void> showPrivacyOptionsForm();
}
