import 'package:flutter/material.dart';

import 'network_status_banner.dart' show NetworkBannerHost;

/// Preserves child rendering during offline/degraded connectivity so users can
/// continue working with cached screens and queued offline mutations while the
/// global [NetworkBannerHost] communicates connectivity and sync state.
class NetworkAwareWidget extends StatelessWidget {
  const NetworkAwareWidget({required this.child, super.key});
  final Widget child;

  @override
  Widget build(BuildContext context) => child;
}
