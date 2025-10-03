# 🚗 Car Wash Cleaner Assignment System

## 📋 Overview

This Firebase Cloud Function automatically assigns cleaners to car wash bookings when customers purchase packages. It ensures efficient workload distribution while preventing overbooking and handles race conditions through atomic transactions.

## 🔄 Flow Diagram

```
Customer Purchase → Booking Created → Cloud Function Triggered → Cleaner Assignment → Assignment Record Created
     ↓                    ↓                    ↓                    ↓                    ↓
  Package Selected   Firestore Event    Query Available      Update Cleaner      Store in
  & Payment Made     onCreate Trigger    Cleaners           Workload & Status   assignments
```

## 🎯 Key Features

### ✅ **Automatic Assignment**
- Triggers on every new `bookings` document creation
- Automatically finds available cleaners based on building and date
- Assigns cleaner with lowest current workload for better distribution

### ✅ **Race Condition Protection**
- Uses Firestore transactions for atomic operations
- Prevents double-booking when multiple requests arrive simultaneously
- Re-validates cleaner capacity before assignment

### ✅ **Workload Management**
- Tracks `assigned_dates` for each cleaner (e.g., `"2025-01-15": 3`)
- Respects `max_cars_per_day` limit (default: 5 cars per day)
- Balances workload across available cleaners

### ✅ **Assignment Records**
- Creates dedicated records in `assignments` collection
- Tracks assignment history and status
- Enables future reporting and analytics

## 🏗️ Data Structure

### **Bookings Collection**
```javascript
{
  user_id: "customer_uid",           // Customer's user ID
  building_id: "building_123",       // Building/location identifier
  package_id: "package_456",         // Package identifier
  date: "2025-01-15",               // Date for car wash (YYYY-MM-DD)
  status: "pending",                 // Initial status
  cleaner_id: null,                  // Initially empty, set by function
  // ... other booking fields
}
```

### **Users Collection (Cleaners)**
```javascript
{
  userType: "Cleaner",               // Must be "Cleaner"
  building_id: "building_123",       // Building they work at
  max_cars_per_day: 5,              // Maximum cars per day
  assigned_dates: {                  // Map of dates to car count
    "2025-01-15": 3,                // 3 cars on Jan 15
    "2025-01-16": 1                 // 1 car on Jan 16
  },
  // ... other user fields
}
```

### **Assignments Collection**
```javascript
{
  assignment_id: "auto_generated",   // Unique assignment ID
  cleaner_id: "cleaner_789",        // Assigned cleaner
  booking_id: "booking_123",        // Reference to booking
  user_id: "customer_uid",          // Customer reference
  package_id: "package_456",        // Package reference
  building_id: "building_123",      // Building reference
  date: "2025-01-15",              // Assignment date
  status: "assigned",               // Assignment status
  created_at: "timestamp",          // Creation timestamp
  updated_at: "timestamp"           // Last update timestamp
}
```

## 🚀 Function Details

### **Main Function: `autoAssignCleaner`**

**Trigger:** `bookings/{bookingId}` onCreate
**Purpose:** Automatically assign cleaner to new booking

**Process:**
1. **Extract & Validate** booking data
2. **Query Cleaners** for the specified building
3. **Find Best Cleaner** (lowest current workload)
4. **Atomic Assignment** using transaction:
   - Update cleaner's `assigned_dates`
   - Update booking with `cleaner_id` and status
   - Create assignment record
5. **Handle Errors** gracefully

### **Helper Functions**

#### `findAvailableCleaner(building_id, dateString)`
- Finds available cleaner for recurring packages
- Returns cleaner with lowest workload
- Includes comprehensive logging

#### `updateCleanerAssignment(cleanerId, dateString)`
- Safely increments cleaner's workload
- Prevents overbooking
- Handles errors gracefully

#### `updateBookingStatus(bookingId, status)`
- Updates booking status safely
- Includes error handling and logging

## 📊 Status Values

### **Booking Statuses**
- `"pending"` - Initial status when booking created
- `"scheduled"` - Cleaner assigned successfully
- `"pending_no_cleaner"` - No cleaners available
- `"assignment_failed"` - Assignment process failed

### **Assignment Statuses**
- `"assigned"` - Cleaner successfully assigned
- `"completed"` - Task completed (future use)
- `"cancelled"` - Assignment cancelled (future use)

## 🔧 Deployment

### **1. Install Dependencies**
```bash
cd functions
npm install
```

### **2. Deploy Functions**
```bash
firebase deploy --only functions
```

### **3. Verify Deployment**
```bash
firebase functions:log
```

## 🧪 Testing

### **Test Data Setup**

1. **Create Test Cleaner:**
```javascript
// In Firestore console
Collection: users
Document ID: test_cleaner_123
{
  userType: "Cleaner",
  building_id: "test_building",
  max_cars_per_day: 5,
  assigned_dates: {},
  fullName: "Test Cleaner",
  email: "cleaner@test.com"
}
```

2. **Create Test Booking:**
```javascript
// In Firestore console
Collection: bookings
Document ID: test_booking_123
{
  user_id: "test_customer",
  building_id: "test_building",
  package_id: "test_package",
  date: "2025-01-15",
  status: "pending",
  cleaner_id: null
}
```

### **Expected Results**

After creating the test booking:
- ✅ Cleaner assigned automatically
- ✅ Booking status updated to "scheduled"
- ✅ Assignment record created in `assignments` collection
- ✅ Cleaner's `assigned_dates` updated

## 📝 Logging

The system provides comprehensive logging:

```
=== AUTO ASSIGN CLEANER TRIGGERED ===
Booking ID: test_booking_123
✅ All required fields present
🔍 Found 1 cleaners for building: test_building
👷 Cleaner test_cleaner_123 (Test Cleaner): 0/5 cars on 2025-01-15
   ✅ Selected as candidate (current load: 0)
✅ Selected cleaner: test_cleaner_123 (current load: 0)
✅ Cleaner assignment completed successfully!

🎯 === FINAL ASSIGNMENT SUMMARY ===
📋 Location Details:
   - Building ID: test_building
   - Assignment Date: 2025-01-15
👷 Cleaner Details:
   - Cleaner ID: test_cleaner_123
   - Previous Load: 0
   - New Load: 1
📝 Assignment Record:
   - Status: assigned
🎉 === ASSIGNMENT PROCESS COMPLETED ===
```

## 🚨 Error Handling

### **Common Error Scenarios**

1. **Missing Required Fields**
   - Logs detailed error information
   - Continues without assignment
   - Booking remains in "pending" status

2. **No Cleaners Available**
   - Sets booking status to "pending_no_cleaner"
   - Logs building and date information
   - Allows manual intervention

3. **Race Conditions**
   - Transaction fails if cleaner becomes unavailable
   - Automatic retry mechanism
   - Prevents double-booking

4. **System Errors**
   - Sets booking status to "assignment_failed"
   - Logs detailed error information
   - Maintains system stability

## 🔮 Future Extensions

### **Recurring Packages**
The system is designed to easily handle recurring packages:
- Weekly/monthly subscriptions
- Multiple date assignments
- Batch cleaner assignments

### **Advanced Features**
- Priority-based assignments
- Skill-based matching
- Dynamic capacity management
- Performance analytics

## 📞 Support

For issues or questions:
1. Check Firebase Functions logs
2. Verify data structure matches requirements
3. Ensure proper Firestore security rules
4. Check function deployment status

---

**Last Updated:** January 2025
**Version:** 1.0.0
**Author:** Prime Wash Development Team
