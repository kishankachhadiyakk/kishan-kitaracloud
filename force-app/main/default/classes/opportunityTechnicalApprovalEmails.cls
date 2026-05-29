public class opportunityTechnicalApprovalEmails {
    @InvocableMethod(label='Opportunity Technical Approval Emails')
    public static void sendEmail(List<Id> recordId) {
        try{
        String oppId = recordId[0];
        Opportunity opp = [SELECT Id, Name, SA__c, SA__r.Email, OwnerId, Owner.Email FROM Opportunity WHERE Id = :oppId LIMIT 1];
        
        List<Messaging.SingleEmailMessage> emails = new List<Messaging.SingleEmailMessage>();
        
        if (opp.OwnerId != null) {
            sendTemplateEmail(opp.OwnerId, opp, emails);
        }
        
        if (!emails.isEmpty()) {
            Messaging.sendEmail(emails);
        }
        }catch(Exception ex){
            NileException.logException(ex);
        }
    }
    
    private static void sendTemplateEmail(Id primaryRecipientId, Opportunity opp, List<Messaging.SingleEmailMessage> emails) {
        String emailTemDevName = 'Opportunity_Technical_Approval_Emails';
        EmailTemplate emailTem = [Select Id, Name, DeveloperName from EmailTemplate where DeveloperName =:emailTemDevName];
        
        // Render the template for the primary recipient
        Messaging.SingleEmailMessage email = Messaging.renderStoredEmailTemplate(emailTem.Id, primaryRecipientId, opp.Id);
        List<String> ccAddresses = new List<String>();
        if(opp.SA__c != null){
            List<String> additionalRecipients = new List<String>{opp.SA__r.Email};
                //List<String> additionalRecipients = new List<String>{'rahul.gelani@kitaracloud.com'};
                email.setToAddresses(additionalRecipients);
        }
        String ccAddressJoanna = System.Label.Joanna_Email;
        String ccAddressDhrumit = System.Label.Dhrumit_Email;
        if (String.isNotBlank(ccAddressJoanna)) {
            ccAddresses.add(ccAddressJoanna);
        }
        if (String.isNotBlank(ccAddressDhrumit)) {
            ccAddresses.add(ccAddressDhrumit);
        }
        if (!ccAddresses.isEmpty()) {
            email.setCcAddresses(ccAddresses);
        }   
        email.setSaveAsActivity(false);
        emails.add(email);
    }
}