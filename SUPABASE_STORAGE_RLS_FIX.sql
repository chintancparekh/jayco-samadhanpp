-- SUPABASE STORAGE RLS POLICIES FIX
-- This enables users to upload and manage their own files

-- 1. First, check if the storage bucket exists and create it if needed
INSERT INTO storage.buckets (id, name, public)
VALUES ('documents', 'documents', false)
ON CONFLICT (id) DO NOTHING;

-- 2. Drop existing policies (if any) to start fresh
DROP POLICY IF EXISTS "Users can upload documents" ON storage.objects;
DROP POLICY IF EXISTS "Users can read own documents" ON storage.objects;
DROP POLICY IF EXISTS "Users can delete own documents" ON storage.objects;
DROP POLICY IF EXISTS "Users can update own documents" ON storage.objects;

-- 3. Enable RLS on storage.objects (if not already enabled)
ALTER TABLE storage.objects ENABLE ROW LEVEL SECURITY;

-- 4. Create new RLS policies for storage.objects

-- Allow users to upload files to their own folder (documents/userid/...)
CREATE POLICY "Users can upload documents"
ON storage.objects FOR INSERT
WITH CHECK (
  bucket_id = 'documents' AND
  (storage.foldername(name))[1] = auth.uid()::text
);

-- Allow users to read their own files
CREATE POLICY "Users can read own documents"
ON storage.objects FOR SELECT
USING (
  bucket_id = 'documents' AND
  (storage.foldername(name))[1] = auth.uid()::text
);

-- Allow users to delete their own files
CREATE POLICY "Users can delete own documents"
ON storage.objects FOR DELETE
USING (
  bucket_id = 'documents' AND
  (storage.foldername(name))[1] = auth.uid()::text
);

-- Allow users to update their own files (e.g., metadata)
CREATE POLICY "Users can update own documents"
ON storage.objects FOR UPDATE
WITH CHECK (
  bucket_id = 'documents' AND
  (storage.foldername(name))[1] = auth.uid()::text
);

-- 5. Create bucket policy to allow authentication
CREATE POLICY "Bucket access" ON storage.buckets
FOR SELECT USING (id = 'documents');

-- Verify policies created
SELECT * FROM storage.buckets WHERE id = 'documents';
SELECT * FROM pg_policies WHERE tablename = 'objects' AND schemaname = 'storage';
