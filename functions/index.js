const functions = require('firebase-functions');
const admin = require('firebase-admin');

admin.initializeApp();

// Initialize Stripe (will be configured after deployment)
let stripe;
try {
  const stripeConfig = functions.config().stripe;
  if (stripeConfig && stripeConfig.secret_key) {
    stripe = require('stripe')(stripeConfig.secret_key);
  }
} catch (error) {
  console.log('Stripe not configured yet');
}

// Firestore trigger for automatic cleaner assignment when a new booking is created
// This function automatically assigns a cleaner to a car wash booking and creates
// a dedicated task record in the assignments collection
exports.autoAssignCleaner = functions.firestore
  .document('bookings/{bookingId}')
  .onCreate(async (snap, context) => {
    const bookingData = snap.data();
    const bookingId = context.params.bookingId;
    
    console.log('=== AUTO ASSIGN CLEANER TRIGGERED ===');
    console.log('Booking ID:', bookingId);
    console.log('Booking Data:', JSON.stringify(bookingData, null, 2));
    console.log('Field Mapping: user_id, building_id, package_id, date, status, cleaner_id');
    
    try {
      // Extract required fields from booking
      const {
        user_id: customerId,
        package_id,
        date: bookingDate,
        building_id,
        status,
        cleaner_id
      } = bookingData;
      
      // Validate required fields
      if (!customerId || !package_id || !bookingDate || !building_id) {
        console.log('❌ Missing required fields for cleaner assignment');
        console.log('Required: user_id, package_id, date, building_id');
        console.log('Received:', { customerId, package_id, bookingDate, building_id });
        console.log('Full booking data for debugging:', JSON.stringify(bookingData, null, 2));
        return null;
      }
      
      console.log('✅ All required fields present:');
      console.log('   - user_id:', customerId);
      console.log('   - package_id:', package_id);
      console.log('   - date:', bookingDate);
      console.log('   - building_id:', building_id);
      console.log('   - status:', status);
      console.log('   - cleaner_id:', cleaner_id);
      
      // Check if cleaner is already assigned
      if (cleaner_id) {
        console.log('✅ Cleaner already assigned:', cleaner_id);
        return null;
      }
      
      // Get the date for assignment
      let assignmentDate;
      if (bookingDate && bookingDate.toDate) {
        assignmentDate = bookingDate.toDate();
      } else if (bookingDate instanceof Date) {
        assignmentDate = bookingDate;
      } else if (typeof bookingDate === 'string') {
        assignmentDate = new Date(bookingDate);
      } else {
        assignmentDate = new Date();
      }
      
      const dateString = assignmentDate.toISOString().split('T')[0]; // Format: YYYY-MM-DD
      console.log('📅 Assignment date:', dateString);
      
      // Query for available cleaners at the specified building
      const cleanersQuery = await admin.firestore()
        .collection('users')
        .where('userType', '==', 'Cleaner')
        .where('building_id', '==', building_id)
        .get();
      
      if (cleanersQuery.empty) {
        console.log('❌ No cleaners found for building:', building_id);
        await updateBookingStatus(bookingId, 'pending_no_cleaner');
        return null;
      }
      
      console.log(`🔍 Found ${cleanersQuery.size} cleaners for building: ${building_id}`);
      
      // Find the best available cleaner (lowest current load)
      let selectedCleaner = null;
      let selectedCleanerId = null;
      let minLoad = Infinity;
      
      console.log('🔍 Analyzing cleaner availability and workload...');
      
      for (const cleanerDoc of cleanersQuery.docs) {
        const cleanerData = cleanerDoc.data();
        const cleanerId = cleanerDoc.id;
        const cleanerName = cleanerData.fullName || cleanerData.name || 'Unknown';
        const cleanerEmail = cleanerData.email || 'No email';
        
        // Get current load for this cleaner on the assignment date
        const assignedDates = cleanerData.assigned_dates || {};
        const currentLoad = assignedDates[dateString] || 0;
        const maxCarsPerDay = cleanerData.max_cars_per_day || 5;
        
        console.log(`👷 Cleaner ${cleanerId} (${cleanerName} - ${cleanerEmail}): ${currentLoad}/${maxCarsPerDay} cars on ${dateString}`);
        
        // Check if cleaner has capacity
        if (currentLoad < maxCarsPerDay) {
          // Prefer cleaner with lower load (better distribution)
          if (currentLoad < minLoad) {
            minLoad = currentLoad;
            selectedCleaner = cleanerData;
            selectedCleanerId = cleanerId;
            console.log(`   ✅ Selected as candidate (current load: ${currentLoad})`);
          }
        } else {
          console.log(`   ❌ At full capacity (${currentLoad}/${maxCarsPerDay})`);
        }
      }
      
      if (!selectedCleaner) {
        console.log('❌ No cleaners available for the specified date');
        await updateBookingStatus(bookingId, 'pending_no_cleaner');
        return null;
      }
      
      console.log(`✅ Selected cleaner: ${selectedCleanerId} (current load: ${minLoad})`);
      
      // Use transaction to ensure atomicity and handle race conditions
      const result = await admin.firestore().runTransaction(async (transaction) => {
        // Re-read the cleaner document to get the latest data
        const cleanerRef = admin.firestore().collection('users').doc(selectedCleanerId);
        const cleanerDoc = await transaction.get(cleanerRef);
        
        if (!cleanerDoc.exists) {
          throw new Error('Cleaner document no longer exists');
        }
        
        const currentCleanerData = cleanerDoc.data();
        const currentAssignedDates = currentCleanerData.assigned_dates || {};
        const currentLoad = currentAssignedDates[dateString] || 0;
        const maxCarsPerDay = currentCleanerData.max_cars_per_day || 5;
        
        // Double-check capacity (race condition protection)
        if (currentLoad >= maxCarsPerDay) {
          throw new Error(`Cleaner ${selectedCleanerId} is now at full capacity for ${dateString}`);
        }
        
        // Update cleaner's assigned dates
        const updatedAssignedDates = {
          ...currentAssignedDates,
          [dateString]: currentLoad + 1
        };
        
        transaction.update(cleanerRef, {
          assigned_dates: updatedAssignedDates,
          updatedAt: admin.firestore.FieldValue.serverTimestamp()
        });
        
        // Update booking with cleaner assignment
        const bookingRef = admin.firestore().collection('bookings').doc(bookingId);
        transaction.update(bookingRef, {
          cleaner_id: selectedCleanerId,
          status: 'scheduled',
          assignment_date: dateString,
          updatedAt: admin.firestore.FieldValue.serverTimestamp()
        });
        
        // Create assignment record in the assignments collection
        const assignmentRef = admin.firestore().collection('assignments').doc();
        transaction.set(assignmentRef, {
          assignment_id: assignmentRef.id,
          cleaner_id: selectedCleanerId,
          booking_id: bookingId,
          user_id: customerId,
          package_id: package_id,
          building_id: building_id,
          date: dateString,
          status: 'assigned',
          created_at: admin.firestore.FieldValue.serverTimestamp(),
          updated_at: admin.firestore.FieldValue.serverTimestamp()
        });
        
        return {
          cleanerId: selectedCleanerId,
          assignmentId: assignmentRef.id,
          newLoad: currentLoad + 1
        };
      });
      
      console.log('✅ Cleaner assignment completed successfully!');
      console.log('Cleaner ID:', result.cleanerId);
      console.log('Assignment ID:', result.assignmentId);
      console.log('New load for date:', result.newLoad);
      
      // Log final assignment summary
      console.log('\n🎯 === FINAL ASSIGNMENT SUMMARY ===');
      console.log('📋 Location Details:');
      console.log('   - Building ID:', building_id);
      console.log('   - Assignment Date:', dateString);
      console.log('   - Customer ID:', customerId);
      console.log('   - Package ID:', package_id);
      console.log('👷 Cleaner Details:');
      console.log('   - Cleaner ID:', result.cleanerId);
      console.log('   - Previous Load:', minLoad);
      console.log('   - New Load:', result.newLoad);
      console.log('   - Max Capacity:', selectedCleaner.max_cars_per_day || 5);
      console.log('📝 Assignment Record:');
      console.log('   - Assignment ID:', result.assignmentId);
      console.log('   - Status: assigned');
      console.log('   - Created at:', new Date().toISOString());
      console.log('🎉 === ASSIGNMENT PROCESS COMPLETED ===\n');
      
      return result;
      
    } catch (error) {
      console.error('❌ Error in autoAssignCleaner:', error);
      
      // Update booking status to indicate assignment failed
      try {
        await updateBookingStatus(bookingId, 'assignment_failed');
      } catch (updateError) {
        console.error('Failed to update booking status:', updateError);
      }
      
      throw error;
    }
  });

