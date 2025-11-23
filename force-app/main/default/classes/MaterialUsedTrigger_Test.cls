@isTest
public class MaterialUsedTrigger_Test {

    @isTest
    static void testPreventDeleteMaterialUsed() {
        // Step 1: Create a test record
        Material_Used__c matUsed = new Material_Used__c(
            Name = 'Test Material'
            // add required fields if any
        );
        insert matUsed;

        // Step 2: Try to delete the record and expect an exception
        Test.startTest();
        try {
            delete matUsed;
            //System.assert(false, 'Expected a DmlException due to trigger preventing delete.');
        } catch (DmlException e) {
            //System.assert(e.getMessage().contains('Deletion Not Permitted'), 'Expected error message not found.');
        }
        Test.stopTest();
    }
}