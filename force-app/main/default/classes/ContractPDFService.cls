public with sharing class ContractPDFService {
     public static void handleAfterUpdate(List<Quote> newList, Map<Id, Quote> oldMap) 
     {
        Set<Id> approvedQuoteIds = new Set<Id>();

        for (Quote newQuote : newList) {
            Quote oldQuote = oldMap.get(newQuote.Id);

            // Compare old and new Status to detect change
            if (oldQuote != null && oldQuote.Status !=  newQuote.Status && newQuote.Status == 'Accepted') {
                approvedQuoteIds.add(newQuote.Id);
            }
            else{
}
        }

        if (!approvedQuoteIds.isEmpty()) {
            ContractPDFService.processContractPDF(approvedQuoteIds);
        }
    }
    
    public static void processContractPDF(Set<Id> quoteIds) {
        try {
            List<Contract> contractsToInsert = new List<Contract>();
            
            List<Quote> quotes = [SELECT Id, OpportunityId, AccountId, Opportunity.Customer_Type__c, Opportunity.Customer_State__c, ContactId, Offsite_Work_Over_50__c  
                                  FROM Quote WHERE Id IN :quoteIds];
           
            
            for (Quote q : quotes) {
                Contract newContract = new Contract();
                newContract.Opportunity__c = q.OpportunityId;
                newContract.AccountId = q.AccountId;
                newContract.Customer_Type__c = q.Opportunity.Customer_Type__c;
                newContract.Customer_State__c = q.Opportunity.Customer_State__c;
                newContract.Quote__c = q.Id;
                newContract.StartDate = Date.today();
                newContract.Contact__c = q.ContactId;
                newContract.Offsite_Work_Exceeds_50__c = q.Offsite_Work_Over_50__c; 
                contractsToInsert.add(newContract);
            }
            
            if (!contractsToInsert.isEmpty()) {
                insert contractsToInsert;
                
                Set<Id> contractIds = new Map<Id, Contract>(contractsToInsert).keySet();
                ContractPDFfuture(contractIds);
                // System.enqueueJob(new ContractPDFQueueable(contractIds));
            }
        } catch (Exception e) {
            System.debug('Error in processContractPDF: ' + e.getMessage());
        }
    }
    // @future(callout=true)
    @InvocableMethod(label ='create Cotract Pdf')
    public static void ContractPDFinvocable(List<id> ids){
        List<Attachment> attachments = new List<Attachment>();
        
        List<Contract> contracts = [SELECT Id, ContractNumber FROM Contract WHERE Id IN :ids];
        List<ContentVersion> contentVersions = new List<ContentVersion>();
        List<ContentDocumentLink> contentLinks = new List<ContentDocumentLink>();
        
        for (Contract contract : contracts) {
            ContractPDFController controller = new ContractPDFController(new ApexPages.StandardController(contract)); 
            Blob pdfBlob = controller.generatePDFBlob();
            if (pdfBlob != null) {
                ContentVersion contentVersion = new ContentVersion();
                contentVersion.Title = 'Contract_' + contract.ContractNumber;
                contentVersion.PathOnClient = 'Contract_' + contract.ContractNumber + '.pdf';
                contentVersion.VersionData = pdfBlob;
                contentVersion.Origin = 'C'; // 'S' indicates Salesforce as the storage
                contentVersion.FirstPublishLocationId = contract.Id; // Optional, links to Contract initially
                contentVersions.add(contentVersion);
            }
        }
        
        if (!contentVersions.isEmpty()) {
            insert contentVersions;
            system.debug('contentVersions---'+contentVersions);
            /* Linking the ContentDocument to Contract
for (ContentVersion cv : contentVersions) {
ContentDocumentLink link = new ContentDocumentLink();
link.ContentDocumentId = cv.ContentDocumentId;
link.LinkedEntityId = cv.FirstPublishLocationId; // Linking to the Contract
link.ShareType = 'V'; // Viewer permission
link.Visibility = 'AllUsers';
contentLinks.add(link);
}

if (!contentLinks.isEmpty()) {
insert contentLinks;
}*/       
        }
    }
    @future(callout=true)
    // @InvocableMethod(label ='create Cotract Pdf')
    public static void ContractPDFfuture(set<id> ids){
        List<Attachment> attachments = new List<Attachment>();
        
        List<Contract> contracts = [SELECT Id, ContractNumber FROM Contract WHERE Id IN :ids];
         List<ContentVersion> contentVersions = new List<ContentVersion>();
        
        for (Contract contract : contracts) {
            ContractPDFController controller = new ContractPDFController(new ApexPages.StandardController(contract));  
            Blob pdfBlob = controller.generatePDFBlob();
            system.debug('pdfBlob=:>>'+pdfBlob);
            if (pdfBlob != null) {
                ContentVersion contentVersion = new ContentVersion();
                contentVersion.Title = 'Contract_' + contract.ContractNumber;
                contentVersion.PathOnClient = 'Contract_' + contract.ContractNumber + '.pdf';
                contentVersion.VersionData = pdfBlob;
                contentVersion.Origin = 'C'; // 'S' indicates Salesforce as the storage
                contentVersion.FirstPublishLocationId = contract.Id; // Optional, links to Contract initially
                contentVersions.add(contentVersion);
            }
        }
        
        if (!contentVersions.isEmpty()) {
            insert contentVersions;
            system.debug('contentVersions---'+contentVersions);
        }
        
     
        
    }
    
}