// Helper function to update booking status
// This function safely updates the status of a booking document
async function updateBookingStatus(bookingId, status) {
  try {
    console.log(`📝 Updating booking ${bookingId} status to: ${status}`);
    
    await admin.firestore()
      .collection('bookings')
      .doc(bookingId)
      .update({
        status: status,
        updatedAt: admin.firestore.FieldValue.serverTimestamp()
      });
    
    console.log(`✅ Successfully updated booking ${bookingId} status to: ${status}`);
  } catch (error) {
    console.error(`❌ Failed to update booking ${bookingId} status:`, error);
    throw error; // Re-throw to allow calling function to handle
  }
}

// Firestore trigger for recurring package assignments
exports.assignRecurringPackage = functions.firestore
  .document('bookings/{bookingId}')
  .onCreate(async (snap, context) => {
    const bookingData = snap.data();
    const bookingId = context.params.bookingId;
    
    console.log('=== RECURRING PACKAGE ASSIGNMENT CHECK ===');
    console.log('Booking ID:', bookingId);
    
    try {
      const { autoRenew, startDate, endDate, building_id, user_id: customerId, package_id } = bookingData;
      
      // Only process recurring packages
      if (!autoRenew || !startDate || !endDate) {
        console.log('⏭️ Not a recurring package, skipping');
        return null;
      }
      
      console.log('🔄 Processing recurring package assignment');
      
      // Generate dates for the recurring period
      const start = startDate.toDate();
      const end = endDate.toDate();
      const dates = [];
      
      let currentDate = new Date(start);
      while (currentDate <= end) {
        dates.push(new Date(currentDate));
        currentDate.setDate(currentDate.getDate() + 7); // Weekly recurrence
      }
      
      console.log(`📅 Generated ${dates.length} dates for recurring package`);
      
      // Process each date
      const results = [];
      for (const date of dates) {
        const dateString = date.toISOString().split('T')[0];
        console.log(`📅 Processing date: ${dateString}`);
        
        try {
          // Find available cleaner for this date
          const cleanerResult = await findAvailableCleaner(building_id, dateString);
          
          if (cleanerResult) {
            // Create assignment for this date
            const assignmentRef = admin.firestore().collection('assignments').doc();
            await assignmentRef.set({
              assignment_id: assignmentRef.id,
              cleaner_id: cleanerResult.cleanerId,
              booking_id: bookingId,
              user_id: customerId,
              package_id: package_id,
              building_id: building_id,
              date: dateString,
              status: 'assigned',
              is_recurring: true,
              created_at: admin.firestore.FieldValue.serverTimestamp(),
              updated_at: admin.firestore.FieldValue.serverTimestamp()
            });
            
            // Update cleaner's assigned dates
            await updateCleanerAssignment(cleanerResult.cleanerId, dateString);
            
            results.push({
              date: dateString,
              cleanerId: cleanerResult.cleanerId,
              assignmentId: assignmentRef.id,
              status: 'assigned'
            });
            
            console.log(`✅ Assigned cleaner ${cleanerResult.cleanerId} for ${dateString}`);
          } else {
            results.push({
              date: dateString,
              status: 'no_cleaner_available'
            });
            console.log(`❌ No cleaner available for ${dateString}`);
          }
        } catch (error) {
          console.error(`Error processing date ${dateString}:`, error);
          results.push({
            date: dateString,
            status: 'error',
            error: error.message
          });
        }
      }
      
      console.log('🔄 Recurring package assignment completed');
      console.log('Results:', JSON.stringify(results, null, 2));
      
      return results;
      
    } catch (error) {
      console.error('❌ Error in assignRecurringPackage:', error);
      throw error;
    }
  });

