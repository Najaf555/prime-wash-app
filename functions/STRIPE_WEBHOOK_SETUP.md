# Stripe Webhook Setup Guide

## Overview
This Firebase Function handles Stripe webhook events for subscription management. It processes the following events:
- `checkout.session.completed`
- `invoice.payment_succeeded`
- `customer.subscription.created`
- `customer.subscription.updated`
- `customer.subscription.deleted`

## Setup Instructions

### 1. Configure Stripe Environment Variables

Set up your Stripe configuration in Firebase Functions:

```bash
# Set Stripe secret key
firebase functions:config:set stripe.secret_key="sk_test_your_stripe_secret_key_here"

# Set Stripe webhook secret
firebase functions:config:set stripe.webhook_secret="whsec_your_webhook_secret_here"
```

### 2. Create Stripe Webhook Endpoint

1. Go to your Stripe Dashboard
2. Navigate to Developers > Webhooks
3. Click "Add endpoint"
4. Set the endpoint URL to: `https://your-region-your-project.cloudfunctions.net/stripeWebhook`
5. Select the following events:
   - `checkout.session.completed`
   - `invoice.payment_succeeded`
   - `customer.subscription.created`
   - `customer.subscription.updated`
   - `customer.subscription.deleted`
6. Copy the webhook signing secret and use it in step 1

### 3. Deploy the Function

```bash
# Deploy only the functions
firebase deploy --only functions

# Or deploy everything
firebase deploy
```

### 4. Test the Webhook

You can test the webhook using Stripe CLI:

```bash
# Install Stripe CLI
stripe listen --forward-to https://your-region-your-project.cloudfunctions.net/stripeWebhook

# In another terminal, trigger test events
stripe trigger checkout.session.completed
stripe trigger invoice.payment_succeeded
stripe trigger customer.subscription.created
```

## Function Features

### Event Handling
- **checkout.session.completed**: Updates user subscription status when checkout is completed
- **invoice.payment_succeeded**: Records payment history and updates user's last payment date
- **customer.subscription.created**: Updates user with new subscription details
- **customer.subscription.updated**: Updates subscription status and period information
- **customer.subscription.deleted**: Marks subscription as canceled

### Data Updates
The function updates the following Firestore collections:

#### Users Collection
- `stripeCustomerId`: Stripe customer ID
- `subscriptionId`: Stripe subscription ID
- `subscriptionStatus`: Current subscription status
- `planId`: Stripe price/plan ID
- `currentPeriodStart`: Subscription period start date
- `currentPeriodEnd`: Subscription period end date
- `lastPaymentDate`: Last successful payment date
- `canceledAt`: Subscription cancellation date
- `updatedAt`: Last update timestamp

#### Payments Collection
- `userId`: User document ID
- `userEmail`: User's email address
- `invoiceId`: Stripe invoice ID
- `subscriptionId`: Stripe subscription ID
- `amount`: Payment amount
- `currency`: Payment currency
- `status`: Payment status
- `paymentDate`: Payment timestamp
- `createdAt`: Record creation timestamp

## Security Features

### Webhook Signature Verification
- Verifies webhook signatures using Stripe's webhook secret
- Prevents unauthorized webhook calls
- Returns 400 error for invalid signatures

### Error Handling
- Comprehensive error logging
- Graceful error handling for each event type
- Continues processing other events if one fails

## Monitoring

### Logs
View function logs in Firebase Console:
```bash
firebase functions:log --only stripeWebhook
```

### Metrics
Monitor function performance in Firebase Console:
- Function execution time
- Memory usage
- Error rates
- Invocation counts

## Troubleshooting

### Common Issues

1. **Webhook signature verification failed**
   - Check if webhook secret is correctly set
   - Verify the webhook endpoint URL

2. **User not found in Firestore**
   - Ensure user email matches between Stripe and Firestore
   - Check if user document exists

3. **Function deployment fails**
   - Verify Node.js version (requires 18)
   - Check if all dependencies are installed

### Debug Mode
Enable debug logging by setting environment variable:
```bash
firebase functions:config:set stripe.debug="true"
```

## Production Considerations

1. **Use Production Stripe Keys**
   - Replace test keys with live keys for production
   - Update webhook endpoint to production URL

2. **Monitor Function Performance**
   - Set up alerts for function failures
   - Monitor execution time and memory usage

3. **Backup Strategy**
   - Consider backing up payment data
   - Implement retry logic for failed operations

4. **Rate Limiting**
   - Stripe webhooks have rate limits
   - Implement proper error handling for rate limit errors 