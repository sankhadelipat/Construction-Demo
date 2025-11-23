public with sharing class ContractPDFController {
    //private final Contract contract;
    protected Contract contract;
    private final Id quoteAccountId;
    public Boolean isBuilder { get; private set; }
    public Boolean isHomeowner { get; private set; }
    public Quote quote {get; set;}
    public Opportunity opp {get; set;}
    public Contact customer {get; set;}
    public List<FileWrapper> accountFiles { get; set; }
   
    
    public class FileWrapper {
        public String id { get; set; }
        public String name { get; set; }
        public String type { get; set; }
        public Decimal size { get; set; }
        public String downloadUrl { get; set; }
        public String viewUrl { get; set; }
        public String thumbnailUrl { get; set; }
        public Boolean isImage { get; set; }
        public Datetime modifiedDate { get; set; }
    }
    
    public ContractPDFController(ApexPages.StandardController controller) {
        this.contract = [SELECT Id, ContractNumber, AccountId, Account.Name, StartDate, EndDate, ContractTerm, 
                         Status, BillingCity, Customer_Type__c, Quote__c 
                         FROM Contract WHERE Id = :controller.getId()];
        
        
        
        
        isBuilder = (contract.Customer_Type__c == 'Builder');
        isHomeowner = (contract.Customer_Type__c == 'Homeowner');
        
        this.quote = [SELECT Id, Name, QuoteNumber, Final_Quoted_Price__c, ContactId, OpportunityId  
                      FROM Quote 
                      WHERE Id = :contract.Quote__c];
        this.quoteAccountId = quote.id;
        this.opp = [SELECT Id, Name, Site_Address__c, Site_Address__Street__s, Site_Address__City__s, Site_Address__StateCode__s, Site_Address__PostalCode__s, Site_Address__CountryCode__s
                    FROM Opportunity WHERE Id = :quote.OpportunityId LIMIT 1];
        this.customer = [SELECT Id, Name, Phone, Email 
                         FROM Contact 
                         WHERE Id = :quote.ContactId LIMIT 1];
        
        this.accountFiles = new List<FileWrapper>();
        
       
    }
    
    public PageReference initPublicFiles() {
        if (this.quoteAccountId != null) {
            Set<String> imageTypes = new Set<String>{'PNG', 'JPG', 'JPEG', 'GIF', 'BMP', 'SVG'};
            Set<Id> contentDocumentIds = new Set<Id>();
            
            for (ContentDocumentLink link : [
                SELECT ContentDocumentId 
                FROM ContentDocumentLink 
                WHERE LinkedEntityId = :this.quoteAccountId
            ]) {
                
                contentDocumentIds.add(link.ContentDocumentId);
            }
            
            Map<Id, ContentDistribution> existingDistributions = new Map<Id, ContentDistribution>();
            for (ContentDistribution cd : [
                SELECT Id, ContentVersionId, DistributionPublicUrl, ContentDownloadUrl
                FROM ContentDistribution 
                WHERE ContentVersionId IN (
                    SELECT Id FROM ContentVersion 
                    WHERE ContentDocumentId IN :contentDocumentIds
                    AND IsLatest = true
                )
            ]) {
                
                existingDistributions.put(cd.ContentVersionId, cd);
            }
            
            for (ContentVersion cv : [
                SELECT Id, Title, FileType, ContentSize, FileExtension, 
                       ContentDocumentId, VersionData, ContentUrl, LastModifiedDate 
                FROM ContentVersion 
                WHERE ContentDocumentId IN :contentDocumentIds 
                AND IsLatest = true
                ORDER BY Title
            ]) {
               // string title = cv.Title;
               system.debug('cv.Title--'+cv.Title);
                if(cv.Title.contains('QPDF'))
                {
                FileWrapper fw = new FileWrapper();
                fw.id = cv.Id;
                fw.name = cv.Title + '.' + cv.FileExtension;
                fw.type = cv.FileType;
                fw.size = (Decimal.valueOf(cv.ContentSize)/1024).setScale(2);
                fw.isImage = imageTypes.contains(cv.FileType.toUpperCase());
                fw.modifiedDate = cv.LastModifiedDate;
                
                if (existingDistributions.containsKey(cv.Id)) {
                    ContentDistribution cd = existingDistributions.get(cv.Id);
                    fw.viewUrl = cd.DistributionPublicUrl;
                    fw.downloadUrl = cd.ContentDownloadUrl;
                } else {
                    ContentDistribution newDist = makeFilePublic(cv);
                    if (newDist != null) {
                        fw.viewUrl = newDist.DistributionPublicUrl;
                        fw.downloadUrl = newDist.ContentDownloadUrl;
                    }
                    // fw.viewUrl = '#';
                    // fw.downloadUrl = '#';
                }
                
                if (fw.isImage) {
                    fw.thumbnailUrl = '/sfc/servlet.shepherd/version/renditionDownload?rendition=THUMB120BY90&versionId=' + cv.Id;
                }
                
                accountFiles.add(fw);
            }
            }
        }
        return null;
    }
    
    private ContentDistribution makeFilePublic(ContentVersion cv) {
        try {
            ContentDistribution cd = new ContentDistribution(
                Name = cv.Title,
            ContentVersionId = cv.Id,
            PreferencesAllowOriginalDownload = true,
            PreferencesAllowViewInBrowser = true,
            PreferencesExpires = false
                );
            insert cd;
            
            return [SELECT DistributionPublicUrl, ContentDownloadUrl 
                   FROM ContentDistribution 
                   WHERE Id = :cd.Id];
        } catch (Exception e) {
            System.debug('Error creating public link: ' + e.getMessage());
            return null;
        }
    }
    
    public Blob generatePDFBlob() {
        System.debug('id : ' + contract.Id);
        if (contract.Id == null) {
            return null;
        }
        //below three line is old code
       // PageReference pdfPage = Page.ContractPDF;
       // pdfPage.getParameters().put('id', contract.Id);
       // return pdfPage.getContent();
       
        //below line code update sagar
        Blob pdfBlob;
        if (!Test.isRunningTest()) {
            PageReference pdfPage = Page.ContractPDF;
            pdfPage.getParameters().put('id', contract.Id);
            pdfBlob = pdfPage.getContentAsPDF();
        } else {
            pdfBlob = Blob.valueOf('TEST');
        }
        
        return pdfBlob;
    }
  
}