// Helper function to find available cleaner for recurring packages
// This function finds a cleaner with available capacity for a specific date and building
async function findAvailableCleaner(building_id, dateString) {
  const cleanersQuery = await admin.firestore()
    .collection('users')
    .where('userType', '==', 'Cleaner')
    .where('building_id', '==', building_id)
    .get();
  
  if (cleanersQuery.empty) {
    console.log(`❌ No cleaners found for building: ${building_id}`);
    return null;
  }
  
  let selectedCleanerId = null;
  let minLoad = Infinity;
  
  console.log(`🔍 Finding available cleaner for ${dateString} at building ${building_id}`);
  
  for (const cleanerDoc of cleanersQuery.docs) {
    const cleanerData = cleanerDoc.data();
    const cleanerId = cleanerDoc.id;
    const cleanerName = cleanerData.fullName || cleanerData.name || 'Unknown';
    
    const assignedDates = cleanerData.assigned_dates || {};
    const currentLoad = assignedDates[dateString] || 0;
    const maxCarsPerDay = cleanerData.max_cars_per_day || 5;
    
    console.log(`👷 Cleaner ${cleanerId} (${cleanerName}): ${currentLoad}/${maxCarsPerDay} cars on ${dateString}`);
    
    if (currentLoad < maxCarsPerDay && currentLoad < minLoad) {
      minLoad = currentLoad;
      selectedCleanerId = cleanerId;
      console.log(`   ✅ Selected as candidate (current load: ${currentLoad})`);
    } else if (currentLoad >= maxCarsPerDay) {
      console.log(`   ❌ At full capacity (${currentLoad}/${maxCarsPerDay})`);
    }
  }
  
  if (selectedCleanerId) {
    console.log(`✅ Found available cleaner: ${selectedCleanerId} (load: ${minLoad})`);
    return { cleanerId: selectedCleanerId, currentLoad: minLoad };
  } else {
    console.log(`❌ No available cleaners found for ${dateString}`);
    return null;
  }
}

