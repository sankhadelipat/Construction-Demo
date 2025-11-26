public class StripeCustomerSyncQueueable implements Queueable, Database.AllowsCallouts {
    private static final StripeAuth__c STRIPE_AUTH = StripeAuth__c.getOrgDefaults();
    private static final String STRIPE_API_URL = STRIPE_AUTH.API_URL__c;
    private static final String SECRET_KEY = STRIPE_AUTH.SECRET_KEY__c;

    private String operation; // 'CREATE' or 'UPDATE' or 'DELETE'
    private Set<Id> contactIds;

    public StripeCustomerSyncQueueable(String op, Set<Id> ids) {
        this.operation = op;
        this.contactIds = ids;
    }

    public void execute(QueueableContext context) {
        List<Contact> contactsToUpdate = new List<Contact>();

        // Fetch contacts based on provided IDs
        List<Contact> contacts = [
            SELECT
                Id,
                FirstName,
                LastName,
                Email,
                Phone,
                Stripe_Customer_ID__c,
                MailingStreet,
                MailingCity,
                MailingState,
                MailingPostalCode,
                MailingCountry
            FROM Contact
            WHERE Id IN :contactIds
            ALL ROWS
        ];

        try {
            Http http = new Http();

            for (Contact con : contacts) {
                HttpRequest req = new HttpRequest();

                if (operation == 'CREATE' && con.Stripe_Customer_ID__c == null) {
                    req.setEndpoint(STRIPE_API_URL + '/customers');
                    req.setMethod('POST');

                    Map<String, String> params = new Map<String, String>{
                        'name' => con.FirstName != null ? con.FirstName + ' ' + con.LastName : con.LastName,
                        'email' => con.Email,
                        'phone' => con.Phone,
                        'metadata[salesforce_contact_id]' => con.Id
                    };

                    if (con.MailingStreet != null || con.MailingCity != null) {
                        Map<String, String> address = new Map<String, String>();
                        if (con.MailingStreet != null)
                            address.put('line1', con.MailingStreet);
                        if (con.MailingCity != null)
                            address.put('city', con.MailingCity);
                        if (con.MailingState != null)
                            address.put('state', con.MailingState);
                        if (con.MailingPostalCode != null)
                            address.put('postal_code', con.MailingPostalCode);
                        if (con.MailingCountry != null)
                            address.put('country', con.MailingCountry);

                        params.put('address', JSON.serialize(address));
                    }
                    req.setBody(encodeParams(params));
                } else if (operation == 'UPDATE' && con.Stripe_Customer_ID__c != null) {
                    req.setEndpoint(STRIPE_API_URL + '/customers/' + con.Stripe_Customer_ID__c);
                    req.setMethod('POST');

                    Map<String, String> params = new Map<String, String>{
                        'name' => con.FirstName != null ? con.FirstName + ' ' + con.LastName : con.LastName,
                        'email' => con.Email,
                        'phone' => con.Phone
                    };
                    req.setBody(encodeParams(params));
                } else if (operation == 'DELETE' && con.Stripe_Customer_ID__c != null) {
                    req.setEndpoint(STRIPE_API_URL + '/customers/' + con.Stripe_Customer_ID__c);
                    req.setMethod('DELETE');
                }

                req.setHeader('Authorization', 'Basic ' + EncodingUtil.base64Encode(Blob.valueOf(SECRET_KEY + ':')));
                req.setHeader('Content-Type', 'application/x-www-form-urlencoded');

                HttpResponse res = http.send(req);

                if (res.getStatusCode() == 200) {
                    // Parse response to get Stripe Customer ID
                    Map<String, Object> responseMap = (Map<String, Object>) JSON.deserializeUntyped(res.getBody());

                    if (operation == 'CREATE' || operation == 'UPDATE') {
                        con.Stripe_Customer_ID__c = (String) responseMap.get('id');
                        contactsToUpdate.add(con);
                    }
                } else {
                    System.debug(
                        'Error during ' + operation + ' for Contact ' + con.Id + ': ' + res.getStatusCode() + ' - ' + res.getBody()
                    );
                    throw new CalloutException('Stripe API call failed with status ' + res.getStatusCode());
                }
            }
        } catch (Exception e) {
            System.debug('Exception occurred: ' + e.getMessage());
            throw e;
        } finally {
            StripeTriggerHandler.enableBypass('Contact');
            if (!contactsToUpdate.isEmpty()) {
                update contactsToUpdate;
            }
            StripeTriggerHandler.disableBypass('Contact');
        }
    }

    private static String encodeParams(Map<String, String> params) {
        List<String> encodedParams = new List<String>();
        for (String key : params.keySet()) {
            if (params.get(key) != null) {
                encodedParams.add(EncodingUtil.urlEncode(key, 'UTF-8') + '=' + EncodingUtil.urlEncode(params.get(key), 'UTF-8'));
            }
        }
        return String.join(encodedParams, '&');
    }
}
