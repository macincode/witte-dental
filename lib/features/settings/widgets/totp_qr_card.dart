// ignore_for_file: use_is_even_rather_than_modulo

import 'dart:convert';
import 'dart:math' as math;
import 'dart:typed_data';

import 'package:flutter/material.dart';

/// Pure-Dart ISO/IEC 18004 QR Code widget (Byte mode, Error Correction Level M, Versions 1-12).
/// Keeps TOTP secrets 100% on-device with zero external HTTP calls.
class TotpQrCodeView extends StatelessWidget {
  const TotpQrCodeView({super.key, required this.data, this.size = 180});

  final String data;
  final double size;

  @override
  Widget build(BuildContext context) {
    final matrix = _QrEncoder.generate(data);
    if (matrix == null) {
      return Container(
        width: size,
        height: size,
        alignment: Alignment.center,
        decoration: BoxDecoration(
          color: Colors.grey.shade100,
          borderRadius: BorderRadius.circular(12),
          border: Border.all(color: Colors.grey.shade300),
        ),
        child: const Text(
          'QR unavailable',
          style: TextStyle(fontSize: 12, color: Colors.black54),
        ),
      );
    }

    return Container(
      width: size,
      height: size,
      padding: const EdgeInsets.all(10),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: Colors.grey.shade300),
      ),
      child: CustomPaint(
        painter: _QrPainter(matrix),
        size: Size.square(size - 20),
      ),
    );
  }
}

class _QrPainter extends CustomPainter {
  _QrPainter(this.modules);

  final List<List<bool>> modules;

  @override
  void paint(Canvas canvas, Size size) {
    final n = modules.length;
    if (n == 0) return;
    final cellSize = size.width / n;
    final paint = Paint()
      ..color = const Color(0xFF111827)
      ..style = PaintingStyle.fill;

    for (var r = 0; r < n; r++) {
      for (var c = 0; c < n; c++) {
        if (modules[r][c]) {
          canvas.drawRect(
            Rect.fromLTWH(
              c * cellSize,
              r * cellSize,
              cellSize + 0.15,
              cellSize + 0.15,
            ),
            paint,
          );
        }
      }
    }
  }

  @override
  bool shouldRepaint(covariant _QrPainter oldDelegate) =>
      oldDelegate.modules != modules;
}

class _QrEncoder {
  static const Map<int, List<int>> _ecMTable = {
    1: [10, 1, 16, 0, 0],
    2: [16, 1, 28, 0, 0],
    3: [26, 1, 44, 0, 0],
    4: [18, 2, 32, 0, 0],
    5: [24, 2, 43, 0, 0],
    6: [16, 4, 27, 0, 0],
    7: [18, 4, 31, 0, 0],
    8: [22, 2, 38, 2, 39],
    9: [22, 3, 36, 2, 37],
    10: [26, 4, 43, 1, 44],
    11: [30, 1, 50, 4, 51],
    12: [22, 6, 36, 2, 37],
  };

  static const Map<int, List<int>> _alignmentCenters = {
    1: [],
    2: [6, 18],
    3: [6, 22],
    4: [6, 26],
    5: [6, 30],
    6: [6, 34],
    7: [6, 22, 38],
    8: [6, 24, 42],
    9: [6, 26, 46],
    10: [6, 28, 50],
    11: [6, 30, 54],
    12: [6, 32, 58],
  };

  static final Uint8List _gfExp = Uint8List(512);
  static final Uint8List _gfLog = Uint8List(256);
  static bool _gfReady = false;

  static void _initGf() {
    if (_gfReady) return;
    var x = 1;
    for (var i = 0; i < 255; i++) {
      _gfExp[i] = x;
      _gfLog[x] = i;
      x <<= 1;
      if ((x & 0x100) != 0) x ^= 0x11d;
    }
    for (var i = 255; i < 512; i++) {
      _gfExp[i] = _gfExp[i - 255];
    }
    _gfReady = true;
  }

  static int _gfMul(int a, int b) {
    if (a == 0 || b == 0) return 0;
    return _gfExp[_gfLog[a] + _gfLog[b]];
  }

  static List<int> _rsGenPoly(int degree) {
    var poly = <int>[1];
    for (var i = 0; i < degree; i++) {
      final next = List<int>.filled(poly.length + 1, 0);
      final root = _gfExp[i];
      for (var j = 0; j < poly.length; j++) {
        next[j] ^= poly[j];
        next[j + 1] ^= _gfMul(poly[j], root);
      }
      poly = next;
    }
    return poly;
  }

  static List<int> _rsRemainder(List<int> data, int ecCount) {
    final gen = _rsGenPoly(ecCount);
    final res = List<int>.filled(ecCount, 0);
    for (final byte in data) {
      final factor = byte ^ res[0];
      for (var j = 0; j < ecCount - 1; j++) {
        res[j] = res[j + 1];
      }
      res[ecCount - 1] = 0;
      if (factor != 0) {
        for (var j = 0; j < ecCount; j++) {
          res[j] ^= _gfMul(gen[j + 1], factor);
        }
      }
    }
    return res;
  }

