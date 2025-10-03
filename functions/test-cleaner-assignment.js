/**
 * Test Script for Cleaner Assignment Cloud Function
 * 
 * This script helps test the automatic cleaner assignment functionality
 * by creating test data and simulating the booking creation process.
 * 
 * Usage:
 * 1. Deploy the Cloud Function first
 * 2. Run this script in the Firebase Functions shell
 * 3. Check the results in Firestore
 */

const admin = require('firebase-admin');

// Test data configuration
const TEST_CONFIG = {
  location: 'Test Building A',
  customerId: 'test_customer_001',
  packageId: 'test_package_001',
  startDate: new Date('2025-01-15T10:00:00Z'),
  endDate: new Date('2025-01-22T10:00:00Z')
};

/**
 * Create test cleaner users
 */
async function createTestCleaners() {
  console.log('🧹 Creating test cleaners...');
  
  const cleaners = [
    {
      userType: 'Cleaner',
      fullName: 'John Cleaner',
      email: 'john.cleaner@test.com',
      location: TEST_CONFIG.location,
      max_cars_per_day: 5,
      assigned_dates: {},
      phone: '+1234567890',
      isActive: true,
      createdAt: admin.firestore.FieldValue.serverTimestamp(),
      updatedAt: admin.firestore.FieldValue.serverTimestamp()
    },
    {
      userType: 'Cleaner',
      fullName: 'Sarah Cleaner',
      email: 'sarah.cleaner@test.com',
      location: TEST_CONFIG.location,
      max_cars_per_day: 3,
      assigned_dates: {},
      phone: '+1234567891',
      isActive: true,
      createdAt: admin.firestore.FieldValue.serverTimestamp(),
      updatedAt: admin.firestore.FieldValue.serverTimestamp()
    },
    {
      userType: 'Cleaner',
      fullName: 'Mike Cleaner',
      email: 'mike.cleaner@test.com',
      location: TEST_CONFIG.location,
      max_cars_per_day: 4,
      assigned_dates: {
        '2025-01-15': 2, // Already has 2 cars assigned
        '2025-01-16': 1  // Already has 1 car assigned
      },
      phone: '+1234567892',
      isActive: true,
      createdAt: admin.firestore.FieldValue.serverTimestamp(),
      updatedAt: admin.firestore.FieldValue.serverTimestamp()
    }
  ];
  
  const createdCleaners = [];
  
  for (const cleanerData of cleaners) {
    try {
      const docRef = await admin.firestore().collection('users').add(cleanerData);
      createdCleaners.push({
        id: docRef.id,
        ...cleanerData
      });
      console.log(`✅ Created cleaner: ${cleanerData.fullName} (ID: ${docRef.id})`);
    } catch (error) {
      console.error(`❌ Failed to create cleaner ${cleanerData.fullName}:`, error);
    }
  }
  
  return createdCleaners;
}

/**
 * Create test customer user
 */
async function createTestCustomer() {
  console.log('👤 Creating test customer...');
  
  const customerData = {
    userType: 'user',
    fullName: 'Test Customer',
    email: 'test.customer@test.com',
    phone: '+1234567899',
    isActive: true,
    createdAt: admin.firestore.FieldValue.serverTimestamp(),
    updatedAt: admin.firestore.FieldValue.serverTimestamp()
  };
  
  try {
    const docRef = await admin.firestore().collection('users').add(customerData);
    console.log(`✅ Created customer: ${customerData.fullName} (ID: ${docRef.id})`);
    return docRef.id;
  } catch (error) {
    console.error('❌ Failed to create customer:', error);
    return null;
  }
}

/**
 * Create test package
 */
async function createTestPackage() {
  console.log('📦 Creating test package...');
  
  const packageData = {
    packageName: 'Test Car Wash Package',
    packagePrice: '$25.00',
    packageDescription: 'Test package for cleaner assignment',
    packageFeatures: ['Exterior Wash', 'Interior Clean'],
    isActive: true,
    createdAt: admin.firestore.FieldValue.serverTimestamp(),
    updatedAt: admin.firestore.FieldValue.serverTimestamp()
  };
  
  try {
    const docRef = await admin.firestore().collection('packages').add(packageData);
    console.log(`✅ Created package: ${packageData.packageName} (ID: ${docRef.id})`);
    return docRef.id;
  } catch (error) {
    console.error('❌ Failed to create package:', error);
    return null;
  }
}

/**
 * Create test booking (this will trigger the Cloud Function)
 */
async function createTestBooking(customerId, packageId) {
  console.log('📅 Creating test booking...');
  
  const bookingData = {
    bookingId: `test_${Date.now()}`,
    userId: customerId,
    packageId: packageId,
    startDate: TEST_CONFIG.startDate,
    endDate: TEST_CONFIG.endDate,
    location: TEST_CONFIG.location,
    status: 'pending',
    cleaner_id: null,
    autoRenew: false,
    createdAt: admin.firestore.FieldValue.serverTimestamp(),
    updatedAt: admin.firestore.FieldValue.serverTimestamp()
  };
  
  try {
    const docRef = await admin.firestore().collection('bookings').add(bookingData);
    console.log(`✅ Created booking: ${docRef.id}`);
    console.log('🔄 Cloud Function should now trigger automatically...');
    return docRef.id;
  } catch (error) {
    console.error('❌ Failed to create booking:', error);
    return null;
  }
}

