import 'dart:convert';
import 'dart:typed_data';

import 'package:archive/archive.dart';
import 'package:flutter/services.dart' show rootBundle;
import 'package:image/image.dart' as img;

/// Pembuat PowerPoint (.pptx) sederhana: teks, kotak berwarna, dan gambar
/// di atas template kosong 16:9 (assets/pptx/base.pptx).
class PptxBuilder {
  static const emu = 12700; // 1 pt
  static const slideW = 960; // pt (16:9)
  static const slideH = 540;

  final List<_Slide> _slides = [];
  final List<Uint8List> _media = [];

  PSlide addSlide() {
    final s = _Slide(this);
    _slides.add(s);
    return PSlide._(s);
  }

  int _addMedia(Uint8List b) {
    _media.add(b);
    return _media.length;
  }

  Future<Uint8List> build() async {
    final base = await rootBundle.load('assets/pptx/base.pptx');
    final src = ZipDecoder().decodeBytes(base.buffer.asUint8List());
    final out = Archive();
    String text(String name) => utf8.decode(src.findFile(name)!.content as List<int>);

    var ct = text('[Content_Types].xml');
    var pres = text('ppt/presentation.xml');
    var rels = text('ppt/_rels/presentation.xml.rels');

    final ids = StringBuffer('<p:sldIdLst>');
    final ovr = StringBuffer();
    final rel = StringBuffer();
    for (var i = 0; i < _slides.length; i++) {
      final n = i + 1;
      ids.write('<p:sldId id="${255 + n}" r:id="rIdS$n"/>');
      ovr.write('<Override PartName="/ppt/slides/slide$n.xml" '
          'ContentType="application/vnd.openxmlformats-officedocument.presentationml.slide+xml"/>');
      rel.write('<Relationship Id="rIdS$n" '
          'Type="http://schemas.openxmlformats.org/officeDocument/2006/relationships/slide" Target="slides/slide$n.xml"/>');
    }
    ids.write('</p:sldIdLst>');
    pres = pres.replaceFirst('</p:sldMasterIdLst>', '</p:sldMasterIdLst>$ids');
    rels = rels.replaceFirst('</Relationships>', '$rel</Relationships>');
    ct = ct.replaceFirst('</Types>', '$ovr</Types>');

    void put(String name, List<int> bytes) => out.addFile(ArchiveFile(name, bytes.length, bytes));
    for (final f in src.files) {
      if (!f.isFile) continue;
      if (f.name == '[Content_Types].xml' || f.name == 'ppt/presentation.xml' || f.name == 'ppt/_rels/presentation.xml.rels') {
        continue;
      }
      put(f.name, f.content as List<int>);
    }
    put('[Content_Types].xml', utf8.encode(ct));
    put('ppt/presentation.xml', utf8.encode(pres));
    put('ppt/_rels/presentation.xml.rels', utf8.encode(rels));
    for (var i = 0; i < _slides.length; i++) {
      final s = _slides[i];
      put('ppt/slides/slide${i + 1}.xml', utf8.encode(s.xml()));
      put('ppt/slides/_rels/slide${i + 1}.xml.rels', utf8.encode(s.relsXml()));
    }
    for (var i = 0; i < _media.length; i++) {
      put('ppt/media/image${i + 1}.jpeg', _media[i]);
    }
    return Uint8List.fromList(ZipEncoder().encode(out) ?? const <int>[]);
  }
}

String _esc(String s) => s
    .replaceAll('&', '&amp;')
    .replaceAll('<', '&lt;')
    .replaceAll('>', '&gt;')
    .replaceAll('"', '&quot;')
    .replaceAll(RegExp(r'[\x00-\x08\x0B\x0C\x0E-\x1F]'), '');

class _Slide {
  final PptxBuilder b;
  final List<String> shapes = [];
  final List<int> images = []; // index media (1-based)
  int _id = 2;
  _Slide(this.b);

  String xml() => '<?xml version="1.0" encoding="UTF-8" standalone="yes"?>'
      '<p:sld xmlns:a="http://schemas.openxmlformats.org/drawingml/2006/main" '
      'xmlns:r="http://schemas.openxmlformats.org/officeDocument/2006/relationships" '
      'xmlns:p="http://schemas.openxmlformats.org/presentationml/2006/main">'
      '<p:cSld><p:spTree><p:nvGrpSpPr><p:cNvPr id="1" name=""/><p:cNvGrpSpPr/><p:nvPr/></p:nvGrpSpPr>'
      '<p:grpSpPr><a:xfrm><a:off x="0" y="0"/><a:ext cx="0" cy="0"/><a:chOff x="0" y="0"/><a:chExt cx="0" cy="0"/></a:xfrm></p:grpSpPr>'
      '${shapes.join()}</p:spTree></p:cSld><p:clrMapOvr><a:masterClrMapping/></p:clrMapOvr></p:sld>';

