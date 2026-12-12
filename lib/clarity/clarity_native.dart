import 'package:clarity_flutter/clarity_flutter.dart';
import 'package:flutter/widgets.dart';

void runWithClarity({
  required Widget app,
  required String projectId,
  required bool debug,
}) {
  runApp(
    ClarityWidget(
      app: app,
      clarityConfig: ClarityConfig(
        projectId: projectId,
        logLevel: debug ? LogLevel.Verbose : LogLevel.None,
      ),
    ),
  );
}
