public class QuotePDFExtension {
    public List<QuoteItemNameGroup> groupedQuoteItems { get; set; }
    public List<FileWrapper> accountFiles { get; set; }
    public Opportunity opp { get; set; }
    public Id quoteId;
    public Id quoteAccountId;
    public Id quoteOpportunityId;
    
    public class QuoteItemNameGroup {
        public String quoteItemName { get; set; }
        public List<Quote_Item__c> items { get; set; }
        public Decimal groupTotal { get; set; }
    }
    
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
    
    public QuotePDFExtension(ApexPages.StandardController stdController) {
        Quote quote = (Quote) stdController.getRecord();
        quote = [SELECT Id, AccountId, OpportunityId FROM Quote WHERE Id = :quote.Id];
        this.quoteId = quote.Id;
        this.quoteAccountId = quote.AccountId;
        this.quoteOpportunityId = quote.OpportunityId;
        
        // Get the opportunity related to the quote
        this.opp = [
            SELECT Id, Name, Site_Address__c, Site_Address__Street__s, Site_Address__City__s, Site_Address__StateCode__s, Site_Address__PostalCode__s, Site_Address__CountryCode__s 
            FROM Opportunity 
            WHERE Id = :this.quoteOpportunityId LIMIT 1
        ];
        
        // Initialize the Quote Item Name groups
        this.groupedQuoteItems = new List<QuoteItemNameGroup>();
        
        // Get all quote items grouped by Item Name
        Map<String, List<Quote_Item__c>> itemsByItemName = new Map<String, List<Quote_Item__c>>();
        
        Map<String, String> quoteItemNames = new Map<String, String>();
        
        for (Quote_Item__c item : [
            SELECT Name, Quote_Item_Name__c, Total_Project_Area__c, CreatedDate,Product__c, Description1__c, Qty_Unit__c, Final_Quote_Price__c, Discount_Price__c, Discounted_Final_Quote_Price__c
            FROM Quote_Item__c 
            WHERE Quote__c = :quote.Id
            ORDER BY Quote_Item_Name__c, Name
        ]) {
            String itemName = item.Quote_Item_Name__c;
            if (!itemsByItemName.containsKey(itemName)) {
                itemsByItemName.put(itemName, new List<Quote_Item__c>());
                quoteItemNames.put(itemName, itemName);
            }
            itemsByItemName.get(itemName).add(item);
        }
        
        // Create QuoteItemNameGroup objects
        for (String itemName : itemsByItemName.keySet()) {
            QuoteItemNameGroup grp = new QuoteItemNameGroup();
            grp.quoteItemName = itemName;
            grp.items = itemsByItemName.get(itemName);
            grp.groupTotal = calculateGroupTotal(grp.items);
            this.groupedQuoteItems.add(grp);
        }
        
        this.accountFiles = new List<FileWrapper>();
    }
    
    public  Decimal calculateGroupTotal(List<Quote_Item__c> items) {
        Decimal total = 0;
        for (Quote_Item__c item : items) {
            if (item.Discount_Price__c != null) {
                total += item.Discounted_Final_Quote_Price__c;
            } else if (item.Final_Quote_Price__c != null) {
                total += item.Final_Quote_Price__c;
            }
        }
        return total;
    }
    
