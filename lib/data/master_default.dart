import '../models.dart';

/// Data awal (dari Excel rancangan). Dipakai saat Data Master di Firestore masih kosong.
const defaultItems = <CheckItem>[
  CheckItem(1, 'Tersedia Tempat Sampah Organik & Anorganik', 1),
  CheckItem(2, 'Terdapat Tanaman Hias/Tumbuhan di Depan Rumah', 1),
  CheckItem(3, 'Pintu dan Jendela Tersedia dan Berfungsi Normal', 2),
  CheckItem(4, 'Kolong Rumah Bersih', 3),
  CheckItem(5, 'Dinding dan Plafon Rumah Tidak Ada yang Rusak', 2),
  CheckItem(6, 'Gantungan Pakaian Tidak Menumpuk', 1),
  CheckItem(7, 'Kamar Mandi Bersih, WC Tidak Mampet, Saluran Air Tidak Bocor', 3),
  CheckItem(8, 'Dapur Bersih, Makanan Ditutup dengan Tudung Saji', 3),
  CheckItem(9, 'Penampungan Air Tertutup, Tidak Ada Jentik Nyamuk, Sumber Air Tersedia', 3),
  CheckItem(10, 'Kondisi Dalam Rumah Tidak Banyak Debu', 2),
  CheckItem(11, 'Tidak Ada Asbak dan Aktivitas Merokok di Dalam Rumah', 3),
  CheckItem(12, 'Seluruh Parit Perumahan Tidak Ada yang Mampet', 2),
  CheckItem(13, 'Ada Pagar Safety dan Amaran pada Galian Lubang', 3),
  CheckItem(14, 'Tidak Ada Aktivitas Pembakaran Langsung di Atas Tanah', 3),
  CheckItem(15, 'Selang dan Tandon Suplai Air Tidak Ada yang Rusak', 2),
  CheckItem(16, 'Permukaan Tanah di Perumahan Tidak Ada yang Longsor', 3),
  CheckItem(17, 'Tidak Ada Limbah B3 yang Tercecer', 3),
  CheckItem(18, 'Tidak Ada Septic Tank yang Pecah/Bocor', 3),
];

const defaultEstates = <EstateMaster>[
  EstateMaster('TL1', ['1', '2', '3', 'KT1.2'], {'1': 'R.1', '2': 'R.1', '3': 'R.2', 'KT1.2': 'KT1.2'}),
  EstateMaster('DP1', ['4', '5', 'LA/JJK', '6', '7'], {'4': 'R.3', '5': 'R.3', 'LA/JJK': 'R.3', '6': 'R.4', '7': 'R.4'}),
  EstateMaster('SM1', ['12', '13', '14', 'KT1.1', 'KT1.4a'], {'12': 'R.7', '13': 'R.7', '14': 'R.8', 'KT1.1': 'KT1.1'}),
  EstateMaster('SM2', ['8', '9', '10', '11', 'KT1.3', 'KT1.4b'], {'8': 'R.5', '9': 'R.5', '10': 'R.6', '11': 'R.6', 'KT1.3': 'R.5'}),
  EstateMaster('KBB', ['KBB'], {'KBB': 'KBB'}),
  EstateMaster('PKS9', ['PKS9'], {'PKS9': 'PKS9'}),
  EstateMaster('CWS', ['CWS'], {'CWS': 'CWS'}),
];
