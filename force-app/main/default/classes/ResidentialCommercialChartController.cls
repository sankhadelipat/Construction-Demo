public with sharing class ResidentialCommercialChartController {
    @AuraEnabled(cacheable=true)
    public static List<Map<String, Object>> getResidentialVsCommercialCounts() {
        // Prepare response format
        Map<String, Map<String, Object>> buckets = new Map<String, Map<String, Object>>{
            'Residential' => new Map<String, Object>{
                'label' => 'Residential',
                'count' => 0,
                'quotes' => new List<String>()
            },
            'Commercial' => new Map<String, Object>{
                'label' => 'Commercial',
                'count' => 0,
                'quotes' => new List<String>()
            }
        };

        // Fetch all relevant quotes
        for (Quote q : [
            SELECT Id, Name, Project_Type__c
            FROM Quote
            WHERE Project_Type__c != NULL
        ]) {
            if (q.Project_Type__c == 'Residential Cladding' || q.Project_Type__c == 'Residential Roofing') {
                Map<String,Object> res = buckets.get('Residential');
                res.put('count', (Integer)res.get('count') + 1);
                ((List<String>)res.get('quotes')).add(q.Name);
            } else if (q.Project_Type__c == 'Commercial Cladding' || q.Project_Type__c == 'Commercial Roofing') {
                Map<String,Object> com = buckets.get('Commercial');
                com.put('count', (Integer)com.get('count') + 1);
                ((List<String>)com.get('quotes')).add(q.Name);
            }
        }

        return new List<Map<String,Object>>{ buckets.get('Residential'), buckets.get('Commercial') };
    }
}