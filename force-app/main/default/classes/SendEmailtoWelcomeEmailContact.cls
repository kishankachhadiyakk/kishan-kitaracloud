/**
 * @@
 * #APEX CLASS NAME       : SendEmailtoWelcomeEmailContact
 * #DESCRIPTION           : This Apex is use to send email to welcome email contact and update timestamp field.
 * #Created By            :
 * #Created Date          :
 * @@
 */
public class SendEmailtoWelcomeEmailContact {
    @AuraEnabled
    public static void sendEmailtocontact(String ccAddress, String ccAddress1, String senderAddress, String emailTemplateName, String contactId, String oppId) {
        
        try{
            List<SendEmailInvocable.EmailRequest> emailRequestList = new List<SendEmailInvocable.EmailRequest>();
            SendEmailInvocable.EmailRequest er = new SendEmailInvocable.EmailRequest();
            er.ccAddress = ccAddress;
            er.ccAddress1 = ccAddress1;
            er.contactId = contactId;
            er.emailTemplateName = emailTemplateName;
            er.opportunityId = oppId;
            er.senderAddress = senderAddress;
            emailRequestList.add(er);
            SendEmailInvocable.sendEmail(emailRequestList);
            
            Opportunity opp = new Opportunity(Id=oppId);
                opp.welcomeEmailTimestamp__c = system.now();
                update opp;
        }catch(Exception e){
            NileException.logException(e);
        }
    }
}