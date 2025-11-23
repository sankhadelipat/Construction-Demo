public with sharing class JobGanttChartController {
    @AuraEnabled(cacheable=true)
    public static List<Map<String, Object>> getProjectPhases() {
        List<Job__c> jobs = [
            SELECT Id, Name, No_of_Phases__c,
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
        ];

        List<Job_Assignment__c> assignments = [
            SELECT Job__c, Labour__r.Name, Start_Date__c, End_Date__c
            FROM Job_Assignment__c
            WHERE Labour__r.Name != null
        ];

        Map<Id, List<Job_Assignment__c>> jobToAssignments = new Map<Id, List<Job_Assignment__c>>();
        for (Job_Assignment__c a : assignments) {
            if (!jobToAssignments.containsKey(a.Job__c)) {
                jobToAssignments.put(a.Job__c, new List<Job_Assignment__c>());
            }
            jobToAssignments.get(a.Job__c).add(a);
        }

        List<Map<String, Object>> result = new List<Map<String, Object>>();

        for (Job__c job : jobs) {
            Integer phases = job.No_of_Phases__c != null ? Integer.valueOf(job.No_of_Phases__c) : 0;

            for (Integer i = 1; i <= phases; i++) {
                String startField = 'Phase_' + i + '_Start_Date__c';
                String endField = 'Phase_' + i + '_End_Date__c';

                Date phaseStart = (Date)job.get(startField);
                Date phaseEnd = (Date)job.get(endField);

                if (phaseStart != null && phaseEnd != null) {
                    List<Map<String, String>> flattenedLabours = new List<Map<String, String>>();

                    if (jobToAssignments.containsKey(job.Id)) {
                        Map<String, List<Date[]>> rawDateRanges = new Map<String, List<Date[]>>();

                        // Step 1: Collect all relevant date ranges per labour
                        for (Job_Assignment__c a : jobToAssignments.get(job.Id)) {
                            if (a.Start_Date__c != null && a.End_Date__c != null &&
                                a.End_Date__c >= phaseStart && a.Start_Date__c <= phaseEnd) {

                                String name = a.Labour__r.Name;

                                if (!rawDateRanges.containsKey(name)) {
                                    rawDateRanges.put(name, new List<Date[]>());
                                }
                                rawDateRanges.get(name).add(new Date[]{a.Start_Date__c, a.End_Date__c});
                            }
                        }

                        // Step 2: Merge overlapping/consecutive ranges
                        for (String name : rawDateRanges.keySet()) {
                            List<Date[]> ranges = rawDateRanges.get(name);

                            // Sort by start date (manual bubble sort due to Apex limitations)
                            for (Integer j = 0; j < ranges.size(); j++) {
                                for (Integer k = j + 1; k < ranges.size(); k++) {
                                    if (ranges[j][0] > ranges[k][0]) {
                                        Date[] temp = ranges[j];
                                        ranges[j] = ranges[k];
                                        ranges[k] = temp;
                                    }
                                }
                            }

                            Date currentStart = null;
                            Date currentEnd = null;

                            for (Date[] range : ranges) {
                                if (currentStart == null) {
                                    currentStart = range[0];
                                    currentEnd = range[1];
                                } else if (range[0].addDays(-1) <= currentEnd) {
                                    currentEnd = (range[1] > currentEnd) ? range[1] : currentEnd;
                                } else {
                                    flattenedLabours.add(new Map<String, String>{
                                        'name' => name,
                                        'start' => currentStart.format(),
                                        'end' => currentEnd.format()
                                    });
                                    currentStart = range[0];
                                    currentEnd = range[1];
                                }
                            }

                            // Add the last merged range
                            if (currentStart != null && currentEnd != null) {
                                flattenedLabours.add(new Map<String, String>{
                                    'name' => name,
                                    'start' => currentStart.format(),
                                    'end' => currentEnd.format()
                                });
                            }
                        }
                    }

                    result.add(new Map<String, Object>{
                        'projectName' => job.Name,
                        'projectId' => job.Id,
                        'phase' => 'Phase ' + i,
                        'startDate' => phaseStart,
                        'endDate' => phaseEnd,
                        'labours' => flattenedLabours // ✅ FLATTENED ARRAY
                    });
                }
            }
        }

        return result;
    }
}