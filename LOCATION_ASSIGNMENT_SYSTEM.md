# 🏢 Automatic Location Assignment System for Cleaners

## 📋 Overview

This system automatically assigns new locations to available cleaners when an admin adds them. The assignment is based on user type (only cleaners) and uses load balancing to distribute locations evenly among the 9 registered cleaners.

## 🚀 Key Features

- **Automatic Assignment**: Locations are automatically assigned to cleaners when created
- **Load Balancing**: Distributes locations evenly among available cleaners
- **User Type Filtering**: Only cleaners can receive location assignments
- **Real-time Updates**: Cleaners see their assigned locations immediately
- **Admin Overview**: Admins can see all locations and their assignments

## 🏗️ System Architecture

### **Collections Used**

1. **`locations`** - Stores location information
2. **`users`** - Stores user accounts (including cleaners)
3. **`location_assignments`** - Tracks location-cleaner assignments

### **Data Flow**

```
Admin Adds Location → Location Created → Automatic Assignment → 
Cleaner Selection → Assignment Record Created → Location Updated
```

## 📊 Data Models

### **Location Document Structure**
```json
{
  "location_id": "auto_generated",
  "name": "Building A",
  "address": "123 Main Street",
  "assigned_cleaner_id": "cleaner_user_id",
  "assigned_cleaner_name": "John Cleaner",
  "assignment_status": "assigned",
  "assigned_at": "timestamp",
  "createdAt": "timestamp",
  "updatedAt": "timestamp"
}
```

### **Location Assignment Document Structure**
```json
{
  "assignment_id": "auto_generated",
  "location_id": "location_id",
  "cleaner_id": "cleaner_user_id",
  "cleaner_name": "John Cleaner",
  "location_name": "Building A",
  "assigned_at": "timestamp",
  "status": "active",
  "is_active": true
}
```

### **Cleaner User Structure**
```json
{
  "userType": "Cleaner",
  "fullName": "John Cleaner",
  "email": "john@primewash.com",
  "isActive": true,
  "createdAt": "timestamp",
  "updatedAt": "timestamp"
}
```

## 🔄 How It Works

### **1. Admin Adds Location**
- Admin navigates to `AddLocationView`
- Enters location name and address
- Taps "Save Location"

### **2. Automatic Assignment Process**
- Location document is created in `locations` collection
- System queries for all active cleaners
- Counts current assignments per cleaner
- Selects cleaner with least assignments (load balancing)
- Creates assignment record in `location_assignments` collection
- Updates location document with cleaner assignment info

### **3. Load Balancing Algorithm**
```dart
// Find cleaner with least assignments
Map<String, int> cleanerAssignmentCounts = {};
// Count existing assignments for each cleaner
// Select cleaner with minimum count
String? selectedCleanerId;
int minAssignments = int.maxFinite;

for (var entry in cleanerAssignmentCounts.entries) {
  if (entry.value < minAssignments) {
    minAssignments = entry.value;
    selectedCleanerId = entry.key;
  }
}
```

### **4. Assignment Distribution**
- **First 9 locations**: Each cleaner gets 1 location
- **10th location**: Goes to cleaner with 1 location (now has 2)
- **11th location**: Goes to cleaner with 1 location (now has 2)
- **Continues**: Maintaining even distribution

## 📱 User Interface

### **Admin View (`AddLocationView`)**
- **Add New Location**: Form to create locations
- **Existing Locations**: List of all locations with assignment info
- **Assignment Display**: Shows which cleaner is assigned to each location

### **Cleaner View (`LocationView`)**
- **My Assigned Locations**: Only shows locations assigned to current cleaner
- **Location Details**: Name, address, assignment date
- **Access Control**: Only cleaners can view assigned locations

### **Admin Location Overview**
- **All Locations**: Complete list of all locations
- **Assignment Status**: Shows which cleaner is assigned
- **Unassigned Locations**: Displays "Unassigned" if no cleaner assigned

## ⚙️ Setup Requirements

### **1. User Structure**
Ensure cleaners have the correct structure:
```json
{
  "userType": "Cleaner",
  "isActive": true
}
```

### **2. Firestore Security Rules**
Add rules for the new collections:
```javascript
rules_version = '2';
service cloud.firestore {
  match /databases/{database}/documents {
    // Locations collection
    match /locations/{locationId} {
      allow read: if request.auth != null;
      allow write: if request.auth != null && 
        (request.auth.token.admin == true);
    }
    
    // Location assignments collection
    match /location_assignments/{assignmentId} {
      allow read: if request.auth != null;
      allow write: if request.auth != null && 
        (request.auth.token.admin == true);
    }
  }
}
```

