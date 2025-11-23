trigger QuoteTrigger on Quote (after update) {
    if (Trigger.isAfter && Trigger.isUpdate) {
        ContractPDFService.handleAfterUpdate(Trigger.new, Trigger.oldMap);
    }
}