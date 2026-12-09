import 'dart:typed_data';

import 'package:camera/camera.dart';
import 'package:flutter/material.dart';

abstract interface class KioskCameraService {
  Future<void> initialize();

  Widget buildPreview();

  Future<Uint8List> captureJpeg();

  Future<void> dispose();
}

class DeviceKioskCameraService implements KioskCameraService {
  CameraController? _controller;

  @override
  Future<void> initialize() async {
    final cameras = await availableCameras();
    if (cameras.isEmpty) {
      throw StateError('No camera is available on this device.');
    }
    final camera = cameras.firstWhere(
      (candidate) => candidate.lensDirection == CameraLensDirection.front,
      orElse: () => cameras.first,
    );
    final controller = CameraController(
      camera,
      ResolutionPreset.medium,
      enableAudio: false,
    );
    _controller = controller;
    await controller.initialize();
  }

  @override
  Widget buildPreview() {
    final controller = _controller;
    if (controller == null || !controller.value.isInitialized) {
      return const SizedBox.shrink();
    }
    return CameraPreview(controller);
  }

  @override
  Future<Uint8List> captureJpeg() async {
    final controller = _controller;
    if (controller == null || !controller.value.isInitialized) {
      throw StateError('The camera has not been initialized.');
    }
    final image = await controller.takePicture();
    return image.readAsBytes();
  }

  @override
  Future<void> dispose() async {
    final controller = _controller;
    _controller = null;
    if (controller != null) await controller.dispose();
  }
}
