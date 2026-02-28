# Business Sign-Up Form - Field Specifications & Validation

## 🏢 **Business Registration Fields**

Your Flutter app now includes a comprehensive business sign-up form with the following fields and validation:

### **1. Company Name**
- **Field Type**: Text Input
- **Icon**: Business outline icon
- **Validation Rules**:
  - Required field
  - Minimum 2 characters
  - Allows: Letters, numbers, spaces, periods, hyphens, ampersands
  - **Regex**: `^[a-zA-Z0-9\s\.\-\&]+$`
- **Examples**: 
  - ✅ "Tech Solutions Pvt. Ltd."
  - ✅ "ABC Manufacturing & Co"
  - ❌ "Company@123" (special chars not allowed)

### **2. Contact Person**
- **Field Type**: Text Input (Title Case)
- **Icon**: Person outline icon
- **Validation Rules**:
  - Required field
  - Minimum 2 characters
  - Only letters and spaces allowed
  - **Regex**: `^[a-zA-Z\s]+$`
- **Examples**:
  - ✅ "John Smith"
  - ✅ "Mary Jane Wilson"
  - ❌ "John123" (numbers not allowed)

### **3. Contact Number**
- **Field Type**: Phone Input
- **Icon**: Phone outline icon
- **Input Filter**: Only numbers and + symbol
- **Validation Rules**:
  - Required field
  - 10-15 digits allowed
  - Can start with + for country code
  - **Regex**: `^[+]?[0-9]{10,15}$`
- **Examples**:
  - ✅ "+919876543210"
  - ✅ "9876543210"
  - ✅ "01234567890"
  - ❌ "123" (too short)

### **4. Email ID**
- **Field Type**: Email Input
- **Icon**: Email outline icon
- **Validation Rules**:
  - Required field
  - Must be valid email format
  - **Regex**: `^[\w-\.]+@([\w-]+\.)+[\w-]{2,4}$`
- **Examples**:
  - ✅ "contact@company.com"
  - ✅ "john.doe@business.co.in"
  - ❌ "invalid.email" (missing domain)

### **5. GST Number**
- **Field Type**: Text Input (Uppercase)
- **Icon**: Receipt outline icon
- **Input Filter**: Only numbers and uppercase letters
- **Character Limit**: Exactly 15 characters
- **Validation Rules**:
  - Required field
  - Must follow GST format exactly
  - **Regex**: `^[0-9]{2}[A-Z]{5}[0-9]{4}[A-Z]{1}[1-9A-Z]{1}Z[0-9A-Z]{1}$`
  - **Format**: `##AAAAA####A#Z#`
    - First 2 digits: State code
    - Next 5 letters: PAN first 5 characters
    - Next 4 digits: Entity number
    - 1 letter: Checksum
    - 1 digit/letter: Entity code
    - Letter Z: Fixed
    - Last digit/letter: Check code
- **Examples**:
  - ✅ "27AAPFU0939F1ZV"
  - ✅ "09ABCDE1234F1Z5"
  - ❌ "27AAPFU0939F1Z" (too short)
  - ❌ "27aapfu0939f1zv" (lowercase not allowed)

### **6. Password**
- **Field Type**: Password Input
- **Icon**: Lock outline icon
- **Features**: Toggle visibility button
- **Validation Rules**:
  - Required field
  - Minimum 6 characters
  - Secure password recommended

### **7. Confirm Password**
- **Field Type**: Password Input
- **Icon**: Lock outline icon
- **Features**: Toggle visibility button
- **Validation Rules**:
  - Required field
  - Must match the password field

## 🎨 **UI Features**

### **Visual Design**
- **Background**: Beautiful purple gradient (`#764ba2` to `#667eea`)
- **Cards**: White containers with shadow and rounded corners
- **Typography**: Google Fonts (Poppins) for modern look
- **Icons**: Material Design icons for each field
- **Responsive**: Adapts to different screen sizes

### **Form Features**
- **Real-time Validation**: Instant feedback on field errors
- **Input Formatting**: Automatic uppercase for GST, phone number filtering
- **Terms Checkbox**: Required agreement before submission
- **Loading States**: Spinner during account creation
- **Success/Error Messages**: Clear feedback to users

### **User Experience**
- **Smooth Scrolling**: Single scroll view for long form
- **Tab Navigation**: Easy movement between fields
- **Clear Labels**: Descriptive field names
- **Helpful Validation**: Specific error messages for each field type

## 🔧 **Technical Implementation**

### **Regex Patterns Used**
```dart
// Email validation
static const String _emailRegex = r'^[\w-\.]+@([\w-]+\.)+[\w-]{2,4}$';

// Phone validation (10-15 digits, optional +)
static const String _phoneRegex = r'^[+]?[0-9]{10,15}$';

// GST validation (exact 15-character format)
static const String _gstRegex = r'^[0-9]{2}[A-Z]{5}[0-9]{4}[A-Z]{1}[1-9A-Z]{1}Z[0-9A-Z]{1}$';

// Company name (alphanumeric, spaces, basic punctuation)
static const String _companyNameRegex = r'^[a-zA-Z0-9\s\.\-\&]+$';

// Contact person (letters and spaces only)
static const String _contactPersonRegex = r'^[a-zA-Z\s]+$';
```

### **Input Formatters**
- **GST Number**: Uppercase conversion + 15 character limit
- **Contact Number**: Numbers and + symbol only
- **Contact Person**: Auto-capitalize words

### **Data Storage**
Business information is stored in Supabase user metadata:
- `full_name`: Contact person name
- `company_name`: Company name
- `contact_number`: Phone number
- `gst_number`: GST registration number

## 🚀 **Usage**

1. **Navigate to Sign-up**: Click "Sign Up" from login page
2. **Fill Business Details**: Complete all required fields
3. **Accept Terms**: Check the terms and conditions box
4. **Submit**: Click "Create Business Account"
5. **Email Verification**: Check email for verification link
6. **Success**: Redirects to home page after successful registration

## ✅ **Validation Summary**

- **Real-time validation** for all fields
- **Specific error messages** for each validation rule
- **Indian business standards** compliance (GST format)
- **International phone** number support
- **Email format** verification
- **Password security** requirements
- **Terms acceptance** requirement

The form now provides a professional business registration experience with comprehensive validation suitable for Indian business requirements!