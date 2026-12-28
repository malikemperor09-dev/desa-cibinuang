-- Allow application/json in cibinuang-private bucket for encrypted/private PostgreSQL logical backups
UPDATE storage.buckets
SET allowed_mime_types = ARRAY['image/jpeg', 'image/png', 'image/webp', 'image/gif', 'application/json']
WHERE id = 'cibinuang-private';
