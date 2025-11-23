public with sharing class QuoteStatusChartController {
    @AuraEnabled(cacheable=true)
    public static List<Map<String, Object>> getQuoteStatusCounts() {
        List<String> statuses = new List<String>{
            'Completed',
            'Quoted',
            'Lost',
            'Highly Probable',
            'Won'
        };

        // Initialize map with empty data
        Map<String, Map<String, Object>> statusMap = new Map<String, Map<String, Object>>();
        for (String s : statuses) {
            statusMap.put(s, new Map<String, Object>{
                'status' => s,
                'count' => 0,
                'quotes' => new List<String>()
            });
        }

        // Query all quotes with these statuses
        for (Quote q : [
            SELECT Id, Name, Quote_Status__c
            FROM Quote
            WHERE Quote_Status__c IN :statuses
        ]) {
            Map<String, Object> entry = statusMap.get(q.Quote_Status__c);
            entry.put('count', (Integer)entry.get('count') + 1);
            ((List<String>)entry.get('quotes')).add(q.Name);
        }

        // Preserve order
        List<Map<String, Object>> results = new List<Map<String, Object>>();
        for (String s : statuses) {
            results.add(statusMap.get(s));
        }
        return results;
    }
}