public with sharing class LabourStatusController {
    @AuraEnabled(cacheable=true)
    public static Map<String, Object> getLabourStatusData(Date fromDate, Date toDate) {
        // Fetch only active labours
        List<Labour__c> allLabours = [
            SELECT Id, Name 
            FROM Labour__c 
        ];

        // Fetch all assignments within the date range
        List<Job_Assignment__c> assignments = [
            SELECT Id, Labour__c, Start_Date__c, End_Date__c
            FROM Job_Assignment__c
            //WHERE Start_Date__c <= :toDate AND End_Date__c >= :fromDate
        ];

        // Group assignments by Labour Id
        Map<Id, List<Job_Assignment__c>> labourAssignments = new Map<Id, List<Job_Assignment__c>>();
        for (Job_Assignment__c ja : assignments) {
            if (!labourAssignments.containsKey(ja.Labour__c)) {
                labourAssignments.put(ja.Labour__c, new List<Job_Assignment__c>());
            }
            labourAssignments.get(ja.Labour__c).add(ja);
        }

        // Preload last known end date for each labour for fallback
        Map<Id, Date> labourLastEndMap = new Map<Id, Date>();
        for (AggregateResult ar : [
            SELECT Labour__c labourId, MAX(End_Date__c) maxEnd
            FROM Job_Assignment__c
            GROUP BY Labour__c
        ]) {
            labourLastEndMap.put((Id)ar.get('labourId'), (Date)ar.get('maxEnd'));
        }

        // Lists to return
        List<Map<String, Object>> assigned = new List<Map<String, Object>>();
        List<Map<String, Object>> available = new List<Map<String, Object>>();
        List<Map<String, Object>> unavailable = new List<Map<String, Object>>();

        // Evaluate each labour
        for (Labour__c l : allLabours) {
            List<Job_Assignment__c> relevantAssignments = new List<Job_Assignment__c>();

            // Filter only overlapping assignments for this labour
            if (labourAssignments.containsKey(l.Id)) {
                for (Job_Assignment__c ja : labourAssignments.get(l.Id)) {
                    if (ja.Start_Date__c <= toDate && ja.End_Date__c >= fromDate) {
                        relevantAssignments.add(ja);
                    }
                }
            }

            if (!relevantAssignments.isEmpty()) {
                // Mark as Assigned
                Date maxEnd = null;
                for (Job_Assignment__c ja : relevantAssignments) {
                    if (maxEnd == null || ja.End_Date__c > maxEnd) {
                        maxEnd = ja.End_Date__c;
                    }
                }

                assigned.add(new Map<String, Object>{
                    'name' => l.Name,
                    'availableFrom' => maxEnd != null ? maxEnd.addDays(1) : null
                });

            } else {
                // Not assigned in current range: check past end date
                Date lastEnd = labourLastEndMap.get(l.Id);
                if (lastEnd == null || lastEnd < fromDate) {
                    available.add(new Map<String, Object>{
                        'name' => l.Name
                    });
                } else {
                    unavailable.add(new Map<String, Object>{
                        'name' => l.Name,
                        'unavailableSince' => lastEnd.addDays(1)
                    });
                }
            }
        }

        return new Map<String, Object>{
            'assigned' => assigned,
            'available' => available,
            'unavailable' => unavailable
        };
    }
}