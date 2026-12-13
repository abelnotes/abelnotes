import 'package:abelnotes/core/e2e/e2e_controller.dart';
import 'package:abelnotes/core/providers/remote_store_provider.dart';

/// Encryption known to be off: widget tests with a configured backend skip
/// the key file round trip, which would outlive the test.
final e2eOffOverride = e2eControllerProvider.overrideWith(
    (ref) => E2eController(null)..value = const E2eStatus(E2eMode.off));
