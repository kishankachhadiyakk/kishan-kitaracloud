/** 
 * @@
 * #APEX CLASS NAME     : OpportunityValidationHelper
 * Test Class			: OpportunityTriggerTest
 * #DESCRIPTION         : Helper class to perform Opportunity validation and send POC (Proof of Concept) request emails.
 *                        - Wraps calls to utility methods for validating key fields on stage changes.
 *                        - Composes and sends notification emails when Opportunities of type 'POC' are created.
 * Created by           : Kishan Kachhadiya
**/
public class OpportunityValidationHelper {
    /**@@
    * Method Name   : validateKeyFieldsOnStageChange
    * DESCRIPTION   : Validates key fields on Opportunity stage changes by delegating to OpportunityUtil.
    * @param oldMap   Map of old Opportunities (before update).
    * @param newList  List of newly inserted/updated Opportunities.
    @@**/
    public static void validateKeyFieldsOnStageChange(List<Opportunity> newList, Map<Id, Opportunity> oldMap) {
        try {
            OpportunityUtil.validateKeyFieldsOnStageChange(newList, oldMap);
        } catch (Exception ex) {
            NileException.logException(ex);
            throw ex;
        }
    }
    /**@@
    * Method Name   : sendPOCRequestEmailsforOppOwner
    * DESCRIPTION   : Sending Email to Opportunity Owner
    * @param oppList  List of newly inserted Opportunities.
    @@*
    public static void sendPOCRequestEmailsforOppOwner(List<Opportunity> oppList) {
        try {
            OpportunityUtil.sendPOCRequestEmails(oppList);
        } catch (Exception ex) { NileException.logException(ex); throw ex;
        }
    }*/
}