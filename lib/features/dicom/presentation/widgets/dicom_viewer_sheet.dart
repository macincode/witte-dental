import 'dart:typed_data';

import 'package:dio/dio.dart' show Options, ResponseType;
import 'package:flutter/material.dart';
import 'package:get/get.dart';

import '../../../../core/constants/api_endpoints.dart';
import '../../../../core/services/dio_service.dart';
import '../../../../core/utils/haptic_utils.dart';
import '../../../../core/utils/treatment_formatter.dart';

class DicomViewerSheet {
  static Future<void> show(BuildContext context, Map<String, dynamic> file) {
    HapticUtils.light();
    return Navigator.of(context).push<void>(
      MaterialPageRoute<void>(
        fullscreenDialog: true,
        builder: (_) => _DicomViewerPage(file: file),
      ),
    );
  }
}

class _DicomViewerPage extends StatefulWidget {
  const _DicomViewerPage({required this.file});

  final Map<String, dynamic> file;

  @override
  State<_DicomViewerPage> createState() => _DicomViewerPageState();
}

class _DicomViewerPageState extends State<_DicomViewerPage> {
  final ApiServices _api = Get.find<ApiServices>();
  bool _loading = true;
  String? _error;
  Uint8List? _imageBytes;
  bool _invertColors = false;
  double _brightness = 0;
  double _contrast = 1;

  @override
  void initState() {
    super.initState();
    _loadDicomImage();
  }

  String get _fileId =>
      (widget.file['id'] ??
              widget.file['file_id'] ??
              widget.file['dicom_file_id'] ??
              '')
          .toString();

  String get _displayName =>
      (widget.file['filename'] ??
              widget.file['file_name'] ??
              widget.file['study_description'] ??
              'DICOM Study')
          .toString();

  Future<void> _loadDicomImage() async {
    if (_fileId.isEmpty) {
      setState(() {
        _loading = false;
        _error = 'Invalid DICOM file reference.';
      });
      return;
    }

    setState(() {
      _loading = true;
      _error = null;
    });

    try {
      final imgPath = ApiEndpoints.getDicomFileImage.replaceAll(
        '{id}',
        _fileId,
      );
      final res = await _api.get(
        imgPath,
        options: Options(
          responseType: ResponseType.bytes,
          validateStatus: (s) => s != null && s <= 500,
          extra: const {'suppressErrorPage': true},
        ),
      );

      final bytes = _coerceBytes(res.data);
      if (res.statusCode != null &&
          res.statusCode! < 300 &&
          bytes != null &&
          bytes.length > 64 &&
          _looksLikeImage(bytes)) {
        if (mounted) {
          setState(() {
            _imageBytes = bytes;
            _loading = false;
          });
        }
        return;
      }

      // Fallback: fetch raw DICOM stream and extract embedded JPEG frame if present
      final dlPath = ApiEndpoints.downloadDicomFile.replaceAll('{id}', _fileId);
      final dlRes = await _api.get(
        dlPath,
        options: Options(
          responseType: ResponseType.bytes,
          validateStatus: (s) => s != null && s <= 500,
          extra: const {'suppressErrorPage': true},
        ),
      );
      final rawBytes = _coerceBytes(dlRes.data);
      if (rawBytes != null) {
        final embedded = _extractEmbeddedJpeg(rawBytes);
        if (embedded != null && mounted) {
          setState(() {
            _imageBytes = embedded;
            _loading = false;
          });
          return;
        }
      }

      if (mounted) {
        setState(() {
          _loading = false;
          _error = 'Unable to decode preview image for $_displayName.';
        });
      }
    } catch (e) {
      if (mounted) {
        setState(() {
          _loading = false;
          _error = 'Failed to load DICOM image: $e';
        });
      }
    }
  }

  Uint8List? _coerceBytes(dynamic data) {
    if (data is Uint8List) return data;
    if (data is List<int>) return Uint8List.fromList(data);
    return null;
  }

  bool _looksLikeImage(Uint8List bytes) {
    if (bytes.length < 4) return false;
    // PNG signature or JPEG SOI
    final isPng =
        bytes[0] == 0x89 &&
        bytes[1] == 0x50 &&
        bytes[2] == 0x4E &&
        bytes[3] == 0x47;
    final isJpeg = bytes[0] == 0xFF && bytes[1] == 0xD8;
    return isPng || isJpeg;
  }

  Uint8List? _extractEmbeddedJpeg(Uint8List raw) {
    for (var i = 0; i < raw.length - 3; i++) {
      if (raw[i] == 0xFF && raw[i + 1] == 0xD8 && raw[i + 2] == 0xFF) {
        for (var j = raw.length - 2; j > i + 3; j--) {
          if (raw[j] == 0xFF && raw[j + 1] == 0xD9) {
            return Uint8List.sublistView(raw, i, j + 2);
          }
        }
        return Uint8List.sublistView(raw, i);
      }
    }
    return null;
  }

