import 'dart:async';
import 'dart:convert';
import 'dart:math' as math;
import 'dart:typed_data';
import 'dart:ui' as ui;

import 'package:dio/dio.dart' show Options, ResponseType;
import 'package:flutter/material.dart';
import 'package:get/get.dart';

import '../../../../core/constants/api_endpoints.dart';
import '../../../../core/services/dio_service.dart';
import '../../../../core/utils/haptic_utils.dart';
import '../../../../core/utils/treatment_formatter.dart';
import '../../../shared/widgets/global_widgets.dart' show dPrint;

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
          .toString()
          .trim();

  String get _displayName =>
      (widget.file['filename'] ??
              widget.file['file_name'] ??
              widget.file['study_description'] ??
              'DICOM Study')
          .toString();

  Options get _byteOptions {
    final headers = _tenantHeadersFromFile();
    return Options(
      headers: headers.isEmpty ? null : headers,
      responseType: ResponseType.bytes,
      receiveTimeout: const Duration(seconds: 90),
      validateStatus: (s) => s != null && s <= 500,
      extra: const {'suppressErrorPage': true},
    );
  }

  Options get _jsonOptions {
    final headers = _tenantHeadersFromFile();
    return Options(
      headers: headers.isEmpty ? null : headers,
      receiveTimeout: const Duration(seconds: 30),
      validateStatus: (s) => s != null && s <= 500,
      extra: const {'suppressErrorPage': true},
    );
  }

  Map<String, String> _tenantHeadersFromFile() {
    final headers = <String, String>{};
    final bizId = widget.file['business_id']?.toString().trim() ?? '';
    final hospId = widget.file['hospital_id']?.toString().trim() ?? '';
    if (bizId.isNotEmpty) headers['X-Business-ID'] = bizId;
    if (hospId.isNotEmpty) headers['X-Hospital-ID'] = hospId;
    return headers;
  }

  String? _lastHttpError;
  bool _accessDenied = false;

  Future<void> _loadDicomImage() async {
    if (_fileId.isEmpty && _directUrlFrom(widget.file) == null) {
      setState(() {
        _loading = false;
        _error = 'Invalid DICOM file reference.';
      });
      return;
    }

    _lastHttpError = null;
    _accessDenied = false;
    setState(() {
      _loading = true;
      _error = null;
    });

    // 1. Direct URL attached on metadata (if any)
    final metaDirect = _directUrlFrom(widget.file);
    if (metaDirect != null) {
      final decoded = await _fetchAndDecodePath(metaDirect);
      if (decoded != null) {
        _finishWithImage(decoded);
        return;
      }
    }

    // 2. Try standard DICOM endpoints in order, isolating errors per endpoint
    //    so a 404/error on `/image` never aborts `/download` (matches web DicomViewer.jsx).
    if (_fileId.isNotEmpty) {
      final candidatePaths = <String>[
        ApiEndpoints.downloadDicomFile.replaceAll('{id}', _fileId),
        ApiEndpoints.getDicomFileImage.replaceAll('{id}', _fileId),
        ApiEndpoints.getDicomFileThumbnail.replaceAll('{id}', _fileId),
      ];
      for (final path in candidatePaths) {
        final decoded = await _fetchAndDecodePath(path);
        if (decoded != null) {
          _finishWithImage(decoded);
          return;
        }
        if (_accessDenied) break;
      }

      // 3. Fallback: inspect /dicom/file/{id} JSON for URL or embedded base64 payload
      if (!_accessDenied) {
        try {
          final metaPath = ApiEndpoints.getDicomFileDetails.replaceAll(
            '{id}',
            _fileId,
          );
          final metaRes = await _api.get(metaPath, options: _jsonOptions);
          if (metaRes.statusCode != null && metaRes.statusCode! < 300) {
            final decoded = await _decodeDynamicPayload(metaRes.data);
            if (decoded != null) {
              _finishWithImage(decoded);
              return;
            }
          } else {
            _recordHttpError(metaPath, metaRes.statusCode, metaRes.data);
          }
        } catch (e) {
          dPrint('⚠️ DICOM metadata fetch failed: $e');
        }
      }
    }

    if (mounted) {
      setState(() {
        _loading = false;
        _error =
            _lastHttpError ??
            'Unable to decode preview image for $_displayName.';
      });
    }
  }

  void _recordHttpError(String path, int? statusCode, dynamic body) {
    var msg = '';
    try {
      dynamic decoded = body;
      if (body is Uint8List || body is List<int>) {
        final text = utf8.decode(
          body is Uint8List ? body : Uint8List.fromList(body as List<int>),
          allowMalformed: true,
        );
        if (text.trim().startsWith('{')) {
          decoded = jsonDecode(text);
        } else {
          msg = text.trim();
        }
      } else if (body is String && body.trim().startsWith('{')) {
        decoded = jsonDecode(body);
      }
      if (decoded is Map) {
        msg = ApiServices.extractErrorMessage(decoded, fallback: msg);
      }
    } catch (_) {}
    dPrint(
      '⚠️ DICOM fetch $path returned HTTP ${statusCode ?? '?'}${msg.isNotEmpty ? ': $msg' : ''}',
    );
    if (statusCode == 401 || statusCode == 403) {
      _accessDenied = true;
      _lastHttpError = msg.isNotEmpty
          ? 'Access denied ($statusCode): $msg'
          : 'Access denied (HTTP $statusCode). Patient login may not be permitted to download this DICOM file on the server.';
    } else if (_lastHttpError == null && msg.isNotEmpty) {
      _lastHttpError = 'HTTP ${statusCode ?? ''}: $msg'.trim();
    }
  }

  void _finishWithImage(Uint8List bytes) {
    if (!mounted) return;
    setState(() {
      _imageBytes = bytes;
      _loading = false;
      _error = null;
    });
  }

  String? _directUrlFrom(dynamic obj) {
    if (obj is! Map) return null;
    for (final key in [
      'image_url',
      'thumbnail_url',
      'file_url',
      'download_url',
      'url',
    ]) {
      final v = obj[key]?.toString().trim() ?? '';
      if (v.startsWith('http://') || v.startsWith('https://')) {
        return v;
      }
    }
    if (obj['data'] is Map) return _directUrlFrom(obj['data']);
    if (obj['file'] is Map) return _directUrlFrom(obj['file']);
    return null;
  }

  Future<Uint8List?> _fetchAndDecodePath(String path) async {
    try {
      final res = await _api.get(path, options: _byteOptions);
      if (res.statusCode == null || res.statusCode! >= 300) {
        _recordHttpError(path, res.statusCode, res.data);
        return null;
      }
      return await _decodeDynamicPayload(res.data);
    } catch (e) {
      dPrint('⚠️ DICOM fetch $path failed: $e');
      return null;
    }
  }

  Future<Uint8List?> _decodeDynamicPayload(dynamic payload) async {
    if (payload == null) return null;
    if (payload is Map) {
      for (final key in ['image_data', 'base64', 'image', 'data']) {
        final v = payload[key];
        if (v is String && v.trim().isNotEmpty) {
          final fromB64 = await _tryDecodeString(v);
          if (fromB64 != null) return fromB64;
        }
      }
      final url = _directUrlFrom(payload);
      if (url != null) {
        return _fetchAndDecodePath(url);
      }
      if (payload['data'] is Map) {
        return _decodeDynamicPayload(payload['data']);
      }
      return null;
    }
    if (payload is String) {
      return _tryDecodeString(payload);
    }
    final bytes = _coerceBytes(payload);
    if (bytes == null || bytes.isEmpty) return null;
    return _decodeBytesToDisplayImage(bytes);
  }

  Future<Uint8List?> _tryDecodeString(String rawText) async {
    final trimmed = rawText.trim();
    if (trimmed.isEmpty) return null;
    if (trimmed.startsWith('{') || trimmed.startsWith('[')) {
      try {
        return await _decodeDynamicPayload(jsonDecode(trimmed));
      } catch (_) {}
    }
    final b64Part = trimmed.contains('base64,')
        ? trimmed.split('base64,').last.trim()
        : trimmed;
    try {
      final bytes = base64Decode(b64Part);
      if (bytes.isNotEmpty) {
        return await _decodeBytesToDisplayImage(bytes);
      }
    } catch (_) {}
    return null;
  }

  Future<Uint8List?> _decodeBytesToDisplayImage(Uint8List raw) async {
    if (raw.length > 16 && _looksLikeImage(raw)) {
      return raw;
    }
    // Check if response bytes are JSON text wrapped inside ResponseType.bytes
    final firstByte = raw.first;
    if (firstByte == 0x7B || firstByte == 0x5B) {
      try {
        final decoded = utf8.decode(raw, allowMalformed: true);
        return await _tryDecodeString(decoded);
      } catch (_) {}
    }
    // Parse raw DICOM Part-10 binary (uncompressed pixels or encapsulated JPEG)
    final dicomPng = await _decodeDicomPart10ToPng(raw);
    if (dicomPng != null) return dicomPng;

    // Last resort: scan raw stream for an embedded JPEG frame
    return _extractEmbeddedJpeg(raw);
  }

  Uint8List? _coerceBytes(dynamic data) {
    if (data is Uint8List) return data;
    if (data is List<int>) return Uint8List.fromList(data);
    return null;
  }

  bool _looksLikeImage(Uint8List bytes) {
    if (bytes.length < 12) return false;
    // PNG
    if (bytes[0] == 0x89 &&
        bytes[1] == 0x50 &&
        bytes[2] == 0x4E &&
        bytes[3] == 0x47) {
      return true;
    }
    // JPEG
    if (bytes[0] == 0xFF && bytes[1] == 0xD8 && bytes[2] == 0xFF) {
      return true;
    }
    // WebP (RIFF....WEBP)
    if (bytes[0] == 0x52 &&
        bytes[1] == 0x49 &&
        bytes[2] == 0x46 &&
        bytes[3] == 0x46 &&
        bytes[8] == 0x57 &&
        bytes[9] == 0x45 &&
        bytes[10] == 0x42 &&
        bytes[11] == 0x50) {
      return true;
    }
    // GIF
    if (bytes[0] == 0x47 && bytes[1] == 0x49 && bytes[2] == 0x46) {
      return true;
    }
    // BMP
    if (bytes[0] == 0x42 && bytes[1] == 0x4D) {
      return true;
    }
    return false;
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

  /// Minimal Part-10 DICOM binary pixel decoder supporting uncompressed
  /// 8-bit/16-bit MONOCHROME1, MONOCHROME2, and RGB images as well as
  /// encapsulated JPEG frames.
  Future<Uint8List?> _decodeDicomPart10ToPng(Uint8List bytes) async {
    if (bytes.length < 132) return null;
    final hasMagic =
        bytes[128] == 0x44 &&
        bytes[129] == 0x49 &&
        bytes[130] == 0x43 &&
        bytes[131] == 0x4D;
    var pos = hasMagic ? 132 : 0;
    final bd = ByteData.sublistView(bytes);

    var explicitVr = true;
    var endian = Endian.little;
    var transferSyntax = '';
    var rows = 0;
    var cols = 0;
    var bitsAllocated = 8;
    var pixelRepresentation = 0; // 0 = unsigned, 1 = signed
    var samplesPerPixel = 1;
    var photometric = 'MONOCHROME2';
    double? windowCenter;
    double? windowWidth;
    var rescaleSlope = 1.0;
    var rescaleIntercept = 0.0;
    Uint8List? pixelData;

    const longVrs = {
      'OB',
      'OD',
      'OF',
      'OL',
      'OV',
      'OW',
      'SQ',
      'SV',
      'UC',
      'UN',
      'UR',
      'UT',
    };

    while (pos + 8 <= bytes.length) {
      final group = bd.getUint16(pos, endian);
      final element = bd.getUint16(pos + 2, endian);
      pos += 4;

      // Switch VR/endianness once File Meta Information (group 0x0002) ends
      if (group > 0x0002 && transferSyntax.isNotEmpty) {
        if (transferSyntax == '1.2.840.10008.1.2') {
          explicitVr = false;
          endian = Endian.little;
        } else if (transferSyntax == '1.2.840.10008.1.2.2') {
          explicitVr = true;
          endian = Endian.big;
        } else {
          explicitVr = true;
          endian = Endian.little;
        }
      }

      int vl;
      var vr = '';
      if (group == 0xFFFE) {
        vl = bd.getUint32(pos, endian);
        pos += 4;
      } else if (explicitVr || group == 0x0002) {
        if (pos + 2 > bytes.length) break;
        vr = String.fromCharCodes(bytes.sublist(pos, pos + 2));
        pos += 2;
        if (longVrs.contains(vr)) {
          if (pos + 6 > bytes.length) break;
          pos += 2; // reserved 2 bytes
          vl = bd.getUint32(pos, endian);
          pos += 4;
        } else {
          if (pos + 2 > bytes.length) break;
          vl = bd.getUint16(pos, endian);
          pos += 2;
        }
      } else {
        vl = bd.getUint32(pos, endian);
        pos += 4;
      }

      if (group == 0x7FE0 && element == 0x0010) {
        if (vl == 0xFFFFFFFF) {
          // Encapsulated pixel data (e.g. JPEG / lossless JPEG inside items)
          return _extractEmbeddedJpeg(Uint8List.sublistView(bytes, pos));
        }
        final end = math.min(bytes.length, pos + vl);
        pixelData = Uint8List.sublistView(bytes, pos, end);
        break;
      }

      if (vl == 0xFFFFFFFF) {
        // Skip undefined-length sequence container header
        continue;
      }

      if (pos + vl > bytes.length || vl < 0) break;
      final valueBytes = Uint8List.sublistView(bytes, pos, pos + vl);
      final valueBd = ByteData.sublistView(valueBytes);
      pos += vl;

      if (group == 0x0002 && element == 0x0010) {
        transferSyntax = ascii
            .decode(valueBytes, allowInvalid: true)
            .replaceAll('\x00', '')
            .trim();
      } else if (group == 0x0028) {
        if (element == 0x0002 && valueBytes.length >= 2) {
          samplesPerPixel = valueBd.getUint16(0, endian);
        } else if (element == 0x0004) {
          photometric = ascii
              .decode(valueBytes, allowInvalid: true)
              .replaceAll('\x00', '')
              .trim()
              .toUpperCase();
        } else if (element == 0x0010 && valueBytes.length >= 2) {
          rows = valueBd.getUint16(0, endian);
        } else if (element == 0x0011 && valueBytes.length >= 2) {
          cols = valueBd.getUint16(0, endian);
        } else if (element == 0x0100 && valueBytes.length >= 2) {
          bitsAllocated = valueBd.getUint16(0, endian);
        } else if (element == 0x0103 && valueBytes.length >= 2) {
          pixelRepresentation = valueBd.getUint16(0, endian);
        } else if (element == 0x1050) {
          windowCenter = _firstDicomNumber(valueBytes);
        } else if (element == 0x1051) {
          windowWidth = _firstDicomNumber(valueBytes);
        } else if (element == 0x1052) {
          rescaleIntercept = _firstDicomNumber(valueBytes) ?? 0.0;
        } else if (element == 0x1053) {
          rescaleSlope = _firstDicomNumber(valueBytes) ?? 1.0;
        }
      }
    }

    if (pixelData == null || rows <= 0 || cols <= 0) {
      return null;
    }

    final totalPixels = rows * cols;
    final rgba = Uint8List(totalPixels * 4);

    if (samplesPerPixel >= 3 && bitsAllocated == 8) {
      final available = math.min(totalPixels, pixelData.length ~/ 3);
      for (var i = 0; i < available; i++) {
        final s = i * 3;
        final d = i * 4;
        rgba[d] = pixelData[s];
        rgba[d + 1] = pixelData[s + 1];
        rgba[d + 2] = pixelData[s + 2];
        rgba[d + 3] = 255;
      }
    } else {
      final is16Bit = bitsAllocated > 8;
      final pixBd = ByteData.sublistView(pixelData);
      final count = is16Bit
          ? math.min(totalPixels, pixelData.length ~/ 2)
          : math.min(totalPixels, pixelData.length);
      final values = Float64List(count);
      var minV = double.infinity;
      var maxV = double.negativeInfinity;

      for (var i = 0; i < count; i++) {
        final rawSample = is16Bit
            ? (pixelRepresentation == 1
                  ? pixBd.getInt16(i * 2, endian).toDouble()
                  : pixBd.getUint16(i * 2, endian).toDouble())
            : pixelData[i].toDouble();
        final v = rawSample * rescaleSlope + rescaleIntercept;
        values[i] = v;
        if (v < minV) minV = v;
        if (v > maxV) maxV = v;
      }

      var low = minV;
      var high = maxV;
      if (windowWidth != null &&
          windowCenter != null &&
          windowWidth > 1 &&
          windowCenter >= minV &&
          windowCenter <= maxV) {
        low = windowCenter - windowWidth / 2.0;
        high = windowCenter + windowWidth / 2.0;
      }
      final range = high > low ? (high - low) : 1.0;
      final invertMono1 = photometric == 'MONOCHROME1';

      for (var i = 0; i < count; i++) {
        var norm = ((values[i] - low) / range).clamp(0.0, 1.0);
        if (invertMono1) norm = 1.0 - norm;
        final lum = (norm * 255.0).round().clamp(0, 255);
        final d = i * 4;
        rgba[d] = lum;
        rgba[d + 1] = lum;
        rgba[d + 2] = lum;
        rgba[d + 3] = 255;
      }
    }

    final completer = Completer<ui.Image>();
    ui.decodeImageFromPixels(
      rgba,
      cols,
      rows,
      ui.PixelFormat.rgba8888,
      completer.complete,
    );
    final image = await completer.future;
    try {
      final pngData = await image.toByteData(format: ui.ImageByteFormat.png);
      return pngData?.buffer.asUint8List();
    } finally {
      image.dispose();
    }
  }

  double? _firstDicomNumber(Uint8List bytes) {
    final raw = ascii
        .decode(bytes, allowInvalid: true)
        .replaceAll('\x00', '')
        .trim();
    if (raw.isEmpty) return null;
    final first = raw.split(r'\').first.trim();
    return double.tryParse(first);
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
    final scheme = Theme.of(context).colorScheme;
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
        surfaceTintColor: Colors.transparent,
        leading: IconButton(
          tooltip: 'Back',
          icon: Container(
            width: 36,
            height: 36,
            decoration: BoxDecoration(
              color: Colors.white.withValues(alpha: 0.1),
              borderRadius: BorderRadius.circular(11),
              border: Border.all(color: Colors.white12),
            ),
            child: const Icon(
              Icons.arrow_back_ios_new_rounded,
              size: 16,
              color: Colors.white,
            ),
          ),
          onPressed: () {
            HapticUtils.selection();
            Navigator.of(context).maybePop();
          },
        ),
        title: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              _displayName,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w700),
            ),
            Text(
              [modality, if (date.isNotEmpty) date].join(' • '),
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: const TextStyle(
                fontSize: 11.5,
                color: Colors.white60,
                fontWeight: FontWeight.w500,
              ),
            ),
          ],
        ),
        actions: [
          IconButton(
            tooltip: 'Invert Radiograph',
            icon: Container(
              width: 36,
              height: 36,
              decoration: BoxDecoration(
                color: _invertColors
                    ? scheme.primary.withValues(alpha: 0.28)
                    : Colors.white.withValues(alpha: 0.08),
                borderRadius: BorderRadius.circular(11),
                border: Border.all(
                  color: _invertColors
                      ? scheme.primary.withValues(alpha: 0.7)
                      : Colors.white12,
                ),
              ),
              child: Icon(
                _invertColors ? Icons.invert_colors : Icons.invert_colors_off,
                size: 18,
                color: _invertColors ? scheme.primary : Colors.white,
              ),
            ),
            onPressed: () {
              HapticUtils.selection();
              setState(() => _invertColors = !_invertColors);
            },
          ),
          IconButton(
            tooltip: 'Reset View',
            icon: Container(
              width: 36,
              height: 36,
              decoration: BoxDecoration(
                color: Colors.white.withValues(alpha: 0.08),
                borderRadius: BorderRadius.circular(11),
                border: Border.all(color: Colors.white12),
              ),
              child: const Icon(
                Icons.refresh_rounded,
                size: 18,
                color: Colors.white,
              ),
            ),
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
          const SizedBox(width: 4),
        ],
      ),
      body: Column(
        children: [
          Expanded(
            child: _loading
                ? Center(
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        CircularProgressIndicator(color: scheme.primary),
                        const SizedBox(height: 14),
                        const Text(
                          'Loading radiograph...',
                          style: TextStyle(
                            color: Colors.white70,
                            fontSize: 13,
                            fontWeight: FontWeight.w500,
                          ),
                        ),
                      ],
                    ),
                  )
                : _error != null || _imageBytes == null
                ? Center(
                    child: Padding(
                      padding: const EdgeInsets.all(24),
                      child: Container(
                        constraints: const BoxConstraints(maxWidth: 340),
                        padding: const EdgeInsets.all(24),
                        decoration: BoxDecoration(
                          color: const Color(0xFF0E131B),
                          borderRadius: BorderRadius.circular(20),
                          border: Border.all(color: Colors.white12),
                        ),
                        child: Column(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            Container(
                              width: 56,
                              height: 56,
                              decoration: BoxDecoration(
                                color: Colors.redAccent.withValues(alpha: 0.14),
                                borderRadius: BorderRadius.circular(16),
                              ),
                              child: const Icon(
                                Icons.broken_image_outlined,
                                color: Colors.redAccent,
                                size: 30,
                              ),
                            ),
                            const SizedBox(height: 14),
                            const Text(
                              'Radiograph Unavailable',
                              style: TextStyle(
                                color: Colors.white,
                                fontSize: 16,
                                fontWeight: FontWeight.w700,
                              ),
                            ),
                            const SizedBox(height: 6),
                            Text(
                              _error ?? 'Preview unavailable',
                              textAlign: TextAlign.center,
                              style: const TextStyle(
                                color: Colors.white70,
                                fontSize: 13,
                              ),
                            ),
                            const SizedBox(height: 18),
                            FilledButton.icon(
                              style: FilledButton.styleFrom(
                                minimumSize: const Size(150, 44),
                                shape: RoundedRectangleBorder(
                                  borderRadius: BorderRadius.circular(12),
                                ),
                              ),
                              onPressed: () {
                                HapticUtils.selection();
                                _loadDicomImage();
                              },
                              icon: const Icon(Icons.refresh_rounded, size: 18),
                              label: const Text('Retry'),
                            ),
                          ],
                        ),
                      ),
                    ),
                  )
                : Stack(
                    children: [
                      InteractiveViewer(
                        minScale: 0.5,
                        maxScale: 6,
                        child: Center(
                          child: ColorFiltered(
                            colorFilter: ColorFilter.matrix(
                              _buildColorMatrix(),
                            ),
                            child: Image.memory(
                              _imageBytes!,
                              fit: BoxFit.contain,
                              gaplessPlayback: true,
                            ),
                          ),
                        ),
                      ),
                      Positioned(
                        top: 10,
                        left: 0,
                        right: 0,
                        child: Center(
                          child: IgnorePointer(
                            child: Container(
                              padding: const EdgeInsets.symmetric(
                                horizontal: 12,
                                vertical: 5,
                              ),
                              decoration: BoxDecoration(
                                color: Colors.black.withValues(alpha: 0.65),
                                borderRadius: BorderRadius.circular(20),
                                border: Border.all(color: Colors.white12),
                              ),
                              child: const Text(
                                'Pinch to zoom • Drag to pan',
                                style: TextStyle(
                                  color: Colors.white70,
                                  fontSize: 11,
                                  fontWeight: FontWeight.w500,
                                ),
                              ),
                            ),
                          ),
                        ),
                      ),
                    ],
                  ),
          ),
          SafeArea(
            top: false,
            child: Container(
              width: double.infinity,
              padding: const EdgeInsets.fromLTRB(16, 12, 16, 14),
              decoration: const BoxDecoration(
                color: Color(0xFF0E131B),
                border: Border(top: BorderSide(color: Colors.white12)),
              ),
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
                      const SizedBox(
                        width: 68,
                        child: Text(
                          'Brightness',
                          style: TextStyle(
                            color: Colors.white70,
                            fontSize: 12,
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                      ),
                      Expanded(
                        child: Slider(
                          value: _brightness,
                          min: -0.4,
                          max: 0.4,
                          onChanged: (v) => setState(() => _brightness = v),
                        ),
                      ),
                      SizedBox(
                        width: 42,
                        child: Text(
                          '${(_brightness * 100).round()}%',
                          textAlign: TextAlign.end,
                          style: const TextStyle(
                            color: Colors.white70,
                            fontSize: 11.5,
                            fontWeight: FontWeight.w600,
                          ),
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
                      const SizedBox(
                        width: 68,
                        child: Text(
                          'Contrast',
                          style: TextStyle(
                            color: Colors.white70,
                            fontSize: 12,
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                      ),
                      Expanded(
                        child: Slider(
                          value: _contrast,
                          min: 0.5,
                          max: 2,
                          onChanged: (v) => setState(() => _contrast = v),
                        ),
                      ),
                      SizedBox(
                        width: 42,
                        child: Text(
                          '${_contrast.toStringAsFixed(1)}x',
                          textAlign: TextAlign.end,
                          style: const TextStyle(
                            color: Colors.white70,
                            fontSize: 11.5,
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 6),
                  Row(
                    children: [
                      Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 8,
                          vertical: 3,
                        ),
                        decoration: BoxDecoration(
                          color: scheme.primary.withValues(alpha: 0.2),
                          borderRadius: BorderRadius.circular(8),
                        ),
                        child: Text(
                          modality,
                          style: TextStyle(
                            color: scheme.primary,
                            fontSize: 11,
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                      ),
                      const SizedBox(width: 8),
                      Expanded(
                        child: Text(
                          [
                            if (date.isNotEmpty) 'Study: $date',
                            if (sizeLabel.isNotEmpty) sizeLabel,
                          ].join(' • '),
                          style: const TextStyle(
                            color: Colors.white60,
                            fontSize: 12,
                          ),
                        ),
                      ),
                    ],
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
