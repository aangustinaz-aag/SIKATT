import 'dart:typed_data';

import 'package:flutter/foundation.dart';
import 'package:geolocator/geolocator.dart';
import 'package:image/image.dart' as img;
import 'package:image_picker/image_picker.dart';

import '../models.dart';

/// Satu foto yang sudah diperkecil. [stamp] berisi koordinat + waktu (null untuk foto galeri).
class PhotoShot {
  final Uint8List bytes;
  final String? stamp;
  final double? lat;
  final double? lng;
  PhotoShot(this.bytes, {this.stamp, this.lat, this.lng});
  bool get fromGallery => stamp == null;
}

class PhotoService {
  static final _picker = ImagePicker();

  /// Ambil foto dari kamera (dengan koordinat + waktu) atau galeri (bisa beberapa).
  static Future<List<PhotoShot>> pick({required bool camera}) async {
    if (camera) {
      final x = await _picker.pickImage(source: ImageSource.camera, maxWidth: 1600, imageQuality: 85);
      if (x == null) return [];
      final pos = await _position();
      final now = DateTime.now();
      final coord = pos == null
          ? 'Koordinat tidak tersedia'
          : '${pos.latitude.toStringAsFixed(6)}, ${pos.longitude.toStringAsFixed(6)}';
      final bytes = await compute(_shrink, await x.readAsBytes());
      return [PhotoShot(bytes, stamp: '$coord · ${fmtTglJam.format(now)}', lat: pos?.latitude, lng: pos?.longitude)];
    }
    final xs = await _picker.pickMultiImage(maxWidth: 1600, imageQuality: 85);
    final out = <PhotoShot>[];
    for (final x in xs.take(6)) {
      out.add(PhotoShot(await compute(_shrink, await x.readAsBytes())));
    }
    return out;
  }

  static Future<Position?> _position() async {
    try {
      if (!await Geolocator.isLocationServiceEnabled()) return null;
      var p = await Geolocator.checkPermission();
      if (p == LocationPermission.denied) p = await Geolocator.requestPermission();
      if (p == LocationPermission.denied || p == LocationPermission.deniedForever) return null;
      return await Geolocator.getCurrentPosition(
        locationSettings: const LocationSettings(accuracy: LocationAccuracy.high, timeLimit: Duration(seconds: 15)),
      );
    } catch (_) {
      try {
        return await Geolocator.getLastKnownPosition();
      } catch (_) {
        return null;
      }
    }
  }

  /// Gabungkan beberapa foto menjadi satu kolase JPG; cap koordinat + waktu di bawah tiap foto kamera.
  static Future<Uint8List> collage(List<PhotoShot> shots) =>
      compute(_collage, shots.map((s) => [s.bytes, s.stamp]).toList());
}

Uint8List _shrink(Uint8List b) {
  final im = img.decodeImage(b);
  if (im == null) return b;
  final o = img.bakeOrientation(im);
  final r = (o.width > 1600 || o.height > 1600)
      ? (o.width >= o.height ? img.copyResize(o, width: 1600) : img.copyResize(o, height: 1600))
      : o;
  return Uint8List.fromList(img.encodeJpg(r, quality: 85));
}

img.Image _cover(img.Image src, int w, int h) {
  final scale = (w / src.width) > (h / src.height) ? w / src.width : h / src.height;
  final r = img.copyResize(src, width: (src.width * scale).ceil(), height: (src.height * scale).ceil());
  return img.copyCrop(r, x: (r.width - w) ~/ 2, y: (r.height - h) ~/ 2, width: w, height: h);
}

void _stamp(img.Image im, String text) {
  final big = im.width >= 900;
  final font = big ? img.arial24 : img.arial14;
  final barH = big ? 40 : 26;
  img.fillRect(im,
      x1: 0, y1: im.height - barH, x2: im.width, y2: im.height,
      color: img.ColorRgba8(0, 0, 0, 160));
  img.drawString(im, text, font: font, x: 10, y: im.height - barH + (big ? 8 : 6),
      color: img.ColorRgb8(255, 255, 255));
}

Uint8List _collage(List<List<Object?>> items) {
  final imgs = <img.Image>[];
  final stamps = <String?>[];
  for (final it in items) {
    final d = img.decodeImage(it[0] as Uint8List);
    if (d != null) {
      imgs.add(d);
      stamps.add(it[1] as String?);
    }
  }
  if (imgs.isEmpty) throw Exception('Foto tidak terbaca');
  if (imgs.length == 1) {
    final one = imgs.first.clone();
    if (stamps.first != null) _stamp(one, stamps.first!);
    return Uint8List.fromList(img.encodeJpg(one, quality: 80));
  }
  final n = imgs.length;
  final cols = n <= 4 ? 2 : 3;
  final rows = (n / cols).ceil();
  const cw = 800, ch = 600, gap = 6;
  final canvas = img.Image(width: cols * cw + (cols - 1) * gap, height: rows * ch + (rows - 1) * gap);
  img.fill(canvas, color: img.ColorRgb8(255, 255, 255));
  for (var i = 0; i < n; i++) {
    final cell = _cover(imgs[i], cw, ch);
    if (stamps[i] != null) _stamp(cell, stamps[i]!);
    img.compositeImage(canvas, cell, dstX: (i % cols) * (cw + gap), dstY: (i ~/ cols) * (ch + gap));
  }
  return Uint8List.fromList(img.encodeJpg(canvas, quality: 80));
}
