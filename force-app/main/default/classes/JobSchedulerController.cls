public with sharing class JobSchedulerController {
    
    @AuraEnabled(cacheable=true)
    public static List<Labour__c> getAllWorkers() {
        return [SELECT Id, Name FROM Labour__c WHERE Unavailable__c != true];
    }

    @AuraEnabled
    public static void assignWorkerToJob(Id jobId, Id labourId, Date startDate, Date endDate) {
        if (startDate == null || endDate == null || jobId == null || labourId == null) return;

        List<Job_Assignment__c> assignments = new List<Job_Assignment__c>();
        Date current = startDate;

        while (current <= endDate) {
            assignments.add(new Job_Assignment__c(
                Job__c = jobId,
                Labour__c = labourId,
                Start_Date__c = current,
                End_Date__c = current,
                Hours__c = 7.6
            ));
            current = current.addDays(1);
        }

        insert assignments;

        Labour__c labour = [SELECT Id FROM Labour__c WHERE Id = :labourId LIMIT 1];
        labour.Unavailable__c = false;
        update labour;
    }

    @AuraEnabled(cacheable=true)
    public static List<Job_Assignment__c> getAssignments(Id jobId) {
        return [
            SELECT Id, Labour__c, Labour__r.Name, Start_Date__c, End_Date__c
            FROM Job_Assignment__c
            WHERE Job__c = :jobId
        ];
    }

    @AuraEnabled
    public static void removeWorkerFromJob(Id assignmentId) {
        if (assignmentId == null) return;

        Job_Assignment__c assignment = [
            SELECT Id FROM Job_Assignment__c WHERE Id = :assignmentId LIMIT 1
        ];
        
        delete assignment;
    }

    @AuraEnabled
    public static void updateLabourAvailability(Id labourId, String reason, String days, Date startUnavailableDate, String reason1) {
        if (labourId == null || String.isBlank(reason) || String.isBlank(days) || startUnavailableDate == null) return;

        Integer numDays = Integer.valueOf(days);

        // Step 1: Update Labour record
        Labour__c labour = [SELECT Id FROM Labour__c WHERE Id = :labourId LIMIT 1];
        labour.Not_Available_Reason__c = reason;
        labour.Not_Available_Days__c = days;
        //labour.Unavailable__c = true;
        labour.Unavailablity_Date__c = startUnavailableDate;
        labour.Reason__c = reason1;
        update labour;

        // Step 2: Build set of dates to delete
        Set<Date> targetDates = new Set<Date>();
        for (Integer i = 0; i < numDays; i++) {
            targetDates.add(startUnavailableDate.addDays(i));
        }

        // Step 3: Fetch and delete matching assignments
        List<Job_Assignment__c> toDelete = [
            SELECT Id, Start_Date__c 
            FROM Job_Assignment__c 
            WHERE Labour__c = :labourId AND Start_Date__c IN :targetDates
        ];

        if (!toDelete.isEmpty()) {
            delete toDelete;
        }
    }


    @AuraEnabled
    public static void rescheduleLabourAssignments(Id labourId, Date fromDate, Date toDate, String reason) {
        if (labourId != null) {
            // Calculate unavailable days (inclusive calendar days)
            Integer unavailableDays = 0;
            if (fromDate != null && toDate != null) {
                unavailableDays = fromDate.daysBetween(toDate) + 1;
            }

            // Update Labour record with reason and availability info
            Labour__c labourToUpdate = [
                SELECT Id, Reason__c, Not_Available_Days__c, Unavailable__c
                FROM Labour__c
                WHERE Id = :labourId
                LIMIT 1
            ];
            labourToUpdate.Reason__c = reason;
            labourToUpdate.Unavailable__c = true;
            labourToUpdate.Not_Available_Days__c = String.valueOf(unavailableDays);
            update labourToUpdate;
        }

        // Step 1: Get affected assignments fully inside the range
        List<Job_Assignment__c> affectedAssignments = [
            SELECT Id, Start_Date__c, End_Date__c, Job__c, Labour__c
            FROM Job_Assignment__c
            WHERE Labour__c = :labourId
            AND Start_Date__c >= :fromDate
            AND End_Date__c   <= :toDate
            ORDER BY Start_Date__c
        ];
        if (affectedAssignments.isEmpty()) return;

        // Step 2: Get the latest assignment end date AFTER the leave window
        AggregateResult latestResult = [
            SELECT MAX(End_Date__c) latest
            FROM Job_Assignment__c
            WHERE Labour__c = :labourId
            AND End_Date__c > :toDate
        ];
        Date lastDate = (Date) latestResult.get('latest');
        if (lastDate == null) lastDate = toDate;

        // Step 3: Reschedule (skip weekends)
        Date nextAvailable = getNextWorkingDay(lastDate.addDays(1));

        List<Job_Assignment__c> newAssignments = new List<Job_Assignment__c>();
        List<Job_Assignment__c> assignmentsToUpdate = new List<Job_Assignment__c>();

        for (Job_Assignment__c oldJA : affectedAssignments) {
            // Original duration in calendar days (inclusive length = daysBetween + 1)
            Integer duration = oldJA.Start_Date__c.daysBetween(oldJA.End_Date__c);

            // Mark old assignment as "In Leave"
            oldJA.In_Leave__c = true;
            assignmentsToUpdate.add(oldJA);

            // New assignment, preserving inclusive length in WORKING days
            Job_Assignment__c newJA = new Job_Assignment__c();
            newJA.Job__c = oldJA.Job__c;
            newJA.Labour__c = oldJA.Labour__c;
            newJA.Start_Date__c = nextAvailable;

            // Build End_Date__c by counting only weekdays
            Date calculatedEnd = nextAvailable;
            Integer daysAdded = 0;
            while (daysAdded < duration) {
                calculatedEnd = calculatedEnd.addDays(1);
                if (!isWeekend(calculatedEnd)) {
                    daysAdded++;
                }
            }
            newJA.End_Date__c = calculatedEnd;
            newJA.In_Leave__c = false;
            newAssignments.add(newJA);

            // Advance nextAvailable to the first working day after this new assignment
            nextAvailable = getNextWorkingDay(calculatedEnd.addDays(1));
        }

        if (!assignmentsToUpdate.isEmpty()) update assignmentsToUpdate;
        if (!newAssignments.isEmpty()) insert newAssignments;
    }

    /** Returns true if the given Date is Saturday or Sunday. */
    private static Boolean isWeekend(Date d) {
        // Use GMT to avoid timezone shifting across midnight
        Datetime dt = Datetime.newInstanceGmt(d.year(), d.month(), d.day(), 0, 0, 0);
        Integer dow = Integer.valueOf(dt.format('u')); // 1=Mon ... 6=Sat, 7=Sun
        return (dow == 6 || dow == 7);
    }

    /** Rolls forward to the next Monday if the date is Sat/Sun; otherwise returns the same date. */
    private static Date getNextWorkingDay(Date inputDate) {
        while (isWeekend(inputDate)) {
            inputDate = inputDate.addDays(1);
        }
        return inputDate;
    }

    @AuraEnabled(cacheable=true)
    public static List<Job_Assignment__c> getWorkerAssignments(Id labourId) {
        return [SELECT Id, Job__c, Start_Date__c, End_Date__c 
                FROM Job_Assignment__c 
                WHERE Labour__c = :labourId];
    }



}