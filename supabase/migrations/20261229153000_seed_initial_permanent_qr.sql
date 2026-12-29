-- ============================================================================
-- MIGRASI SEED QR PERMANEN AWAL UNTUK SELURUH PERANGKAT DESA TERDAFTAR
-- Memastikan seluruh aparatur Desa Cibinuang yang sudah terdaftar langsung
-- memiliki 1 QR Permanen Unik (`CBNSTF.<qr_uid>.<random_secret>`) saat
-- dashboard dibuka, tanpa mengubah data atau kredensial yang sudah ada.
-- ============================================================================

BEGIN;

INSERT INTO public.perangkat_qr_codes (
  user_id,
  qr_uid,
  qr_token,
  label_nama,
  label_jabatan,
  is_active,
  created_by
)
SELECT
  s.id,
  s.uid,
  'CBNSTF.' || s.uid || '.' || s.secret,
  s.full_name,
  s.jabatan,
  1,
  1
FROM (
  SELECT
    u.id,
    u.full_name,
    u.jabatan,
    'PRF-' || UPPER(SUBSTRING(REPLACE(GEN_RANDOM_UUID()::TEXT, '-', '') FROM 1 FOR 8)) AS uid,
    LOWER(REPLACE(GEN_RANDOM_UUID()::TEXT, '-', '') || SUBSTRING(REPLACE(GEN_RANDOM_UUID()::TEXT, '-', '') FROM 1 FOR 8)) AS secret
  FROM public.users u
  WHERE u.aktif = 1
    AND NOT EXISTS (
      SELECT 1 FROM public.perangkat_qr_codes q WHERE q.user_id = u.id
    )
) s;

COMMIT;
