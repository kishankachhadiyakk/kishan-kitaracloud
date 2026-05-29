public class SendEmailInvocable {
    
    @InvocableMethod(label = 'Send Welcome Email To Contact')
    public static void sendEmail(List<EmailRequest> emailRequestList){
        try{
            if(!emailRequestList.isEmpty()){
                Messaging.SingleEmailMessage[] messages = new List<Messaging.SingleEmailMessage>();
                List<EmailTemplate> emailTemplateList = [SELECT Id, Name, DeveloperName, Subject, HtmlValue, Body 
                                                         FROM EmailTemplate 
                                                         WHERE Name =: emailRequestList[0].emailTemplateName  LIMIT 1];
                
                //Change the email address to adrena@nilesecure.com
                List<OrgWideEmailAddress> orgWideAddList = [SELECT Id 
                                                            FROM OrgWideEmailAddress 
                                                            WHERE Address =: emailRequestList[0].senderAddress LIMIT 1];
                
                if(orgWideAddList.isEmpty() || emailTemplateList.isEmpty()){
                    return;
                }
                
                for(EmailRequest emailReq : emailRequestList){
                    Messaging.SingleEmailMessage emailMsg = new Messaging.SingleEmailMessage();
                    emailMsg.setTemplateID(emailTemplateList[0].Id);
                    emailMsg.setTargetObjectId(emailReq.contactId);
                    if (emailReq.opportunityId != null && emailReq.opportunityId != '') {
                        emailMsg.setWhatId(emailReq.opportunityId);
                    }
                    List<String> ccAddressList = new List<String>();
                    ccAddressList.add(emailReq.ccAddress);
                    if(emailReq.ccAddress1 != null && emailReq.ccAddress1 != ''){
                        ccAddressList.add(emailReq.ccAddress1);
                    }
                    emailMsg.setCcAddresses(ccAddressList);
                    emailMsg.setOrgWideEmailAddressId(orgWideAddList[0].Id);
                    messages.add(emailMsg);
                }
                Messaging.sendEmail(messages);
            }
            
        }catch(Exception e){
            NileException.logException(e);
        }
        
    }
    
    public class EmailRequest
    {
        @InvocableVariable(label = 'ccAddress' required = true)
        public String ccAddress;
        @InvocableVariable(label = 'Record Owner Email' )
        public String ccAddress1;
        @InvocableVariable(label = 'senderAddress' required = true)
        public String senderAddress;
        @InvocableVariable(label = 'Template to Send Welcome Email' required = true)
        public String emailTemplateName;
        @InvocableVariable(label = 'contactId' required = true)
        public String contactId; 
        @InvocableVariable(label = 'Opportunity ID')
        public String opportunityId; 
        
    }
}