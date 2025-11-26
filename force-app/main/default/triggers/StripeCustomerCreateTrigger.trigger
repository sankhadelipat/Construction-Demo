trigger StripeCustomerCreateTrigger on Contract(after insert) {
    Set<Id> contactIds = new Set<Id>();

    for (Contract con : Trigger.New) {
        if (con.Contact__c != null) {
            Contact c = [SELECT Id, Stripe_Customer_ID__c FROM Contact WHERE Id = :con.Contact__c LIMIT 1];

            if (c.Stripe_Customer_ID__c == null) {
                contactIds.add(c.Id);
            }
        }
    }

    if (!contactIds.isEmpty()) {
        System.enqueueJob(new StripeCustomerSyncQueueable('CREATE', contactIds));
    }
}