// Helper function to update cleaner assignment for recurring packages
// This function safely increments a cleaner's assigned_dates for a specific date
async function updateCleanerAssignment(cleanerId, dateString) {
  try {
    console.log(`🔄 Updating cleaner assignment: ${cleanerId} for ${dateString}`);
    
    const cleanerRef = admin.firestore().collection('users').doc(cleanerId);
    const cleanerDoc = await cleanerRef.get();
    
    if (cleanerDoc.exists) {
      const cleanerData = cleanerDoc.data();
      const assignedDates = cleanerData.assigned_dates || {};
      const currentLoad = assignedDates[dateString] || 0;
      const maxCarsPerDay = cleanerData.max_cars_per_day || 5;
      
      // Safety check to prevent overbooking
      if (currentLoad >= maxCarsPerDay) {
        console.log(`❌ Cleaner ${cleanerId} is already at full capacity for ${dateString}`);
        throw new Error(`Cleaner ${cleanerId} is at full capacity for ${dateString}`);
      }
      
      const newLoad = currentLoad + 1;
      console.log(`📊 Updating cleaner ${cleanerId}: ${currentLoad} → ${newLoad} cars on ${dateString}`);
      
      await cleanerRef.update({
        [`assigned_dates.${dateString}`]: newLoad,
        updatedAt: admin.firestore.FieldValue.serverTimestamp()
      });
      
      console.log(`✅ Successfully updated cleaner ${cleanerId} assignment for ${dateString}`);
    } else {
      console.log(`❌ Cleaner document ${cleanerId} not found`);
      throw new Error(`Cleaner document ${cleanerId} not found`);
    }
  } catch (error) {
    console.error(`❌ Error updating cleaner assignment: ${error.message}`);
    throw error;
  }
}

exports.deleteUser = functions.https.onCall(async (data, context) => {
  // Check if the request is authenticated
  if (!context.auth) {
    throw new functions.https.HttpsError('unauthenticated', 'User must be authenticated');
  }

  // Check if the user is an admin
  const adminUid = context.auth.uid;
  const adminDoc = await admin.firestore().collection('users').doc(adminUid).get();
  const adminData = adminDoc.data();
  
  if (!adminData || adminData.userType !== 'admin') {
    throw new functions.https.HttpsError('permission-denied', 'Only admins can delete users');
  }

  const { uid, email } = data;

  if (!uid) {
    throw new functions.https.HttpsError('invalid-argument', 'User UID is required');
  }

  try {
    // Delete the user from Firebase Authentication
    await admin.auth().deleteUser(uid);
    
    console.log(`User deleted from Firebase Auth: ${email} (UID: ${uid})`);
    
    return {
      success: true,
      message: `User ${email} deleted successfully from Firebase Authentication`
    };
  } catch (error) {
    console.error('Error deleting user from Firebase Auth:', error);
    throw new functions.https.HttpsError('internal', 'Failed to delete user from Firebase Authentication', error);
  }
});

