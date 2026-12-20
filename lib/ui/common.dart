import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../models.dart';
import '../services/photo.dart';

const kTeal = Color(0xFF0F766E);
const kDark = Color(0xFF134E4A);
const kMuted = Color(0xFF52606D);
const kRed = Color(0xFFB42318);
const kOrange = Color(0xFFB54708);
const kGreen = Color(0xFF067647);

ThemeData buildTheme() {
  final scheme = ColorScheme.fromSeed(seedColor: kTeal, primary: kTeal);
  return ThemeData(
    colorScheme: scheme,
    useMaterial3: true,
    scaffoldBackgroundColor: const Color(0xFFF4F6F5),
    appBarTheme: const AppBarTheme(backgroundColor: kDark, foregroundColor: Colors.white),
    cardTheme: const CardThemeData(
      color: Colors.white,
      elevation: 0,
      margin: EdgeInsets.zero,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.all(Radius.circular(12))),
    ),
    inputDecorationTheme: const InputDecorationTheme(
      border: OutlineInputBorder(borderRadius: BorderRadius.all(Radius.circular(10))),
      isDense: true,
      filled: true,
      fillColor: Colors.white,
    ),
    filledButtonTheme: FilledButtonThemeData(
      style: FilledButton.styleFrom(
          minimumSize: const Size(64, 48),
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10))),
    ),
    outlinedButtonTheme: OutlinedButtonThemeData(
      style: OutlinedButton.styleFrom(
          minimumSize: const Size(64, 44),
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10))),
    ),
  );
}

class UpperCaseFormatter extends TextInputFormatter {
  @override
  TextEditingValue formatEditUpdate(TextEditingValue o, TextEditingValue n) =>
      n.copyWith(text: n.text.toUpperCase());
}

void showMsg(BuildContext context, String msg, {bool error = false}) {
  ScaffoldMessenger.of(context).showSnackBar(SnackBar(
    content: Text(msg),
    backgroundColor: error ? kRed : null,
  ));
}

Future<bool> confirm(BuildContext context, String title, String msg, {String ok = 'Ya'}) async {
  final r = await showDialog<bool>(
    context: context,
    builder: (c) => AlertDialog(
      title: Text(title),
      content: Text(msg),
      actions: [
        TextButton(onPressed: () => Navigator.pop(c, false), child: const Text('Batal')),
        FilledButton(onPressed: () => Navigator.pop(c, true), child: Text(ok)),
      ],
    ),
  );
  return r == true;
}

/// Jalankan aksi dengan dialog "memproses".
Future<T?> runBusy<T>(BuildContext context, String label, Future<T> Function() fn) async {
  showDialog(
    context: context,
    barrierDismissible: false,
    builder: (_) => PopScope(
      canPop: false,
      child: AlertDialog(
        content: Row(children: [
          const SizedBox(width: 24, height: 24, child: CircularProgressIndicator(strokeWidth: 3)),
          const SizedBox(width: 16),
          Expanded(child: Text(label)),
        ]),
      ),
    ),
  );
  try {
    final r = await fn();
    if (context.mounted) Navigator.of(context, rootNavigator: true).pop();
    return r;
  } catch (e) {
    if (context.mounted) {
      Navigator.of(context, rootNavigator: true).pop();
      showMsg(context, e.toString().replaceFirst('Exception: ', ''), error: true);
    }
    return null;
  }
}

class SectionCard extends StatelessWidget {
  final String? title;
  final Widget child;
  final Widget? trailing;
  const SectionCard({super.key, this.title, required this.child, this.trailing});

  @override
  Widget build(BuildContext context) => Card(
        child: Padding(
          padding: const EdgeInsets.all(14),
          child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
            if (title != null)
              Padding(
                padding: const EdgeInsets.only(bottom: 10),
                child: Row(children: [
                  Expanded(child: Text(title!, style: const TextStyle(fontSize: 15, fontWeight: FontWeight.w700))),
                  if (trailing != null) trailing!,
                ]),
              ),
            child,
          ]),
        ),
      );
}

class FieldLabel extends StatelessWidget {
  final String text;
  const FieldLabel(this.text, {super.key});
  @override
  Widget build(BuildContext context) => Padding(
        padding: const EdgeInsets.only(bottom: 6, top: 4),
        child: Text(text, style: const TextStyle(fontSize: 12, fontWeight: FontWeight.w600, color: kMuted)),
      );
}

/// Pilihan chip (satu atau banyak).
class ChipPicker extends StatelessWidget {
  final List<String> options;
  final List<String> selected;
  final bool multi;
  final ValueChanged<List<String>> onChanged;
  final String? allLabel; // tampilkan chip "Semua" (= daftar kosong)
  const ChipPicker({
    super.key,
    required this.options,
    required this.selected,
    required this.onChanged,
    this.multi = true,
    this.allLabel,
  });

