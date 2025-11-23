public with sharing class MonthlyForecastController {
    @AuraEnabled(cacheable=true)
    public static List<Map<String, Object>> getMonthlyForecastData() {
        Decimal targetRevenue = 250000;

        Date startDate = Date.today().toStartOfMonth();
        Date endDate = startDate.addMonths(8).addDays(-1);

        Map<String, Map<String, Object>> monthDataMap = new Map<String, Map<String, Object>>();

        // Initialize months
        for (Integer i = 0; i <= 8; i++) {
            Date month = startDate.addMonths(i);
            String year = String.valueOf(month.year());
            String paddedMonth = (month.month() < 10 ? '0' : '') + String.valueOf(month.month());
            String key = year + '-' + paddedMonth;

            DateTime monthDateTime = DateTime.newInstance(month, Time.newInstance(0, 0, 0, 0));
            String monthLabel = monthDateTime.format('MMMM yyyy');

            monthDataMap.put(key, new Map<String, Object>{
                'monthLabel' => monthLabel,
                'secure' => 0,
                'completed' => 0,
                'likely' => 0,
                'empty' => 0,
                'target' => targetRevenue
            });
        }

        // -------------------------
        // Invoices → Completed
        // -------------------------
        List<AggregateResult> invoiceAggs = [
            SELECT CALENDAR_YEAR(Invoice_Date__c) year,
                CALENDAR_MONTH(Invoice_Date__c) month,
                SUM(Amount__c) total
            FROM Invoice__c
            WHERE Invoice_Date__c >= :startDate AND Invoice_Date__c <= :endDate
                AND Status__c = 'Paid'
            GROUP BY CALENDAR_YEAR(Invoice_Date__c), CALENDAR_MONTH(Invoice_Date__c)
        ];

        for (AggregateResult ar : invoiceAggs) {
            Integer year = (Integer)ar.get('year');
            Integer month = (Integer)ar.get('month');
            String paddedMonth = (month < 10 ? '0' : '') + String.valueOf(month);
            String key = year + '-' + paddedMonth;

            if (monthDataMap.containsKey(key)) {
                monthDataMap.get(key).put('completed', (Decimal)ar.get('total'));
            }
        }

        // -------------------------
        // Completed Quotes (prorated if invoiced)
        // -------------------------
        List<Quote> completedQuotes = [
            SELECT Id, Start_Date__c, CloseDate__c, Final_Quoted_Price__c, Quote_Value__c,
                (SELECT Id FROM Invoices__r WHERE Status__c = 'Paid')
            FROM Quote
            WHERE Quote_Status__c = 'Completed'
            AND Start_Date__c <= :endDate
            AND CloseDate__c >= :startDate
        ];

        for (Quote q : completedQuotes) {
            if (q.Start_Date__c == null || q.CloseDate__c == null) continue;
            if (q.Invoices__r.isEmpty()) continue;

            Date currentMonth = q.Start_Date__c.toStartOfMonth();
            Date endMonth = q.CloseDate__c.toStartOfMonth();
            //Decimal valueToUse = (q.Quote_Value__c != null) ? q.Quote_Value__c : q.Final_Quoted_Price__c;

            Integer monthCount = 0;
            while (currentMonth <= endMonth) {
                monthCount++;
                currentMonth = currentMonth.addMonths(1);
            }
            if (monthCount <= 0) continue;

            //Decimal monthlyValue = valueToUse / monthCount;
            Decimal monthlyValue = q.Final_Quoted_Price__c / monthCount;

            currentMonth = q.Start_Date__c.toStartOfMonth();
            while (currentMonth <= endMonth) {
                String key = currentMonth.year() + '-' +
                            (currentMonth.month() < 10 ? '0' : '') + String.valueOf(currentMonth.month());

                if (monthDataMap.containsKey(key)) {
                    monthDataMap.get(key).put(
                        'completed',
                        ((Decimal)monthDataMap.get(key).get('completed')) + monthlyValue
                    );
                }
                currentMonth = currentMonth.addMonths(1);
            }
        }

        // -------------------------
        // Secured + Highly Probable Quotes
        // -------------------------
        List<Quote> quotes = [
            SELECT Start_Date__c, CloseDate__c, Quote_Status__c, Final_Quoted_Price__c,
                Quote_Value_1__c, Quote_Value_2__c, Quote_Value_3__c,
                Quote_Value_4__c, Quote_Value_5__c, Quote_Value_6__c,
                Quote_Value_7__c, Quote_Value_8__c, Quote_Value_9__c,
                Quote_Value_10__c, Quote_Value_11__c, Quote_Value_12__c, Quote_Value__c
            FROM Quote
            WHERE Start_Date__c <= :endDate
            AND CloseDate__c >= :startDate
        ];

        for (Quote q : quotes) {
            if (q.Start_Date__c == null || q.CloseDate__c == null) continue;

            Date quoteStart = q.Start_Date__c.toStartOfMonth();
            Date quoteEnd = q.CloseDate__c.toStartOfMonth();

            if (q.Quote_Status__c == 'Secured') {
                // Just drop full Final_Quoted_Price__c into overlapping months
                Decimal valueToUse = (q.Quote_Value__c != null) ? q.Quote_Value__c : q.Final_Quoted_Price__c;
                Date m = quoteStart;
                while (m <= quoteEnd) {
                    String key = m.year() + '-' + (m.month() < 10 ? '0' : '') + m.month();
                    if (monthDataMap.containsKey(key)) {
                        monthDataMap.get(key).put(
                            'secure',
                            ((Decimal)monthDataMap.get(key).get('secure')) + valueToUse
                        );
                    }
                    m = m.addMonths(1);
                }
            }
            else if (q.Quote_Status__c == 'Highly Probable') {
                // Build month sequence between start and end
                List<Date> months = new List<Date>();
                Date m = quoteStart;
                while (m <= quoteEnd) {
                    months.add(m);
                    m = m.addMonths(1);
                }

                Boolean hasSplitValues = false;
                for (Integer i = 0; i < months.size(); i++) {
                    Decimal monthVal = (Decimal)q.get('Quote_Value_' + String.valueOf(i+1) + '__c');
                    if (monthVal != null && monthVal > 0) {
                        hasSplitValues = true;
                        break;
                    }
                }

                if (hasSplitValues) {
                    // Use split fields
                    for (Integer i = 0; i < months.size(); i++) {
                        Decimal monthVal = (Decimal)q.get('Quote_Value_' + String.valueOf(i+1) + '__c');
                        if (monthVal == null) continue;

                        String key = months[i].year() + '-' +
                                    (months[i].month() < 10 ? '0' : '') + months[i].month();

                        if (monthDataMap.containsKey(key)) {
                            monthDataMap.get(key).put(
                                'likely',
                                ((Decimal)monthDataMap.get(key).get('likely')) + monthVal
                            );
                        }
                    }
                } else {
                    // Fallback → spread Final_Quoted_Price__c equally
                    if (months.size() > 0 && q.Final_Quoted_Price__c != null) {
                        Decimal monthlyValue = q.Final_Quoted_Price__c / months.size();
                        for (Date d : months) {
                            String key = d.year() + '-' + (d.month() < 10 ? '0' : '') + d.month();
                            if (monthDataMap.containsKey(key)) {
                                monthDataMap.get(key).put(
                                    'likely',
                                    ((Decimal)monthDataMap.get(key).get('likely')) + monthlyValue
                                );
                            }
                        }
                    }
                }
            }
        }

        // -------------------------
        // Empty Gap
        // -------------------------
        for (String key : monthDataMap.keySet()) {
            Map<String, Object> m = monthDataMap.get(key);
            Decimal totalSoFar = (Decimal)m.get('secure') + (Decimal)m.get('completed') + (Decimal)m.get('likely');
            Decimal gap = targetRevenue - totalSoFar;
            if (gap < 0) gap = 0;
            m.put('empty', gap);
        }

        return monthDataMap.values();
    }

    @AuraEnabled(cacheable=true)
    public static List<Quote> getQuotesForMonth(Integer year, Integer month) {
        Date monthStart = Date.newInstance(year, month, 1);
        Date monthEnd = monthStart.addMonths(1).addDays(-1);

        return [
            SELECT Id, Name, Final_Quoted_Price__c, Quote_Status__c, CloseDate__c, Start_Date__c, Quote_Value__c, 
            Quote_Value_1__c, Quote_Value_2__c, Quote_Value_3__c,
               Quote_Value_4__c, Quote_Value_5__c, Quote_Value_6__c,
               Quote_Value_7__c, Quote_Value_8__c, Quote_Value_9__c,
               Quote_Value_10__c, Quote_Value_11__c, Quote_Value_12__c,
            Job__c,
               Job__r.No_of_Phases__c,
               Job__r.Phase_1_Start_Date__c, Job__r.Phase_1_End_Date__c,
               Job__r.Phase_2_Start_Date__c, Job__r.Phase_2_End_Date__c,
               Job__r.Phase_3_Start_Date__c, Job__r.Phase_3_End_Date__c,
               Job__r.Phase_4_Start_Date__c, Job__r.Phase_4_End_Date__c,
               Job__r.Phase_5_Start_Date__c, Job__r.Phase_5_End_Date__c,
               Job__r.Phase_6_Start_Date__c, Job__r.Phase_6_End_Date__c,
               Job__r.Phase_7_Start_Date__c, Job__r.Phase_7_End_Date__c,
               Job__r.Phase_8_Start_Date__c, Job__r.Phase_8_End_Date__c,
               Job__r.Phase_9_Start_Date__c, Job__r.Phase_9_End_Date__c,
               Job__r.Phase_10_Start_Date__c, Job__r.Phase_10_End_Date__c,
               Job__r.Phase_11_Start_Date__c, Job__r.Phase_11_End_Date__c,
               Job__r.Phase_12_Start_Date__c, Job__r.Phase_12_End_Date__c,
               Job__r.Phase_13_Start_Date__c, Job__r.Phase_13_End_Date__c,
               Job__r.Phase_14_Start_Date__c, Job__r.Phase_14_End_Date__c,
               Job__r.Phase_15_Start_Date__c, Job__r.Phase_15_End_Date__c,
               Job__r.Phase_1_Value_of_Work__c, Job__r.Phase_2_Value_of_Work__c, 
               Job__r.Phase_3_Value_of_Work__c, Job__r.Phase_4_Value_of_Work__c,
               Job__r.Phase_5_Value_of_Work__c, Job__r.Phase_6_Value_of_Work__c,
               Job__r.Phase_7_Value_of_Work__c, Job__r.Phase_8_Value_of_Work__c,
               Job__r.Phase_9_Value_of_Work__c, Job__r.Phase_10_Value_of_Work__c,
               Job__r.Phase_11_Value_of_Work__c, Job__r.Phase_12_Value_of_Work__c,
               Job__r.Phase_13_Value_of_Work__c, Job__r.Phase_14_Value_of_Work__c,
               Job__r.Phase_15_Value_of_Work__c
            FROM Quote
            WHERE Start_Date__c <= :monthEnd
              AND CloseDate__c >= :monthStart
              AND Quote_Status__c IN ('Highly Probable', 'Pending Approval', 'Secured', 'Completed')
        ];
        
    }

    @AuraEnabled(cacheable=true)
    public static Decimal getTargetRevenue() {
        Forecast_Settings__c settings = Forecast_Settings__c.getOrgDefaults();
        return settings != null ? settings.Target_Revenue__c : 0;
    }

    @AuraEnabled
    public static void updateTargetRevenue(Decimal targetRevenue) {
        Forecast_Settings__c settings = Forecast_Settings__c.getOrgDefaults();
        if (settings == null) {
            settings = new Forecast_Settings__c();
        }
        settings.Target_Revenue__c = targetRevenue;
        upsert settings;
    } 

    /*@AuraEnabled
    public static String updateJobPhaseDates(Id jobId, List<PhaseWrapper> phases) {
        if (jobId == null || phases == null) {
            return '⚠ Missing jobId or phases';
        }

        Job__c job = [SELECT Id FROM Job__c WHERE Id = :jobId LIMIT 1];

        for (PhaseWrapper ph : phases) {
            if (ph.phaseNumber != null) {
                if (ph.startDate != null) {
                    job.put('Phase_' + ph.phaseNumber + '_Start_Date__c', ph.startDate);
                }
                if (ph.endDate != null) {
                    job.put('Phase_' + ph.phaseNumber + '_End_Date__c', ph.endDate);
                }
            }
        }

        update job;
        return 'SUCCESS';
    }

    public class PhaseWrapper {
        @AuraEnabled public Integer phaseNumber;
        @AuraEnabled public Date startDate;
        @AuraEnabled public Date endDate;
    }*/
    
    @AuraEnabled
    public static String updateJobPhaseDates(Id jobId, Integer phaseNumber, Date startDate, Date endDate, Integer workVal) {
        if (jobId == null || phaseNumber == null) {
            return '⚠ Missing jobId or phaseNumber';
        }

        Job__c job = new Job__c(Id = jobId);

        String startField = 'Phase_' + phaseNumber + '_Start_Date__c';
        String endField   = 'Phase_' + phaseNumber + '_End_Date__c';
        String valField = 'Phase_' + phaseNumber + '_Value_of_Work__c';

        if (startDate != null) {
            job.put(startField, startDate);
        }
        if (endDate != null) {
            job.put(endField, endDate);
        }
        if (workVal != null) {
            job.put(valField, workVal);
        }

        update job;
        return 'SUCCESS';
    }

    @AuraEnabled
    public static Quote updateQuoteDates(Id quoteId, Date startDate, Date endDate) {
        if (String.isBlank(quoteId)) {
            throw new AuraHandledException('QuoteId is required');
        }

        Quote q = [SELECT Id, Start_Date__c, CloseDate__c FROM Quote WHERE Id = :quoteId LIMIT 1];
        q.Start_Date__c = startDate;
        q.CloseDate__c = endDate;

        update q;
        return q;
    }

    @AuraEnabled
    public static String updateQuoteValue(Id quoteId, Decimal newValue) {
        if (quoteId == null) {
            return '⚠ Missing Quote Id';
        }
        Quote q = new Quote(Id = quoteId);
        q.Quote_Value__c = newValue;
        update q;
        return 'SUCCESS';
    }

    @AuraEnabled
    public static String updateQuotePhases(Id quoteId, String newPhase) {
        if (String.isBlank(quoteId) || String.isBlank(newPhase)) {
            return '⚠ Missing Quote Id or No_of_Phases__c value';
        }

        // Get the Job lookup
        Quote q = [SELECT Id, Job__c FROM Quote WHERE Id = :quoteId LIMIT 1];

        if (q.Job__c == null) {
            return '⚠ No Job linked to Quote';
        }

        Job__c job = new Job__c(Id = q.Job__c);
        job.No_of_Phases__c = newPhase;
        update job;
        return 'SUCCESS';
    }

    @AuraEnabled
    public static String updateQuoteMonthlyValue(Id quoteId, Integer monthIndex, Decimal newValue) {
        if (quoteId == null || monthIndex == null) {
            return '⚠ Missing Quote Id or monthIndex';
        }

        Quote q = new Quote(Id = quoteId);
        String fieldName = 'Quote_Value_' + monthIndex + '__c';
        q.put(fieldName, newValue);

        update q;
        return 'SUCCESS';
    }
    
     
}