public with sharing class WeatherDelayController {
    @AuraEnabled(cacheable=true)
    public static List<String> getStates() {
        Set<String> stateSet = new Set<String>();

        for (Job_Assignment__c ja : [
            SELECT Job__r.Site_Address__City__s
            FROM Job_Assignment__c
            WHERE Job__r.Site_Address__City__s != NULL
            WITH SECURITY_ENFORCED
        ]) {
            stateSet.add(ja.Job__r.Site_Address__City__s);
        }

        return new List<String>(stateSet);
    }
    @AuraEnabled
    public static void delayAssignments(String weather, Integer daysToDelay, String state) {
        Date today = Date.today();

        // Fetch current & future assignments
        List<Job_Assignment__c> assignments = [
            SELECT Id, Start_Date__c, End_Date__c
            FROM Job_Assignment__c
            WHERE Start_Date__c >= :today
            AND Job__r.Site_Address__City__s = :state
        ];

        for (Job_Assignment__c a : assignments) {
            if (a.Start_Date__c != null) {
                a.Start_Date__c = a.Start_Date__c.addDays(daysToDelay);
            }
            if (a.End_Date__c != null) {
                a.End_Date__c = a.End_Date__c.addDays(daysToDelay);
            }
        }

        if (!assignments.isEmpty()) {
            update assignments;
        }
    }
}