  @override
  Widget build(BuildContext context) => Wrap(spacing: 6, runSpacing: 6, children: [
        if (allLabel != null)
          ChoiceChip(
            label: Text(allLabel!),
            selected: selected.isEmpty,
            onSelected: (_) => onChanged([]),
          ),
        for (final o in options)
          FilterChip(
            label: Text(o),
            selected: selected.contains(o),
            showCheckmark: multi,
            onSelected: (v) {
              if (!multi) {
                onChanged([o]);
                return;
              }
              final n = [...selected];
              v ? n.add(o) : n.remove(o);
              onChanged(options.where(n.contains).toList());
            },
          ),
      ]);
}

class StatCard extends StatelessWidget {
  final String value;
  final String label;
  final Color? color;
  const StatCard(this.value, this.label, {super.key, this.color});
  @override
  Widget build(BuildContext context) => Card(
        child: Padding(
          padding: const EdgeInsets.all(12),
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Text(value, style: TextStyle(fontSize: 24, fontWeight: FontWeight.w700, color: color ?? kTeal)),
            const SizedBox(height: 2),
            Text(label, style: const TextStyle(fontSize: 12, color: kMuted)),
          ]),
        ),
      );
}

class ScoreBadge extends StatelessWidget {
  final int score;
  const ScoreBadge(this.score, {super.key});
  @override
  Widget build(BuildContext context) => Container(
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
        decoration: BoxDecoration(color: Skor.bg(score), borderRadius: BorderRadius.circular(999)),
        child: Text('$score', style: TextStyle(fontWeight: FontWeight.w700, color: Skor.color(score))),
      );
}

class Pill extends StatelessWidget {
  final String text;
  final Color fg;
  final Color bg;
  const Pill(this.text, {super.key, required this.fg, required this.bg});
  @override
  Widget build(BuildContext context) => Container(
        padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
        decoration: BoxDecoration(color: bg, borderRadius: BorderRadius.circular(999)),
        child: Text(text, style: TextStyle(fontSize: 11, fontWeight: FontWeight.w700, color: fg)),
      );
}

Pill bobotPill(int b) => b >= 3
    ? Pill('Bobot $b', fg: kRed, bg: const Color(0xFFFEF3F2))
    : b == 2
        ? Pill('Bobot $b', fg: kOrange, bg: const Color(0xFFFFFAEB))
        : Pill('Bobot $b', fg: const Color(0xFF175CD3), bg: const Color(0xFFEFF8FF));

Pill followupPill(Followup f) {
  if (!f.isOpen) {
    return f.tepatWaktu == false
        ? Pill(f.badge, fg: kOrange, bg: const Color(0xFFFFFAEB))
        : Pill(f.badge, fg: kGreen, bg: const Color(0xFFECFDF3));
  }
  if (f.isLate) return Pill(f.badge, fg: Colors.white, bg: kRed);
  if (f.needsReminder) return Pill(f.badge, fg: kOrange, bg: const Color(0xFFFFFAEB));
  return Pill(f.badge, fg: kMuted, bg: const Color(0xFFF1F3F5));
}

String driveThumb(String id, {int size = 800}) => 'https://drive.google.com/thumbnail?id=$id&sz=w$size';

/// Foto yang tersimpan di Google Drive.
class DriveImage extends StatelessWidget {
  final String? id;
  final double? height;
  final double? width;
  final BoxFit fit;
  const DriveImage(this.id, {super.key, this.height, this.width, this.fit = BoxFit.cover});

  @override
  Widget build(BuildContext context) {
    if (id == null) {
      return Container(
        height: height,
        width: width,
        color: const Color(0xFFE4E7EB),
        child: const Icon(Icons.image_not_supported_outlined, color: kMuted),
      );
    }
    return GestureDetector(
      onTap: () => showDialog(
        context: context,
        builder: (c) => Dialog(
          insetPadding: const EdgeInsets.all(12),
          child: Stack(children: [
            InteractiveViewer(
              child: Image.network(driveThumb(id!, size: 1600),
                  webHtmlElementStrategy: kIsWeb ? WebHtmlElementStrategy.prefer : WebHtmlElementStrategy.never),
            ),
            Positioned(
              right: 4,
              top: 4,
              child: IconButton.filled(onPressed: () => Navigator.pop(c), icon: const Icon(Icons.close)),
            ),
          ]),
        ),
      ),
      child: ClipRRect(
        borderRadius: BorderRadius.circular(8),
        child: Image.network(
          driveThumb(id!),
          height: height,
          width: width,
          fit: fit,
          webHtmlElementStrategy: kIsWeb ? WebHtmlElementStrategy.prefer : WebHtmlElementStrategy.never,
          errorBuilder: (_, __, ___) => Container(
            height: height,
            width: width,
            color: const Color(0xFFE4E7EB),
            child: const Icon(Icons.broken_image_outlined, color: kMuted),
          ),
        ),
      ),
    );
  }
}

