import 'dart:io';

import 'package:connectivity_plus/connectivity_plus.dart';

/// Reports usable Internet access, not only a local network connection.
class ConnectivityService {
  ConnectivityService({
    Connectivity? connectivity,
    Future<bool> Function()? internetProbe,
  }) : _connectivity = connectivity ?? Connectivity(),
       _internetProbe = internetProbe ?? _probeInternet;

  final Connectivity _connectivity;
  final Future<bool> Function() _internetProbe;

  Future<bool> isOnline() async {
    final transports = await _connectivity.checkConnectivity();
    if (transports.isEmpty ||
        transports.every((r) => r == ConnectivityResult.none)) {
      return false;
    }
    try {
      return await _internetProbe().timeout(const Duration(seconds: 3));
    } on Object {
      return false;
    }
  }

  Stream<bool> watchOnline() async* {
    yield await isOnline();
    yield* _connectivity.onConnectivityChanged.asyncMap((transports) async {
      if (transports.isEmpty ||
          transports.every((r) => r == ConnectivityResult.none)) {
        return false;
      }
      try {
        return await _internetProbe().timeout(const Duration(seconds: 3));
      } on Object {
        return false;
      }
    }).distinct();
  }

  static Future<bool> _probeInternet() async {
    final result = await InternetAddress.lookup(
      'connectivitycheck.gstatic.com',
    );
    return result.isNotEmpty && result.first.rawAddress.isNotEmpty;
  }
}
