import 'package:flutter_test/flutter_test.dart';

import 'package:abelnotes/ui/screens/default_notebook_title.dart';

void main() {
  String fmt(int n) => 'Notebook $n';

  test('the first notebook is number 1', () {
    expect(nextNumberedTitle(fmt, const []), 'Notebook 1');
  });

  test('it takes the first number that is free, ignoring case and spaces', () {
    expect(nextNumberedTitle(fmt, const ['Notebook 1', ' notebook 2 ', 'Other']), 'Notebook 3');
    expect(nextNumberedTitle(fmt, const ['Notebook 2']), 'Notebook 1');
  });
}
