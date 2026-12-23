import 'package:flutter/foundation.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:monekin/core/utils/keyboard_intents.dart';

void main() {
  tearDown(() => debugDefaultTargetPlatformOverride = null);

  test('the back keys are not mapped on Android', () {
    // The system back gesture already arrives as a pop request; mapping the
    // key too would pop two routes with a single gesture
    debugDefaultTargetPlatformOverride = TargetPlatform.android;

    expect(appShortcuts, isEmpty);
  });

  test('the back keys are mapped on Windows', () {
    debugDefaultTargetPlatformOverride = TargetPlatform.windows;

    expect(appShortcuts, hasLength(2));
    expect(appShortcuts.values, everyElement(isA<GoBackIntent>()));
  });
}
