/**@@
#APEX CLASS NAME  : quoteApprovalNotification
#DESCRIPTION      : This Apex class used to send Email Notification when Approval Status is Approved
@@**/
public class quoteApprovalNotification {
    /**@@
        #Method Name   : notificationsFromFlow
        #DESCRIPTION   : This method processes approval notifications triggered from a Flow.
 						 Flow-invocable method to process Approval notifications
     					 @param requests List of request to process
        #Paramaters    : requests (List<Request>)
        #Return Type   : void - No return value, sends email notifications to users
    @@**/
    @InvocableMethod(label='Process update stage' description='Sends notifications for Approval Different stages')
    public static void notificationsFromFlow(List<Request> requests) {
        try{
            Set<Id> approvalIds = new Set<Id>();
            for (Request req : requests) {
                approvalIds.add(req.ApprovalId);
            }
            if (!approvalIds.isEmpty()) {
                List<sbaa__Approval__c> approvals = [SELECT Id, sbaa__Status__c,Quote__c, CreatedById 
                                                     FROM sbaa__Approval__c 
                                                     WHERE Id IN :approvalIds];
                sendNotifications(approvals);
            }
        }catch (Exception ex) {
            NileException.logException(ex);
        }
    }  
     /**@@
        #Method Name   : sendNotifications
        #DESCRIPTION   : This method sends email notifications for the provided approval records.
                         Send email notifications for approvals
                         @param approvals List of Approvals requiring notifications
        #Paramaters    : approvals (List<sbaa__Approval__c>) 
        #Return Type   : void - No return value, sends email notifications to users
    @@**/
    public static void sendNotifications(List<sbaa__Approval__c> approvals) {
        try{
            EmailTemplate et = [SELECT Id, Htmlvalue, Body, Subject 
                                FROM EmailTemplate 
                                WHERE DeveloperName = :Constant.EMAIL_Quote_Approved_Notification
                                LIMIT 1];
            
            List<GroupMember> groupMembers = [SELECT UserOrGroupId FROM GroupMember WHERE Group.DeveloperName =:Constant.QUOTE_APPROVAL_TEAM];
            
            Set<Id> userIds = new Set<Id>();
            for (GroupMember member : groupMembers) {
                if (member.UserOrGroupId != null) {
                    userIds.add(member.UserOrGroupId);
                }
            }
            
            List<User> users = [SELECT Email FROM User WHERE Id IN :userIds];
            
            Map<Id, String> userEmailMap = new Map<Id, String>();
            for (User user : users) {
                if (user.Email != null) {
                    userEmailMap.put(user.Id, user.Email);
                }
            }
            
            List<String> toAddresses = new List<String>();
            for (GroupMember member : groupMembers) {
                if (member.UserOrGroupId != null && userEmailMap.containsKey(member.UserOrGroupId)) {
                    toAddresses.add(userEmailMap.get(member.UserOrGroupId));
                }
            }
            
            if (!toAddresses.isEmpty()) {
                List<Messaging.SingleEmailMessage> messages = new List<Messaging.SingleEmailMessage>();
                for (sbaa__Approval__c approval : approvals) {
                    Messaging.SingleEmailMessage message1 = Messaging.renderStoredEmailTemplate(et.Id, approval.CreatedById, approval.Id);
                    Messaging.SingleEmailMessage message = new Messaging.SingleEmailMessage();
                    message.setSaveAsActivity(false);
                    message.setSubject(message1.getSubject());
                    message.setPlainTextBody(message1.getPlainTextBody());
                    message.setHtmlBody(message1.getHtmlBody());
                    message.setToAddresses(toAddresses);
                    messages.add(message);
                }
                
                if (!messages.isEmpty()) {
                    Messaging.sendEmail(messages);
                }
            }
        } catch (Exception ex) {
            NileException.logException(ex);
        }
    }
    
    
    /**@@
        #Wrapper Class : Request
        #DESCRIPTION   : This class represents a request with an ApprovalId for processing approval notifications.
        #Variables     : ApprovalId (String)
    @@**/
    public class Request {
        @InvocableVariable(required = true)
        public String ApprovalId;
    }
}