### **3. Required Indexes**
Create composite indexes for efficient queries:
```javascript
// Collection: location_assignments
// Fields: cleaner_id (Ascending), is_active (Ascending), assigned_at (Descending)
// Query: where('cleaner_id', '==', currentUserId) && where('is_active', '==', true)
```

## 🧪 Testing the System

### **1. Create Test Cleaners**
```dart
// Ensure you have 9 cleaners with userType = 'Cleaner'
// and isActive = true
```

### **2. Add Test Locations**
```dart
// Navigate to AddLocationView as admin
// Add multiple locations
// Verify automatic assignment
```

### **3. Check Assignment Distribution**
```dart
// Monitor location_assignments collection
// Verify even distribution among cleaners
```

## 📈 Monitoring and Maintenance

### **Function Logs**
The system provides detailed logging:
```
✅ Location "Building A" assigned to cleaner: John Cleaner (ID: abc123)
📊 Cleaner assignment counts: {cleaner1: 2, cleaner2: 1, cleaner3: 1}
```

### **Key Metrics to Watch**
- Assignment distribution among cleaners
- Assignment success rate
- Cleaner workload balance
- Unassigned locations (if any)

### **Common Issues and Solutions**

1. **No Cleaners Available**
   - Verify cleaners exist with `userType = 'Cleaner'`
   - Check `isActive = true` status

2. **Assignment Failures**
   - Check Firestore permissions
   - Verify collection structure

3. **Uneven Distribution**
   - System automatically balances over time
   - New locations go to cleaners with fewer assignments

## 🔧 Customization Options

### **Adjust Assignment Logic**
```dart
// Modify the load balancing algorithm in _assignLocationToCleaner
// Change from "least assignments" to other criteria
```

### **Add Assignment Rules**
```dart
// Add business logic for specific assignments
// Consider cleaner expertise, location proximity, etc.
```

### **Modify Assignment Status**
```dart
// Add more status types: 'pending', 'completed', 'cancelled'
// Implement status change workflows
```

## 🚀 Future Enhancements

### **Immediate Improvements**
- [ ] Email notifications for cleaners when assigned
- [ ] Assignment history and audit trail
- [ ] Manual assignment override for admins
- [ ] Bulk location assignment

### **Advanced Features**
- [ ] Location-specific cleaner requirements
- [ ] Assignment scheduling and time slots
- [ ] Performance metrics and reporting
- [ ] Mobile push notifications

### **Integration Opportunities**
- [ ] Calendar integration for cleaners
- [ ] Task management system
- [ ] Performance tracking
- [ ] Customer feedback system

## 📚 File Structure

### **Modified Files**
1. **`lib/views/add_location_view.dart`**
   - Added automatic cleaner assignment
   - Load balancing algorithm
   - Assignment record creation

2. **`lib/views/location_view.dart`**
   - Admin vs. cleaner view logic
   - Assigned locations filtering
   - User type validation

### **New Collections**
1. **`location_assignments`** - Assignment tracking
2. **Enhanced `locations`** - Assignment information

## 🎉 Success Criteria

### **✅ System is Working When:**
- New locations are automatically assigned to cleaners
- Assignment distribution is relatively even
- Cleaners can see only their assigned locations
- Admins can see all locations with assignment info
- Assignment records are created in `location_assignments` collection

### **🔍 Validation Checklist**
- [ ] 9 cleaners exist with correct user type
- [ ] Location creation triggers automatic assignment
- [ ] Assignment records are created successfully
- [ ] Cleaners can view assigned locations
- [ ] Admin can see assignment information
- [ ] Load balancing distributes locations evenly

## 🆘 Support and Troubleshooting

### **Common Questions**
- **Q**: Why aren't locations being assigned?
- **A**: Check if cleaners exist with `userType = 'Cleaner'` and `isActive = true`

- **Q**: Why can't cleaners see locations?
- **A**: Verify user authentication and user type in Firestore

- **Q**: How do I monitor assignments?
- **A**: Check the `location_assignments` collection and system logs

### **Getting Help**
1. Check Firestore collections and documents
2. Verify user authentication and permissions
3. Review assignment logic and load balancing
4. Check system logs for assignment details

---

## 🎯 **Ready to Use!**

The automatic location assignment system is fully implemented and ready for production use. Cleaners will automatically receive location assignments, and the system will maintain balanced workload distribution among all available cleaners.

**Next Steps**: Deploy → Test → Monitor → Optimize

