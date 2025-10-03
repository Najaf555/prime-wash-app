# Firebase Cloud Functions - User Deletion

This Cloud Function allows admins to delete users from Firebase Authentication.

## Setup Instructions

### 1. Install Firebase CLI
```bash
npm install -g firebase-tools
```

### 2. Login to Firebase
```bash
firebase login
```

### 3. Initialize Firebase Functions (if not already done)
```bash
firebase init functions
```

### 4. Install Dependencies
```bash
cd functions
npm install
```

### 5. Deploy the Function
```bash
firebase deploy --only functions
```

## Function Details

### `deleteUser`
- **Trigger**: HTTPS Callable
- **Purpose**: Deletes a user from Firebase Authentication
- **Security**: Only authenticated admins can call this function
- **Parameters**: 
  - `uid`: User's Firebase Auth UID
  - `email`: User's email address

### Security Rules
- User must be authenticated
- User must have `userType: 'admin'` in Firestore
- Function validates admin privileges before deletion

## Usage in Flutter App

The Flutter app calls this function when an admin deletes a user:

```dart
final functions = FirebaseFunctions.instance;
final result = await functions.httpsCallable('deleteUser').call({
  'uid': userUid,
  'email': userEmail,
});
```

## Error Handling

The function includes comprehensive error handling:
- Authentication errors
- Permission denied errors
- Invalid argument errors
- Internal server errors

## Logging

All deletion attempts are logged to Firebase Functions logs for audit purposes. 