  String relsXml() {
    final sb = StringBuffer('<?xml version="1.0" encoding="UTF-8" standalone="yes"?>'
        '<Relationships xmlns="http://schemas.openxmlformats.org/package/2006/relationships">'
        '<Relationship Id="rId1" Type="http://schemas.openxmlformats.org/officeDocument/2006/relationships/slideLayout" '
        'Target="../slideLayouts/slideLayout7.xml"/>');
    for (var i = 0; i < images.length; i++) {
      sb.write('<Relationship Id="rIdI${i + 1}" '
          'Type="http://schemas.openxmlformats.org/officeDocument/2006/relationships/image" '
          'Target="../media/image${images[i]}.jpeg"/>');
    }
    sb.write('</Relationships>');
    return sb.toString();
  }

  String xfrm(num x, num y, num w, num h) => '<a:xfrm><a:off x="${(x * PptxBuilder.emu).round()}" '
      'y="${(y * PptxBuilder.emu).round()}"/><a:ext cx="${(w * PptxBuilder.emu).round()}" '
      'cy="${(h * PptxBuilder.emu).round()}"/></a:xfrm>';
}

/// Satu baris teks dalam kotak.
class PText {
  final String text;
  final double size;
  final bool bold;
  final String color;
  const PText(this.text, {this.size = 14, this.bold = false, this.color = '1F2933'});
}

class PSlide {
  final _Slide _s;
  PSlide._(this._s);

  /// Kotak teks (koordinat dalam pt; slide 960 × 540).
  void text(num x, num y, num w, num h, List<PText> lines,
      {String? fill, String align = 'l', String anchor = 't'}) {
    final id = _s._id++;
    final paras = lines
        .map((l) => '<a:p><a:pPr algn="$align"/><a:r><a:rPr lang="id-ID" sz="${(l.size * 100).round()}"'
            '${l.bold ? ' b="1"' : ''} dirty="0"><a:solidFill><a:srgbClr val="${l.color}"/></a:solidFill>'
            '</a:rPr><a:t>${_esc(l.text)}</a:t></a:r></a:p>')
        .join();
    final f = fill == null ? '<a:noFill/>' : '<a:solidFill><a:srgbClr val="$fill"/></a:solidFill>';
    _s.shapes.add('<p:sp><p:nvSpPr><p:cNvPr id="$id" name="Teks $id"/><p:cNvSpPr txBox="1"/><p:nvPr/></p:nvSpPr>'
        '<p:spPr>${_s.xfrm(x, y, w, h)}<a:prstGeom prst="rect"><a:avLst/></a:prstGeom>$f<a:ln><a:noFill/></a:ln></p:spPr>'
        '<p:txBody><a:bodyPr wrap="square" lIns="91440" tIns="45720" rIns="91440" bIns="45720" anchor="$anchor">'
        '<a:normAutofit/></a:bodyPr><a:lstStyle/>${paras.isEmpty ? '<a:p/>' : paras}</p:txBody></p:sp>');
  }

  void rect(num x, num y, num w, num h, String fill) {
    final id = _s._id++;
    _s.shapes.add('<p:sp><p:nvSpPr><p:cNvPr id="$id" name="Kotak $id"/><p:cNvSpPr/><p:nvPr/></p:nvSpPr>'
        '<p:spPr>${_s.xfrm(x, y, w, h)}<a:prstGeom prst="rect"><a:avLst/></a:prstGeom>'
        '<a:solidFill><a:srgbClr val="$fill"/></a:solidFill><a:ln><a:noFill/></a:ln></p:spPr></p:sp>');
  }

  /// Gambar JPG dimuat pas di dalam kotak (rasio dijaga, di tengah).
  void image(Uint8List jpg, num x, num y, num w, num h) {
    var iw = 4.0, ih = 3.0;
    try {
      final info = img.JpegDecoder().startDecode(jpg);
      if (info != null && info.width > 0) {
        iw = info.width.toDouble();
        ih = info.height.toDouble();
      }
    } catch (_) {}
    final scale = (w / iw) < (h / ih) ? w / iw : h / ih;
    final dw = iw * scale, dh = ih * scale;
    final m = _s.b._addMedia(jpg);
    _s.images.add(m);
    final rid = 'rIdI${_s.images.length}';
    final id = _s._id++;
    _s.shapes.add('<p:pic><p:nvPicPr><p:cNvPr id="$id" name="Foto $id"/><p:cNvPicPr><a:picLocks noChangeAspect="1"/>'
        '</p:cNvPicPr><p:nvPr/></p:nvPicPr><p:blipFill><a:blip r:embed="$rid"/><a:stretch><a:fillRect/></a:stretch>'
        '</p:blipFill><p:spPr>${_s.xfrm(x + (w - dw) / 2, y + (h - dh) / 2, dw, dh)}'
        '<a:prstGeom prst="rect"><a:avLst/></a:prstGeom></p:spPr></p:pic>');
  }
}
