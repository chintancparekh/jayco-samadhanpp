# Supabase Database Setup for Jayco Business App

## 📋 **Database Schema Setup**

### **Step 1: Create Business Profiles Table**

Run this SQL in your Supabase SQL Editor:

```sql
-- Create business profiles table
CREATE TABLE public.business_profiles (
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

-- Create indexes for better performance
CREATE INDEX idx_business_profiles_user_id ON public.business_profiles(user_id);
CREATE INDEX idx_business_profiles_company_name ON public.business_profiles(company_name);
CREATE INDEX idx_business_profiles_gst_number ON public.business_profiles(gst_number);

-- Enable RLS (Row Level Security)
ALTER TABLE public.business_profiles ENABLE ROW LEVEL SECURITY;

-- RLS Policies
CREATE POLICY "Users can view their own business profile" 
ON public.business_profiles FOR SELECT 
USING (auth.uid() = user_id);

CREATE POLICY "Users can insert their own business profile" 
ON public.business_profiles FOR INSERT 
WITH CHECK (auth.uid() = user_id);

CREATE POLICY "Users can update their own business profile" 
ON public.business_profiles FOR UPDATE 
USING (auth.uid() = user_id);

CREATE POLICY "Users can delete their own business profile" 
ON public.business_profiles FOR DELETE 
USING (auth.uid() = user_id);

-- Create updated_at trigger
CREATE OR REPLACE FUNCTION public.handle_updated_at()
RETURNS TRIGGER AS $$
BEGIN
  NEW.updated_at = NOW();
  RETURN NEW;
END;
$$ LANGUAGE plpgsql;

CREATE TRIGGER handle_business_profiles_updated_at
  BEFORE UPDATE ON public.business_profiles
  FOR EACH ROW EXECUTE FUNCTION public.handle_updated_at();
```

### **Step 2: Optional - Create Additional Business Tables**

```sql
-- Business Documents Table (for future expansion)
CREATE TABLE public.business_documents (
  id UUID DEFAULT uuid_generate_v4() PRIMARY KEY,
  business_profile_id UUID REFERENCES public.business_profiles(id) ON DELETE CASCADE,
  document_type TEXT NOT NULL, -- 'gst_certificate', 'pan_card', 'business_license', etc.
  file_name TEXT NOT NULL,
  file_url TEXT NOT NULL,
  file_size BIGINT,
  mime_type TEXT,
  uploaded_at TIMESTAMPTZ DEFAULT NOW()
);

-- Business Addresses Table (for multiple locations)
CREATE TABLE public.business_addresses (
  id UUID DEFAULT uuid_generate_v4() PRIMARY KEY,
  business_profile_id UUID REFERENCES public.business_profiles(id) ON DELETE CASCADE,
  address_type TEXT NOT NULL, -- 'registered', 'billing', 'shipping', etc.
  street_address TEXT NOT NULL,
  city TEXT NOT NULL,
  state TEXT NOT NULL,
  postal_code TEXT NOT NULL,
  country TEXT DEFAULT 'India',
  is_primary BOOLEAN DEFAULT FALSE,
  created_at TIMESTAMPTZ DEFAULT NOW()
);

-- Enable RLS for new tables
ALTER TABLE public.business_documents ENABLE ROW LEVEL SECURITY;
ALTER TABLE public.business_addresses ENABLE ROW LEVEL SECURITY;

-- RLS Policies for documents
CREATE POLICY "Users can manage their business documents" 
ON public.business_documents FOR ALL 
USING (
  auth.uid() IN (
    SELECT bp.user_id FROM public.business_profiles bp 
    WHERE bp.id = business_documents.business_profile_id
  )
);

-- RLS Policies for addresses
CREATE POLICY "Users can manage their business addresses" 
ON public.business_addresses FOR ALL 
USING (
  auth.uid() IN (
    SELECT bp.user_id FROM public.business_profiles bp 
    WHERE bp.id = business_addresses.business_profile_id
  )
);
```

## 🔧 **Implementation Status**

### **✅ What's Already Done:**

1. **Enhanced AuthService** - Now saves data to database tables
2. **BusinessService** - Comprehensive business data management
3. **BusinessProfile Model** - Type-safe data model
4. **Updated Home Page** - Retrieves data from database
5. **Backward Compatibility** - Falls back to user metadata if needed

### **📊 Data Flow:**

```
Sign Up Form → AuthService.signUp() → business_profiles table
                                    ↓
Home Page → AuthService.getBusinessData() → Display Business Info
```

### **🗄️ Database Fields:**

- **id** - Unique profile identifier
- **user_id** - Links to auth.users
- **company_name** - Business name
- **contact_person** - Primary contact
- **contact_number** - Phone number
- **gst_number** - Tax ID
- **business_address** - Physical address
- **business_type** - Industry category
- **website_url** - Company website
- **description** - Business description
- **created_at** - Account creation
- **updated_at** - Last modification

## 🚀 **Next Steps:**

1. **Run the SQL commands** in Supabase SQL Editor
2. **Test the signup flow** - Create a new account
3. **Verify data storage** - Check the business_profiles table
4. **Test data retrieval** - Login and view home page

## 🔍 **Verification Commands:**

```sql
-- View all business profiles
SELECT * FROM public.business_profiles;

-- Check specific user's data
SELECT * FROM public.business_profiles WHERE user_id = 'USER_ID_HERE';

-- Count total business accounts
SELECT COUNT(*) FROM public.business_profiles;
```

Your business data is now being saved to and retrieved from the Supabase database!