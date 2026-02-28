-- SUPABASE SQL SETUP COMMANDS
-- Copy and paste these commands into your Supabase SQL Editor

-- 1. First, let's check if the table exists and see its structure
SELECT table_name, column_name, data_type, is_nullable
FROM information_schema.columns 
WHERE table_name = 'business_profiles'
ORDER BY ordinal_position;

-- 2. If the table doesn't exist or has wrong structure, create it:
CREATE TABLE IF NOT EXISTS public.business_profiles (
    id UUID DEFAULT uuid_generate_v4() PRIMARY KEY,
    user_id UUID REFERENCES auth.users(id) ON DELETE CASCADE,
    company_name TEXT NOT NULL,
    contact_person TEXT NOT NULL,
    contact_number TEXT,
    gst_number TEXT,
    business_address TEXT,
    business_type TEXT,
    website_url TEXT,
    description TEXT,
    created_at TIMESTAMPTZ DEFAULT NOW(),
    updated_at TIMESTAMPTZ DEFAULT NOW()
);

-- 3. Create business_documents table for document uploads
CREATE TABLE IF NOT EXISTS public.business_documents (
    id SERIAL PRIMARY KEY,
    user_id UUID REFERENCES auth.users(id) ON DELETE CASCADE,
    file_name TEXT NOT NULL,
    document_type TEXT NOT NULL,
    storage_path TEXT NOT NULL,
    file_size BIGINT,
    uploaded_at TIMESTAMPTZ DEFAULT NOW()
);

-- 4. Create support_tickets table for support system
CREATE TABLE IF NOT EXISTS public.support_tickets (
    id SERIAL PRIMARY KEY,
    user_id UUID REFERENCES auth.users(id) ON DELETE SET NULL,
    email TEXT NOT NULL,
    issue TEXT NOT NULL,
    status TEXT DEFAULT 'open' CHECK (status IN ('open', 'in_progress', 'resolved', 'closed')),
    created_at TIMESTAMPTZ DEFAULT NOW(),
    updated_at TIMESTAMPTZ DEFAULT NOW()
);

-- 5. Create storage bucket for documents
INSERT INTO storage.buckets (id, name, public)
VALUES ('documents', 'documents', false)
ON CONFLICT (id) DO NOTHING;

-- 6. Enable Row Level Security (RLS)
ALTER TABLE public.business_profiles ENABLE ROW LEVEL SECURITY;
ALTER TABLE public.business_documents ENABLE ROW LEVEL SECURITY;
ALTER TABLE public.support_tickets ENABLE ROW LEVEL SECURITY;

-- 7. Create RLS Policies for business_profiles
CREATE POLICY IF NOT EXISTS "Users can view their own business profile" 
ON public.business_profiles FOR SELECT 
USING (auth.uid() = user_id);

CREATE POLICY IF NOT EXISTS "Users can insert their own business profile" 
ON public.business_profiles FOR INSERT 
WITH CHECK (auth.uid() = user_id);

CREATE POLICY IF NOT EXISTS "Users can update their own business profile" 
ON public.business_profiles FOR UPDATE 
USING (auth.uid() = user_id);

CREATE POLICY IF NOT EXISTS "Users can delete their own business profile" 
ON public.business_profiles FOR DELETE 
USING (auth.uid() = user_id);

-- 8. Create RLS Policies for business_documents
CREATE POLICY IF NOT EXISTS "Users can view their own documents" 
ON public.business_documents FOR SELECT 
USING (auth.uid() = user_id);

CREATE POLICY IF NOT EXISTS "Users can insert their own documents" 
ON public.business_documents FOR INSERT 
WITH CHECK (auth.uid() = user_id);

CREATE POLICY IF NOT EXISTS "Users can delete their own documents" 
ON public.business_documents FOR DELETE 
USING (auth.uid() = user_id);

-- 9. Create RLS Policies for support_tickets
CREATE POLICY IF NOT EXISTS "Users can view their own support tickets" 
ON public.support_tickets FOR SELECT 
USING (auth.uid() = user_id OR user_id IS NULL);

CREATE POLICY IF NOT EXISTS "Users can insert their own support tickets" 
ON public.support_tickets FOR INSERT 
WITH CHECK (auth.uid() = user_id OR user_id IS NULL);

-- 10. Storage policies for documents bucket
CREATE POLICY IF NOT EXISTS "Users can upload their own documents"
ON storage.objects FOR INSERT
WITH CHECK (bucket_id = 'documents' AND (auth.uid()::text = (storage.foldername(name))[1]));

CREATE POLICY IF NOT EXISTS "Users can view their own documents"
ON storage.objects FOR SELECT
USING (bucket_id = 'documents' AND (auth.uid()::text = (storage.foldername(name))[1]));

CREATE POLICY IF NOT EXISTS "Users can delete their own documents"
ON storage.objects FOR DELETE
USING (bucket_id = 'documents' AND (auth.uid()::text = (storage.foldername(name))[1]));

-- 11. Create indexes for better performance
CREATE INDEX IF NOT EXISTS idx_business_profiles_user_id ON public.business_profiles(user_id);
CREATE INDEX IF NOT EXISTS idx_business_documents_user_id ON public.business_documents(user_id);
CREATE INDEX IF NOT EXISTS idx_support_tickets_user_id ON public.support_tickets(user_id);
CREATE INDEX IF NOT EXISTS idx_support_tickets_status ON public.support_tickets(status);

-- 12. Test insert (replace YOUR_USER_ID with an actual user ID from auth.users)
-- First check if there are any users
SELECT id, email, created_at FROM auth.users LIMIT 5;

-- 13. Test data insertion function
CREATE OR REPLACE FUNCTION test_business_profile_insert() 
RETURNS TEXT AS $$
DECLARE
    test_user_id UUID;
    result TEXT;
BEGIN
    -- Get a test user ID
    SELECT id INTO test_user_id FROM auth.users LIMIT 1;
    
    IF test_user_id IS NULL THEN
        RETURN 'No users found. Please create a user account first.';
    END IF;
    
    -- Try to insert test data
    INSERT INTO public.business_profiles (
        user_id, 
        company_name, 
        contact_person, 
        contact_number, 
        gst_number
    ) VALUES (
        test_user_id,
        'Test Company',
        'Test Person', 
        '1234567890',
        'TEST123456789'
    );
    
    RETURN 'Test insert successful for user: ' || test_user_id;
EXCEPTION
    WHEN OTHERS THEN
        RETURN 'Test insert failed: ' || SQLERRM;
END;
$$ LANGUAGE plpgsql;

-- 14. Run the test
SELECT test_business_profile_insert();

-- 15. Clean up test data
DELETE FROM public.business_profiles WHERE company_name = 'Test Company';

-- 16. Check current auth configuration
SELECT * FROM auth.config;

-- 17. Check if email confirmation is required
-- If email_confirm_required is true, users must confirm email before they can insert data
SELECT setting_value FROM auth.config WHERE setting_name = 'email_confirm_required';