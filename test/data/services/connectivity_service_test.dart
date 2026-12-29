import 'dart:async';

import 'package:connectivity_plus/connectivity_plus.dart';
import 'package:doanmonhoc_hanzi/data/services/connectivity_service.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mocktail/mocktail.dart';

class _MockConnectivity extends Mock implements Connectivity {}

void main() {
  late _MockConnectivity connectivity;

  setUp(() => connectivity = _MockConnectivity());

  test(
    'no network transport is offline without probing the Internet',
    () async {
      when(() => connectivity.checkConnectivity())
          .thenAnswer((_) async => [ConnectivityResult.none]);
      var probed = false;
      final service = ConnectivityService(
        connectivity: connectivity,
        internetProbe: () async => probed = true,
      );

      expect(await service.isOnline(), isFalse);
      expect(probed, isFalse);
    },
  );

  test('Wi-Fi without Internet is offline', () async {
    when(() => connectivity.checkConnectivity())
        .thenAnswer((_) async => [ConnectivityResult.wifi]);
    final service = ConnectivityService(
      connectivity: connectivity,
      internetProbe: () async => false,
    );

    expect(await service.isOnline(), isFalse);
  });

  test('watchOnline checks the Internet as transport changes', () async {
    final changes = StreamController<List<ConnectivityResult>>.broadcast();
    addTearDown(changes.close);
    when(() => connectivity.checkConnectivity())
        .thenAnswer((_) async => [ConnectivityResult.none]);
    when(() => connectivity.onConnectivityChanged)
        .thenAnswer((_) => changes.stream);
    final service = ConnectivityService(
      connectivity: connectivity,
      internetProbe: () async => true,
    );
    final values = <bool>[];
    final sub = service.watchOnline().listen(values.add);
    addTearDown(sub.cancel);

    await Future<void>.delayed(Duration.zero);
    changes.add([ConnectivityResult.wifi]);
    await Future<void>.delayed(Duration.zero);
    expect(values, [false, true]);
  });
}
