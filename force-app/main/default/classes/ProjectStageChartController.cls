public with sharing class ProjectStageChartController {
    @AuraEnabled(cacheable=true)
    public static List<Map<String, Object>> getProjectStageData() {
        // Define all expected statuses
        List<String> statuses = new List<String>{
            'Completed',
            'Quoted',
            'Lost',
            'Highly Probable',
            'Won'
        };

        // Initialize structure
        Map<String, Map<String, Object>> stageMap = new Map<String, Map<String, Object>>();
        for (String s : statuses) {
            stageMap.put(s, new Map<String, Object>{
                'status' => s,
                'count' => 0,
                'quotes' => new List<String>()
            });
        }

        // Query all quotes for these stages
        for (Quote q : [
            SELECT Id, Name, Quote_Status__c
            FROM Quote
            WHERE Quote_Status__c IN :statuses
        ]) {
            Map<String, Object> entry = stageMap.get(q.Quote_Status__c);
            entry.put('count', (Integer)entry.get('count') + 1);
            ((List<String>)entry.get('quotes')).add(q.Name);
        }

        // Return in consistent order
        List<Map<String, Object>> results = new List<Map<String, Object>>();
        for (String s : statuses) {
            results.add(stageMap.get(s));
        }
        return results;
    }
}