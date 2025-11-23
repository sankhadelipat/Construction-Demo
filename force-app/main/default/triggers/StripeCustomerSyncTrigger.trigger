trigger StripeCustomerSyncTrigger on Contact(after insert, after update, after delete) {
    if (StripeTriggerHandler.isBypassEnabled('Contact')) {
        return;
    }
    
    if (Trigger.isAfter) {
        if (Trigger.isInsert) {
            System.enqueueJob(new StripeCustomerSyncQueueable('CREATE', Trigger.newMap.keySet()));
        } else if (Trigger.isUpdate) {
            StripeCustomerSyncHandler.syncCustomers(Trigger.newMap, Trigger.oldMap);
        } else if (Trigger.isDelete) {
            System.enqueueJob(new StripeCustomerSyncQueueable('DELETE', Trigger.oldMap.keySet()));
        }
    }
}