// Stripe Webhook Handler for Subscription Events
exports.stripeWebhook = functions.https.onRequest(async (req, res) => {
  // Check if Stripe is configured
  if (!stripe) {
    console.error('Stripe is not configured. Please set up Stripe configuration.');
    return res.status(500).json({ error: 'Stripe not configured' });
  }

  const sig = req.headers['stripe-signature'];
  const webhookSecret = functions.config().stripe?.webhook_secret;

  if (!webhookSecret) {
    console.error('Stripe webhook secret is not configured.');
    return res.status(500).json({ error: 'Webhook secret not configured' });
  }

  let event;

  try {
    // Verify the webhook signature
    event = stripe.webhooks.constructEvent(req.rawBody, sig, webhookSecret);
  } catch (err) {
    console.error('Webhook signature verification failed:', err.message);
    return res.status(400).send(`Webhook Error: ${err.message}`);
  }

  // Handle the event
  try {
    switch (event.type) {
      case 'checkout.session.completed':
        await handleCheckoutSessionCompleted(event.data.object);
        break;
      
      case 'invoice.payment_succeeded':
        await handleInvoicePaymentSucceeded(event.data.object);
        break;
      
      case 'customer.subscription.created':
        await handleSubscriptionCreated(event.data.object);
        break;
      
      case 'customer.subscription.updated':
        await handleSubscriptionUpdated(event.data.object);
        break;
      
      case 'customer.subscription.deleted':
        await handleSubscriptionDeleted(event.data.object);
        break;
      
      default:
        console.log(`Unhandled event type: ${event.type}`);
    }

    // Log the event
    console.log(`Stripe webhook event processed: ${event.type}`, {
      eventId: event.id,
      eventType: event.type,
      timestamp: new Date().toISOString(),
      objectId: event.data.object.id
    });

    res.json({ received: true });
  } catch (error) {
    console.error('Error processing webhook event:', error);
    res.status(500).json({ error: 'Webhook processing failed' });
  }
});

// Event handlers
async function handleCheckoutSessionCompleted(session) {
  console.log('Checkout session completed:', {
    sessionId: session.id,
    customerId: session.customer,
    subscriptionId: session.subscription,
    amount: session.amount_total,
    currency: session.currency,
    status: session.status
  });

  // Update user subscription status in Firestore
  if (session.customer) {
    try {
      const customer = await stripe.customers.retrieve(session.customer);
      if (customer.email) {
        const userQuery = await admin.firestore()
          .collection('users')
          .where('email', '==', customer.email)
          .limit(1)
          .get();

        if (!userQuery.empty) {
          const userDoc = userQuery.docs[0];
          await userDoc.ref.update({
            stripeCustomerId: session.customer,
            subscriptionId: session.subscription,
            subscriptionStatus: 'active',
            lastPaymentDate: admin.firestore.FieldValue.serverTimestamp(),
            updatedAt: admin.firestore.FieldValue.serverTimestamp()
          });
          console.log(`Updated user subscription for: ${customer.email}`);
        }
      }
    } catch (error) {
      console.error('Error updating user subscription:', error);
    }
  }
}

async function handleInvoicePaymentSucceeded(invoice) {
  console.log('Invoice payment succeeded:', {
    invoiceId: invoice.id,
    customerId: invoice.customer,
    subscriptionId: invoice.subscription,
    amount: invoice.amount_paid,
    currency: invoice.currency,
    status: invoice.status
  });

  // Update user payment history
  if (invoice.customer) {
    try {
      const customer = await stripe.customers.retrieve(invoice.customer);
      if (customer.email) {
        const userQuery = await admin.firestore()
          .collection('users')
          .where('email', '==', customer.email)
          .limit(1)
          .get();

        if (!userQuery.empty) {
          const userDoc = userQuery.docs[0];
          
          // Add payment record
          await admin.firestore()
            .collection('payments')
            .add({
              userId: userDoc.id,
              userEmail: customer.email,
              invoiceId: invoice.id,
              subscriptionId: invoice.subscription,
              amount: invoice.amount_paid,
              currency: invoice.currency,
              status: 'succeeded',
              paymentDate: admin.firestore.FieldValue.serverTimestamp(),
              createdAt: admin.firestore.FieldValue.serverTimestamp()
            });

          // Update user's last payment date
          await userDoc.ref.update({
            lastPaymentDate: admin.firestore.FieldValue.serverTimestamp(),
            updatedAt: admin.firestore.FieldValue.serverTimestamp()
          });

          console.log(`Payment recorded for user: ${customer.email}`);
        }
      }
    } catch (error) {
      console.error('Error recording payment:', error);
    }
  }
}

