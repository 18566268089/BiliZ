import 'package:flutter_test/flutter_test.dart';

import 'layout_media_check.dart' as checks;

void main() {
  test(
    'browse preferences and Android media presentation invariants',
    checks.main,
  );
}