  List<double> _buildColorMatrix() {
    final scale = (_invertColors ? -1.0 : 1.0) * _contrast;
    final offset = 127.5 * (1 - scale) + (_brightness * 255.0);
    return <double>[
      scale,
      0,
      0,
      0,
      offset,
      0,
      scale,
      0,
      0,
      offset,
      0,
      0,
      scale,
      0,
      offset,
      0,
      0,
      0,
      1,
      0,
    ];
  }

  @override
  Widget build(BuildContext context) {
    final modality = (widget.file['modality'] ?? 'OT').toString();
    final date = formatAppointmentDate(
      widget.file['study_date'] ?? widget.file['created_at'],
    );
    final sizeBytes = int.tryParse('${widget.file['file_size'] ?? 0}') ?? 0;
    final sizeLabel = sizeBytes > 0
        ? '${(sizeBytes / (1024 * 1024)).toStringAsFixed(2)} MB'
        : '';

    return Scaffold(
      backgroundColor: Colors.black,
      appBar: AppBar(
        backgroundColor: Colors.black,
        foregroundColor: Colors.white,
        title: Text(_displayName, maxLines: 1, overflow: TextOverflow.ellipsis),
        actions: [
          IconButton(
            tooltip: 'Invert Radiograph',
            icon: Icon(
              _invertColors ? Icons.invert_colors : Icons.invert_colors_off,
            ),
            onPressed: () {
              HapticUtils.selection();
              setState(() => _invertColors = !_invertColors);
            },
          ),
          IconButton(
            tooltip: 'Reset View',
            icon: const Icon(Icons.refresh_rounded),
            onPressed: () {
              HapticUtils.selection();
              setState(() {
                _invertColors = false;
                _brightness = 0;
                _contrast = 1;
              });
              _loadDicomImage();
            },
          ),
        ],
      ),
      body: Column(
        children: [
          Expanded(
            child: _loading
                ? const Center(
                    child: CircularProgressIndicator(color: Colors.white),
                  )
                : _error != null || _imageBytes == null
                ? Center(
                    child: Padding(
                      padding: const EdgeInsets.all(24),
                      child: Column(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          const Icon(
                            Icons.broken_image_outlined,
                            color: Colors.white54,
                            size: 56,
                          ),
                          const SizedBox(height: 12),
                          Text(
                            _error ?? 'Preview unavailable',
                            textAlign: TextAlign.center,
                            style: const TextStyle(color: Colors.white70),
                          ),
                          const SizedBox(height: 16),
                          FilledButton.icon(
                            onPressed: _loadDicomImage,
                            icon: const Icon(Icons.refresh_rounded),
                            label: const Text('Retry'),
                          ),
                        ],
                      ),
                    ),
                  )
                : InteractiveViewer(
                    minScale: 0.5,
                    maxScale: 6,
                    child: Center(
                      child: ColorFiltered(
                        colorFilter: ColorFilter.matrix(_buildColorMatrix()),
                        child: Image.memory(
                          _imageBytes!,
                          fit: BoxFit.contain,
                          gaplessPlayback: true,
                        ),
                      ),
                    ),
                  ),
          ),
          SafeArea(
            top: false,
            child: Container(
              width: double.infinity,
              padding: const EdgeInsets.fromLTRB(16, 10, 16, 12),
              color: const Color(0xFF111827),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                mainAxisSize: MainAxisSize.min,
                children: [
                  Row(
                    children: [
                      const Icon(
                        Icons.brightness_6_rounded,
                        color: Colors.white70,
                        size: 18,
                      ),
                      const SizedBox(width: 8),
                      const Text(
                        'Brightness',
                        style: TextStyle(color: Colors.white70, fontSize: 12),
                      ),
                      Expanded(
                        child: Slider(
                          value: _brightness,
                          min: -0.4,
                          max: 0.4,
                          onChanged: (v) => setState(() => _brightness = v),
                        ),
                      ),
                    ],
                  ),
                  Row(
                    children: [
                      const Icon(
                        Icons.tonality_rounded,
                        color: Colors.white70,
                        size: 18,
                      ),
                      const SizedBox(width: 8),
                      const Text(
                        'Contrast',
                        style: TextStyle(color: Colors.white70, fontSize: 12),
                      ),
                      Expanded(
                        child: Slider(
                          value: _contrast,
                          min: 0.5,
                          max: 2.0,
                          onChanged: (v) => setState(() => _contrast = v),
                        ),
                      ),
                    ],
                  ),
                  Text(
                    [
                      'Modality: $modality',
                      if (date.isNotEmpty) 'Study: $date',
                      if (sizeLabel.isNotEmpty) sizeLabel,
                    ].join(' • '),
                    style: const TextStyle(color: Colors.white60, fontSize: 12),
                  ),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }
}
