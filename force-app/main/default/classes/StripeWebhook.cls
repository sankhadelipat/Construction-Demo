@RestResource(urlMapping='/stripe/webhook')
global without sharing class StripeWebhook {
    @HttpPost
    global static void handleWebhook() {
        RestRequest req = RestContext.request;
        RestResponse res = RestContext.response;

        String requestBody = req.requestBody.toString();
        System.debug('Received Stripe Webhook: ' + requestBody);

        Map<String, Object> payload = (Map<String, Object>) JSON.deserializeUntyped(requestBody);
        String eventType = (String) payload.get('type');
        System.debug('Event Type: ' + eventType);

        if (
            eventType.equals('invoice.finalized') ||
            eventType.equals('invoice.sent') ||
            eventType.equals('invoice.paid') ||
            eventType.equals('invoice.overdue')
        ) {
            Map<String, Object> data = (Map<String, Object>) payload.get('data');
            Map<String, Object> objectData = (Map<String, Object>) data.get('object');
            String stripeInvoiceId = (String) objectData.get('id');
            System.debug('Processing paid invoice with Stripe ID: ' + stripeInvoiceId);

            Stripe_Capture_Invoice__e stripeInv = new Stripe_Capture_Invoice__e();
            stripeInv.Stripe_Invoice_ID__c = stripeInvoiceId;

            // Publish event
            EventBus.publish(stripeInv);
        }
    }
}
