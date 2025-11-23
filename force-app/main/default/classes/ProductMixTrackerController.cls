public with sharing class ProductMixTrackerController {

    @AuraEnabled(cacheable=true)
    public static Map<String, Object> getMaterialUsageByQuoteStatus(Date startDate, Date endDate) {
        Map<String, Map<String, Integer>> result = new Map<String, Map<String, Integer>>();

        String query = 'SELECT Id, Select_Material__c, RecordType.Name, Quote__r.Status, Quote__r.CreatedDate, Quote__r.Owner.Email, Quote__r.Start_Date__c, Quote__r.CloseDate__c ' +
                       'FROM Quote_Item__c ' +
                       'WHERE RecordType.Name = \'Architectural Panels\' ' +
                       'AND Quote__r.Status IN (\'Draft\', \'In Review\', \'Accepted\') ' +
                       'AND Select_Material__c != null';

        if (startDate != null) {
            query += ' AND Quote__r.Start_Date__c >= :startDate';
        }
        if (endDate != null) {
            query += ' AND Quote__r.Start_Date__c <= :endDate';
        }

        List<Quote_Item__c> items = Database.query(query);

        Map<String, Integer> materialTotals = new Map<String, Integer>();
        Map<String, Set<String>> materialToEmails = new Map<String, Set<String>>();
        Integer grandTotal = 0;

        for (Quote_Item__c item : items) {
            String status = item.Quote__r.Status;
            String material = item.Select_Material__c;
            String email = item.Quote__r.Owner.Email;

            if (String.isBlank(material)) continue;

            if (!result.containsKey(status)) {
                result.put(status, new Map<String, Integer>());
            }

            Map<String, Integer> statusMap = result.get(status);
            statusMap.put(material, (statusMap.containsKey(material) ? statusMap.get(material) : 0) + 1);

            materialTotals.put(material, (materialTotals.containsKey(material) ? materialTotals.get(material) : 0) + 1);
            grandTotal++;

            if (!materialToEmails.containsKey(material)) {
                materialToEmails.put(material, new Set<String>());
            }

            if (!String.isBlank(email)) {
                materialToEmails.get(material).add(email);
            }
        }

        // === Email Alert Logic ===
        Integer colorbondCount = materialTotals.get('Colorbond') != null ? materialTotals.get('Colorbond') : 0;
        Integer otherCount = 0;
        for (String mat : materialTotals.keySet()) {
            if (mat != 'Colorbond') {
                otherCount += materialTotals.get(mat);
            }
        }

        if (colorbondCount > otherCount) {
            Set<String> recipientEmails = new Set<String>();
            if (materialToEmails.containsKey('Colorbond')) {
                recipientEmails.addAll(materialToEmails.get('Colorbond'));
            }

            for (String email : recipientEmails) {
                sendAlertEmail(email, colorbondCount, otherCount);
            }
        }

        // === Return Result ===
        Map<String, Decimal> materialProfit = new Map<String, Decimal>{
            'Colorbond' => 10, 'Zinc' => 18, 'Copper' => 22
        };

        Map<String, Object> finalResult = new Map<String, Object>();
        finalResult.put('data', result);

        if (grandTotal > 0 && colorbondCount > 0) {
            Decimal percent = ((Decimal) colorbondCount / grandTotal) * 100;

            if (percent > 60) {
                Decimal zincGain = materialProfit.get('Zinc') - materialProfit.get('Colorbond');
                Decimal copperGain = materialProfit.get('Copper') - materialProfit.get('Colorbond');

                finalResult.put('profitGain', new Map<String, Object>{
                    'colorbondPercent' => percent.setScale(1),
                    'zincGainPercent' => zincGain.setScale(1),
                    'copperGainPercent' => copperGain.setScale(1)
                });
            }
        }

        return finalResult;
    }

    private static void sendAlertEmail(String recipient, Integer colorbondCount, Integer otherCount) {
        Messaging.SingleEmailMessage email = new Messaging.SingleEmailMessage();
        email.setToAddresses(new String[] { recipient });
        email.setSubject('⚠️ Alert: Excessive Colorbond Usage in Quotes');
        email.setPlainTextBody(
            'Hello,\n\n' +
            'Colorbond is currently being used in ' + colorbondCount + ' quotes, which exceeds the combined total of all other materials (' + otherCount + ').\n\n' +
            'Please consider recommending Zinc or Copper in future quotes to maintain balanced material usage and improve profits.\n\n' +
            '- Product Mix Tracker'
        );

        Messaging.sendEmail(new Messaging.SingleEmailMessage[] { email });
    }
}