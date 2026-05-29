public class Opportunityreminderfor180days {
    
    public static final List<String> NOTIFICATION_RECIPIENTS = new List<String>{
       Constant.USER_EMAIL_DANIEL_COOKS,
       Constant.USER_EMAIL_SURBHI_KAUL,
   	   Constant.USER_EMAIL_JAIME_VELA,
       Constant.USER_EMAIL_FANNY_KRISTYATI,
       Constant.USER_EMAIL_PAUL_JOSEPH
    };
   
    /**
     * Flow-invocable method to process Opportunity notifications
     * @param requests List of request to process
     */
    @InvocableMethod(label='Opportunity Reminder for 180days' description='Sends notifications for opportunities Contract Renewal')
    public static void contractRenewalnotifications(List<RequestWrapper> requests) {
        set<Id> sOppId = new set<Id>();
        for(RequestWrapper rw: requests){
            sOppId.add(rw.OpportunityId);
        }
        if(!sOppId.isEmpty()){
            List<Opportunity> opportunityList = [SELECT Id, CreatedById FROM Opportunity WHERE Id IN: sOppId];
            sendNotifications(opportunityList);
        }
        
    }
    
    /**
     * Send email notifications for opportunities
     * @param opp The Opportunity requiring notification
     */
    public static void sendNotifications(List<Opportunity> oppList) {
        EmailTemplate et = [SELECT Id, Htmlvalue, Body, Subject 
                          FROM EmailTemplate 
                          WHERE DeveloperName =: Constant.EMAIL_CONTRACT_RENEWAL_REMINDER_180_DAYS
                          LIMIT 1];
        
        OrgWideEmailAddress owea = [SELECT Id FROM OrgWideEmailAddress WHERE Address =: Constant.ORGWIDEDEFAULT_ADDRESS LIMIT 1];
        
        List<Messaging.SingleEmailMessage> messages = new List<Messaging.SingleEmailMessage>();
        for(Opportunity opp: oppList){
            Messaging.SingleEmailMessage message1 = Messaging.renderStoredEmailTemplate(et.Id, opp.CreatedById, opp.Id);
            Messaging.SingleEmailMessage message = new Messaging.SingleEmailMessage();
            message.setTargetObjectId(opp.CreatedById);
            message.setSaveAsActivity(false);
            message.setSubject(message1.getSubject());
            message.setPlainTextBody(message1.getPlainTextBody());
            message.setHtmlBody(message1.getHtmlBody());
            message.setToAddresses(NOTIFICATION_RECIPIENTS);
            message.setOrgWideEmailAddressId(owea.Id);
            messages.add(message);
        }
        
        if (!messages.isEmpty()) {
            try {
                Messaging.sendEmail(messages);
            } catch (Exception e) {
                System.debug('Error sending CSM notification emails: ' + e.getMessage());
                throw new OpportunityNotificationException('Failed to send notification emails: ' + e.getMessage());
            }
        }
    }
    
    // Custom exception class for better error handling
    public class OpportunityNotificationException extends Exception {}
    public class RequestWrapper {
        @InvocableVariable(required = true)
        public String OpportunityId;
        
    }
}