/**
 * Check the results of the assignment
 */
async function checkAssignmentResults(bookingId) {
  console.log('🔍 Checking assignment results...');
  
  try {
    // Wait a bit for the Cloud Function to complete
    await new Promise(resolve => setTimeout(resolve, 5000));
    
    // Check booking status
    const bookingDoc = await admin.firestore().collection('bookings').doc(bookingId).get();
    if (bookingDoc.exists) {
      const bookingData = bookingDoc.data();
      console.log('📋 Booking Status:', {
        id: bookingId,
        status: bookingData.status,
        cleaner_id: bookingData.cleaner_id,
        assignment_date: bookingData.assignment_date
      });
    }
    
    // Check assignments collection
    const assignmentsQuery = await admin.firestore()
      .collection('assignments')
      .where('booking_id', '==', bookingId)
      .get();
    
    console.log(`📝 Found ${assignmentsQuery.size} assignment(s):`);
    assignmentsQuery.forEach(doc => {
      const data = doc.data();
      console.log('  - Assignment:', {
        id: doc.id,
        cleaner_id: data.cleaner_id,
        date: data.date,
        status: data.status
      });
    });
    
    // Check cleaner workload
    if (bookingDoc.exists && bookingDoc.data().cleaner_id) {
      const cleanerId = bookingDoc.data().cleaner_id;
      const cleanerDoc = await admin.firestore().collection('users').doc(cleanerId).get();
      
      if (cleanerDoc.exists) {
        const cleanerData = cleanerDoc.data();
        console.log('👷 Cleaner Workload:', {
          name: cleanerData.fullName,
          assigned_dates: cleanerData.assigned_dates
        });
      }
    }
    
  } catch (error) {
    console.error('❌ Error checking results:', error);
  }
}

/**
 * Clean up test data
 */
async function cleanupTestData(bookingId, customerId, packageId) {
  console.log('🧹 Cleaning up test data...');
  
  try {
    // Delete booking
    if (bookingId) {
      await admin.firestore().collection('bookings').doc(bookingId).delete();
      console.log('✅ Deleted test booking');
    }
    
    // Delete assignments
    const assignmentsQuery = await admin.firestore()
      .collection('assignments')
      .where('booking_id', '==', bookingId)
      .get();
    
    for (const doc of assignmentsQuery.docs) {
      await doc.ref.delete();
    }
    console.log(`✅ Deleted ${assignmentsQuery.size} assignment(s)`);
    
    // Delete customer
    if (customerId) {
      await admin.firestore().collection('users').doc(customerId).delete();
      console.log('✅ Deleted test customer');
    }
    
    // Delete package
    if (packageId) {
      await admin.firestore().collection('packages').doc(packageId).delete();
      console.log('✅ Deleted test package');
    }
    
    // Delete test cleaners
    const cleanersQuery = await admin.firestore()
      .collection('users')
      .where('email', 'in', [
        'john.cleaner@test.com',
        'sarah.cleaner@test.com',
        'mike.cleaner@test.com'
      ])
      .get();
    
    for (const doc of cleanersQuery.docs) {
      await doc.ref.delete();
    }
    console.log(`✅ Deleted ${cleanersQuery.size} test cleaner(s)`);
    
  } catch (error) {
    console.error('❌ Error during cleanup:', error);
  }
}

/**
 * Main test function
 */
async function runTest() {
  console.log('🚀 Starting Cleaner Assignment Test...\n');
  
  let customerId = null;
  let packageId = null;
  let bookingId = null;
  
  try {
    // Step 1: Create test data
    const cleaners = await createTestCleaners();
    customerId = await createTestCustomer();
    packageId = await createTestPackage();
    
    if (!customerId || !packageId) {
      throw new Error('Failed to create required test data');
    }
    
    console.log('\n📊 Test data created successfully!');
    console.log(`Cleaners: ${cleaners.length}`);
    console.log(`Customer: ${customerId}`);
    console.log(`Package: ${packageId}\n`);
    
    // Step 2: Create test booking (triggers Cloud Function)
    bookingId = await createTestBooking(customerId, packageId);
    
    if (!bookingId) {
      throw new Error('Failed to create test booking');
    }
    
    // Step 3: Wait and check results
    console.log('\n⏳ Waiting for Cloud Function to complete...');
    await checkAssignmentResults(bookingId);
    
    console.log('\n✅ Test completed successfully!');
    
  } catch (error) {
    console.error('\n❌ Test failed:', error);
  } finally {
    // Step 4: Cleanup (optional - comment out to keep test data)
    console.log('\n🧹 Starting cleanup...');
    await cleanupTestData(bookingId, customerId, packageId);
    console.log('🎉 Test cleanup completed!');
  }
}

// Export for use in Firebase Functions shell
module.exports = {
  runTest,
  createTestCleaners,
  createTestCustomer,
  createTestPackage,
  createTestBooking,
  checkAssignmentResults,
  cleanupTestData
};

// If running directly (for testing purposes)
if (require.main === module) {
  runTest().then(() => {
    console.log('Test script finished');
    process.exit(0);
  }).catch(error => {
    console.error('Test script failed:', error);
    process.exit(1);
  });
}

