trigger QuoteItemTrigger on Quote_Item__c (after insert) {
    /*List<Quote_Item__c> updates = new List<Quote_Item__c>();

    // Query needed fields because Trigger.new does not have RecordType.DeveloperName
    List<Quote_Item__c> qlis = [
        SELECT Id, RecordType.DeveloperName, TotalLabourCost__c, Total_Project_Cost__c, Total_Profit__c
        FROM Quote_Item__c
        WHERE Id IN :Trigger.newMap.keySet()
    ];

    for (Quote_Item__c qli : qlis) {
        Decimal finalQuotePrice;

        if (qli.RecordType.DeveloperName == 'Labour Only') {
            finalQuotePrice = qli.TotalLabourCost__c;
        } else {
            finalQuotePrice = (qli.Total_Project_Cost__c != null ? qli.Total_Project_Cost__c : 0) +
                              (qli.Total_Profit__c != null ? qli.Total_Profit__c : 0);
        }

        updates.add(new Quote_Item__c(
            Id = qli.Id,
            Final_Quote_Price__c = finalQuotePrice
        ));
    }

    if (!updates.isEmpty()) {
        update updates;
    }*/
}