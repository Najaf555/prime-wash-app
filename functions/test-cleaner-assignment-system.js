const admin = require('firebase-admin');

// Initialize Firebase Admin (you'll need to set up service account)
// admin.initializeApp({
//   credential: admin.credential.applicationDefault(),
//   projectId: 'your-project-id'
// });

/**
 * Test script for the Cleaner Assignment System
 * 
 * This script simulates the data flow and tests the system:
 * 1. Creates test cleaners with proper data structure
 * 2. Creates test bookings to trigger the cloud function
 * 3. Verifies assignments are created correctly
 * 4. Cleans up test data
 */

async function testCleanerAssignmentSystem() {
  console.log('🧪 === TESTING CLEANER ASSIGNMENT SYSTEM ===\n');
  
  try {
    // Step 1: Create test cleaners
    console.log('👷 Step 1: Creating test cleaners...');
    const testCleaners = await createTestCleaners();
    console.log(`✅ Created ${testCleaners.length} test cleaners\n`);
    
    // Step 2: Create test bookings
    console.log('📅 Step 2: Creating test bookings...');
    const testBookings = await createTestBookings();
    console.log(`✅ Created ${testBookings.length} test bookings\n`);
    
    // Step 3: Wait for cloud function to process
    console.log('⏳ Step 3: Waiting for cloud function processing...');
    await wait(5000); // Wait 5 seconds for function to process
    
    // Step 4: Verify assignments
    console.log('🔍 Step 4: Verifying assignments...');
    await verifyAssignments(testBookings);
    
    // Step 5: Clean up test data
    console.log('🧹 Step 5: Cleaning up test data...');
    await cleanupTestData(testCleaners, testBookings);
    
    console.log('\n🎉 === TEST COMPLETED SUCCESSFULLY ===');
    
  } catch (error) {
    console.error('❌ Test failed:', error);
  }
}

async function createTestCleaners() {
  const cleaners = [
    {
      id: 'test_cleaner_001',
      data: {
        userType: 'Cleaner',
        building_id: 'test_building_001',
        max_cars_per_day: 5,
        assigned_dates: {},
        fullName: 'Test Cleaner 1',
        email: 'cleaner1@test.com',
        createdAt: admin.firestore.FieldValue.serverTimestamp()
      }
    },
    {
      id: 'test_cleaner_002',
      data: {
        userType: 'Cleaner',
        building_id: 'test_building_001',
        max_cars_per_day: 5,
        assigned_dates: {},
        fullName: 'Test Cleaner 2',
        email: 'cleaner2@test.com',
        createdAt: admin.firestore.FieldValue.serverTimestamp()
      }
    }
  ];
  
  const createdCleaners = [];
  for (const cleaner of cleaners) {
    await admin.firestore()
      .collection('users')
      .doc(cleaner.id)
      .set(cleaner.data);
    
    createdCleaners.push(cleaner.id);
    console.log(`   ✅ Created cleaner: ${cleaner.id} (${cleaner.data.fullName})`);
  }
  
  return createdCleaners;
}

async function createTestBookings() {
  const today = new Date();
  const tomorrow = new Date(today);
  tomorrow.setDate(tomorrow.getDate() + 1);
  
  const bookings = [
    {
      id: 'test_booking_001',
      data: {
        user_id: 'test_customer_001',
        building_id: 'test_building_001',
        package_id: 'test_package_001',
        date: today.toISOString().split('T')[0], // YYYY-MM-DD format
        status: 'pending',
        cleaner_id: null,
        packageName: 'Test Package 1',
        amount: 2500, // $25.00 in cents
        createdAt: admin.firestore.FieldValue.serverTimestamp()
      }
    },
    {
      id: 'test_booking_002',
      data: {
        user_id: 'test_customer_002',
        building_id: 'test_building_001',
        package_id: 'test_package_002',
        date: tomorrow.toISOString().split('T')[0],
        status: 'pending',
        cleaner_id: null,
        packageName: 'Test Package 2',
        amount: 3000, // $30.00 in cents
        createdAt: admin.firestore.FieldValue.serverTimestamp()
      }
    }
  ];
  
  const createdBookings = [];
  for (const booking of bookings) {
    await admin.firestore()
      .collection('bookings')
      .doc(booking.id)
      .set(booking.data);
    
    createdBookings.push(booking.id);
    console.log(`   ✅ Created booking: ${booking.id} for ${booking.data.date}`);
  }
  
  return createdBookings;
}

