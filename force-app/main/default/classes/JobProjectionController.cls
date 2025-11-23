public with sharing class JobProjectionController {
    @AuraEnabled(cacheable=true)
    public static Map<String, Object> getJobProjection(Id jobId) {
        Job__c job = [
            SELECT Id, Name, Quoted_Hours__c
            FROM Job__c
            WHERE Id = :jobId
            LIMIT 1
        ];

        if (job == null || job.Quoted_Hours__c == null) {
            throw new AuraHandledException('Job or estimated hours not found.');
        }

        // Build map: Date → total hours worked that day
        Map<Date, Decimal> hoursMap = new Map<Date, Decimal>();

        for (Job_Assignment__c ja : [
            SELECT Start_Date__c, In_Leave__c, Hours__c
            FROM Job_Assignment__c
            WHERE Job__c = :jobId AND Start_Date__c != NULL AND In_Leave__c = FALSE
        ]) {
            Date d = ja.Start_Date__c;
            Decimal dayHours = (ja.Hours__c != null ? ja.Hours__c : 0);
            hoursMap.put(d, hoursMap.containsKey(d) ? hoursMap.get(d) + dayHours : dayHours);
        }

        Decimal remainingHours = job.Quoted_Hours__c;
        List<Map<String, Object>> dailyBreakdown = new List<Map<String, Object>>();
        List<Date> sortedDates = new List<Date>(hoursMap.keySet());
        sortedDates.sort();

        Decimal lastDailyHours = 0;

        // Deduct daily worked hours
        for (Date day : sortedDates) {
            Decimal workedHours = hoursMap.get(day);
            lastDailyHours = workedHours;
            remainingHours -= workedHours;

            dailyBreakdown.add(new Map<String, Object>{
                'd' => String.valueOf(day),
                'workers' => workedHours > 0 ? (workedHours / averageDailyHours(hoursMap, day)) : 0, // optional
                'workedHours' => workedHours,
                'remainingHours' => remainingHours > 0 ? remainingHours.setScale(1) : 0
            });

            if (remainingHours <= 0) {
                remainingHours = 0;
                break;
            }
        }

        Decimal projectedDays = 0;
        if (remainingHours > 0 && lastDailyHours > 0) {
            Decimal dailyCapacity = lastDailyHours; 
            projectedDays = remainingHours / dailyCapacity;
        } else {
            projectedDays = remainingHours / 8;
        }

        return new Map<String, Object>{
            'jobName' => job.Name,
            'estimatedHours' => job.Quoted_Hours__c,
            'dailyBreakdown' => dailyBreakdown,
            'remainingHours' => remainingHours.setScale(1),
            'projectedDays' => Math.ceil(projectedDays)
        };
    }

    // Optional helper if you need to calculate workers from hours
    private static Decimal averageDailyHours(Map<Date, Decimal> hoursMap, Date day) {
        // You could enhance this if you store individual worker's hours per day
        return hoursMap.get(day) != null ? hoursMap.get(day) : 0;
    }
}