public with sharing class JobController {

    @AuraEnabled(cacheable=true)
    public static List<Job__c> getJobs() {
        return [SELECT Id, Name, Final_Quoted_Price__c, Total_Actual_Cost__c, 
                       Cost_of_Total_Material_Used__c, Actual_Labor_Cost__c, Quoted_Hours__c, Actual_Hours__c, 
                       Total_Material_Cost__c, Total_Materials_Used__c, Total_Material_Used__c, Total_Labour_Cost__c
                FROM Job__c WHERE Final_Quoted_Price__c != null];
    }

    @AuraEnabled(cacheable=true)
    public static List<Job__c> getAllJobs() {
        return [SELECT Id, Name, No_of_Phases__c FROM Job__c WHERE No_of_Phases__c != null];
    }

    @AuraEnabled(cacheable=true)
    public static Map<String, Object> getJobPhaseData(Id jobId, Integer phaseNumber) {
        Job__c job = [
            SELECT 
                No_of_Phases__c,
                Phase_1_Start_Date__c, Phase_1_End_Date__c,
                Phase_2_Start_Date__c, Phase_2_End_Date__c,
                Phase_3_Start_Date__c, Phase_3_End_Date__c,
                Phase_4_Start_Date__c, Phase_4_End_Date__c,
                Phase_5_Start_Date__c, Phase_5_End_Date__c,
                Phase_6_Start_Date__c, Phase_6_End_Date__c,
                Phase_7_Start_Date__c, Phase_7_End_Date__c,
                Phase_8_Start_Date__c, Phase_8_End_Date__c,
                Phase_9_Start_Date__c, Phase_9_End_Date__c,
                Phase_10_Start_Date__c, Phase_10_End_Date__c,
                Phase_11_Start_Date__c, Phase_11_End_Date__c,
                Phase_12_Start_Date__c, Phase_12_End_Date__c,
                Phase_13_Start_Date__c, Phase_13_End_Date__c,
                Phase_14_Start_Date__c, Phase_14_End_Date__c,
                Phase_15_Start_Date__c, Phase_15_End_Date__c
            FROM Job__c WHERE Id = :jobId LIMIT 1
        ];

        String startField = 'Phase_' + phaseNumber + '_Start_Date__c';
        String endField = 'Phase_' + phaseNumber + '_End_Date__c';

        Map<String, Object> result = new Map<String, Object>();
        result.put('startDate', job.get(startField));
        result.put('endDate', job.get(endField));
        result.put('noOfPhases', Integer.valueOf(String.valueOf(job.No_of_Phases__c)));

        return result;
    }

    @AuraEnabled
    public static void updateJobPhaseDates(Id jobId, Integer phaseNumber, Date startDate, Date endDate) {
        Job__c job = new Job__c(Id = jobId);

        String startField = 'Phase_' + phaseNumber + '_Start_Date__c';
        String endField = 'Phase_' + phaseNumber + '_End_Date__c';

        job.put(startField, startDate);
        job.put(endField, endDate);

        update job;
    }

    @AuraEnabled(cacheable=true)
    public static List<Labour__c> getAllWorkers() {
        return [SELECT Id, Name FROM Labour__c];
    }

    @AuraEnabled
    public static List<Job_Assignment__c> getAssignmentsForPhase(Id jobId, Integer phaseNumber) {
        String startField = 'Phase_' + phaseNumber + '_Start_Date__c';
        String endField = 'Phase_' + phaseNumber + '_End_Date__c';

        Job__c job = [
            SELECT 
                Phase_1_Start_Date__c, Phase_1_End_Date__c,
                Phase_2_Start_Date__c, Phase_2_End_Date__c,
                Phase_3_Start_Date__c, Phase_3_End_Date__c,
                Phase_4_Start_Date__c, Phase_4_End_Date__c,
                Phase_5_Start_Date__c, Phase_5_End_Date__c,
                Phase_6_Start_Date__c, Phase_6_End_Date__c,
                Phase_7_Start_Date__c, Phase_7_End_Date__c,
                Phase_8_Start_Date__c, Phase_8_End_Date__c,
                Phase_9_Start_Date__c, Phase_9_End_Date__c,
                Phase_10_Start_Date__c, Phase_10_End_Date__c,
                Phase_11_Start_Date__c, Phase_11_End_Date__c,
                Phase_12_Start_Date__c, Phase_12_End_Date__c,
                Phase_13_Start_Date__c, Phase_13_End_Date__c,
                Phase_14_Start_Date__c, Phase_14_End_Date__c,
                Phase_15_Start_Date__c, Phase_15_End_Date__c
            FROM Job__c 
            WHERE Id = :jobId
            LIMIT 1
        ];

        Date startDate = (Date) job.get(startField);
        Date endDate = (Date) job.get(endField);

        return [
            SELECT Id, Name, Job__c, Labour__c, Labour__r.Name, Start_Date__c, End_Date__c, In_Leave__c
            FROM Job_Assignment__c
            WHERE Job__c = :jobId
            AND Start_Date__c >= :startDate
            AND End_Date__c <= :endDate
        ];
    }

    @AuraEnabled
    public static void createJobAssignment(Id jobId, Integer phaseNumber, Id labourId, Date startDate, Date endDate) {
        Job_Assignment__c assignment = new Job_Assignment__c(
            Job__c = jobId,
            Labour__c = labourId,
            Start_Date__c = startDate,
            End_Date__c = endDate,
            Hours__c = 7.6

        );
        insert assignment;
    }

    @AuraEnabled
    public static void removeJobAssignment(Id assignmentId) {
        Job_Assignment__c assignment = [SELECT Id FROM Job_Assignment__c WHERE Id = :assignmentId LIMIT 1];
        delete assignment;
    }

    @AuraEnabled
    public static Boolean isWorkerAvailable(Id jobId, Id labourId, Date startDate, Date endDate) {
        List<Job_Assignment__c> conflicts = [
            SELECT Id 
            FROM Job_Assignment__c
            WHERE Labour__c = :labourId
            AND (
                (Start_Date__c <= :endDate AND End_Date__c >= :startDate)
            )
            AND (
                Job__c != :jobId OR Job__c = :jobId
            )
            LIMIT 1
        ];
        return conflicts.isEmpty();
    }

}