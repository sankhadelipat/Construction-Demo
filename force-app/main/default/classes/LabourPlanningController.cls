public with sharing class LabourPlanningController {
    @AuraEnabled(cacheable=true)
    public static List<LabourWeeklyAvailabilityWrapper> getPredictedShortages() {
        Date today = Date.today();
        List<LabourWeeklyAvailabilityWrapper> result = new List<LabourWeeklyAvailabilityWrapper>();

        // Let's simulate for the next 3 weeks
        for (Integer i = 0; i < 3; i++) {
            Date weekStart = today.addDays(i * 7);
            Date weekEnd = weekStart.addDays(6);

            // Query available labour for this week
            List<Labour__c> availableLabours = [
                SELECT Id, Name
                FROM Labour__c
                WHERE (Unavailable__c = false OR Unavailable__c = null)
               AND (Unavailablity_Date__c = null OR Unavailablity_Date__c < :weekStart OR Unavailablity_Date__c > :weekEnd)
            ];

            Integer availableCount = availableLabours.size();
            Integer requiredCount = getRequiredWorkerCount(weekStart); // This should be based on your project/demand logic

            Boolean isShortage = availableCount < requiredCount;

            result.add(new LabourWeeklyAvailabilityWrapper(
                weekStart,
                availableCount,
                requiredCount,
                isShortage
            ));
        }

        return result;
    }

     private static Integer getRequiredWorkerCount(Date weekStart) {
        Date weekEnd = weekStart.addDays(6);
        Double totalHoursThisWeek = 0;

        // Fetch jobs that intersect with this week
        List<Job__c> jobs = [
            SELECT Date__c, Projected_Completion_Date__c
            FROM Job__c
            WHERE Date__c <= :weekEnd AND Projected_Completion_Date__c >= :weekStart
        ];

        for (Job__c job : jobs) {
            if (job.Date__c == null || job.Projected_Completion_Date__c == null) continue;

            // Total job duration in days (inclusive)
            Integer totalJobDays = job.Date__c.daysBetween(job.Projected_Completion_Date__c) + 1;

            // Estimated total hours for job = total working days * 7.6 hours
            Double totalJobHours = totalJobDays * 7.6;

            // Find the overlap for this week
            Date overlapStart = (job.Date__c > weekStart) ? job.Date__c : weekStart;
            Date overlapEnd = (job.Projected_Completion_Date__c < weekEnd) ? job.Projected_Completion_Date__c : weekEnd;
            Integer daysThisWeek = overlapStart.daysBetween(overlapEnd) + 1;

            if (daysThisWeek > 0 && totalJobDays > 0) {
                // Portion of total job hours falling into this week
                Double hoursForThisWeek = (daysThisWeek / (Double)totalJobDays) * totalJobHours;
                totalHoursThisWeek += hoursForThisWeek;
            }
        }

        // One worker provides 7.6 hours * 5 days = 38 hours/week
        Double hoursPerWorkerPerWeek = 7.6 * 5;
        Integer requiredWorkers = (Integer)Math.ceil(totalHoursThisWeek / hoursPerWorkerPerWeek);
        return requiredWorkers;
    }

public class LabourWeeklyAvailabilityWrapper {
        @AuraEnabled public Date weekStart;
        @AuraEnabled public Integer availableWorkers;
        @AuraEnabled public Integer requiredWorkers;
        @AuraEnabled public Boolean shortage;

        public LabourWeeklyAvailabilityWrapper(Date w, Integer a, Integer r, Boolean s) {
            weekStart = w;
            availableWorkers = a;
            requiredWorkers = r;
            shortage = s;
        }
    }
}