/// Deretan foto lokal + tombol Kamera/Galeri.
class PhotoPicker extends StatelessWidget {
  final List<PhotoShot> shots;
  final ValueChanged<List<PhotoShot>> onChanged;
  final bool required;
  final String? existingId;
  const PhotoPicker({super.key, required this.shots, required this.onChanged, this.required = false, this.existingId});

  Future<void> _add(BuildContext context, bool camera) async {
    try {
      final n = await PhotoService.pick(camera: camera);
      if (n.isNotEmpty) onChanged([...shots, ...n].take(6).toList());
    } catch (e) {
      showMsg(context, 'Gagal mengambil foto: $e', error: true);
    }
  }

  @override
  Widget build(BuildContext context) {
    return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
      if (shots.isEmpty && existingId != null)
        Padding(
          padding: const EdgeInsets.only(bottom: 8),
          child: DriveImage(existingId, height: 140),
        ),
      if (shots.isNotEmpty)
        SizedBox(
          height: 84,
          child: ListView.separated(
            scrollDirection: Axis.horizontal,
            itemCount: shots.length,
            separatorBuilder: (_, __) => const SizedBox(width: 6),
            itemBuilder: (_, i) => Stack(children: [
              ClipRRect(
                borderRadius: BorderRadius.circular(8),
                child: Image.memory(shots[i].bytes, width: 84, height: 84, fit: BoxFit.cover),
              ),
              Positioned(
                right: 0,
                top: 0,
                child: InkWell(
                  onTap: () => onChanged([...shots]..removeAt(i)),
                  child: Container(
                    decoration: const BoxDecoration(color: Colors.black54, shape: BoxShape.circle),
                    padding: const EdgeInsets.all(3),
                    child: const Icon(Icons.close, size: 14, color: Colors.white),
                  ),
                ),
              ),
              if (shots[i].stamp != null)
                const Positioned(left: 4, bottom: 4, child: Icon(Icons.place, size: 14, color: Colors.white)),
            ]),
          ),
        ),
      if (shots.length > 1)
        const Padding(
          padding: EdgeInsets.only(top: 4),
          child: Text('Beberapa foto otomatis digabung menjadi kolase.', style: TextStyle(fontSize: 11, color: kMuted)),
        ),
      const SizedBox(height: 8),
      Row(children: [
        Expanded(
          child: OutlinedButton.icon(
            onPressed: () => _add(context, true),
            icon: const Icon(Icons.photo_camera_outlined),
            label: const Text('Kamera'),
          ),
        ),
        const SizedBox(width: 8),
        Expanded(
          child: OutlinedButton.icon(
            onPressed: () => _add(context, false),
            icon: const Icon(Icons.photo_library_outlined),
            label: const Text('Galeri'),
          ),
        ),
      ]),
    ]);
  }
}

class EmptyState extends StatelessWidget {
  final String text;
  final IconData icon;
  const EmptyState(this.text, {super.key, this.icon = Icons.inbox_outlined});
  @override
  Widget build(BuildContext context) => Padding(
        padding: const EdgeInsets.symmetric(vertical: 32),
        child: Column(children: [
          Icon(icon, size: 40, color: kMuted),
          const SizedBox(height: 8),
          Text(text, textAlign: TextAlign.center, style: const TextStyle(color: kMuted)),
        ]),
      );
}

/// Pesan error query (mis. indeks Firestore belum dibuat).
class QueryError extends StatelessWidget {
  final Object error;
  const QueryError(this.error, {super.key});
  @override
  Widget build(BuildContext context) {
    final s = '$error';
    final idx = s.contains('index');
    return Card(
      color: const Color(0xFFFEF3F2),
      child: Padding(
        padding: const EdgeInsets.all(12),
        child: SelectableText(
          idx
              ? 'Indeks Firestore belum dibuat. Buat indeks sesuai docs/PANDUAN-SETUP.md (langkah Indeks), atau buka tautan di pesan ini:\n\n$s'
              : 'Gagal memuat data: $s',
          style: const TextStyle(color: kRed, fontSize: 12),
        ),
      ),
    );
  }
}
