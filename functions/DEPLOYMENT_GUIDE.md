# 🚀 Deployment Guide - Cleaner Assignment System

## 📋 Prerequisites

Before deploying the cleaner assignment system, ensure you have:

- ✅ Firebase CLI installed (`npm install -g firebase-tools`)
- ✅ Firebase project created and configured
- ✅ Node.js 18+ installed
- ✅ Proper Firebase permissions (Owner/Editor)

## 🔧 Setup Steps

### **1. Initialize Firebase (if not already done)**

```bash
# Login to Firebase
firebase login

# Initialize project (if not already done)
firebase init

# Select your project
firebase use your-project-id
```

### **2. Install Dependencies**

```bash
cd functions
npm install
```

### **3. Verify Configuration**

Check that your `functions/package.json` contains:

```json
{
  "dependencies": {
    "firebase-admin": "^11.8.0",
    "firebase-functions": "^4.3.1"
  },
  "engines": {
    "node": "18"
  }
}
```

## 🚀 Deployment

### **Option 1: Deploy All Functions**

```bash
# From project root
firebase deploy --only functions
```

### **Option 2: Deploy Specific Function**

```bash
# Deploy only the cleaner assignment function
firebase deploy --only functions:autoAssignCleaner
```

### **Option 3: Deploy with Emulator (Testing)**

```bash
# Start emulator
firebase emulators:start --only functions

# In another terminal, deploy to emulator
firebase deploy --only functions --project demo-project
```

## ✅ Verification

### **1. Check Deployment Status**

```bash
firebase functions:list
```

Expected output:
```
┌─────────────────────┬─────────────────────┬─────────┬─────────┐
│ Function            │ Status              │ Location│ Runtime │
├─────────────────────┼─────────────────────┼─────────┼─────────┐
│ autoAssignCleaner   │ ACTIVE              │ us-central1 │ nodejs18 │
│ assignRecurringPackage │ ACTIVE          │ us-central1 │ nodejs18 │
└─────────────────────┴─────────────────────┴─────────┴─────────┘
```

### **2. Check Function Logs**

```bash
# View real-time logs
firebase functions:log --only autoAssignCleaner

# View recent logs
firebase functions:log --only autoAssignCleaner --limit 50
```

### **3. Test the Function**

1. **Create a test cleaner in Firestore:**
   ```javascript
   Collection: users
   Document ID: test_cleaner_001
   {
     userType: "Cleaner",
     building_id: "test_building",
     max_cars_per_day: 5,
     assigned_dates: {},
     fullName: "Test Cleaner",
     email: "cleaner@test.com"
   }
   ```

2. **Create a test booking:**
   ```javascript
   Collection: bookings
   Document ID: test_booking_001
   {
     user_id: "test_customer",
     building_id: "test_building",
     package_id: "test_package",
     date: "2025-01-15",
     status: "pending",
     cleaner_id: null
   }
   ```

3. **Check the logs for automatic assignment**

## 🔍 Troubleshooting

### **Common Issues**

#### **1. Function Not Deploying**
```bash
# Check Firebase CLI version
firebase --version

# Update if needed
npm install -g firebase-tools

# Check project configuration
firebase projects:list
firebase use your-project-id
```

#### **2. Function Deployed but Not Working**
```bash
# Check function logs
firebase functions:log --only autoAssignCleaner

# Verify trigger configuration
firebase functions:config:get
```

#### **3. Permission Errors**
```bash
# Check Firebase permissions
firebase projects:list

# Ensure you're logged in with correct account
firebase logout
firebase login
```

### **Debug Commands**

```bash
# View function details
firebase functions:config:get

# Check function source
firebase functions:source:get

# View function metrics
firebase functions:log --only autoAssignCleaner --limit 100
```

## 📊 Monitoring

### **1. Firebase Console**

- Go to [Firebase Console](https://console.firebase.google.com)
- Select your project
- Navigate to Functions
- Monitor execution count, errors, and performance

### **2. Logs Analysis**

```bash
# Search for specific errors
firebase functions:log --only autoAssignCleaner | grep "ERROR"

# Search for successful assignments
firebase functions:log --only autoAssignCleaner | grep "ASSIGNMENT COMPLETED"

# Monitor real-time activity
firebase functions:log --only autoAssignCleaner --follow
```

### **3. Performance Metrics**

- **Execution Time:** Should be under 10 seconds
- **Memory Usage:** Should be under 256MB
- **Error Rate:** Should be under 1%

## 🔒 Security

### **1. Firestore Rules**

Ensure your Firestore security rules allow the function to:
- Read from `users` collection
- Read/write to `bookings` collection
- Write to `assignments` collection

Example rules:
```javascript
rules_version = '2';
service cloud.firestore {
  match /databases/{database}/documents {
    // Allow function to read users
    match /users/{userId} {
      allow read: if request.auth != null;
    }
    
    // Allow function to manage bookings
    match /bookings/{bookingId} {
      allow read, write: if request.auth != null;
    }
    
    // Allow function to create assignments
    match /assignments/{assignmentId} {
      allow read, write: if request.auth != null;
    }
  }
}
```

### **2. Function Permissions**

The function runs with admin privileges, so ensure:
- Only authorized users can create bookings
- Cleaner data is properly validated
- Assignment records are secure

## 🧪 Testing

### **1. Local Testing**

```bash
# Start emulator
firebase emulators:start --only functions

# Test with sample data
node test-cleaner-assignment-system.js
```

### **2. Production Testing**

1. Create test data in production
2. Monitor function execution
3. Verify assignments are created
4. Clean up test data

### **3. Load Testing**

- Create multiple bookings simultaneously
- Test race condition handling
- Verify workload distribution

## 📈 Scaling

### **1. Performance Optimization**

- Monitor function execution time
- Optimize database queries
- Use appropriate indexes

### **2. Cost Management**

- Monitor function invocations
- Set up billing alerts
- Optimize cold start times

## 🔄 Updates

### **1. Update Function**

```bash
# Deploy updated function
firebase deploy --only functions:autoAssignCleaner

# Verify update
firebase functions:log --only autoAssignCleaner
```

### **2. Rollback (if needed)**

```bash
# Deploy previous version
firebase deploy --only functions:autoAssignCleaner --force
```

## 📞 Support

### **1. Firebase Support**

- [Firebase Documentation](https://firebase.google.com/docs)
- [Firebase Community](https://firebase.google.com/community)
- [Stack Overflow](https://stackoverflow.com/questions/tagged/firebase)

### **2. Function-Specific Issues**

- Check function logs for errors
- Verify data structure matches requirements
- Test with minimal data set

---

**Last Updated:** January 2025  
**Version:** 1.0.0  
**Author:** Prime Wash Development Team
