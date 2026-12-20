/**
 * SIKATT - Google Apps Script
 * Fungsi: simpan foto ke Google Drive, ambil foto, dan backup data ke Spreadsheet.
 *
 * Script Properties yang wajib diisi (Project Settings > Script Properties):
 *   FIREBASE_API_KEY  : Web API Key project Firebase
 *   FIREBASE_PROJECT  : Project ID Firebase
 *   FOLDER_ID         : ID folder Google Drive untuk foto
 *   SHEET_ID          : ID Spreadsheet backup
 *
 * Deploy: Deploy > New deployment > Web app > Execute as: Me > Who has access: Anyone.
 */

function doPost(e) {
  try {
    var body = JSON.parse(e.postData.contents);
    var user = verifyUser_(body.idToken);
    var result;
    switch (body.action) {
      case 'upload': result = upload_(body, user); break;
      case 'image': result = image_(body); break;
      case 'backup':
        if (user.role !== 'admin') throw new Error('Hanya Admin yang boleh backup.');
        result = backup_(body);
        break;
      default: throw new Error('Aksi tidak dikenal: ' + body.action);
    }
    result.ok = true;
    return json_(result);
  } catch (err) {
    return json_({ ok: false, error: String(err && err.message || err) });
  }
}

function doGet() {
  return json_({ ok: true, app: 'SIKATT', time: new Date().toISOString() });
}

function json_(o) {
  return ContentService.createTextOutput(JSON.stringify(o)).setMimeType(ContentService.MimeType.JSON);
}

function prop_(k) {
  var v = PropertiesService.getScriptProperties().getProperty(k);
  if (!v) throw new Error('Script Property ' + k + ' belum diisi.');
  return v;
}

/** Verifikasi token login Firebase dan baca profil user (role, aktif) dari Firestore. */
function verifyUser_(idToken) {
  if (!idToken) throw new Error('Belum login.');
  var cache = CacheService.getScriptCache();
  var key = 'u_' + Utilities.base64EncodeWebSafe(
      Utilities.computeDigest(Utilities.DigestAlgorithm.SHA_256, idToken)).slice(0, 40);
  var hit = cache.get(key);
  if (hit) return JSON.parse(hit);

  var r = UrlFetchApp.fetch('https://identitytoolkit.googleapis.com/v1/accounts:lookup?key=' + prop_('FIREBASE_API_KEY'), {
    method: 'post', contentType: 'application/json', payload: JSON.stringify({ idToken: idToken }), muteHttpExceptions: true
  });
  if (r.getResponseCode() !== 200) throw new Error('Sesi login tidak valid. Silakan login ulang.');
  var uid = JSON.parse(r.getContentText()).users[0].localId;

  var d = UrlFetchApp.fetch('https://firestore.googleapis.com/v1/projects/' + prop_('FIREBASE_PROJECT') +
      '/databases/(default)/documents/users/' + uid, {
    headers: { Authorization: 'Bearer ' + idToken }, muteHttpExceptions: true
  });
  if (d.getResponseCode() !== 200) throw new Error('Profil user tidak ditemukan.');
  var f = JSON.parse(d.getContentText()).fields || {};
  var user = {
    uid: uid,
    role: f.role ? f.role.stringValue : 'viewer',
    aktif: f.aktif ? f.aktif.booleanValue !== false : true
  };
  if (!user.aktif) throw new Error('Akun dinonaktifkan.');
  cache.put(key, JSON.stringify(user), 300);
  return user;
}

function folderByPath_(path) {
  var folder = DriveApp.getFolderById(prop_('FOLDER_ID'));
  String(path || '').split('/').filter(function (p) { return p; }).forEach(function (name) {
    var it = folder.getFoldersByName(name);
    folder = it.hasNext() ? it.next() : folder.createFolder(name);
  });
  return folder;
}

function upload_(b, user) {
  if (user.role === 'viewer') throw new Error('Viewer tidak boleh mengunggah foto.');
  var lock = LockService.getScriptLock();
  lock.waitLock(20000);
  var folder;
  try { folder = folderByPath_(b.folder); } finally { lock.releaseLock(); }
  var name = String(b.name || ('foto_' + Date.now() + '.jpg'));
  var old = folder.getFilesByName(name);
  while (old.hasNext()) old.next().setTrashed(true);
  var blob = Utilities.newBlob(Utilities.base64Decode(b.data), b.mime || 'image/jpeg', name);
  var file = folder.createFile(blob);
  file.setSharing(DriveApp.Access.ANYONE_WITH_LINK, DriveApp.Permission.VIEW);
  return { id: file.getId(), url: 'https://drive.google.com/file/d/' + file.getId() + '/view' };
}

function image_(b) {
  var file = DriveApp.getFileById(b.id);
  return { data: Utilities.base64Encode(file.getBlob().getBytes()), mime: file.getMimeType() };
}

/** Upsert baris per sheet berdasarkan kolom pertama (ID). */
function backup_(b) {
  var ss = SpreadsheetApp.openById(prop_('SHEET_ID'));
  var lock = LockService.getScriptLock();
  lock.waitLock(30000);
  try {
    Object.keys(b.sheets || {}).forEach(function (name) {
      var s = b.sheets[name];
      var headers = s.headers;
      var rows = s.rows || [];
      var sh = ss.getSheetByName(name) || ss.insertSheet(name);
      var width = Math.max(headers.length, sh.getLastColumn());
      sh.getRange(1, 1, 1, headers.length).setValues([headers]).setFontWeight('bold')
        .setBackground('#134E4A').setFontColor('#FFFFFF');
      sh.setFrozenRows(1);
      if (!rows.length) return;
      var last = sh.getLastRow();
      var index = {};
      if (last > 1) {
        var ids = sh.getRange(2, 1, last - 1, 1).getValues();
        for (var i = 0; i < ids.length; i++) index[String(ids[i][0])] = i + 2;
      }
      var appends = [];
      rows.forEach(function (r) {
        var row = headers.map(function (_, k) { return r[k] === null || r[k] === undefined ? '' : r[k]; });
        var at = index[String(row[0])];
        if (at) sh.getRange(at, 1, 1, row.length).setValues([row]);
        else appends.push(row);
      });
      if (appends.length) {
        sh.getRange(sh.getLastRow() + 1, 1, appends.length, headers.length).setValues(appends);
      }
    });
    var log = ss.getSheetByName('Log Backup') || ss.insertSheet('Log Backup');
    log.appendRow([new Date(), Object.keys(b.sheets || {}).join(', ')]);
  } finally {
    lock.releaseLock();
  }
  return { url: ss.getUrl() };
}

/** Jalankan sekali dari editor untuk memberi izin akses Drive, Spreadsheet, dan UrlFetch. */
function setupIzin() {
  DriveApp.getFolderById(prop_('FOLDER_ID')).getName();
  SpreadsheetApp.openById(prop_('SHEET_ID')).getName();
  UrlFetchApp.fetch('https://www.google.com', { muteHttpExceptions: true });
  Logger.log('Izin OK');
}
