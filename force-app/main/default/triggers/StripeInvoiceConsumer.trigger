trigger StripeInvoiceConsumer on Stripe_Capture_Invoice__e(after insert) {
    for (Stripe_Capture_Invoice__e event : Trigger.New) {
        System.enqueueJob(new StripeInvoiceQueueable(event.Stripe_Invoice_ID__c));
    }
}