async function handleSubscriptionCreated(subscription) {
  console.log('Subscription created:', {
    subscriptionId: subscription.id,
    customerId: subscription.customer,
    status: subscription.status,
    currentPeriodStart: new Date(subscription.current_period_start * 1000),
    currentPeriodEnd: new Date(subscription.current_period_end * 1000),
    planId: subscription.items.data[0]?.price.id
  });

  // Update user subscription details
  if (subscription.customer) {
    try {
      const customer = await stripe.customers.retrieve(subscription.customer);
      if (customer.email) {
        const userQuery = await admin.firestore()
          .collection('users')
          .where('email', '==', customer.email)
          .limit(1)
          .get();

        if (!userQuery.empty) {
          const userDoc = userQuery.docs[0];
          await userDoc.ref.update({
            subscriptionId: subscription.id,
            subscriptionStatus: subscription.status,
            planId: subscription.items.data[0]?.price.id,
            currentPeriodStart: new Date(subscription.current_period_start * 1000),
            currentPeriodEnd: new Date(subscription.current_period_end * 1000),
            updatedAt: admin.firestore.FieldValue.serverTimestamp()
          });
          console.log(`Subscription created for user: ${customer.email}`);
        }
      }
    } catch (error) {
      console.error('Error updating subscription creation:', error);
    }
  }
}

async function handleSubscriptionUpdated(subscription) {
  console.log('Subscription updated:', {
    subscriptionId: subscription.id,
    customerId: subscription.customer,
    status: subscription.status,
    currentPeriodStart: new Date(subscription.current_period_start * 1000),
    currentPeriodEnd: new Date(subscription.current_period_end * 1000),
    planId: subscription.items.data[0]?.price.id
  });

  // Update user subscription details
  if (subscription.customer) {
    try {
      const customer = await stripe.customers.retrieve(subscription.customer);
      if (customer.email) {
        const userQuery = await admin.firestore()
          .collection('users')
          .where('email', '==', customer.email)
          .limit(1)
          .get();

        if (!userQuery.empty) {
          const userDoc = userQuery.docs[0];
          await userDoc.ref.update({
            subscriptionStatus: subscription.status,
            planId: subscription.items.data[0]?.price.id,
            currentPeriodStart: new Date(subscription.current_period_start * 1000),
            currentPeriodEnd: new Date(subscription.current_period_end * 1000),
            updatedAt: admin.firestore.FieldValue.serverTimestamp()
          });
          console.log(`Subscription updated for user: ${customer.email}`);
        }
      }
    } catch (error) {
      console.error('Error updating subscription:', error);
    }
  }
}

async function handleSubscriptionDeleted(subscription) {
  console.log('Subscription deleted:', {
    subscriptionId: subscription.id,
    customerId: subscription.customer,
    status: subscription.status,
    canceledAt: subscription.canceled_at ? new Date(subscription.canceled_at * 1000) : null
  });

  // Update user subscription status
  if (subscription.customer) {
    try {
      const customer = await stripe.customers.retrieve(subscription.customer);
      if (customer.email) {
        const userQuery = await admin.firestore()
          .collection('users')
          .where('email', '==', customer.email)
          .limit(1)
          .get();

        if (!userQuery.empty) {
          const userDoc = userQuery.docs[0];
          await userDoc.ref.update({
            subscriptionStatus: 'canceled',
            canceledAt: subscription.canceled_at ? new Date(subscription.canceled_at * 1000) : null,
            updatedAt: admin.firestore.FieldValue.serverTimestamp()
          });
          console.log(`Subscription canceled for user: ${customer.email}`);
        }
      }
    } catch (error) {
      console.error('Error updating subscription cancellation:', error);
    }
  }
}