    public PageReference initPublicFiles() {
        
        if (this.quoteAccountId != null) {
            Set<String> imageTypes = new Set<String>{'PNG', 'JPG', 'JPEG', 'GIF', 'BMP', 'SVG'};
            Set<Id> contentDocumentIds = new Set<Id>();
            
            // Get all ContentDocumentLinks for the account
            for (ContentDocumentLink link : [
                SELECT ContentDocumentId 
                FROM ContentDocumentLink 
                WHERE LinkedEntityId = :  this.quoteId//this.quoteAccountId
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
                FileWrapper fw = new FileWrapper();
                fw.id = cv.Id;
                fw.name = cv.Title;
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
        return null;
    }
    
    public static ContentDistribution makeFilePublic(ContentVersion cv) {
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
    
    @InvocableMethod(label='CreatPDF & SendEmail')
    public static void savePdfAsAttachment(List<string>quoteid) //List<string>quoteid
    {
        string quoid;
        for(string sn :quoteid)
        {
            quoid = sn;
        }
        try{
            
            Quote qc = [Select id,Name,ContactID, OpportunityId ,Next_Follow_Up_Date__c, AccountId from Quote where id =:quoid];
            system.debug('qc--'+qc);
            
            
            
            Contact con = [Select id,email, Name, AccountId from contact where id  =:qc.ContactID LIMIT 1];
            system.debug('con--'+con);
            
            Opportunity opp = [Select id, Site_Address__c from Opportunity where id =: qc.OpportunityId LIMIT 1 ];
            
            
            
            String addressStr = opp.Site_Address__c.getCity();
            /*if (opp.Site_Address__c != null) {
                if (opp.Site_Address__c.getStreet() != null)
                    addressStr += opp.Site_Address__c.getStreet() + ', ';
                if (opp.Site_Address__c.getCity() != null)
                    addressStr += opp.Site_Address__c.getCity() + ', ';
                if (opp.Site_Address__c.getState() != null)
                    addressStr += opp.Site_Address__c.getState() + ', ';
                if (opp.Site_Address__c.getPostalCode() != null)
                    addressStr += opp.Site_Address__c.getPostalCode() + ', ';
                if (opp.Site_Address__c.getCountry() != null)
                    addressStr += opp.Site_Address__c.getCountry();
                
                // Remove the last comma and space if present
                if (addressStr.endsWith(', ')) {
                    addressStr = addressStr.substring(0, addressStr.length() - 2);
                }
            }*/
            // system.debug('recordId--'+recordId);
            // Render the VF page as PDF
            PageReference pdfPage = Page.QuotePDFPage;
            pdfPage.getParameters().put('id', qc.Id);
            Blob pdfBlob;
            if (Test.isRunningTest() == true)
            {
                pdfBlob = Blob.valueOf('test');
            }
            else
            {
                pdfBlob = pdfPage.getContentAsPDF();
            }
            
            if(qc.Next_Follow_Up_Date__c == null)
            {
                
                    ContentDocument contentDoc;
                ContentVersion contentVersion;
                
                
                contentVersion = new ContentVersion(
                    Title = qc.Name +'QPDF' +System.now().format('yyyyMMddHHmmss') + '.pdf',
                PathOnClient = qc.Name + System.now().format('yyyyMMddHHmmss') + '.pdf',
                VersionData = pdfBlob,
                FirstPublishLocationId = qc.Id,
                Origin = 'C'
                    );
                insert contentVersion;
                
                qc.Quoted_Date__c = Date.today();
                update qc;
                
                if (qc.OpportunityId != null) {
                    Opportunity relatedOpp = [
                        SELECT Id, StageName 
                        FROM Opportunity 
                        WHERE Id = :qc.OpportunityId 
                        LIMIT 1
                    ];
                    relatedOpp.StageName = 'Quote Sent';
                    update relatedOpp;
                    System.debug('Updated Opportunity stage to Quote Sent');
                }
                
                // Retrieve the latest ContentVersion ID
                contentVersion = [SELECT Id, ContentDocumentId FROM ContentVersion WHERE Id = :contentVersion.Id LIMIT 1];
                System.debug('Success: PDF saved as Attachment successfully.'+contentVersion);
                
                // Send Email with PDF attachment
                String baseUrl = System.label.EuroClad_SF_Public_Site;//'https://customization-java-6347--eurodev.sandbox.my.site.com/s/?varQuoteId=';
                String reviewUrl = baseUrl + qc.Id + '&varQuoteStatus=Needs_Review';
                String acceptUrl = baseUrl + qc.Id + '&varQuoteStatus=Approved';
                String rejectUrl = baseUrl +qc.Id + '&varQuoteStatus=Rejected';
                
                
                
                String emailBody = 'Dear ' +con.name+',<br><br>' +
                    'Thank you for the opportunity to quote on your '+addressStr+' project – we '+
                    'really appreciate the opportunity.<br><br>' +
                    'Attached is your Euroclad quote, which includes a breakdown of materials, specs, pricing, and scope based on the details '+
                    'you’ve shared. We’ve tailored it to suitboth the look and performance goals of your project.<br><br>'+
                    '<b>You can review the quote and either approve or request changes using the buttons below:</b><br><br>'+
                    '<a href="' + reviewUrl + '" style="background-color: grey; color: white; padding: 10px; text-decoration: none;">Review Quote</a><br><br>' +
                    '<a href="' + acceptUrl + '" style="background-color: green; color: white; padding: 10px; text-decoration: none;">Accept Quote</a><br><br>' +
                    '<a href="' + rejectUrl + '" style="background-color: red; color: white; padding: 10px; text-decoration: none;">Reject Quote</a><br><br>' +
                    'If you have any questions, want to tweak something, or explore other options, just let us know – we’re always here '+
                    'to help make sure everything lines up with what you need.<br><br>'+
                    'Looking forward to hearing from you again shortly.<br><br>'+
                    'Warm regards,<br><b>The Euroclad Team</b><br><a href="https://euroclad.com.au/">www.euroclad.com.au</a><br>📞07 5610 5755 | ✉️info@euroclad.com.au';
                
                Messaging.SingleEmailMessage email = new Messaging.SingleEmailMessage();
                email.setToAddresses(new String[] { con.Email });
                email.setSubject('Quote PDF: ' + qc.Name);
                email.setHTMLBody(emailBody);
                email.setTargetObjectId(con.Id);
                email.setWhatId(qc.Id);
                email.setSaveAsActivity(true);
                
                Messaging.EmailFileAttachment pdfAttachment = new Messaging.EmailFileAttachment();
                pdfAttachment.setFileName(qc.Name + '.pdf');
                pdfAttachment.setBody(pdfBlob);
                pdfAttachment.setContentType('application/pdf');
                email.setFileAttachments(new Messaging.EmailFileAttachment[] { pdfAttachment });
                
                Messaging.SendEmailResult[] results = Messaging.sendEmail(new Messaging.SingleEmailMessage[] { email });
                
                // Verify email was sent successfully
                if (results != null && results[0].isSuccess()) {
                    System.debug('Success: Email sent successfully to: ' + con.Email);
                } else {
                    System.debug('Error: Email sending failed.');
                }
            }
            else
            {
                // Send Email with PDF attachment
                String baseUrl = System.label.EuroClad_SF_Public_Site;//'https://customization-java-6347--eurodev.sandbox.my.site.com/s/?varQuoteId=';
                String reviewUrl = baseUrl + qc.Id + '&varQuoteStatus=Needs Review';
                String acceptUrl = baseUrl + qc.Id + '&varQuoteStatus=Approved';
                String rejectUrl = baseUrl +qc.Id + '&varQuoteStatus=Rejected';
                
                String emailBody = 'Dear ' +con.name+',<br><br>' +
                    'You have received a quote for review. Please click the link below to accept or reject it.<br><br>' +
                    '<a href="' + reviewUrl + '" style="background-color: grey; color: white; padding: 10px; text-decoration: none;">Review Quote</a><br><br>' +
                    '<a href="' + acceptUrl + '" style="background-color: green; color: white; padding: 10px; text-decoration: none;">Accept Quote</a><br><br>' +
                    '<a href="' + rejectUrl + '" style="background-color: red; color: white; padding: 10px; text-decoration: none;">Reject Quote</a><br><br>' +
                    'Best Regards,<br>Sales Team';
                
                Messaging.SingleEmailMessage email = new Messaging.SingleEmailMessage();
                email.setToAddresses(new String[] { con.Email });
                email.setSubject('Quote PDF: ' + qc.Name);
                email.setHTMLBody(emailBody);
                
                Messaging.EmailFileAttachment pdfAttachment = new Messaging.EmailFileAttachment();
                pdfAttachment.setFileName(qc.Name + '.pdf');
                pdfAttachment.setBody(pdfBlob);
                pdfAttachment.setContentType('application/pdf');
                email.setFileAttachments(new Messaging.EmailFileAttachment[] { pdfAttachment });
                
                Messaging.SendEmailResult[] results = Messaging.sendEmail(new Messaging.SingleEmailMessage[] { email });
                
                // Verify email was sent successfully
                if (results != null && results[0].isSuccess()) {
                    System.debug('Success: Email sent successfully to: ' + con.Email);
                } else {
                    System.debug('Error: Email sending failed.');
                }
                
            }
            //  ApexPages.addMessage(new ApexPages.Message(ApexPages.Severity.CONFIRM, 'PDF saved successfully!'));
        } catch (Exception e) {
            system.debug('Error: ' + e.getMessage());
        }
        
        
    }
}