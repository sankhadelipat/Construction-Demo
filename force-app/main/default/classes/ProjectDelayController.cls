public with sharing class ProjectDelayController {
    @AuraEnabled(cacheable=true)
    public static List<Map<String, Object>> updateAndReturnDelayedProjects() {
        List<Map<String, Object>> result = new List<Map<String, Object>>();
        Date today = Date.today();

        // Fetch active jobs with necessary fields
        List<Job__c> jobs = [
            SELECT Id, Name, Date__c, Projected_Completion_Date__c, Quoted_Hours__c, Status__c, Progress_Bar__c
            FROM Job__c
            WHERE Status__c = 'Active'
        ];

        // Get assignment count per job
        Map<Id, Integer> assignmentCounts = new Map<Id, Integer>();
        for (AggregateResult ar : [
            SELECT Job__c jobId, COUNT(Id) total
            FROM Job_Assignment__c
            WHERE Job__c IN :jobs
            GROUP BY Job__c
        ]) {
            assignmentCounts.put((Id)ar.get('jobId'), (Integer)ar.get('total'));
        }

        for (Job__c job : jobs) {
            if (job.Quoted_Hours__c == null || job.Projected_Completion_Date__c == null) continue;

            Decimal quotedHours = job.Quoted_Hours__c;
            Integer requiredWorkers = (Integer)Math.ceil(quotedHours / 7.6);
            Integer assignmentCount = assignmentCounts.get(job.Id) != null ? assignmentCounts.get(job.Id) : 0;
            Integer workersNeeded = requiredWorkers - assignmentCount;

            // Debug Logs
            System.debug('🔍 Job: ' + job.Name);
            System.debug('📌 Quoted Hours: ' + quotedHours);
            System.debug('👷 Required Workers: ' + requiredWorkers);
            System.debug('🧑‍🔧 Assigned Workers: ' + assignmentCount);
            System.debug('❗ Workers Needed: ' + workersNeeded);

            if (assignmentCount < requiredWorkers) {
                Map<String, Object> row = new Map<String, Object>();
                row.put('Id', job.Id);
                row.put('Name', job.Name);
                row.put('Date__c', job.Date__c);  // This is your Start Date
                row.put('Projected_Completion_Date__c', job.Projected_Completion_Date__c);
                row.put('Quoted_Hours__c', quotedHours);
                row.put('Progress__c', job.Progress_Bar__c);
                row.put('Assigned_Workers__c', assignmentCount);
                row.put('Required_Workers__c', requiredWorkers);
                row.put('Workers_Needed__c', workersNeeded);
                row.put('Stage__c', 'Delayed');
                result.add(row);
            }
        }

        return result;
    }
}