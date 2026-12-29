'use strict';

const { getDb } = require('./db');
const { hashPassword } = require('./auth');
const config = require('./config');

function seedDatabase(db = getDb()) {
  // 1. Users (akun perangkat & admin desa — idempotent berdasarkan username)
  const insertUser = db.prepare(`
    INSERT OR IGNORE INTO users (username, nipd, password_hash, full_name, jabatan, role)
    VALUES (?, ?, ?, ?, ?, ?)
  `);
  insertUser.run(
    'perangkat',
    '198504122010011001',
    hashPassword('123456'),
    'Asep Hendra, S.IP',
    'Sekretaris Desa Cibinuang',
    'perangkat'
  );
  insertUser.run(
    'admin',
    '197608202005011002',
    hashPassword('admin123'),
    'Drs. H. Mulyadi',
    'Kepala Desa Cibinuang',
    'admin'
  );
  insertUser.run(
    'kaur_keuangan',
    '199002142015012003',
    hashPassword('123456'),
    'Siti Rohmah, A.Md',
    'Kaur Keuangan',
    'perangkat'
  );
  insertUser.run(
    'kasi_pelayanan',
    '199207182017012004',
    hashPassword('123456'),
    'Dewi Lestari',
    'Kasi Kesejahteraan & Pelayanan',
    'perangkat'
  );

  // 2. Profil Desa
  const profilExists = db.prepare('SELECT id FROM profil_desa WHERE id = 1').get();
  if (!profilExists) {
    const statistik = [
      { key: 'penduduk', label: 'Jumlah Penduduk', value: '2.967 Jiwa', icon: 'people' },
      { key: 'luas', label: 'Luas Wilayah', value: '352,67 Ha', icon: 'landscape' },
      { key: 'kk', label: 'Jumlah Keluarga', value: '934 KK', icon: 'home' },
      { key: 'kepadatan', label: 'Kepadatan Penduduk', value: '795,44 Jiwa/Km²', icon: 'local_library' },
      { key: 'dusun', label: 'Wilayah Dusun', value: '5 Dusun', icon: 'home_work' },
      { key: 'rtrw', label: 'Kelembagaan RT/RW', value: '16 RT / 5 RW', icon: 'nature_people' },
    ];
    db.prepare(`
      INSERT INTO profil_desa (
        id, nama_desa, kecamatan, kabupaten, provinsi, email, telepon, alamat,
        sejarah, visi, misi, batas_utara, batas_selatan, batas_barat, batas_timur,
        latitude, longitude, statistik_json
      ) VALUES (?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?)
    `).run(
      1,
      'Desa Cibinuang',
      'Kecamatan Kuningan',
      'Kabupaten Kuningan',
      'Jawa Barat',
      'pemdes@cibinuang.desa.id',
      '(0232) 123456',
      'Balai Desa Cibinuang, Kec. Kuningan, Kab. Kuningan, Jawa Barat',
      'Desa Cibinuang merupakan salah satu desa yang terletak di Kecamatan Kuningan, Kabupaten Kuningan, Jawa Barat. Nama "Cibinuang" berasal dari gabungan kata "Ci" (Air) dan "Binuang" (Pohon Binuang). Desa ini memiliki sejarah panjang sebagai kawasan pemukiman agraris yang kaya akan adat budaya, keasrian alam, serta kebersamaan gotong royong warga.',
      'Terwujudnya Desa Cibinuang yang Mandiri, Sejahtera, Berbudaya, dan Unggul dalam Pelayanan Publik.',
      [
        '1. Mewujudkan tata kelola pemerintahan desa yang transparan dan akuntabel.',
        '2. Meningkatkan kualitas infrastruktur dan sarana prasarana desa.',
        '3. Memperkuat ekonomi warga berbasis potensi lokal dan UMKM Desa.',
        '4. Melestarikan nilai-nilai budaya dan kearifan lokal.',
      ].join('\n'),
      'Kelurahan Kuningan',
      'Desa Nangka',
      'Desa Windujanten',
      'Kelurahan Citangtu',
      config.office.lat,
      config.office.lng,
      JSON.stringify(statistik)
    );
  }

  // 3. Pemerintahan Desa
  const pemCount = db.prepare('SELECT COUNT(*) AS c FROM pemerintahan').get().c;
  if (pemCount === 0) {
    const insertPem = db.prepare(`
      INSERT INTO pemerintahan (nama, jabatan, level, urutan, deskripsi, kontak, aktif)
      VALUES (?, ?, ?, ?, ?, ?, 1)
    `);
    insertPem.run(
      'Drs. H. Mulyadi',
      'Kepala Desa Cibinuang',
      'top',
      1,
      'Penanggung jawab utama penyelenggaraan pemerintahan, pembangunan, dan pemberdayaan masyarakat Desa Cibinuang.',
      '(0232) 123456'
    );
    insertPem.run(
      'Asep Hendra, S.IP',
      'Sekretaris Desa',
      'mid',
      2,
      'Koordinator kesekretariatan, tata naskah dinas, perencanaan anggaran, dan administrasi pemerintahan desa.',
      'pemdes@cibinuang.desa.id'
    );
    insertPem.run(
      'Siti Rohmah, A.Md',
      'Kaur Keuangan',
      'sub',
      3,
      'Pengelola penatausahaan keuangan desa dan pelaporan APBDes secara transparan.',
      ''
    );
    insertPem.run(
      'Budi Santoso',
      'Kaur Perencanaan & Umum',
      'sub',
      4,
      'Pelaksana urusan tata usaha, arsip, inventaris aset desa, dan penyusunan rencana kerja desa.',
      ''
    );
    insertPem.run(
      'Ahmad Fauzi',
      'Kasi Pemerintahan',
      'sub',
      5,
      'Pelaksana manajemen tata praja pemerintahan, administrasi kependudukan, dan ketertiban wilayah.',
      ''
    );
    insertPem.run(
      'Dewi Lestari',
      'Kasi Kesejahteraan & Pelayanan',
      'sub',
      6,
      'Pelaksana pelayanan surat masyarakat, pemberdayaan sosial, keagamaan, dan kesejahteraan warga.',
      ''
    );
  }

  // 4. Lembaga Desa
  const lembagaCount = db.prepare('SELECT COUNT(*) AS c FROM lembaga').get().c;
  if (lembagaCount === 0) {
    const insertLembaga = db.prepare(`
      INSERT INTO lembaga (nama, pimpinan, deskripsi, pengurus_json, urutan)
      VALUES (?, ?, ?, ?, ?)
    `);
    const defaultPengurus = (pimpinan) =>
      JSON.stringify([
        { jabatan: 'Ketua / Pimpinan', nama: pimpinan },
        { jabatan: 'Sekretaris', nama: 'Tim Administrasi & Kesekretariatan' },
        { jabatan: 'Bendahara', nama: 'Pengelolaan Keuangan & Anggaran' },
        { jabatan: 'Seksi / Bidang Operasional', nama: 'Koordinasi Program Kerja Desa' },
      ]);
    insertLembaga.run(
      'PKK (Pemberdayaan Kesejahteraan Keluarga)',
      'Ibu Hj. Siti Nurhayati',
      'Gerakan kemasyarakatan yang bertujuan memberdayakan wanita untuk turut serta meningkatkan kesejahteraan keluarga.',
      defaultPengurus('Ibu Hj. Siti Nurhayati'),
      1
    );
    insertLembaga.run(
      'LINMAS (Perlindungan Masyarakat)',
      'Tim Penggerak',
      'Membantu keamanan, ketenteraman, dan ketertiban masyarakat serta penanggulangan bencana.',
      defaultPengurus('Tim Penggerak'),
      2
    );
    insertLembaga.run(
      'Karang Taruna "Pemuda Harapan"',
      'Sdr. Rizki Ramdani',
      'Organisasi kepemudaan wadah pengembangan generasi muda yang tumbuh atas dasar kesadaran dan tanggung jawab sosial.',
      defaultPengurus('Sdr. Rizki Ramdani'),
      3
    );
    insertLembaga.run(
      'BUMDES MASAGI (Badan Usaha Milik Desa)',
      'Pengurus & Pengelola Profesional',
      'Pilar kegiatan ekonomi di desa yang berfungsi sebagai lembaga sosial dan komersial.',
      defaultPengurus('Pengurus & Pengelola Profesional'),
      4
    );
  }

  // 5. Berita Desa
  const beritaCount = db.prepare('SELECT COUNT(*) AS c FROM berita').get().c;
  if (beritaCount === 0) {
    const insertBerita = db.prepare(`
      INSERT INTO berita (judul, tanggal, snippet, isi_lengkap, is_published)
      VALUES (?, ?, ?, ?, 1)
    `);
    insertBerita.run(
      'Penyaluran BLT Dana Desa Tahap III Berjalan Lancar',
      '17 Oktober 2026',
      'Pemerintah Desa Cibinuang telah menyalurkan Bantuan Langsung Tunai kepada keluarga penerima manfaat...',
      'Pemerintah Desa Cibinuang sukses menyalurkan Bantuan Langsung Tunai (BLT) Dana Desa Tahap III secara tertib dan lancar di Balai Desa. Sebanyak 120 Keluarga Penerima Manfaat (KPM) hadir menerima haknya dengan pendampingan langsung oleh Kepala Desa dan Perangkat Desa Cibinuang.'
    );
    insertBerita.run(
      'Meriah! Festival Budaya & Produk UMKM Desa Cibinuang',
      '10 Oktober 2026',
      'Pameran kreasi seni serta produk kebanggaan warga desa disambut antusias oleh ratusan pengunjung...',
      'Kegiatan Festival Budaya dan Bazar UMKM Desa Cibinuang berlangsung sangat meriah. Warga menampilkan berbagai atraksi seni lokal serta memamerkan produk olahan pangan dan kerajinan tangan khas Desa Cibinuang, Kecamatan Kuningan.'
    );
    insertBerita.run(
      'Kerjasama Pembangunan Infrastruktur',
      '02 Oktober 2026',
      'Peningkatan akses jalan tani guna mendongkrak hasil pertanian...',
      'Pemerintah Desa Cibinuang bersama warga melakukan kegiatan gotong royong perbaikan dan pengaspalan jalan tani utama. Pembangunan infrastruktur ini bertujuan untuk mempermudah mobilitas petani dan mempercepat distribusi hasil panen.'
    );
  }

  // 6. Agenda Desa
  const agendaCount = db.prepare('SELECT COUNT(*) AS c FROM agenda').get().c;
  if (agendaCount === 0) {
    db.prepare(`
      INSERT INTO agenda (judul, waktu_label, lokasi, deskripsi)
      VALUES (?, ?, ?, ?)
    `).run(
      'Kerja Bakti Massal Membersihkan Saluran Air Desa',
      'Minggu, 25 Oktober 2026 • Pukul 07.00 WIB',
      'Seluruh Dusun Desa Cibinuang',
      'Kegiatan gotong royong rutin menjelang musim hujan untuk menjaga kebersihan saluran drainase.'
    );
  }

  // 7. Jenis Surat
  const jenisCount = db.prepare('SELECT COUNT(*) AS c FROM jenis_surat').get().c;
  if (jenisCount === 0) {
    const insertJenis = db.prepare(`
      INSERT INTO jenis_surat (kode, nama, deskripsi) VALUES (?, ?, ?)
    `);
    insertJenis.run(
      'DOMISILI',
      'Surat Keterangan Domisili',
      'Pengajuan permohonan surat keterangan domisili tinggal resmi.'
    );
    insertJenis.run(
      'SKU',
      'Surat Keterangan Usaha (SKU)',
      'Pengajuan surat legalitas operasional usaha/UMKM warga.'
    );
    insertJenis.run(
      'SKTM',
      'Surat Keterangan Tidak Mampu',
      'Untuk keperluan pengajuan beasiswa, bantuan sosial, atau kesehatan.'
    );
  }

  // 8. Katalog UMKM Desa Cibinuang (Data potensi ekonomi riil binaan KWT & BUMDes Masagi)
  const umkmCount = db.prepare('SELECT COUNT(*) AS c FROM umkm').get().c;
  if (umkmCount === 0) {
    const insertUmkm = db.prepare(`
      INSERT INTO umkm (
        nama, kategori, pelaku_usaha, lokasi, deskripsi, info_unggulan, kontak_wa, foto_url, urutan, aktif
      ) VALUES (?, ?, ?, ?, ?, ?, ?, ?, ?, 1)
    `);
    insertUmkm.run(
      'Rangginang & Ketempling Gurih Cibinuang',
      'Olahan Pangan Tradisional',
      'Kelompok Wanita Tani (KWT) Fawase',
      'Kampung Cikopo, Desa Cibinuang',
      'Camilan renyah khas Kuningan berbahan beras ketan dan singkong pilihan hasil kebun warga dengan bumbu rempah alami tanpa pengawet.',
      'Kemasan 250g & 500g • Binaan KWT Desa',
      '(0232) 123456',
      'https://images.unsplash.com/photo-1599490659213-e2b9527bd087?auto=format&fit=crop&w=900&q=80',
      1
    );
    insertUmkm.run(
      'Emping Melinjo & Gemblong Ketan Asli',
      'Camilan Khas Kuningan',
      'Sentra Industri Rumahan Warga',
      'Dusun Kordon, Desa Cibinuang',
      'Emping melinjo tumbuk tradisional dan olahan gemblong bercita rasa gurih-manis yang diproduksi harian oleh perajin rumahan.',
      'Produksi Harian • Siap Kirim Luar Kota',
      '(0232) 123456',
      'https://images.unsplash.com/photo-1604908176997-125f25cc6f3d?auto=format&fit=crop&w=900&q=80',
      2
    );
    insertUmkm.run(
      'Aneka Keripik Pisang, Singkong & Bayam',
      'Olahan Hasil Pertanian',
      'UMKM Mitra BUMDes Masagi',
      'Desa Cibinuang, Kec. Kuningan',
      'Pemanfaatan panen pekarangan dan ladang petani lokal menjadi keripik sayur serta umbi renyah bernilai ekonomi keluarga.',
      'Bahan Pertanian Lokal • Kemasan Higienis',
      '(0232) 123456',
      'https://images.unsplash.com/photo-1621447504864-d8686e12698c?auto=format&fit=crop&w=900&q=80',
      3
    );
    insertUmkm.run(
      'Tahu Segar & Kuliner Golono Khas Kuningan',
      'Kuliner & Pangan Harian',
      'Pengrajin Tahu & Kuliner Lokal',
      'Blok Pasar & Pemukiman Cibinuang',
      'Olahan kedelai bertekstur lembut serta sajian golono ampas tahu berbumbu tradisional yang menjadi ikon kuliner merakyat Kuningan.',
      'Segar Setiap Pagi • Bahan Kedelai Pilihan',
      '(0232) 123456',
      'https://images.unsplash.com/photo-1546069901-ba9599a7e63c?auto=format&fit=crop&w=900&q=80',
      4
    );
    insertUmkm.run(
      'Beras Sawah & Hasil Kebun Lereng Cibinuang',
      'Komoditas Pertanian Desa',
      'Gabungan Kelompok Tani Cibinuang',
      'Lahan Sawah & Perbukitan Cibinuang',
      'Beras pulen hasil pengairan hulu sungai alami serta hasil bumi musiman yang dipasarkan langsung dari petani Desa Cibinuang.',
      'Panen Petani Lokal • Mitra BUMDes Masagi',
      '(0232) 123456',
      'https://images.unsplash.com/photo-1586201375761-83865001e31c?auto=format&fit=crop&w=900&q=80',
      5
    );
    insertUmkm.run(
      'Olahan Pempek Ikan & Cuko Rumahan',
      'Kuliner Rumahan',
      'Usaha Kuliner Ibu Rumah Tangga',
      'Kampung Cikopo, Desa Cibinuang',
      'Inovasi produk olahan ikan segar dengan kuah cuko gula aren kental dalam kemasan vakum praktis untuk pemesanan dalam dan luar daerah.',
      'Tersedia Kemasan Vakum • Pemesanan Online',
      '(0232) 123456',
      'https://images.unsplash.com/photo-1565557623262-b51c2513a641?auto=format&fit=crop&w=900&q=80',
      6
    );
  }

  // 9. Galeri Foto & Media Desa Cibinuang
  const galeriCount = db.prepare('SELECT COUNT(*) AS c FROM galeri_foto').get().c;
  if (galeriCount === 0) {
    const insGaleri = db.prepare(`
      INSERT INTO galeri_foto (judul, deskripsi, kategori, penempatan, foto_url, urutan, is_featured, aktif)
      VALUES (?, ?, ?, ?, ?, ?, ?, 1)
    `);
    insGaleri.run(
      'Bentang Alam & Pemukiman Desa Cibinuang',
      'Lanskap asri kawasan agraris Desa Cibinuang di kaki perbukitan Kabupaten Kuningan.',
      'Lingkungan desa',
      'hero',
      'https://images.unsplash.com/photo-1518548419970-58e3b4079ab2?auto=format&fit=crop&w=1600&q=80',
      1,
      1
    );
    insGaleri.run(
      'Hamparan Sawah & Irigasi Desa Cibinuang',
      'Potensi pertanian pangan warga Desa Cibinuang dengan pengairan alami yang terjaga.',
      'Potensi desa',
      'profil',
      'https://images.unsplash.com/photo-1537996194471-e657df975ab4?auto=format&fit=crop&w=1200&q=80',
      2,
      1
    );
    insGaleri.run(
      'Musyawarah & Pelayanan Masyarakat Balai Desa',
      'Dokumentasi kegiatan pelayanan publik dan kebersamaan warga bersama aparatur desa.',
      'Pelayanan masyarakat',
      'berita_utama',
      'https://images.unsplash.com/photo-1596422846543-75c6fc197f07?auto=format&fit=crop&w=1200&q=80',
      3,
      1
    );
    insGaleri.run(
      'Gotong Royong Infrastruktur Jalan Tani',
      'Partisipasi warga dan perangkat desa dalam pemeliharaan jalan usaha tani dan drainase.',
      'Infrastruktur',
      'galeri',
      'https://images.unsplash.com/photo-1542601906990-b4d3fb778b09?auto=format&fit=crop&w=1200&q=80',
      4,
      0
    );
  }

  // PENTING (Production Clean Data Policy):
  // Jangan pernah mengisi pengajuan_surat atau pengaduan masyarakat dengan NIK / nomor telepon warga fiktif
  // secara default di production! Database surat & pengaduan dimulai bersih (0 data fiktif) dan hanya diisi
  // oleh pengajuan nyata warga (kecuali SEED_SAMPLE_CITIZENS=true secara eksplisit untuk pengujian lokal).
  if (config.seedSampleCitizens) {
    const suratCount = db.prepare('SELECT COUNT(*) AS c FROM pengajuan_surat').get().c;
    if (suratCount === 0) {
      const insertSurat = db.prepare(`
        INSERT INTO pengajuan_surat (kode_surat, jenis_surat, nama_lengkap, nik, no_wa, keperluan, status, created_at)
        VALUES (?, ?, ?, ?, ?, ?, ?, ?)
      `);
      insertSurat.run(
        'SRT-2026-001',
        'Surat Keterangan Domisili',
        'Contoh Pemohon Uji',
        '3208000000000001',
        '080000000001',
        'Pengujian sistem',
        'Siap',
        '2026-10-16 09:00:00'
      );
    }
  }
}

if (require.main === module) {
  seedDatabase();
  console.log('[OK] Database berhasil diisi (seed) di:', config.dbPath);
}

module.exports = { seedDatabase };
