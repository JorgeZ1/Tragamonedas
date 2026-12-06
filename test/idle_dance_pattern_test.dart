import 'package:flutter_test/flutter_test.dart';
import 'package:tragamonedas/ui/animations/idle_dance_pattern.dart';

void main() {
  test('idle dance always renders four distinct perimeter lights', () {
    for (final progress in [0.0, 0.18, 0.34, 0.5, 0.72, 0.99]) {
      final slots = IdleDancePattern.slotsAt(progress);
      expect(slots, hasLength(4));
      expect(slots.every((slot) => slot >= 0 && slot < 24), isTrue);
    }
  });

  test('idle dance includes the paired encounter before rebounding', () {
    expect(IdleDancePattern.slotsAt(0), equals({3, 9, 15, 21}));
    expect(IdleDancePattern.slotsAt(0.15), equals({6, 7, 18, 19}));
    expect(IdleDancePattern.slotsAt(18 / 21), equals({16, 17, 18, 19}));
    expect(IdleDancePattern.slotsAt(19 / 21), equals({0, 6, 12, 18}));
  });
}