async function verifyAssignments(bookingIds) {
  for (const bookingId of bookingIds) {
    console.log(`\n🔍 Verifying assignment for booking: ${bookingId}`);
    
    // Check booking status
    const bookingDoc = await admin.firestore()
      .collection('bookings')
      .doc(bookingId)
      .get();
    
    if (bookingDoc.exists) {
      const bookingData = bookingDoc.data();
      console.log(`   📋 Booking Status: ${bookingData.status}`);
      console.log(`   👷 Assigned Cleaner: ${bookingData.cleaner_id || 'None'}`);
      
      if (bookingData.cleaner_id) {
        // Check assignment record
        const assignmentsQuery = await admin.firestore()
          .collection('assignments')
          .where('booking_id', '==', bookingId)
          .get();
        
        if (!assignmentsQuery.empty) {
          const assignment = assignmentsQuery.docs[0].data();
          console.log(`   ✅ Assignment Record Found:`);
          console.log(`      - Assignment ID: ${assignment.assignment_id}`);
          console.log(`      - Cleaner ID: ${assignment.cleaner_id}`);
          console.log(`      - Status: ${assignment.status}`);
          console.log(`      - Date: ${assignment.date}`);
        } else {
          console.log(`   ❌ No assignment record found`);
        }
        
        // Check cleaner workload
        const cleanerDoc = await admin.firestore()
          .collection('users')
          .doc(bookingData.cleaner_id)
          .get();
        
        if (cleanerDoc.exists) {
          const cleanerData = cleanerDoc.data();
          const assignedDates = cleanerData.assigned_dates || {};
          const date = bookingData.date || new Date().toISOString().split('T')[0];
          const workload = assignedDates[date] || 0;
          
          console.log(`   👷 Cleaner Workload:`);
          console.log(`      - Name: ${cleanerData.fullName}`);
          console.log(`      - Date: ${date}`);
          console.log(`      - Current Load: ${workload}`);
          console.log(`      - Max Capacity: ${cleanerData.max_cars_per_day}`);
        }
      } else {
        console.log(`   ⚠️ No cleaner assigned yet`);
      }
    } else {
      console.log(`   ❌ Booking document not found`);
    }
  }
}

async function cleanupTestData(cleanerIds, bookingIds) {
  console.log('   🧹 Cleaning up test data...');
  
  // Delete test cleaners
  for (const cleanerId of cleanerIds) {
    await admin.firestore()
      .collection('users')
      .doc(cleanerId)
      .delete();
    console.log(`      ✅ Deleted cleaner: ${cleanerId}`);
  }
  
  // Delete test bookings
  for (const bookingId of bookingIds) {
    await admin.firestore()
      .collection('bookings')
      .doc(bookingId)
      .delete();
    console.log(`      ✅ Deleted booking: ${bookingId}`);
  }
  
  // Delete test assignments
  const assignmentsQuery = await admin.firestore()
    .collection('assignments')
    .where('booking_id', 'in', bookingIds)
    .get();
  
  for (const doc of assignmentsQuery.docs) {
    await doc.ref.delete();
    console.log(`      ✅ Deleted assignment: ${doc.id}`);
  }
  
  console.log('   ✅ Test data cleanup completed');
}

function wait(ms) {
  return new Promise(resolve => setTimeout(resolve, ms));
}

// Export for use in other files
module.exports = {
  testCleanerAssignmentSystem,
  createTestCleaners,
  createTestBookings,
  verifyAssignments,
  cleanupTestData
};

// Run test if this file is executed directly
if (require.main === module) {
  console.log('⚠️ This test script requires Firebase Admin setup.');
  console.log('Please configure your service account and uncomment the initialization code.');
  console.log('Then run: node test-cleaner-assignment-system.js');
  
  // Uncomment the line below to run the test
  // testCleanerAssignmentSystem();
}
