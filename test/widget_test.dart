import 'package:flutter_test/flutter_test.dart';
import 'package:planner/dates.dart';

void main() {
  test('day groups', () {
    expect(dayGroup(DateTime(2026, 12, 7)), 'mw'); // Monday
    expect(dayGroup(DateTime(2026, 12, 10)), 'tf'); // Thursday
    expect(dayGroup(DateTime(2026, 12, 13)), 'we'); // Sunday
  });

  test('ranges and differences', () {
    expect(rangeLabel('2026-12-21', '2026-12-25'), '21–25 Ara');
    expect(rangeLabel('2027-05-31', '2027-06-04'), '31 May–4 Haz');
    expect(daysBetween(DateTime(2026, 12, 7), DateTime(2027, 1, 18)), 42);
    expect(daysBetween(DateTime(2026, 12, 8), DateTime(2026, 12, 7)), -1);
    expect(ymd(mondayOf(DateTime(2026, 12, 13))), '2026-12-07');
  });
}
