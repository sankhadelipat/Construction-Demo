public with sharing class WorkerAssignmentReportController {
    @AuraEnabled(cacheable=true)
    public static List<Labour__c> getAllWorkers() {
        return [SELECT Id, Name FROM Labour__c];
    }

    @AuraEnabled(cacheable=true)
    public static List<Job_Assignment__c> getWorkerAssignments(Id labourId, Date startDate, Date endDate) {
        String baseQuery = 
            'SELECT Id, Job__c, Job__r.Name, Start_Date__c, End_Date__c ' +
            'FROM Job_Assignment__c WHERE Labour__c = :labourId';

        if (startDate != null) {
            baseQuery += ' AND Start_Date__c >= :startDate';
        }
        if (endDate != null) {
            baseQuery += ' AND Start_Date__c <= :endDate';
        }

        baseQuery += ' ORDER BY Start_Date__c';

        return Database.query(baseQuery);
    }
}