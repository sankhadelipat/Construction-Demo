trigger StripeInvoiceSyncTrigger on Invoice__c(after insert) {
    if (StripeTriggerHandler.isBypassEnabled('Invoice__c')) {
        return;
    }

    if (Trigger.isAfter) {
        if (Trigger.isInsert) {
            System.enqueueJob(new StripeInvoiceSyncQueueable('CREATE', Trigger.newMap.keySet()));
        }
    }
}
