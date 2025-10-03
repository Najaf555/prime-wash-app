# 🔧 Automatic Cleaner Assignment Cloud Function Setup Guide

## 📋 Overview

This Cloud Function automatically assigns cleaners to car wash bookings when customers purchase packages. It handles both one-time and recurring package assignments, ensuring optimal workload distribution among available cleaners.

## 🚀 Features

- **Automatic Assignment**: Triggers when a new booking is created in the `bookings` collection
- **Smart Load Balancing**: Assigns cleaners based on current workload to ensure fair distribution
- **Race Condition Protection**: Uses Firestore transactions to prevent overbooking
- **Recurring Package Support**: Handles weekly recurring packages automatically
- **Comprehensive Logging**: Detailed logs for debugging and monitoring
- **Error Handling**: Graceful fallback when no cleaners are available

## 🏗️ Architecture

### Collections Used

1. **`bookings`** - Customer car wash bookings
2. **`users`** - User accounts (including cleaners)
3. **`assignments`** - Cleaner-task assignments (new collection)

### Data Flow

```
Customer Books Package → Booking Created → Cloud Function Triggered → 
Find Available Cleaner → Update Cleaner Load → Create Assignment → 
Update Booking Status → Complete
```

## 📊 Data Models

### Booking Document Structure
```json
{
  "bookingId": "auto_generated",
  "userId": "customer_user_id",
  "packageId": "package_identifier",
  "startDate": "timestamp",
  "endDate": "timestamp",
  "location": "building_location",
  "status": "pending|scheduled|pending_no_cleaner|assignment_failed",
  "cleaner_id": "assigned_cleaner_id",
  "assignment_date": "YYYY-MM-DD",
  "autoRenew": false,
  "createdAt": "timestamp",
  "updatedAt": "timestamp"
}
```

### Cleaner User Structure
```json
{
  "userType": "Cleaner",
  "location": "building_location",
  "max_cars_per_day": 5,
  "assigned_dates": {
    "2025-01-15": 3,
    "2025-01-16": 1
  },
  "createdAt": "timestamp",
  "updatedAt": "timestamp"
}
```

### Assignment Document Structure
```json
{
  "assignment_id": "auto_generated",
  "cleaner_id": "cleaner_user_id",
  "booking_id": "booking_id",
  "user_id": "customer_user_id",
  "package_id": "package_identifier",
  "location": "building_location",
  "date": "YYYY-MM-DD",
  "status": "assigned|completed|cancelled",
  "is_recurring": false,
  "created_at": "timestamp",
  "updated_at": "timestamp"
}
```

## ⚙️ Setup Instructions

### 1. Deploy the Cloud Function

```bash
# Navigate to functions directory
cd functions

# Install dependencies (if not already done)
npm install

# Deploy the function
firebase deploy --only functions
```

### 2. Set Up Firestore Security Rules

Add these rules to your `firestore.rules` file:

```javascript
rules_version = '2';
service cloud.firestore {
  match /databases/{database}/documents {
    // Allow Cloud Functions to read/write all collections
    match /{document=**} {
      allow read, write: if request.auth != null && 
        (request.auth.token.admin == true || 
         request.auth.token.cleaner == true ||
         request.auth.token.user == true);
    }
    
    // Specific rules for assignments collection
    match /assignments/{assignmentId} {
      allow read: if request.auth != null;
      allow write: if request.auth != null && 
        (request.auth.token.admin == true || 
         request.auth.token.cleaner == true);
    }
  }
}
```

### 3. Create Indexes (if needed)

The function uses these queries that may require composite indexes:

```javascript
// Collection: users
// Fields: userType (Ascending), location (Ascending)
// Query: where('userType', '==', 'Cleaner') && where('location', '==', location)
```

### 4. Set Up Cleaner Users

Create cleaner accounts with the required structure:

```javascript
// Example cleaner document
{
  "userType": "Cleaner",
  "fullName": "John Cleaner",
  "email": "john@primewash.com",
  "location": "Building A",
  "max_cars_per_day": 5,
  "assigned_dates": {},
  "phone": "+1234567890",
  "isActive": true,
  "createdAt": "timestamp",
  "updatedAt": "timestamp"
}
```

## 🔄 How It Works

### 1. Trigger
- Function triggers on `onCreate` event in `bookings` collection
- Automatically runs when a new booking document is created

### 2. Validation
- Checks for required fields: `userId`, `packageId`, `startDate`, `location`
- Skips if cleaner is already assigned
- Validates date format and converts to YYYY-MM-DD

