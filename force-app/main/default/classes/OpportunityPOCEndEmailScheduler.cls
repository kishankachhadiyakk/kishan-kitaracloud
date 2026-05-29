/** 
 * @@
 * #APEX CLASS NAME     : OpportunityPOCEndEmailScheduler
 * #DESCRIPTION         : Used to Schedule every day Email Notification of Opportunity before 14 days of POC End Date
 * Created by           : Kishan Kachhadiya
**/
global class OpportunityPOCEndEmailScheduler implements Schedulable {
    global void execute(SchedulableContext sc) {
        OpportunityUtil.sendPOC14DaysEmails();
    }
}// End Of class