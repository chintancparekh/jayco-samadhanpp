-- SUPABASE MIGRATION: Fix Missing Tables & Fields
-- Run this AFTER the initial SUPABASE_SETUP_COMMANDS.sql
-- This adds missing tables and fields for folder management and PDF conversion tracking

-- 1. Create document_folders table first (referenced by business_documents)
CREATE TABLE IF NOT EXISTS public.document_folders (
    id UUID DEFAULT uuid_generate_v4() PRIMARY KEY,
    user_id UUID NOT NULL REFERENCES auth.users(id) ON DELETE CASCADE,
    name TEXT NOT NULL,
    description TEXT,
    parent_folder_id UUID REFERENCES public.document_folders(id) ON DELETE CASCADE,
    created_at TIMESTAMPTZ DEFAULT NOW(),
    updated_at TIMESTAMPTZ DEFAULT NOW(),
    UNIQUE(user_id, parent_folder_id, name)
);



-- 2. Create pdf_conversions table for PDF generation tracking
CREATE TABLE IF NOT EXISTS public.pdf_conversions (
    id UUID DEFAULT uuid_generate_v4() PRIMARY KEY,
    user_id UUID NOT NULL REFERENCES auth.users(id) ON DELETE CASCADE,
    source_document_ids JSONB NOT NULL,
    pdf_document_id BIGINT REFERENCES public.business_documents(id) ON DELETE SET NULL,
    conversion_type TEXT NOT NULL CHECK (conversion_type IN ('images_to_pdf', 'documents_to_pdf')),
    status TEXT DEFAULT 'pending' CHECK (status IN ('pending', 'processing', 'completed', 'failed')),
    error_message TEXT,
    created_at TIMESTAMPTZ DEFAULT NOW(),
    completed_at TIMESTAMPTZ
);

-- 3. Add missing columns to business_documents table
ALTER TABLE public.business_documents 
ADD COLUMN IF NOT EXISTS folder_id UUID REFERENCES public.document_folders(id) ON DELETE SET NULL,
ADD COLUMN IF NOT EXISTS source_type TEXT DEFAULT 'upload' CHECK (source_type IN ('upload', 'camera', 'gallery', 'pdf_conversion')),
ADD COLUMN IF NOT EXISTS updated_at TIMESTAMPTZ DEFAULT NOW(),
ADD COLUMN IF NOT EXISTS is_pdf_converted BOOLEAN DEFAULT FALSE,
ADD COLUMN IF NOT EXISTS source_document_ids JSONB;

-- 4. Create indexes for better performance
CREATE INDEX IF NOT EXISTS idx_business_documents_folder_id ON public.business_documents(folder_id);
CREATE INDEX IF NOT EXISTS idx_business_documents_user_source_type ON public.business_documents(user_id, source_type);
CREATE INDEX IF NOT EXISTS idx_document_folders_user_id ON public.document_folders(user_id);
CREATE INDEX IF NOT EXISTS idx_document_folders_parent_id ON public.document_folders(parent_folder_id);
CREATE INDEX IF NOT EXISTS idx_pdf_conversions_user_id ON public.pdf_conversions(user_id);
CREATE INDEX IF NOT EXISTS idx_pdf_conversions_status ON public.pdf_conversions(status);

-- 5. Enable RLS on new tables
ALTER TABLE public.document_folders ENABLE ROW LEVEL SECURITY;
ALTER TABLE public.pdf_conversions ENABLE ROW LEVEL SECURITY;

-- 6. Create RLS Policies for document_folders
DROP POLICY IF EXISTS "Users can view their own folders" ON public.document_folders;
CREATE POLICY "Users can view their own folders"
ON public.document_folders FOR SELECT
USING (auth.uid() = user_id);

DROP POLICY IF EXISTS "Users can create their own folders" ON public.document_folders;
CREATE POLICY "Users can create their own folders"
ON public.document_folders FOR INSERT
WITH CHECK (auth.uid() = user_id);

DROP POLICY IF EXISTS "Users can update their own folders" ON public.document_folders;
CREATE POLICY "Users can update their own folders"
ON public.document_folders FOR UPDATE
USING (auth.uid() = user_id);

DROP POLICY IF EXISTS "Users can delete their own folders" ON public.document_folders;
CREATE POLICY "Users can delete their own folders"
ON public.document_folders FOR DELETE
USING (auth.uid() = user_id);

-- 7. Create RLS Policies for pdf_conversions
DROP POLICY IF EXISTS "Users can view their own PDF conversions" ON public.pdf_conversions;
CREATE POLICY "Users can view their own PDF conversions"
ON public.pdf_conversions FOR SELECT
USING (auth.uid() = user_id);

DROP POLICY IF EXISTS "Users can create PDF conversions" ON public.pdf_conversions;
CREATE POLICY "Users can create PDF conversions"
ON public.pdf_conversions FOR INSERT
WITH CHECK (auth.uid() = user_id);

DROP POLICY IF EXISTS "Users can update their own PDF conversions" ON public.pdf_conversions;
CREATE POLICY "Users can update their own PDF conversions"
ON public.pdf_conversions FOR UPDATE
USING (auth.uid() = user_id);

DROP POLICY IF EXISTS "Users can delete their own PDF conversions" ON public.pdf_conversions;
CREATE POLICY "Users can delete their own PDF conversions"
ON public.pdf_conversions FOR DELETE
USING (auth.uid() = user_id);

-- 8. Update existing RLS policy for business_documents to handle folders
DROP POLICY IF EXISTS "Users can update their own documents" ON public.business_documents;
CREATE POLICY "Users can update their own documents"
ON public.business_documents FOR UPDATE
USING (auth.uid() = user_id);

-- 9. Create function to automatically update updated_at timestamp
CREATE OR REPLACE FUNCTION update_updated_at_column()
RETURNS TRIGGER AS $$
BEGIN
    NEW.updated_at = NOW();
    RETURN NEW;
END;
$$ language 'plpgsql';

-- 10. Create triggers for updated_at
DROP TRIGGER IF EXISTS update_business_documents_updated_at ON public.business_documents;
CREATE TRIGGER update_business_documents_updated_at BEFORE UPDATE
    ON public.business_documents FOR EACH ROW
    EXECUTE FUNCTION update_updated_at_column();

DROP TRIGGER IF EXISTS update_document_folders_updated_at ON public.document_folders;
CREATE TRIGGER update_document_folders_updated_at BEFORE UPDATE
    ON public.document_folders FOR EACH ROW
    EXECUTE FUNCTION update_updated_at_column();

DROP TRIGGER IF EXISTS update_pdf_conversions_updated_at ON public.pdf_conversions;
CREATE TRIGGER update_pdf_conversions_updated_at BEFORE UPDATE
    ON public.pdf_conversions FOR EACH ROW
    EXECUTE FUNCTION update_updated_at_column();

-- 11. Verify the migration
SELECT table_name, column_name, data_type
FROM information_schema.columns
WHERE table_name IN ('business_documents', 'document_folders', 'pdf_conversions')
ORDER BY table_name, ordinal_position;