### 3. Cleaner Search
- Queries `users` collection for cleaners at the specified location
- Filters by `userType = "Cleaner"` and `location`
- Calculates current workload for each cleaner on the assignment date

### 4. Load Balancing
- Selects cleaner with the lowest current load
- Ensures `currentLoad < max_cars_per_day`
- Prefers cleaners with better workload distribution

### 5. Assignment Process
- Uses Firestore transaction for atomicity
- Updates cleaner's `assigned_dates` count
- Updates booking with `cleaner_id` and status
- Creates assignment record in `assignments` collection

### 6. Status Updates
- **Success**: `status = "scheduled"`, `cleaner_id` assigned
- **No Cleaners**: `status = "pending_no_cleaner"`
- **Error**: `status = "assignment_failed"`

## 🔄 Recurring Package Support

For packages with `autoRenew = true`:

1. **Date Generation**: Creates weekly dates between `startDate` and `endDate`
2. **Multiple Assignments**: Creates separate assignment records for each date
3. **Load Management**: Updates cleaner workload for each assigned date
4. **Tracking**: Marks assignments as `is_recurring: true`

## 📝 Logging and Monitoring

The function provides comprehensive logging:

```
=== AUTO ASSIGN CLEANER TRIGGERED ===
Booking ID: abc123
📅 Assignment date: 2025-01-15
🔍 Found 3 cleaners for location: Building A
👷 Cleaner user1: 2/5 cars on 2025-01-15
👷 Cleaner user2: 1/5 cars on 2025-01-15
👷 Cleaner user3: 3/5 cars on 2025-01-15
✅ Selected cleaner: user2 (current load: 1)
✅ Cleaner assignment completed successfully!
```

## 🧪 Testing

### 1. Test Data Setup
```javascript
// Create test cleaner
await admin.firestore().collection('users').add({
  userType: 'Cleaner',
  fullName: 'Test Cleaner',
  location: 'Test Building',
  max_cars_per_day: 5,
  assigned_dates: {}
});

// Create test booking
await admin.firestore().collection('bookings').add({
  userId: 'test_customer',
  packageId: 'test_package',
  startDate: new Date('2025-01-15'),
  location: 'Test Building',
  status: 'pending'
});
```

### 2. Monitor Function Logs
```bash
firebase functions:log --only autoAssignCleaner
```

### 3. Check Results
- Verify cleaner assignment in `bookings` collection
- Check `assignments` collection for new records
- Monitor cleaner workload in `users` collection

## 🚨 Error Handling

### Common Issues and Solutions

1. **No Cleaners Available**
   - Status: `pending_no_cleaner`
   - Solution: Add more cleaners or adjust location

2. **Assignment Failed**
   - Status: `assignment_failed`
   - Check function logs for specific error

3. **Race Conditions**
   - Function uses transactions to prevent overbooking
   - Automatically retries if cleaner becomes unavailable

4. **Missing Fields**
   - Function logs missing fields and skips assignment
   - Ensure all required fields are present in booking

## 🔧 Customization

### Adjust Cleaner Capacity
```javascript
// In the function, modify the default value
const maxCarsPerDay = cleanerData.max_cars_per_day || 5;
```

### Change Assignment Logic
```javascript
// Modify the load balancing algorithm in findAvailableCleaner function
if (currentLoad < maxCarsPerDay && currentLoad < minLoad) {
  // Custom logic here
}
```

### Add New Status Types
```javascript
// Add new status values in updateBookingStatus function
await updateBookingStatus(bookingId, 'custom_status');
```

## 📊 Performance Considerations

- **Indexing**: Ensure proper indexes on `userType` and `location`
- **Batch Operations**: Function processes one booking at a time
- **Transaction Limits**: Firestore transactions have size and time limits
- **Cold Starts**: Function may have initial delay on first invocation

## 🔒 Security

- Function runs with admin privileges
- Input validation prevents malicious data
- No sensitive data exposure in logs
- Proper error handling prevents information leakage

## 📞 Support

For issues or questions:
1. Check function logs: `firebase functions:log`
2. Verify Firestore rules and indexes
3. Test with sample data
4. Check function deployment status

## 🚀 Future Enhancements

- **Priority Assignment**: Assign based on customer priority
- **Skill Matching**: Match cleaners to specific package types
- **Time Slots**: Support for specific time slot assignments
- **Notification System**: Alert cleaners of new assignments
- **Performance Metrics**: Track assignment success rates
- **Manual Override**: Admin ability to reassign cleaners

