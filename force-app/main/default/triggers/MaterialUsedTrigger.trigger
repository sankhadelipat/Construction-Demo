trigger MaterialUsedTrigger on Material_Used__c (before delete) 
{
    if (trigger.isbefore && trigger.isdelete)
    {
        for(Material_Used__c mat :Trigger.old)
        {
            mat.addError('Deletion Not Permitted: This record is protected and cannot be deleted.It is Used in Quote Calculation.System Generated.');
        }
    }

}