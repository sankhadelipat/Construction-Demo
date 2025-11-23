public with sharing class MonthlyQuoteChartController {

    @AuraEnabled(cacheable=true)
    public static List<Map<String, Object>> getMonthlyQuoteChartData() {
        Forecast_Settings__c forecastSettings = Forecast_Settings__c.getInstance();
        Decimal targetRevenue = forecastSettings != null && forecastSettings.Monthly_Submission_Target_Revenue__c != null 
            ? forecastSettings.Monthly_Submission_Target_Revenue__c 
            : 0;

        Date startDate = Date.today().toStartOfMonth();
        Date endDate = startDate.addMonths(8).addDays(-1);

        Map<String, Map<String, Object>> resultMap = new Map<String, Map<String, Object>>();

        for (Integer i = 0; i <= 8; i++) {
            Date month = startDate.addMonths(i);
            DateTime monthDT = DateTime.newInstance(month, Time.newInstance(0, 0, 0, 0));
            String key = monthDT.format('yyyy-MM');
            String label = monthDT.format('MMMM yyyy');

            resultMap.put(key, new Map<String, Object>{
                'monthLabel' => label,
                'totalQuoteValue' => 0,
                'targetRevenue' => targetRevenue,
                'quoteNames' => new List<String>()
            });
        }

        /*List<AggregateResult> quoteAggs = [
            SELECT CALENDAR_YEAR(CloseDate__c) year,
                   CALENDAR_MONTH(CloseDate__c) month,
                   SUM(Final_Quoted_Price__c) total
            FROM Quote
            WHERE CloseDate__c >= :startDate 
              AND CloseDate__c <= :endDate AND Quote_Status__c = 'Quoted'
            GROUP BY CALENDAR_YEAR(CloseDate__c), CALENDAR_MONTH(CloseDate__c)
        ];

        for (AggregateResult ar : quoteAggs) {
            Integer year = (Integer) ar.get('year');
            Integer month = (Integer) ar.get('month');
            String key = year + '-' + (month < 10 ? '0' + month : '' + month);

            if (resultMap.containsKey(key)) {
                resultMap.get(key).put('totalQuoteValue', (Decimal) ar.get('total'));
            }
        }

        return resultMap.values();*/
        // Query all relevant quotes
        List<Quote> quotes = [
            SELECT Id, Name, Final_Quoted_Price__c, Quoted_Date__c
            FROM Quote
            WHERE Quoted_Date__c >= :startDate 
              AND Quoted_Date__c <= :endDate 
              AND Quote_Status__c = 'Quoted'
        ];

        // Assign quotes into buckets
        for (Quote q : quotes) {
            String key = q.Quoted_Date__c.year() + '-' + 
                (q.Quoted_Date__c.month() < 10 ? '0' + q.Quoted_Date__c.month() : '' + q.Quoted_Date__c.month());

            if (resultMap.containsKey(key)) {
                Decimal currTotal = (Decimal) resultMap.get(key).get('totalQuoteValue');
                resultMap.get(key).put('totalQuoteValue', currTotal + (q.Final_Quoted_Price__c != null ? q.Final_Quoted_Price__c : 0));

                List<String> qNames = (List<String>) resultMap.get(key).get('quoteNames');
                qNames.add(q.Name);
                resultMap.get(key).put('quoteNames', qNames);
            }
        }

        return resultMap.values();
    }

    // 🔹 Get Target
    @AuraEnabled(cacheable=true)
    public static Decimal getSubmissionTargetRevenue() {
        Forecast_Settings__c settings = Forecast_Settings__c.getOrgDefaults();
        return settings != null ? settings.Monthly_Submission_Target_Revenue__c : 0;
    }

    // 🔹 Update Target
    @AuraEnabled
    public static void updateSubmissionTargetRevenue(Decimal targetRevenue) {
        Forecast_Settings__c settings = Forecast_Settings__c.getOrgDefaults();
        if (settings == null) {
            settings = new Forecast_Settings__c();
        }
        settings.Monthly_Submission_Target_Revenue__c = targetRevenue;
        upsert settings;
    }
}