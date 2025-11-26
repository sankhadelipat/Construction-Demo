public class StripeInvoiceQueueable implements Queueable, Database.AllowsCallouts {
    private static final StripeAuth__c STRIPE_AUTH = StripeAuth__c.getOrgDefaults();
    private static final String STRIPE_API_URL = STRIPE_AUTH.API_URL__c;
    private static final String SECRET_KEY = STRIPE_AUTH.SECRET_KEY__c;

    String stripeInvoiceId;

    public StripeInvoiceQueueable(String invoiceId) {
        this.stripeInvoiceId = invoiceId;
    }

    public void execute(QueueableContext context) {
        try {
            Http http = new Http();
            HttpRequest req = new HttpRequest();
            req.setEndpoint(STRIPE_API_URL + '/invoices/' + stripeInvoiceId);
            req.setMethod('GET');
            req.setHeader('Authorization', 'Basic ' + EncodingUtil.base64Encode(Blob.valueOf(SECRET_KEY + ':')));
            req.setHeader('Content-Type', 'application/x-www-form-urlencoded');

            HttpResponse res = http.send(req);
            if (res.getStatusCode() == 200) {
                Map<String, Object> invoiceData = (Map<String, Object>) JSON.deserializeUntyped(res.getBody());
                System.debug('Fetched Invoice Data: ' + invoiceData);

                Invoice__c inv = new Invoice__c();
                inv.Stripe_Invoice_ID__c = (String) invoiceData.get('id');
                inv.Status__c = (String) invoiceData.get('status') == 'draft'
                    ? 'Draft'
                    : (String) invoiceData.get('status') == 'open'
                          ? 'Awaiting Payment'
                          : (String) invoiceData.get('status') == 'paid'
                                ? 'Paid'
                                : (String) invoiceData.get('status') == 'past_due' ? 'Overdue' : 'Awaiting Payment';
                inv.Stripe_Invoice_URL__c = (String) invoiceData.get('hosted_invoice_url') != null
                    ? (String) invoiceData.get('hosted_invoice_url')
                    : null;
                inv.Stripe_Invoice_PDF__c = (String) invoiceData.get('invoice_pdf') != null
                    ? (String) invoiceData.get('invoice_pdf')
                    : null;

                StripeTriggerHandler.enableBypass('Invoice__c');
                upsert inv Stripe_Invoice_ID__c;
                StripeTriggerHandler.disableBypass('Invoice__c');
            } else {
                System.debug('Failed to fetch invoice. Status Code: ' + res.getStatusCode());
                throw new CalloutException('Failed to fetch invoice from Stripe. Status Code: ' + res.getStatusCode());
            }
        } catch (Exception e) {
            System.debug('Error during HTTP callout: ' + e.getMessage());
            throw e;
        }
    }
}