  static List<List<bool>>? generate(String text) {
    if (text.isEmpty) return null;
    _initGf();
    final bytes = utf8.encode(text);

    var version = -1;
    for (var v = 1; v <= 12; v++) {
      final t = _ecMTable[v]!;
      final totalData = t[1] * t[2] + t[3] * t[4];
      final headerBits = v <= 9 ? 12 : 20;
      final maxBytes = (totalData * 8 - headerBits) ~/ 8;
      if (bytes.length <= maxBytes) {
        version = v;
        break;
      }
    }
    if (version == -1) return null;

    final t = _ecMTable[version]!;
    final ecPerBlock = t[0];
    final g1B = t[1];
    final g1D = t[2];
    final g2B = t[3];
    final g2D = t[4];
    final totalDataCodewords = g1B * g1D + g2B * g2D;

    final bits = <int>[];
    void pushBits(int val, int len) {
      for (var i = len - 1; i >= 0; i--) {
        bits.add((val >> i) & 1);
      }
    }

    pushBits(0x4, 4);
    pushBits(bytes.length, version <= 9 ? 8 : 16);
    for (final b in bytes) {
      pushBits(b, 8);
    }

    final capBits = totalDataCodewords * 8;
    pushBits(0, math.min(4, capBits - bits.length));
    while (bits.length % 8 != 0) {
      bits.add(0);
    }

    final data = <int>[];
    for (var i = 0; i < bits.length; i += 8) {
      var byte = 0;
      for (var b = 0; b < 8; b++) {
        byte = (byte << 1) | bits[i + b];
      }
      data.add(byte);
    }
    const padBytes = [0xec, 0x11];
    var padIdx = 0;
    while (data.length < totalDataCodewords) {
      data.add(padBytes[padIdx % 2]);
      padIdx++;
    }

    final dataBlocks = <List<int>>[];
    final ecBlocks = <List<int>>[];
    var offset = 0;
    for (var i = 0; i < g1B; i++) {
      final blk = data.sublist(offset, offset + g1D);
      dataBlocks.add(blk);
      ecBlocks.add(_rsRemainder(blk, ecPerBlock));
      offset += g1D;
    }
    for (var i = 0; i < g2B; i++) {
      final blk = data.sublist(offset, offset + g2D);
      dataBlocks.add(blk);
      ecBlocks.add(_rsRemainder(blk, ecPerBlock));
      offset += g2D;
    }

    final interleaved = <int>[];
    final maxDataLen = math.max(g1D, g2D);
    for (var i = 0; i < maxDataLen; i++) {
      for (final blk in dataBlocks) {
        if (i < blk.length) interleaved.add(blk[i]);
      }
    }
    for (var i = 0; i < ecPerBlock; i++) {
      for (final ec in ecBlocks) {
        interleaved.add(ec[i]);
      }
    }

    final size = version * 4 + 17;
    final modules = List.generate(size, (_) => List<bool>.filled(size, false));
    final isFn = List.generate(size, (_) => List<bool>.filled(size, false));

    void setFn(int r, int c, bool dark) {
      if (r >= 0 && r < size && c >= 0 && c < size) {
        modules[r][c] = dark;
        isFn[r][c] = true;
      }
    }

    void drawFinder(int top, int left) {
      for (var dy = -1; dy <= 7; dy++) {
        for (var dx = -1; dx <= 7; dx++) {
          final r = top + dy;
          final c = left + dx;
          if (r < 0 || r >= size || c < 0 || c >= size) continue;
          final dist = math.max((dy - 3).abs(), (dx - 3).abs());
          setFn(r, c, dist != 2 && dist != 4);
        }
      }
    }

    drawFinder(0, 0);
    drawFinder(0, size - 7);
    drawFinder(size - 7, 0);

    for (var i = 8; i < size - 8; i++) {
      setFn(6, i, i.isEven);
      setFn(i, 6, i.isEven);
    }

    final centers = _alignmentCenters[version] ?? const [];
    for (final rCenter in centers) {
      for (final cCenter in centers) {
        if ((rCenter <= 8 && cCenter <= 8) ||
            (rCenter <= 8 && cCenter >= size - 8) ||
            (rCenter >= size - 8 && cCenter <= 8)) {
          continue;
        }
        for (var dy = -2; dy <= 2; dy++) {
          for (var dx = -2; dx <= 2; dx++) {
            final dist = math.max(dy.abs(), dx.abs());
            setFn(rCenter + dy, cCenter + dx, dist == 2 || dist == 0);
          }
        }
      }
    }

    for (var i = 0; i <= 8; i++) {
      if (i != 6) {
        setFn(8, i, false);
        setFn(i, 8, false);
      }
      if (i < 8) {
        setFn(8, size - 1 - i, false);
        setFn(size - 1 - i, 8, false);
      }
    }
    setFn(size - 8, 8, true);

    if (version >= 7) {
      var rem = version;
      for (var i = 0; i < 12; i++) {
        rem = (rem << 1) ^ ((rem >> 11) * 0x1f25);
      }
      final verBits = (version << 12) | rem;
      for (var i = 0; i < 18; i++) {
        final dark = ((verBits >> i) & 1) == 1;
        final a = size - 11 + (i % 3);
        final b = i ~/ 3;
        setFn(a, b, dark);
        setFn(b, a, dark);
      }
    }

    var bitIdx = 0;
    final totalBits = interleaved.length * 8;
    for (var right = size - 1; right >= 1; right -= 2) {
      if (right == 6) right = 5;
      for (var vert = 0; vert < size; vert++) {
        for (var j = 0; j < 2; j++) {
          final col = right - j;
          final upward = ((right + 1) & 2) == 0;
          final row = upward ? size - 1 - vert : vert;
          if (!isFn[row][col]) {
            var dark = false;
            if (bitIdx < totalBits) {
              dark =
                  ((interleaved[bitIdx >> 3] >> (7 - (bitIdx & 7))) & 1) == 1;
              bitIdx++;
            }
            modules[row][col] = dark;
          }
        }
      }
    }

    List<List<bool>> applyMask(int mask) {
      bool cond(int r, int c) {
        switch (mask) {
          case 0:
            return (r + c).isEven;
          case 1:
            return r.isEven;
          case 2:
            return c % 3 == 0;
          case 3:
            return (r + c) % 3 == 0;
          case 4:
            return ((r ~/ 2) + (c ~/ 3)).isEven;
          case 5:
            return ((r * c) % 2) + ((r * c) % 3) == 0;
          case 6:
            return (((r * c) % 2) + ((r * c) % 3)).isEven;
          case 7:
            return (((r + c).isEven ? 0 : 1) + ((r * c) % 3)).isEven;
          default:
            return false;
        }
      }

      final out = List.generate(size, (r) {
        return List<bool>.generate(size, (c) {
          return isFn[r][c] ? modules[r][c] : (modules[r][c] != cond(r, c));
        });
      });

      const ecLevelM = 0;
      final fmtData = (ecLevelM << 3) | mask;
      var rem = fmtData;
      for (var i = 0; i < 10; i++) {
        rem = (rem << 1) ^ ((rem >> 9) * 0x537);
      }
      final bits = ((fmtData << 10) | rem) ^ 0x5412;

      for (var i = 0; i < 6; i++) {
        out[i][8] = ((bits >> i) & 1) == 1;
      }
      out[7][8] = ((bits >> 6) & 1) == 1;
      out[8][8] = ((bits >> 7) & 1) == 1;
      out[8][7] = ((bits >> 8) & 1) == 1;
      for (var i = 9; i < 15; i++) {
        out[8][14 - i] = ((bits >> i) & 1) == 1;
      }
      for (var i = 0; i < 8; i++) {
        out[8][size - 1 - i] = ((bits >> i) & 1) == 1;
      }
      for (var i = 8; i < 15; i++) {
        out[size - 15 + i][8] = ((bits >> i) & 1) == 1;
      }
      out[size - 8][8] = true;
      return out;
    }

    int penalty(List<List<bool>> grid) {
      var score = 0;
      for (var r = 0; r < size; r++) {
        var runColor = grid[r][0];
        var runLen = 1;
        for (var c = 1; c < size; c++) {
          if (grid[r][c] == runColor) {
            runLen++;
          } else {
            if (runLen >= 5) score += 3 + (runLen - 5);
            runColor = grid[r][c];
            runLen = 1;
          }
        }
        if (runLen >= 5) score += 3 + (runLen - 5);
      }
      for (var c = 0; c < size; c++) {
        var runColor = grid[0][c];
        var runLen = 1;
        for (var r = 1; r < size; r++) {
          if (grid[r][c] == runColor) {
            runLen++;
          } else {
            if (runLen >= 5) score += 3 + (runLen - 5);
            runColor = grid[r][c];
            runLen = 1;
          }
        }
        if (runLen >= 5) score += 3 + (runLen - 5);
      }
      for (var r = 0; r < size - 1; r++) {
        for (var c = 0; c < size - 1; c++) {
          final col = grid[r][c];
          if (col == grid[r][c + 1] &&
              col == grid[r + 1][c] &&
              col == grid[r + 1][c + 1]) {
            score += 3;
          }
        }
      }
      var dark = 0;
      for (var r = 0; r < size; r++) {
        for (var c = 0; c < size; c++) {
          if (grid[r][c]) dark++;
        }
      }
      final pct = (dark * 100) / (size * size);
      return score + (((pct - 50).abs()) ~/ 5) * 10;
    }

    List<List<bool>>? best;
    var minPenalty = 1 << 30;
    for (var mask = 0; mask < 8; mask++) {
      final candidate = applyMask(mask);
      final p = penalty(candidate);
      if (p < minPenalty) {
        minPenalty = p;
        best = candidate;
      }
    }
    return best;
  }
}
