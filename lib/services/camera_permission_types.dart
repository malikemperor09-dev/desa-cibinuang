enum CameraAccessState {
  granted,
  denied,
  permanentlyDenied,
  cameraInUse,
  unavailable,
  insecureContext,
}

class CameraPermissionResult {
  final CameraAccessState state;
  final String message;

  const CameraPermissionResult(this.state, this.message);

  bool get isGranted => state == CameraAccessState.granted;
}
