public class StripeInvoiceSyncQueueable implements Queueable, Database.AllowsCallouts {
    private static final StripeAuth__c STRIPE_AUTH = StripeAuth__c.getOrgDefaults();
    private static final String STRIPE_API_URL = STRIPE_AUTH.API_URL__c;
    private static final String SECRET_KEY = STRIPE_AUTH.SECRET_KEY__c;

    private String operation; // 'CREATE' or 'UPDATE' or 'DELETE'
    private Set<Id> invoiceIds;

    public StripeInvoiceSyncQueueable(String op, Set<Id> ids) {
        this.operation = op;
        this.invoiceIds = ids;
    }

    public void execute(QueueableContext context) {
        List<Invoice__c> invoicesToUpdate = new List<Invoice__c>();

        // Fetch invoices based on provided IDs
        List<Invoice__c> invoices = [
            SELECT
                Id,
                Name,
                Amount__c,
                Status__c,
                Invoice_Type__c,
                Stripe_Invoice_ID__c,
                Contact__c,
                Contact__r.Stripe_Customer_ID__c,
                Opportunity__c,
                Opportunity__r.Name
            FROM Invoice__c
            WHERE Id IN :invoiceIds
            ALL ROWS
        ];

        try {
            Http http = new Http();

            for (Invoice__c inv : invoices) {
                HttpRequest req = new HttpRequest();

                // Validate that the related Contact is not null
                if (inv.Contact__c == null) {
                    System.debug('Skipping Invoice ' + inv.Id + ' as related Contact is null.');
                    continue;
                }
                // Validate that the related Contact has a Stripe Customer ID
                if (inv.Contact__r.Stripe_Customer_ID__c == null) {
                    System.debug('Skipping Invoice ' + inv.Id + ' as related Contact has no Stripe Customer ID.');
                    continue;
                }
                // Validate that the related Opportunity is not null
                if (inv.Opportunity__c == null) {
                    System.debug('Skipping Invoice ' + inv.Id + ' as related Opportunity is null.');
                    continue;
                }

                if (operation == 'CREATE') {
                    req.setEndpoint(STRIPE_API_URL + '/invoices');
                    req.setMethod('POST');
                    req.setHeader('Authorization', 'Basic ' + EncodingUtil.base64Encode(Blob.valueOf(SECRET_KEY + ':')));
                    req.setHeader('Content-Type', 'application/x-www-form-urlencoded');

                    Map<String, String> params = new Map<String, String>{
                        'currency' => 'usd',
                        'customer' => inv.Contact__r.Stripe_Customer_ID__c,
                        'auto_advance' => 'true',
                        'number' => inv.Name,
                        'collection_method' => 'send_invoice',
                        'days_until_due' => '7',
                        'metadata[salesforce_invoice_id]' => inv.Id,
                        'metadata[salesforce_opportunity_id]' => inv.Opportunity__c
                    };

                    req.setBody(encodeParams(params));
                    HttpResponse res = http.send(req);

                    if (res.getStatusCode() == 200 || res.getStatusCode() == 201) {
                        // Parse response and update Invoice record with Stripe Invoice ID
                        Map<String, Object> responseMap = (Map<String, Object>) JSON.deserializeUntyped(res.getBody());
                        inv.Stripe_Invoice_ID__c = (String) responseMap.get('id');
                        invoicesToUpdate.add(inv);

                        // Create Invoice Item
                        HttpRequest itemReq = new HttpRequest();
                        itemReq.setEndpoint(STRIPE_API_URL + '/invoiceitems');
                        itemReq.setMethod('POST');
                        itemReq.setHeader('Authorization', 'Basic ' + EncodingUtil.base64Encode(Blob.valueOf(SECRET_KEY + ':')));
                        itemReq.setHeader('Content-Type', 'application/x-www-form-urlencoded');

                        Map<String, String> itemParams = new Map<String, String>{
                            'customer' => inv.Contact__r.Stripe_Customer_ID__c,
                            'invoice' => inv.Stripe_Invoice_ID__c,
                            'amount' => String.valueOf(Integer.valueOf(inv.Amount__c * 100)), // Amount in cents
                            'currency' => 'usd',
                            'description' => inv.Opportunity__r.Name +
                            ' - ' +
                            inv.Invoice_Type__c +
                            ' Invoice'
                        };

                        itemReq.setBody(encodeParams(itemParams));
                        HttpResponse itemRes = http.send(itemReq);

                        if (itemRes.getStatusCode() == 200 || itemRes.getStatusCode() == 201) {
                            System.debug('Successfully created Invoice Item for Invoice ' + inv.Id);
                        } else {
                            System.debug(
                                'Error creating Invoice Item for Invoice ' +
                                    inv.Id +
                                    ': ' +
                                    itemRes.getStatusCode() +
                                    ' - ' +
                                    itemRes.getBody()
                            );
                            throw new CalloutException('Stripe API call failed with status ' + itemRes.getStatusCode());
                        }
                    } else {
                        System.debug(
                            'Error during ' + operation + ' for Invoice ' + inv.Id + ': ' + res.getStatusCode() + ' - ' + res.getBody()
                        );
                        throw new CalloutException('Stripe API call failed with status ' + res.getStatusCode());
                    }
                }
            }
        } catch (Exception e) {
            System.debug('Exception occurred: ' + e.getMessage());
            throw e;
        } finally {
            StripeTriggerHandler.enableBypass('Invoice__c');
            if (!invoicesToUpdate.isEmpty()) {
                update invoicesToUpdate;
            }
            StripeTriggerHandler.disableBypass('Invoice__c');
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
