/// Four independent lights for the classic idle-machine choreography.
///
/// Each row is a key frame around the 24-cell perimeter. The pairs approach,
/// become neighbours for a beat, then move apart again. This has no relation
/// to the game engine or the winning position.
class IdleDancePattern {
  IdleDancePattern._();

  static const int perimeterLength = 24;

  static const List<List<double>> _frames = [
    // BAR 100, ONCE MORE right, 7 and ONCE MORE left.
    [3, 9, 15, 21],
    [4, 8, 16, 20], // all four depart together
    [5, 7, 17, 19], // pairs approach at the same rate
    [6, 7, 18, 19], // first paired encounter
    [5, 8, 17, 20], // synchronized rebound
    [4, 9, 16, 21],
    [5, 7, 17, 19],
    [6, 7, 18, 19], // second encounter creates two red tails
    // The tails move clockwise together and preserve their 12-cell distance.
    // The first pair travels 6 → 54: exactly two 24-cell laps.
    [12, 13, 24, 25],
    [18, 19, 30, 31],
    [24, 25, 36, 37],
    [30, 31, 42, 43],
    [36, 37, 48, 49],
    [42, 43, 54, 55],
    [48, 49, 60, 61],
    [54, 55, 66, 67],

    // After two laps, the first tail accelerates to meet the other.
    [60, 61, 66, 67],
    [63, 64, 66, 67],
    [64, 65, 66, 67], // the two tails meet as a four-light train
    // A coordinated burst puts one light on each board corner.
    [72, 78, 84, 90], // 0, 6, 12, 18 after perimeter wrapping
    [73, 79, 85, 91], // all four leave the corners together
    [75, 81, 87, 93], // same four starting cells, ready for a seamless loop
  ];

  static Set<int> slotsAt(double progress) {
    final clamped = progress.clamp(0.0, 1.0);
    final scaled = clamped * (_frames.length - 1);
    final frame = scaled.floor().clamp(0, _frames.length - 2);
    final fraction = scaled - frame;
    final from = _frames[frame];
    final to = _frames[frame + 1];

    return {
      for (var i = 0; i < from.length; i++)
        (from[i] + (to[i] - from[i]) * fraction).round().remainder(
          perimeterLength,
        ),
    };
  }
}
