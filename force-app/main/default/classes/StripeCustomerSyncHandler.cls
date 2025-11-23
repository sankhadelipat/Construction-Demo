public class StripeCustomerSyncHandler {
    // List of fields to monitor for changes
    private static final Set<String> MONITORED_FIELDS = new Set<String>{
        'FirstName',
        'LastName',
        'Email',
        'Phone',
        'MailingStreet',
        'MailingCity',
        'MailingState',
        'MailingPostalCode',
        'MailingCountry'
    };

    public static void syncCustomers(Map<Id, Contact> oldMap, Map<Id, Contact> newMap) {
        Set<Id> contactIds = new Set<Id>();

        for (Id contactId : newMap.keySet()) {
            Contact newContact = newMap.get(contactId);
            Contact oldContact = oldMap.get(contactId);

            Boolean needsSync = false;

            // Check if any monitored fields have changed
            for (String fieldName : MONITORED_FIELDS) {
                if (newContact.get(fieldName) != oldContact.get(fieldName)) {
                    needsSync = true;
                    break;
                }
            }

            if (needsSync) {
                contactIds.add(contactId);
            }

            if (!contactIds.isEmpty()) {
                // Enqueue the Queueable job for updating Stripe customers
                System.enqueueJob(new StripeCustomerSyncQueueable('UPDATE', contactIds));
            }
        }
    }
}
