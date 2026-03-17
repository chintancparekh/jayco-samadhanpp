-- Document Feature Extension Migration
-- This file contains SQL migrations for folder management and PDF conversion tracking

-- ============================================================================
-- 1. CREATE DOCUMENT_FOLDERS TABLE (for folder hierarchy)
-- ============================================================================
CREATE TABLE IF NOT EXISTS public.document_folders (
  id UUID DEFAULT uuid_generate_v4() PRIMARY KEY,
  user_id UUID REFERENCES auth.users(id) ON DELETE CASCADE NOT NULL,
  business_profile_id UUID REFERENCES public.business_profiles(id) ON DELETE CASCADE,
  name TEXT NOT NULL,
  parent_folder_id UUID REFERENCES public.document_folders(id) ON DELETE CASCADE,
  created_at TIMESTAMPTZ DEFAULT NOW(),
  updated_at TIMESTAMPTZ DEFAULT NOW(),
  UNIQUE(user_id, name, parent_folder_id)
);

-- Index for faster queries
CREATE INDEX IF NOT EXISTS idx_document_folders_user_id ON public.document_folders(user_id);
CREATE INDEX IF NOT EXISTS idx_document_folders_parent_id ON public.document_folders(parent_folder_id);

-- ============================================================================
-- 2. ALTER BUSINESS_DOCUMENTS TABLE (add new columns for enhanced features)
-- ============================================================================
-- Add folder_id column (nullable - allows organizing documents in folders)
ALTER TABLE public.business_documents 
ADD COLUMN IF NOT EXISTS folder_id UUID REFERENCES public.document_folders(id) ON DELETE SET NULL;

-- Add source_type to track where document came from
ALTER TABLE public.business_documents 
ADD COLUMN IF NOT EXISTS source_type TEXT CHECK(source_type IN ('upload', 'camera', 'pdf_generated', 'digilocker'));

-- Add user_id for direct user linkage (alternative to business_profile_id)
ALTER TABLE public.business_documents 
ADD COLUMN IF NOT EXISTS user_id UUID REFERENCES auth.users(id) ON DELETE CASCADE;

-- Add flag for PDF-converted documents
ALTER TABLE public.business_documents 
ADD COLUMN IF NOT EXISTS is_pdf_converted BOOLEAN DEFAULT FALSE;

-- Add reference to original images if this is a generated PDF
ALTER TABLE public.business_documents 
ADD COLUMN IF NOT EXISTS source_document_ids JSONB;

-- Rename tracking
ALTER TABLE public.business_documents 
ADD COLUMN IF NOT EXISTS renamed_from TEXT;

-- Audit trail
ALTER TABLE public.business_documents 
ADD COLUMN IF NOT EXISTS updated_at TIMESTAMPTZ DEFAULT NOW();

-- ============================================================================
-- 3. CREATE PDF_CONVERSIONS TABLE (track PDF generation from images)
-- ============================================================================
CREATE TABLE IF NOT EXISTS public.pdf_conversions (
  id UUID DEFAULT uuid_generate_v4() PRIMARY KEY,
  user_id UUID REFERENCES auth.users(id) ON DELETE CASCADE NOT NULL,
  business_profile_id UUID REFERENCES public.business_profiles(id) ON DELETE CASCADE,
  source_document_ids JSONB NOT NULL, -- Array of source image document IDs
  pdf_document_id UUID REFERENCES public.business_documents(id) ON DELETE CASCADE NOT NULL,
  conversion_type TEXT DEFAULT 'images_to_pdf', -- Could be extended for other conversions
  created_at TIMESTAMPTZ DEFAULT NOW()
);

-- Index for faster queries
CREATE INDEX IF NOT EXISTS idx_pdf_conversions_user_id ON public.pdf_conversions(user_id);
CREATE INDEX IF NOT EXISTS idx_pdf_conversions_pdf_doc_id ON public.pdf_conversions(pdf_document_id);

-- ============================================================================
-- 4. ENABLE RLS FOR NEW TABLES
-- ============================================================================
ALTER TABLE public.document_folders ENABLE ROW LEVEL SECURITY;
ALTER TABLE public.pdf_conversions ENABLE ROW LEVEL SECURITY;

-- ============================================================================
-- 5. RLS POLICIES FOR document_folders
-- ============================================================================
CREATE POLICY "Users can manage their own document folders"
ON public.document_folders FOR ALL
USING (auth.uid() = user_id);

-- ============================================================================
-- 6. RLS POLICIES FOR pdf_conversions
-- ============================================================================
CREATE POLICY "Users can manage their own PDF conversions"
ON public.pdf_conversions FOR ALL
USING (auth.uid() = user_id);

-- ============================================================================
-- 7. ADD INDEXES FOR PERFORMANCE
-- ============================================================================
CREATE INDEX IF NOT EXISTS idx_business_documents_folder_id ON public.business_documents(folder_id);
CREATE INDEX IF NOT EXISTS idx_business_documents_user_id_new ON public.business_documents(user_id);
CREATE INDEX IF NOT EXISTS idx_business_documents_source_type ON public.business_documents(source_type);
CREATE INDEX IF NOT EXISTS idx_business_documents_is_pdf_converted ON public.business_documents(is_pdf_converted);

-- ============================================================================
-- 8. SAMPLE DATA (Optional - for testing)
-- ============================================================================
-- Insert a sample folder for demonstration
-- INSERT INTO public.document_folders (user_id, name, parent_folder_id)
-- VALUES (auth.uid(), 'My Documents', NULL);

-- ============================================================================
-- Notes:
-- - Before running migrations, backup your database
-- - Test in development environment first
-- - existing documents will have folder_id = NULL (not organized in folders)
-- - source_type will be NULL for existing documents (set to 'upload' as default)
-- - is_pdf_converted will be FALSE for existing documents (correct)
-- ============================================================================
